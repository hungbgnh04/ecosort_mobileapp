import 'package:cloud_firestore/cloud_firestore.dart';

import 'google_account_service.dart';

class RewardsSummary {
  final int totalPoints;
  final int weeklyPoints;
  final int monthlyPoints;
  final int missionsClaimedCount;
  final int badgesCount;

  const RewardsSummary({
    required this.totalPoints,
    required this.weeklyPoints,
    required this.monthlyPoints,
    required this.missionsClaimedCount,
    required this.badgesCount,
  });

  static const empty = RewardsSummary(
    totalPoints: 0,
    weeklyPoints: 0,
    monthlyPoints: 0,
    missionsClaimedCount: 0,
    badgesCount: 0,
  );
}

class MissionTemplate {
  final String id;
  final String title;
  final String description;
  final String type;
  final String period;
  final int target;
  final int rewardPoints;
  final String icon;
  final bool isActive;
  final int sortOrder;
  final String? badgeRewardId;

  const MissionTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.period,
    required this.target,
    required this.rewardPoints,
    required this.icon,
    required this.isActive,
    required this.sortOrder,
    this.badgeRewardId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'type': type,
        'period': period,
        'target': target,
        'rewardPoints': rewardPoints,
        'icon': icon,
        'isActive': isActive,
        'sortOrder': sortOrder,
        'badgeRewardId': badgeRewardId,
      };

  static MissionTemplate fromJson(Map<String, dynamic> j) {
    return MissionTemplate(
      id: (j['id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      type: (j['type'] ?? '').toString(),
      period: (j['period'] ?? '').toString(),
      target: _toInt(j['target']),
      rewardPoints: _toInt(j['rewardPoints']),
      icon: (j['icon'] ?? 'task').toString(),
      isActive: (j['isActive'] ?? true) == true,
      sortOrder: _toInt(j['sortOrder']),
      badgeRewardId: j['badgeRewardId']?.toString(),
    );
  }
}

class UserMission {
  final String id;
  final String templateId;
  final String title;
  final String description;
  final String type;
  final String period;
  final String periodKey;
  final int target;
  final int current;
  final int rewardPoints;
  final String status;
  final bool claimed;
  final String icon;
  final String? badgeRewardId;

  const UserMission({
    required this.id,
    required this.templateId,
    required this.title,
    required this.description,
    required this.type,
    required this.period,
    required this.periodKey,
    required this.target,
    required this.current,
    required this.rewardPoints,
    required this.status,
    required this.claimed,
    required this.icon,
    this.badgeRewardId,
  });

  bool get isCompleted => status == 'completed' || status == 'claimed' || current >= target;

  static UserMission fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final j = doc.data() ?? <String, dynamic>{};
    return UserMission(
      id: doc.id,
      templateId: (j['templateId'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      description: (j['description'] ?? '').toString(),
      type: (j['type'] ?? '').toString(),
      period: (j['period'] ?? '').toString(),
      periodKey: (j['periodKey'] ?? '').toString(),
      target: _toInt(j['target']),
      current: _toInt(j['current']),
      rewardPoints: _toInt(j['rewardPoints']),
      status: (j['status'] ?? 'in_progress').toString(),
      claimed: (j['claimed'] ?? false) == true,
      icon: (j['icon'] ?? 'task').toString(),
      badgeRewardId: j['badgeRewardId']?.toString(),
    );
  }
}

class RankingUser {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int totalPoints;
  final int weeklyPoints;
  final int monthlyPoints;

  const RankingUser({
    required this.uid,
    required this.displayName,
    required this.photoUrl,
    required this.totalPoints,
    required this.weeklyPoints,
    required this.monthlyPoints,
  });

  int pointsForRange(String range) {
    switch (range) {
      case 'week':
        return weeklyPoints;
      case 'month':
        return monthlyPoints;
      default:
        return totalPoints;
    }
  }

  static RankingUser fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final j = doc.data() ?? <String, dynamic>{};
    return RankingUser(
      uid: doc.id,
      displayName: (j['displayName'] ?? 'Người dùng').toString(),
      photoUrl: j['photoUrl']?.toString(),
      totalPoints: _toInt(j['totalPoints']),
      weeklyPoints: _toInt(j['weeklyPoints']),
      monthlyPoints: _toInt(j['monthlyPoints']),
    );
  }
}

class RewardsFirestoreService {
  RewardsFirestoreService._();
  static final RewardsFirestoreService instance = RewardsFirestoreService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const List<MissionTemplate> _fallbackTemplates = [
    MissionTemplate(
      id: 'daily_scan_3',
      title: 'Scan 3 món rác',
      description: 'Phân loại 3 món rác trong hôm nay',
      type: 'scan_count',
      period: 'daily',
      target: 3,
      rewardPoints: 20,
      icon: 'scan',
      isActive: true,
      sortOrder: 1,
    ),
    MissionTemplate(
      id: 'daily_feedback_1',
      title: 'Phản hồi 1 kết quả sai',
      description: 'Gửi phản hồi khi AI nhận sai nhãn',
      type: 'wrong_label_feedback_count',
      period: 'daily',
      target: 1,
      rewardPoints: 15,
      icon: 'feedback',
      isActive: true,
      sortOrder: 2,
    ),
    MissionTemplate(
      id: 'daily_learn_1',
      title: 'Học 1 bài kiến thức',
      description: 'Hoàn thành 1 bài kiến thức xanh',
      type: 'knowledge_article_complete',
      period: 'daily',
      target: 1,
      rewardPoints: 10,
      icon: 'learn',
      isActive: true,
      sortOrder: 3,
    ),
    MissionTemplate(
      id: 'weekly_hazardous_2',
      title: 'Xử lý đúng 2 món nguy hại',
      description: 'Hoàn thành xử lý đúng 2 món rác nguy hại trong tuần này',
      type: 'hazardous_disposal_count',
      period: 'weekly',
      target: 2,
      rewardPoints: 50,
      icon: 'hazard',
      isActive: true,
      sortOrder: 4,
      badgeRewardId: 'hazardous_rookie',
    ),
  ];

  Future<String?> currentUid() async {
    final user = GoogleAccountService.instance.currentUser.value;
    if (user == null) return null;
    return user.id;
  }

  Future<void> _upsertUserCore(String uid) async {
    final user = GoogleAccountService.instance.currentUser.value;
    if (user == null) return;
    await _db.collection('users').doc(uid).set({
      'displayName': user.displayName ?? 'Người dùng',
      'photoUrl': user.photoUrl,
      'email': user.email,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<List<MissionTemplate>> _activeTemplates() async {
    final snap = await _db
        .collection('mission_templates')
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    if (snap.docs.isNotEmpty) {
      return snap.docs.map((d) => MissionTemplate.fromJson(d.data())).toList(growable: false);
    }

    // Fallback seed to keep feature usable in fresh project.
    final batch = _db.batch();
    for (final t in _fallbackTemplates) {
      batch.set(_db.collection('mission_templates').doc(t.id), t.toJson(), SetOptions(merge: true));
    }
    await batch.commit();
    return _fallbackTemplates;
  }

  Future<void> ensureMissionsForCurrentPeriod(String uid) async {
    await _upsertUserCore(uid);
    final templates = await _activeTemplates();
    final dailyKey = _dailyKey(DateTime.now());
    final weeklyKey = _weeklyKey(DateTime.now());

    final batch = _db.batch();
    for (final t in templates) {
      final key = t.period == 'weekly' ? weeklyKey : dailyKey;
      final missionId = '${key}_${t.id}';
      final ref = _db.collection('users').doc(uid).collection('missions').doc(missionId);
      final existing = await ref.get();
      if (existing.exists) continue;
      batch.set(ref, {
        'templateId': t.id,
        'title': t.title,
        'description': t.description,
        'type': t.type,
        'period': t.period,
        'periodKey': key,
        'target': t.target,
        'current': 0,
        'rewardPoints': t.rewardPoints,
        'status': 'in_progress',
        'claimed': false,
        'icon': t.icon,
        'badgeRewardId': t.badgeRewardId,
        'completedAt': null,
        'claimedAt': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<List<UserMission>> getMissions(String uid, {required String period}) async {
    final periodKey = period == 'weekly' ? _weeklyKey(DateTime.now()) : _dailyKey(DateTime.now());
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('missions')
        .where('period', isEqualTo: period)
        .where('periodKey', isEqualTo: periodKey)
        .get();
    final missions = snap.docs.map(UserMission.fromDoc).toList();
    missions.sort((a, b) {
      if (a.claimed != b.claimed) return a.claimed ? 1 : -1;
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? -1 : 1;
      return a.title.compareTo(b.title);
    });
    return missions;
  }

  Future<void> incrementMissionProgress({
    required String uid,
    required String missionType,
    int amount = 1,
  }) async {
    if (amount <= 0) return;
    await ensureMissionsForCurrentPeriod(uid);

    final dailyKey = _dailyKey(DateTime.now());
    final weeklyKey = _weeklyKey(DateTime.now());
    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('missions')
        .where('type', isEqualTo: missionType)
        .where('claimed', isEqualTo: false)
        .get();

    final batch = _db.batch();
    for (final doc in snap.docs) {
      final data = doc.data();
      final periodKey = (data['periodKey'] ?? '').toString();
      if (periodKey != dailyKey && periodKey != weeklyKey) continue;

      final current = _toInt(data['current']);
      final target = _toInt(data['target']);
      final next = current + amount;
      final done = next >= target;
      batch.update(doc.reference, {
        'current': next > target ? target : next,
        'status': done ? 'completed' : 'in_progress',
        'completedAt': done ? FieldValue.serverTimestamp() : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<int> claimMission({required String uid, required String missionId}) async {
    final userRef = _db.collection('users').doc(uid);
    final missionRef = userRef.collection('missions').doc(missionId);
    final historyRef = userRef.collection('points_history').doc();

    final awarded = await _db.runTransaction<int>((tx) async {
      final missionSnap = await tx.get(missionRef);
      if (!missionSnap.exists) {
        throw StateError('Nhiệm vụ không tồn tại');
      }
      final mission = missionSnap.data()!;
      final claimed = (mission['claimed'] ?? false) == true;
      final status = (mission['status'] ?? 'in_progress').toString();
      final rewardPoints = _toInt(mission['rewardPoints']);
      final title = (mission['title'] ?? 'Nhiệm vụ').toString();
      final badgeRewardId = mission['badgeRewardId']?.toString();

      if (claimed || (status != 'completed' && status != 'claimed')) {
        throw StateError('Nhiệm vụ chưa thể nhận thưởng');
      }

      tx.update(missionRef, {
        'claimed': true,
        'status': 'claimed',
        'claimedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(userRef, {
        'totalPoints': FieldValue.increment(rewardPoints),
        'weeklyPoints': FieldValue.increment(rewardPoints),
        'monthlyPoints': FieldValue.increment(rewardPoints),
        'missionsClaimedCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      tx.set(historyRef, {
        'type': 'mission_claim',
        'missionId': missionId,
        'templateId': mission['templateId'],
        'points': rewardPoints,
        'title': 'Nhận thưởng nhiệm vụ $title',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (badgeRewardId != null && badgeRewardId.isNotEmpty) {
        final badgeRef = userRef.collection('badges').doc(badgeRewardId);
        tx.set(badgeRef, {
          'badgeId': badgeRewardId,
          'title': badgeRewardId,
          'description': 'Phần thưởng từ nhiệm vụ',
          'earnedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        tx.set(userRef, {
          'badgesCount': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }
      return rewardPoints;
    });
    return awarded;
  }

  Future<RewardsSummary> getUserSummary(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return RewardsSummary.empty;
    final j = doc.data() ?? <String, dynamic>{};
    return RewardsSummary(
      totalPoints: _toInt(j['totalPoints']),
      weeklyPoints: _toInt(j['weeklyPoints']),
      monthlyPoints: _toInt(j['monthlyPoints']),
      missionsClaimedCount: _toInt(j['missionsClaimedCount']),
      badgesCount: _toInt(j['badgesCount']),
    );
  }

  Future<List<Map<String, dynamic>>> getBadges(String uid) async {
    final snap = await _db.collection('users').doc(uid).collection('badges').orderBy('earnedAt', descending: true).limit(30).get();
    return snap.docs.map((d) => d.data()).toList(growable: false);
  }

  Future<List<RankingUser>> getRanking(String range, {int limit = 30}) async {
    final field = range == 'week'
        ? 'weeklyPoints'
        : range == 'month'
            ? 'monthlyPoints'
            : 'totalPoints';
    final snap = await _db.collection('users').orderBy(field, descending: true).limit(limit).get();
    return snap.docs.map(RankingUser.fromDoc).toList(growable: false);
  }

  Future<void> syncGuideAwardToFirestore({
    required int points,
    required String title,
    required String guideId,
  }) async {
    final uid = await currentUid();
    if (uid == null || points <= 0) return;
    final userRef = _db.collection('users').doc(uid);
    await _upsertUserCore(uid);
    await userRef.set({
      'totalPoints': FieldValue.increment(points),
      'weeklyPoints': FieldValue.increment(points),
      'monthlyPoints': FieldValue.increment(points),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await userRef.collection('points_history').add({
      'type': 'guide_completion',
      'guideId': guideId,
      'points': points,
      'title': title,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> onWasteScanned() async {
    final uid = await currentUid();
    if (uid == null) return;
    await incrementMissionProgress(uid: uid, missionType: 'scan_count');
  }

  Future<void> onHazardousDisposed() async {
    final uid = await currentUid();
    if (uid == null) return;
    await incrementMissionProgress(uid: uid, missionType: 'hazardous_disposal_count');
  }

  Future<void> onKnowledgeArticleCompleted() async {
    final uid = await currentUid();
    if (uid == null) return;
    await incrementMissionProgress(uid: uid, missionType: 'knowledge_article_complete');
  }

  Future<void> onWrongLabelFeedbackSubmitted() async {
    final uid = await currentUid();
    if (uid == null) return;
    await incrementMissionProgress(uid: uid, missionType: 'wrong_label_feedback_count');
  }

  String _dailyKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _weeklyKey(DateTime dt) {
    final firstDay = DateTime(dt.year, 1, 1);
    final week = ((dt.difference(firstDay).inDays + firstDay.weekday) / 7).ceil();
    return '${dt.year}-W${week.toString().padLeft(2, '0')}';
  }
}

int _toInt(dynamic v) {
  if (v is int) return v;
  return int.tryParse('$v') ?? 0;
}

