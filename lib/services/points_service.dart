import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'rewards_firestore_service.dart';

class PointsEvent {
  final String id;
  final String title;
  final int points;
  final DateTime at;

  const PointsEvent({
    required this.id,
    required this.title,
    required this.points,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'points': points,
    'at': at.toIso8601String(),
  };

  static PointsEvent fromJson(Map<String, dynamic> j) => PointsEvent(
    id: (j['id'] ?? '').toString(),
    title: (j['title'] ?? '').toString(),
    points: (j['points'] ?? 0) is int
        ? j['points'] as int
        : int.tryParse('${j['points']}') ?? 0,
    at:
        DateTime.tryParse((j['at'] ?? '').toString()) ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Simple local points / gamification.
///
/// - Stores total points locally.
/// - Awards points on every completion (no daily per-type limit).
class PointsService {
  PointsService._();

  static final PointsService instance = PointsService._();

  static const _kTotalPoints = 'points_total';
  static const _kHistory = 'points_history_v1';
  static const _kStreakCount = 'points_streak_count_v1';
  static const _kStreakDay = 'points_streak_day_v1';
  static const _kAccountUid = 'points_account_uid_v1';

  String _todayKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _completedKey(String guideId) =>
      'points_completed_${guideId}_${_todayKey()}';

  String _dayKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime? _parseDayKey(String s) {
    final parts = s.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  Future<int> getStreak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kStreakCount) ?? 0;
  }

  Future<void> _updateStreakOnAward(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _dayKey(now);
    final last = prefs.getString(_kStreakDay);
    final current = prefs.getInt(_kStreakCount) ?? 0;

    if (last == today) {
      // already counted today
      return;
    }

    int next = 1;
    final lastDt = last == null ? null : _parseDayKey(last);
    if (lastDt != null) {
      final yesterday = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 1));
      if (_dayKey(yesterday) == last) {
        next = current <= 0 ? 1 : current + 1;
      }
    }
    await prefs.setInt(_kStreakCount, next);
    await prefs.setString(_kStreakDay, today);
  }

  Future<int> getTotal() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kTotalPoints) ?? 0;
  }

  Future<void> cacheTotal(int total) async {
    if (total < 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kTotalPoints, total);
  }

  Future<void> _clearCachedPoints(SharedPreferences prefs) async {
    final completedKeys = prefs
        .getKeys()
        .where((key) => key.startsWith('points_completed_'))
        .toList(growable: false);
    for (final key in completedKeys) {
      await prefs.remove(key);
    }
    await prefs.remove(_kTotalPoints);
    await prefs.remove(_kHistory);
    await prefs.remove(_kStreakCount);
    await prefs.remove(_kStreakDay);
  }

  Future<void> clearForSignedOut() async {
    final prefs = await SharedPreferences.getInstance();
    await _clearCachedPoints(prefs);
    await prefs.remove(_kAccountUid);
  }

  Future<List<PointsEvent>> getHistory({int limit = 30}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kHistory);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final arr = jsonDecode(raw);
      if (arr is! List) return const [];
      final events = arr
          .whereType<Map>()
          .map(
            (m) => PointsEvent.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList();
      events.sort((a, b) => b.at.compareTo(a.at));
      if (events.length > limit) return events.take(limit).toList();
      return events;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _appendHistory(PointsEvent e, {int maxItems = 50}) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getHistory(limit: maxItems);
    final next = [e, ...current];
    final trimmed = next.take(maxItems).map((x) => x.toJson()).toList();
    await prefs.setString(_kHistory, jsonEncode(trimmed));
  }

  /// Award points for completing a guide today.
  /// Returns (awardedPoints, newTotal).
  Future<(int awarded, int total)> awardForGuideCompletion({
    required String guideId,
    required int points,
    String? title,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentTotal = prefs.getInt(_kTotalPoints) ?? 0;
    if (points <= 0) {
      return (0, currentTotal);
    }

    final nextTotal = currentTotal + points;
    await prefs.setInt(_kTotalPoints, nextTotal);

    await _updateStreakOnAward(DateTime.now());

    await _appendHistory(
      PointsEvent(
        id: 'guide:$guideId:${DateTime.now().millisecondsSinceEpoch}',
        title: title ?? 'Hoàn thành hướng dẫn',
        points: points,
        at: DateTime.now(),
      ),
    );

    // Best-effort Firestore sync (keep current local flow stable even if network fails).
    try {
      await RewardsFirestoreService.instance.syncGuideAwardToFirestore(
        points: points,
        title: title ?? 'Hoàn thành hướng dẫn',
        guideId: guideId,
      );
    } catch (_) {
      // ignore sync failures to avoid blocking core flow
    }
    return (points, nextTotal);
  }

  /// Sync totalPoints from Firestore → local SharedPreferences.
  /// Called after login or on startup so local cache reflects server state.
  Future<void> syncFromFirestore() async {
    try {
      final uid = await RewardsFirestoreService.instance.currentUid();
      if (uid == null || uid.isEmpty) return;
      final summary = await RewardsFirestoreService.instance.getUserSummary(
        uid,
      );
      final prefs = await SharedPreferences.getInstance();
      final cachedUid = prefs.getString(_kAccountUid);
      final accountChanged = cachedUid != uid;

      if (accountChanged) {
        await _clearCachedPoints(prefs);
        await prefs.setString(_kAccountUid, uid);
        await prefs.setInt(_kTotalPoints, summary.totalPoints);
        return;
      }

      final local = prefs.getInt(_kTotalPoints) ?? 0;
      // Take the higher value — local might have offline activity not yet synced.
      if (summary.totalPoints > local) {
        await prefs.setInt(_kTotalPoints, summary.totalPoints);
      }
    } catch (_) {
      // Best-effort; never block the login flow.
    }
  }

  /// Add points from an external flow (e.g. mission claim from Firestore)
  /// and persist to local history so Home/Profile stay in sync.
  Future<(int awarded, int total)> addExternalReward({
    required String id,
    required String title,
    required int points,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentTotal = prefs.getInt(_kTotalPoints) ?? 0;
    if (points <= 0) {
      return (0, currentTotal);
    }

    final nextTotal = currentTotal + points;
    await prefs.setInt(_kTotalPoints, nextTotal);
    await _updateStreakOnAward(DateTime.now());
    await _appendHistory(
      PointsEvent(id: id, title: title, points: points, at: DateTime.now()),
    );
    return (points, nextTotal);
  }

  /// Spend points in a reward/redemption flow and keep local history consistent.
  /// Returns (spentPoints, newTotal). If points are insufficient, spentPoints is 0.
  Future<(int spent, int total)> spendPoints({
    required String id,
    required String title,
    required int points,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentTotal = prefs.getInt(_kTotalPoints) ?? 0;
    if (points <= 0 || currentTotal < points) {
      return (0, currentTotal);
    }

    final nextTotal = currentTotal - points;
    await prefs.setInt(_kTotalPoints, nextTotal);
    await _appendHistory(
      PointsEvent(id: id, title: title, points: -points, at: DateTime.now()),
    );
    return (points, nextTotal);
  }
}
