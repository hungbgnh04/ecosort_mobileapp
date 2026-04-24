import 'package:flutter/material.dart';

import '../services/points_service.dart';
import '../services/rewards_firestore_service.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  String? _uid;
  int _points = 0;
  int _streak = 0;
  RewardsSummary _summary = RewardsSummary.empty;
  List<UserMission> _daily = const [];
  List<UserMission> _weekly = const [];
  List<Map<String, dynamic>> _badges = const [];
  List<RankingUser> _ranking = const [];
  String _rankingRange = 'all';
  final Set<String> _claimingMissionIds = <String>{};
  bool _loading = true;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uid = await RewardsFirestoreService.instance.currentUid();
      final pts = await PointsService.instance.getTotal();
      final streak = await PointsService.instance.getStreak();
      RewardsSummary summary = RewardsSummary.empty;
      List<UserMission> daily = const [];
      List<UserMission> weekly = const [];
      List<Map<String, dynamic>> badges = const [];
      List<RankingUser> ranking = const [];

      if (uid != null) {
        await RewardsFirestoreService.instance.ensureMissionsForCurrentPeriod(uid);
        final data = await Future.wait([
          RewardsFirestoreService.instance.getUserSummary(uid),
          RewardsFirestoreService.instance.getMissions(uid, period: 'daily'),
          RewardsFirestoreService.instance.getMissions(uid, period: 'weekly'),
          RewardsFirestoreService.instance.getBadges(uid),
          RewardsFirestoreService.instance.getRanking(_rankingRange),
        ]);
        summary = data[0] as RewardsSummary;
        daily = data[1] as List<UserMission>;
        weekly = data[2] as List<UserMission>;
        badges = data[3] as List<Map<String, dynamic>>;
        ranking = data[4] as List<RankingUser>;
      }

      if (!mounted) return;
      setState(() {
        _uid = uid;
        _points = pts;
        _streak = streak;
        _summary = summary;
        _daily = daily;
        _weekly = weekly;
        _badges = badges;
        _ranking = ranking;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không thể tải Rewards: $e';
      });
    }
  }

  Future<void> _reloadRanking(String range) async {
    setState(() => _rankingRange = range);
    final ranking = await RewardsFirestoreService.instance.getRanking(range);
    if (!mounted) return;
    setState(() => _ranking = ranking);
  }

  Future<void> _claimMission(UserMission mission) async {
    final uid = _uid;
    if (uid == null) return;
    if (_claimingMissionIds.contains(mission.id)) return;
    setState(() => _claimingMissionIds.add(mission.id));
    try {
      final awarded = await RewardsFirestoreService.instance.claimMission(uid: uid, missionId: mission.id);
      await PointsService.instance.addExternalReward(
        id: 'mission:${mission.id}:${DateTime.now().millisecondsSinceEpoch}',
        title: 'Nhận thưởng ${mission.title}',
        points: awarded,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bạn đã nhận +$awarded điểm')),
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể nhận thưởng lúc này')),
      );
    } finally {
      if (mounted) {
        setState(() => _claimingMissionIds.remove(mission.id));
      }
    }
  }

  String _rangeLabel() {
    switch (_rankingRange) {
      case 'week':
        return 'Tuần này';
      case 'month':
        return 'Tháng này';
      default:
        return 'Tất cả';
    }
  }

  int _missionDoneToday() {
    return _daily.where((m) => m.claimed || m.isCompleted).length;
  }

  int _scoreFor(RankingUser u) => u.pointsForRange(_rankingRange);

  Widget _buildMissionsTab() {
    const cardBg = Color(0xFFF2EFFA);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: _Card(
                  bg: cardBg,
                  icon: Icons.eco_outlined,
                  title: 'Điểm của bạn',
                  value: '${_summary.totalPoints > 0 ? _summary.totalPoints : _points}',
                  suffix: 'điểm',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _Card(
                  bg: cardBg,
                  icon: Icons.task_alt_outlined,
                  title: 'Hôm nay',
                  value: '${_missionDoneToday()}/${_daily.length}',
                  suffix: 'nhiệm vụ',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _MissionSection(
            title: 'Nhiệm vụ hôm nay',
            missions: _daily,
            loading: _loading,
            claimingMissionIds: _claimingMissionIds,
            onClaim: _claimMission,
          ),
          const SizedBox(height: 14),
          _MissionSection(
            title: 'Thử thách tuần này',
            missions: _weekly,
            loading: _loading,
            claimingMissionIds: _claimingMissionIds,
            onClaim: _claimMission,
          ),
          const SizedBox(height: 8),
          Text('Chuỗi hoạt động: $_streak ngày', style: const TextStyle(fontWeight: FontWeight.w700)),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
    );
  }

  Widget _buildBadgesTab() {
    const cardBg = Color(0xFFF2EFFA);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Text('Đã mở khóa: ${_badges.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final b in _badges)
              Container(
                width: 160,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.workspace_premium_rounded),
                    const SizedBox(height: 6),
                    Text((b['title'] ?? 'Badge').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text((b['description'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            if (_badges.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16)),
                child: const Text('Bạn chưa có huy hiệu nào. Hoàn thành nhiệm vụ để mở khóa!'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildRedeemTab() {
    const cardBg = Color(0xFFF2EFFA);
    final items = const [
      ('Voucher cây xanh', 200),
      ('Bình nước tái sử dụng', 350),
      ('Túi canvas ECOMeSort', 500),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        for (final item in items)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                const Icon(Icons.card_giftcard_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.$1, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${item.$2} điểm'),
                    ],
                  ),
                ),
                OutlinedButton(onPressed: null, child: const Text('Sắp ra mắt')),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRankingTab() {
    const cardBg = Color(0xFFF2EFFA);
    final myIndex = _uid == null ? -1 : _ranking.indexWhere((x) => x.uid == _uid);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFFF2EFFA), Color(0xFFEAF6FF)]),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bảng xếp hạng', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              SizedBox(height: 4),
              Text('Cạnh tranh lành mạnh mỗi ngày'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: const Text('Tuần này'), selected: _rankingRange == 'week', onSelected: (_) => _reloadRanking('week')),
            ChoiceChip(label: const Text('Tháng này'), selected: _rankingRange == 'month', onSelected: (_) => _reloadRanking('month')),
            ChoiceChip(label: const Text('Tất cả'), selected: _rankingRange == 'all', onSelected: (_) => _reloadRanking('all')),
          ],
        ),
        const SizedBox(height: 12),
        if (_ranking.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(14)),
            child: const Text('Chưa có dữ liệu xếp hạng.'),
          )
        else
          for (int i = 0; i < _ranking.length; i++) ...[
            _RankingListItem(
              user: _ranking[i],
              rank: i + 1,
              score: _scoreFor(_ranking[i]),
              isMe: _ranking[i].uid == _uid,
            ),
            const SizedBox(height: 8),
          ],
        if (myIndex == -1 && _uid != null) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF2D1676)),
            ),
            child: Row(
              children: [
                const Icon(Icons.person_rounded, color: Color(0xFF2D1676)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bạn chưa xuất hiện trong top này • ${_rangeLabel()}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text('${_summary.totalPoints} điểm', style: const TextStyle(fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          title: const Text('Điểm thưởng', style: TextStyle(fontWeight: FontWeight.w800)),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Nhiệm vụ'),
              Tab(text: 'Huy hiệu'),
              Tab(text: 'Đổi quà'),
              Tab(text: 'Ranking'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildMissionsTab(),
            _buildBadgesTab(),
            _buildRedeemTab(),
            _buildRankingTab(),
          ],
        ),
      ),
    );
  }
}

class _MissionSection extends StatelessWidget {
  final String title;
  final List<UserMission> missions;
  final bool loading;
  final Set<String> claimingMissionIds;
  final ValueChanged<UserMission> onClaim;

  const _MissionSection({
    required this.title,
    required this.missions,
    required this.loading,
    required this.claimingMissionIds,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    const cardBg = Color(0xFFF2EFFA);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (missions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Chưa có nhiệm vụ nào'),
            )
          else
            for (final m in missions)
              _MissionCard(
                mission: m,
                claiming: claimingMissionIds.contains(m.id),
                onClaim: () => onClaim(m),
              ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  final UserMission mission;
  final bool claiming;
  final VoidCallback onClaim;

  const _MissionCard({required this.mission, required this.claiming, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    final progress = mission.target <= 0 ? 0.0 : (mission.current / mission.target).clamp(0.0, 1.0);
    final canClaim = mission.status == 'completed' && !mission.claimed;
    final statusText = mission.claimed
        ? 'Đã nhận'
        : canClaim
            ? 'Nhận thưởng'
            : mission.isCompleted
                ? 'Hoàn thành'
                : 'Đang làm';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: canClaim ? const Color(0xFF2D1676) : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.task_alt_rounded, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(mission.title, style: const TextStyle(fontWeight: FontWeight.w800))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF2D1676).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('+${mission.rewardPoints}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(mission.description),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(999)),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('${mission.current}/${mission.target}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (canClaim)
                ElevatedButton(
                  onPressed: claiming ? null : onClaim,
                  child: Text(claiming ? 'Đang nhận...' : statusText),
                )
              else
                OutlinedButton(onPressed: null, child: Text(statusText)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RankingListItem extends StatelessWidget {
  final RankingUser user;
  final int rank;
  final int score;
  final bool isMe;

  const _RankingListItem({
    required this.user,
    required this.rank,
    required this.score,
    required this.isMe,
  });

  static const _medals = ['🥇', '🥈', '🥉'];
  static const _medalColors = [
    Color(0xFFFFD700),
    Color(0xFFB0B8C1),
    Color(0xFFCD7F32),
  ];

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    final isTop3 = rank <= 3;
    final medalColor = isTop3 ? _medalColors[rank - 1] : null;
    final bg = isMe
        ? const Color(0xFFF2EFFA)
        : isTop3
            ? Colors.white
            : Colors.white;
    final borderColor = isMe
        ? green
        : isTop3
            ? (medalColor ?? Colors.black).withValues(alpha: 0.30)
            : Colors.black.withValues(alpha: 0.07);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: isTop3 || isMe ? 1.5 : 1),
        boxShadow: isTop3
            ? [
                BoxShadow(
                  color: (medalColor ?? Colors.grey).withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: isTop3
                ? Text(_medals[rank - 1], style: const TextStyle(fontSize: 24), textAlign: TextAlign.center)
                : Text(
                    '#$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF9CA3AF)),
                  ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: isTop3 ? 22 : 18,
            backgroundColor: const Color(0xFFF2EFFA),
            backgroundImage: (user.photoUrl != null && user.photoUrl!.isNotEmpty)
                ? NetworkImage(user.photoUrl!)
                : null,
            child: (user.photoUrl == null || user.photoUrl!.isEmpty)
                ? Text(
                    user.displayName.isEmpty ? '?' : user.displayName[0].toUpperCase(),
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: isTop3 ? 15 : 13),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: isTop3 ? 15 : 14),
                ),
                if (isMe)
                  const Text('Bạn', style: TextStyle(fontSize: 11, color: green, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: isTop3 ? 17 : 15,
                  color: medalColor ?? Colors.black87,
                ),
              ),
              const Text('điểm', style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
            ],
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Color bg;
  final IconData icon;
  final String title;
  final String value;
  final String suffix;

  const _Card({
    required this.bg,
    required this.icon,
    required this.title,
    required this.value,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: green.withValues(alpha: 0.18), shape: BoxShape.circle),
            child: Icon(icon, color: green, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF6B7280))),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text('$value $suffix', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
