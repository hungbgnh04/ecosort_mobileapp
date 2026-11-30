import 'package:flutter/material.dart';

import '../services/points_service.dart';
import '../services/rewards_firestore_service.dart';
import '../utils/user_facing_error.dart';
import 'login_screen.dart';
import 'points_history_screen.dart';

class RewardsScreen extends StatefulWidget {
  final int refreshToken;

  const RewardsScreen({super.key, this.refreshToken = 0});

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
  final Set<String> _redeemingIds = <String>{};
  bool _loading = true;
  String? _error;
  Future<void>? _loadFuture;

  Future<void> _load() {
    final existing = _loadFuture;
    if (existing != null) return existing;
    final future = _loadInternal();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) {
        _loadFuture = null;
      }
    });
    return future;
  }

  Future<void> _loadInternal() async {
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
        await RewardsFirestoreService.instance.ensureMissionsForCurrentPeriod(
          uid,
        );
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
        _error = 'Không thể tải Điểm thưởng: $e';
      });
    }
  }

  Future<void> _reloadRanking(String range) async {
    if (_rankingRange != range) {
      setState(() => _rankingRange = range);
    }
    try {
      final ranking = await RewardsFirestoreService.instance.getRanking(range);
      if (!mounted) return;
      setState(() => _ranking = ranking);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userFacingError(
              e,
              fallback: 'Không thể cập nhật bảng xếp hạng lúc này.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _claimMission(UserMission mission) async {
    final uid = _uid;
    if (uid == null) return;
    if (_claimingMissionIds.contains(mission.id)) return;
    setState(() => _claimingMissionIds.add(mission.id));
    try {
      final awarded = await RewardsFirestoreService.instance.claimMission(
        uid: uid,
        missionId: mission.id,
      );
      await PointsService.instance.addExternalReward(
        id: 'mission:${mission.id}:${DateTime.now().millisecondsSinceEpoch}',
        title: 'Nhận thưởng ${mission.title}',
        points: awarded,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Bạn đã nhận +$awarded điểm')));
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

  int get _availablePoints =>
      _summary.totalPoints > 0 ? _summary.totalPoints : _points;

  bool get _isGuest => _uid == null;

  Future<void> _openLogin() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _redeemContribution(_ContributionItem item) async {
    if (_redeemingIds.contains(item.id)) return;
    final balance = _availablePoints;
    if (balance < item.cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bạn cần thêm ${item.cost - balance} điểm để đổi mục này',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Đổi ${item.cost} điểm?'),
        content: Text('${item.title}\n\n${item.description}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _redeemingIds.add(item.id));
    try {
      if (_uid != null) {
        await RewardsFirestoreService.instance.redeemContribution(
          points: item.cost,
          title: item.title,
          description: item.description,
        );
        if (_summary.totalPoints > _points) {
          await PointsService.instance.cacheTotal(_summary.totalPoints);
        }
      }
      final (spent, _) = await PointsService.instance.spendPoints(
        id: 'redeem:${item.id}:${DateTime.now().millisecondsSinceEpoch}',
        title: 'Đổi điểm: ${item.title}',
        points: item.cost,
      );
      if (!mounted) return;
      if (spent == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không đủ điểm để đổi mục này')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã đổi ${item.cost} điểm cho "${item.title}"'),
          ),
        );
        await _load();
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(
              Icons.task_alt_rounded,
              color: Color(0xFF1F8A5B),
              size: 42,
            ),
            title: const Text('Quy đổi thành công'),
            content: Text(
              '${item.title}\n\nĐã sử dụng ${item.cost} điểm xanh. '
              'Đóng góp của bạn đã được ghi nhận.',
              textAlign: TextAlign.center,
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Hoàn tất'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userFacingError(
              e,
              fallback: 'Không thể đổi điểm lúc này. Vui lòng thử lại sau.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _redeemingIds.remove(item.id));
    }
  }

  Widget _buildMissionsTab() {
    if (_isGuest && !_loading) {
      return _AccountRequiredPane(
        title: 'Nhiệm vụ cần tài khoản',
        description:
            'Đăng nhập Google để nhận nhiệm vụ hằng ngày, lưu tiến độ và nhận điểm thưởng vào hồ sơ của bạn.',
        onLogin: _openLogin,
      );
    }
    const cardBg = Color(0xFFF2EFFA);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          _ImpactHeader(
            points: _summary.totalPoints > 0 ? _summary.totalPoints : _points,
            completedToday: _missionDoneToday(),
            dailyTotal: _daily.length,
            streak: _streak,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Card(
                  bg: cardBg,
                  icon: Icons.eco_outlined,
                  title: 'Điểm của bạn',
                  value:
                      '${_summary.totalPoints > 0 ? _summary.totalPoints : _points}',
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
          Text(
            'Chuỗi hoạt động: $_streak ngày',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
        ],
      ),
    );
  }

  Widget _buildBadgesTab() {
    if (_isGuest && !_loading) {
      return _AccountRequiredPane(
        title: 'Huy hiệu cần tài khoản',
        description:
            'Huy hiệu được lưu theo tài khoản Google để bạn không mất thành tích khi đổi máy.',
        onLogin: _openLogin,
      );
    }
    const cardBg = Color(0xFFF2EFFA);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Text(
          'Đã mở khóa: ${_badges.length}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final b in _badges)
              Container(
                width: 160,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.workspace_premium_rounded),
                    const SizedBox(height: 6),
                    Text(
                      (b['title'] ?? 'Badge').toString(),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (b['description'] ?? '').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            if (_badges.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Bạn chưa có huy hiệu nào. Hoàn thành nhiệm vụ để mở khóa!',
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildRedeemTab() {
    if (_isGuest && !_loading) {
      return _AccountRequiredPane(
        title: 'Đổi điểm cần tài khoản',
        description:
            'Đăng nhập Google để xác nhận số dư điểm, lưu lịch sử quy đổi và đồng bộ đóng góp xanh.',
        onLogin: _openLogin,
      );
    }
    final contributionItems = const [
      _ContributionItem(
        id: 'native_tree',
        title: 'Góp cây bản địa',
        cost: 200,
        description:
            'Quy đổi thành lượt đóng góp cho hoạt động trồng và chăm sóc cây.',
        icon: Icons.park_rounded,
      ),
      _ContributionItem(
        id: 'battery_dropoff',
        title: 'Hỗ trợ điểm thu gom pin',
        cost: 350,
        description:
            'Dành điểm để mở rộng hộp thu pin/ắc quy tại trường học, văn phòng.',
        icon: Icons.battery_charging_full_rounded,
      ),
      _ContributionItem(
        id: 'sorting_bags',
        title: 'Tài trợ túi phân loại rác',
        cost: 500,
        description:
            'Hỗ trợ bộ túi phân loại cho hộ gia đình mới bắt đầu phân loại tại nguồn.',
        icon: Icons.inventory_2_rounded,
      ),
    ];
    final balance = _availablePoints;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF2EFFA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7E1F4)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: Color(0xFF2D1676),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bạn có $balance điểm xanh để quy đổi',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
        for (final item in contributionItems)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF7EF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFCBE8D6)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(item.icon, color: const Color(0xFF1F8A5B)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        style: const TextStyle(
                          color: Color(0xFF4B635A),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item.cost} điểm xanh',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _redeemingIds.contains(item.id)
                      ? null
                      : () => _redeemContribution(item),
                  child: Text(
                    _redeemingIds.contains(item.id) ? 'Đang đổi...' : 'Đổi',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRankingTab() {
    if (_isGuest && !_loading) {
      return _AccountRequiredPane(
        title: 'Ranking cần tài khoản',
        description:
            'Đăng nhập Google để xuất hiện trên bảng xếp hạng và so sánh điểm theo tuần/tháng.',
        onLogin: _openLogin,
      );
    }
    const cardBg = Color(0xFFF2EFFA);
    final myIndex = _uid == null
        ? -1
        : _ranking.indexWhere((x) => x.uid == _uid);

    return RefreshIndicator(
      onRefresh: () => _reloadRanking(_rankingRange),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFFF2EFFA), Color(0xFFEAF6FF)],
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bảng xếp hạng',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 4),
                Text('Cạnh tranh lành mạnh mỗi ngày'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Tuần này'),
                selected: _rankingRange == 'week',
                onSelected: (_) => _reloadRanking('week'),
              ),
              ChoiceChip(
                label: const Text('Tháng này'),
                selected: _rankingRange == 'month',
                onSelected: (_) => _reloadRanking('month'),
              ),
              ChoiceChip(
                label: const Text('Tất cả'),
                selected: _rankingRange == 'all',
                onSelected: (_) => _reloadRanking('all'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_ranking.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
              ),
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
                  Text(
                    '${_summary.totalPoints} điểm',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant RewardsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Cập nhật điểm',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Lịch sử điểm',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PointsHistoryScreen()),
              ),
              icon: const Icon(Icons.history_rounded),
            ),
          ],
          title: const Text(
            'Điểm thưởng',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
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
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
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

class _AccountRequiredPane extends StatelessWidget {
  final String title;
  final String description;
  final VoidCallback onLogin;

  const _AccountRequiredPane({
    required this.title,
    required this.description,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFF2EFFA),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE7E1F4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock_person_rounded, color: green),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onLogin,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Đăng nhập Google'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContributionItem {
  final String id;
  final String title;
  final int cost;
  final String description;
  final IconData icon;

  const _ContributionItem({
    required this.id,
    required this.title,
    required this.cost,
    required this.description,
    required this.icon,
  });
}

class _ImpactHeader extends StatelessWidget {
  final int points;
  final int completedToday;
  final int dailyTotal;
  final int streak;

  const _ImpactHeader({
    required this.points,
    required this.completedToday,
    required this.dailyTotal,
    required this.streak,
  });

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF102A2D);
    const green = Color(0xFF1F8A5B);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBE8D6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: green,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.volunteer_activism_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Điểm xanh = đóng góp môi trường',
                  style: TextStyle(
                    color: ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Ưu tiên các hành động có tác động thật: phân loại đúng, làm sạch vật liệu tái chế và cách ly rác nguy hại.',
            style: TextStyle(
              color: Color(0xFF365E52),
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ImpactPill(icon: Icons.eco_rounded, label: '$points điểm xanh'),
              _ImpactPill(
                icon: Icons.task_alt_rounded,
                label: '$completedToday/$dailyTotal hôm nay',
              ),
              _ImpactPill(
                icon: Icons.local_fire_department_rounded,
                label: '$streak ngày liên tục',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ImpactPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFCBE8D6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF1F8A5B)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF21433A),
              fontSize: 12,
            ),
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

  const _MissionCard({
    required this.mission,
    required this.claiming,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final progress = mission.target <= 0
        ? 0.0
        : (mission.current / mission.target).clamp(0.0, 1.0);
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
          color: canClaim
              ? const Color(0xFF2D1676)
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _MissionIcon(name: mission.icon),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mission.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF2D1676).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+${mission.rewardPoints}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(mission.description),
          if (mission.impactLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF7EF),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFCBE8D6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.eco_rounded,
                    size: 14,
                    color: Color(0xFF1F8A5B),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      mission.impactLabel,
                      style: const TextStyle(
                        color: Color(0xFF1F6F4A),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            borderRadius: BorderRadius.circular(999),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '${mission.current}/${mission.target}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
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

class _MissionIcon extends StatelessWidget {
  final String name;

  const _MissionIcon({required this.name});

  @override
  Widget build(BuildContext context) {
    final icon = switch (name) {
      'scan' => Icons.document_scanner_rounded,
      'feedback' => Icons.fact_check_rounded,
      'recycle' || 'learn' => Icons.recycling_rounded,
      'hazard' => Icons.warning_amber_rounded,
      _ => Icons.task_alt_rounded,
    };
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 17, color: const Color(0xFF1F8A5B)),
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

  static const _medals = ['\u{1F947}', '\u{1F948}', '\u{1F949}'];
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
                ? Text(
                    _medals[rank - 1],
                    style: const TextStyle(fontSize: 24),
                    textAlign: TextAlign.center,
                  )
                : Text(
                    '#$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: isTop3 ? 22 : 18,
            backgroundColor: const Color(0xFFF2EFFA),
            backgroundImage:
                (user.photoUrl != null && user.photoUrl!.isNotEmpty)
                ? NetworkImage(user.photoUrl!)
                : null,
            child: (user.photoUrl == null || user.photoUrl!.isEmpty)
                ? Text(
                    user.displayName.isEmpty
                        ? '?'
                        : user.displayName[0].toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: isTop3 ? 15 : 13,
                    ),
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
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: isTop3 ? 15 : 14,
                  ),
                ),
                if (isMe)
                  const Text(
                    'Bạn',
                    style: TextStyle(
                      fontSize: 11,
                      color: green,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
              const Text(
                'điểm',
                style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
              ),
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
            decoration: BoxDecoration(
              color: green.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: green, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '$value $suffix',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
