import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/local_waste_mission_service.dart';
import '../services/points_service.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const _joinedGroupKey = 'community_joined_group_v1';

  int _points = 0;
  int _streak = 0;
  String? _joinedGroupId;
  bool _loading = true;

  final List<_CommunityGroup> _groups = const [
    _CommunityGroup(
      id: 'school_green',
      name: 'Trường học xanh',
      description: 'Góp điểm đổi hộp thu pin cho lớp.',
      members: 128,
      weeklyPoints: 4260,
      icon: Icons.school_rounded,
      color: Color(0xFF2D1676),
    ),
    _CommunityGroup(
      id: 'office_recycle',
      name: 'Văn phòng tái chế',
      description: 'Theo dõi nhựa sạch và điểm thu gom hay dùng.',
      members: 84,
      weeklyPoints: 3180,
      icon: Icons.business_center_rounded,
      color: Color(0xFF1976D2),
    ),
    _CommunityGroup(
      id: 'neighborhood_clean',
      name: 'Khu phố sạch',
      description: 'Tập trung pin, rác nguy hại và lịch thu gom.',
      members: 96,
      weeklyPoints: 2895,
      icon: Icons.location_city_rounded,
      color: Color(0xFF1F8A5B),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final points = await PointsService.instance.getTotal();
    final streak = await PointsService.instance.getStreak();
    if (!mounted) return;
    setState(() {
      _points = points;
      _streak = streak;
      _joinedGroupId = prefs.getString(_joinedGroupKey);
      _loading = false;
    });
  }

  Future<void> _joinGroup(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_joinedGroupKey, id);
    if (!mounted) return;
    setState(() => _joinedGroupId = id);
    final group = _groups.firstWhere((g) => g.id == id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã tham gia ${group.name}')),
    );
  }

  Future<void> _leaveGroup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_joinedGroupKey);
    if (!mounted) return;
    setState(() => _joinedGroupId = null);
  }

  Future<void> _contributeToGoal(GroupGoal goal, int amount) async {
    if (goal.isCompleted || goal.isExpired(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mục tiêu này đã kết thúc.')),
      );
      return;
    }
    if (_points < amount) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bạn cần thêm ${amount - _points} điểm để góp.')),
      );
      return;
    }

    final updated = contributeToGroupGoal(goal: goal, points: amount);
    await PointsService.instance.spendPoints(
      id: 'group_goal:${goal.id}:${DateTime.now().millisecondsSinceEpoch}',
      title: 'Góp điểm: ${goal.title}',
      points: amount,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_goalPointsKey(goal.groupId), updated.currentPoints);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã góp $amount điểm cho mục tiêu nhóm.')),
    );
  }

  _CommunityGroup? get _joinedGroup {
    for (final group in _groups) {
      if (group.id == _joinedGroupId) return group;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final joined = _joinedGroup;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hội nhóm xanh', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            _CommunityHeader(
              loading: _loading,
              points: _points,
              streak: _streak,
              joinedGroupName: joined?.name,
            ),
            const SizedBox(height: 14),
            if (joined != null)
              FutureBuilder<int>(
                future: _loadGoalPoints(joined.id),
                builder: (context, snapshot) {
                  final currentPoints = snapshot.data ?? _defaultGoalPoints(joined.id);
                  final now = DateTime.now();
                  final scans = _mockScansForGroup(joined.id, now);
                  return GroupImpactDashboard(
                    groupId: joined.id,
                    scans: scans,
                    availableUserPoints: _points,
                    goal: createWeeklyGroupGoal(
                      groupId: joined.id,
                      now: now,
                      targetPoints: 1000,
                      currentPoints: currentPoints,
                    ),
                    onContribute: _contributeToGoal,
                  );
                },
              )
            else
              const _NoGroupState(),
            const SizedBox(height: 18),
            const Text('Nhóm gợi ý', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            for (final group in _groups) ...[
              _GroupCard(
                group: group,
                joined: group.id == _joinedGroupId,
                onJoin: () => _joinGroup(group.id),
                onLeave: _leaveGroup,
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class GroupImpactDashboard extends StatelessWidget {
  final String groupId;
  final List<WasteScan> scans;
  final int availableUserPoints;
  final GroupGoal goal;
  final Future<void> Function(GroupGoal goal, int amount) onContribute;

  const GroupImpactDashboard({
    super.key,
    required this.groupId,
    required this.scans,
    required this.availableUserPoints,
    required this.goal,
    required this.onContribute,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hasData = hasGroupScanData(scans, groupId, now: now);
    final missions = generateLocalWasteMissions(scans, groupId, now: now);
    final receipt = generateImpactReceipt(scans, groupId, now: now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GoalCard(
          goal: goal,
          availableUserPoints: availableUserPoints,
          onContribute: onContribute,
        ),
        const SizedBox(height: 12),
        if (!hasData)
          const _NoScanDataState()
        else ...[
          _MissionListCard(missions: missions),
          const SizedBox(height: 12),
          _ImpactReceiptCard(receipt: receipt),
        ],
      ],
    );
  }
}

class _CommunityHeader extends StatelessWidget {
  final bool loading;
  final int points;
  final int streak;
  final String? joinedGroupName;

  const _CommunityHeader({
    required this.loading,
    required this.points,
    required this.streak,
    required this.joinedGroupName,
  });

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF2D1676);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EFFA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7E1F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: primary, shape: BoxShape.circle),
                child: const Icon(Icons.groups_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  joinedGroupName == null ? 'Chọn nhóm để cùng tạo tác động' : 'Bạn đang ở $joinedGroupName',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatPill(icon: Icons.eco_rounded, label: loading ? 'Đang tải' : '$points điểm cá nhân'),
              _StatPill(icon: Icons.local_fire_department_rounded, label: loading ? 'Đang tải' : '$streak ngày liên tục'),
              const _StatPill(icon: Icons.receipt_long_rounded, label: 'Có biên lai tác động'),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final GroupGoal goal;
  final int availableUserPoints;
  final Future<void> Function(GroupGoal goal, int amount) onContribute;

  const _GoalCard({
    required this.goal,
    required this.availableUserPoints,
    required this.onContribute,
  });

  @override
  Widget build(BuildContext context) {
    final progress = goal.targetPoints <= 0 ? 0.0 : (goal.currentPoints / goal.targetPoints).clamp(0.0, 1.0).toDouble();
    final completed = goal.isCompleted;
    final expired = goal.isExpired(DateTime.now());
    final canContribute = !completed && !expired;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: completed ? const Color(0xFFEAF7EF) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: completed ? const Color(0xFFCBE8D6) : const Color(0xFFE7E1F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(completed ? Icons.check_circle_rounded : Icons.savings_rounded, color: const Color(0xFF2D1676)),
              const SizedBox(width: 8),
              Expanded(child: Text(goal.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
              Text(completed ? 'Hoàn thành' : '${goal.currentPoints}/${goal.targetPoints}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 6),
          Text(goal.description, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: progress, minHeight: 9, borderRadius: BorderRadius.circular(999)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: canContribute ? () => onContribute(goal, 50) : null,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Góp 50'),
              ),
              OutlinedButton.icon(
                onPressed: canContribute ? () => onContribute(goal, 100) : null,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Góp 100'),
              ),
              _StatPill(icon: Icons.account_balance_wallet_rounded, label: '$availableUserPoints điểm của bạn'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MissionListCard extends StatelessWidget {
  final List<LocalWasteMission> missions;

  const _MissionListCard({required this.missions});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE7B3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Nhiệm vụ địa phương từ dữ liệu scan', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 8),
          if (missions.isEmpty)
            const Text(
              'Chưa có cụm rác nào đạt 10 lượt quét trong 7 ngày gần đây.',
              style: TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700),
            )
          else
            for (final mission in missions) ...[
              _MissionTile(mission: mission),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _MissionTile extends StatelessWidget {
  final LocalWasteMission mission;

  const _MissionTile({required this.mission});

  @override
  Widget build(BuildContext context) {
    final progress = mission.targetCount <= 0 ? 0.0 : (mission.currentCount / mission.targetCount).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(mission.title, style: const TextStyle(fontWeight: FontWeight.w900))),
              Text(mission.isCompleted ? 'Xong' : '${mission.currentCount}/${mission.targetCount}', style: const TextStyle(fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 5),
          Text(mission.description, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 7, borderRadius: BorderRadius.circular(999)),
        ],
      ),
    );
  }
}

class _ImpactReceiptCard extends StatelessWidget {
  final ImpactReceipt receipt;

  const _ImpactReceiptCard({required this.receipt});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFCBE4FA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.ios_share_rounded, color: Color(0xFF1976D2)),
              SizedBox(width: 8),
              Expanded(child: Text('Impact Receipt tuần này', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ReceiptMetric(value: '${receipt.totalScans}', label: 'món đã phân loại'),
              _ReceiptMetric(value: '${receipt.correctScans}', label: 'phân loại đúng'),
              _ReceiptMetric(value: '${receipt.hazardousWasteCount}', label: 'rác nguy hại'),
              _ReceiptMetric(value: receipt.plasticWeightKg.toStringAsFixed(1), label: 'kg nhựa sạch'),
              _ReceiptMetric(value: '${receipt.usedCollectionPointCount}', label: 'điểm thu gom'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReceiptMetric extends StatelessWidget {
  final String value;
  final String label;

  const _ReceiptMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 128,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1976D2))),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }
}

class _NoGroupState extends StatelessWidget {
  const _NoGroupState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E1F4)),
      ),
      child: const Text(
        'Tham gia một nhóm để mở mục tiêu tuần, nhiệm vụ theo dữ liệu scan và biên lai tác động.',
        style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B7280)),
      ),
    );
  }
}

class _NoScanDataState extends StatelessWidget {
  const _NoScanDataState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E1F4)),
      ),
      child: const Text(
        'Chưa có dữ liệu scan trong 7 ngày gần đây. Khi thành viên scan rác, dashboard sẽ tự tạo nhiệm vụ và receipt.',
        style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B7280)),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final _CommunityGroup group;
  final bool joined;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  const _GroupCard({
    required this.group,
    required this.joined,
    required this.onJoin,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: joined ? group.color.withValues(alpha: 0.10) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: joined ? group.color.withValues(alpha: 0.45) : const Color(0xFFE7E1F4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: group.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
            child: Icon(group.icon, color: group.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(group.name, style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(group.description, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _MiniMetric(icon: Icons.person_rounded, label: '${group.members} thành viên'),
                    _MiniMetric(icon: Icons.bolt_rounded, label: '${group.weeklyPoints} điểm tuần'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          joined
              ? OutlinedButton(onPressed: onLeave, child: const Text('Rời'))
              : FilledButton(onPressed: onJoin, child: const Text('Tham gia')),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE7E1F4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF2D1676)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MiniMetric({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF6B7280)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _CommunityGroup {
  final String id;
  final String name;
  final String description;
  final int members;
  final int weeklyPoints;
  final IconData icon;
  final Color color;

  const _CommunityGroup({
    required this.id,
    required this.name,
    required this.description,
    required this.members,
    required this.weeklyPoints,
    required this.icon,
    required this.color,
  });
}

Future<int> _loadGoalPoints(String groupId) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getInt(_goalPointsKey(groupId)) ?? _defaultGoalPoints(groupId);
}

String _goalPointsKey(String groupId) => 'community_goal_points_$groupId';

int _defaultGoalPoints(String groupId) {
  return switch (groupId) {
    'school_green' => 420,
    'office_recycle' => 360,
    'neighborhood_clean' => 250,
    _ => 0,
  };
}

List<WasteScan> _mockScansForGroup(String groupId, DateTime now) {
  if (groupId == 'office_recycle') {
    return [
      for (var i = 0; i < 12; i++)
        _mockScan(
          id: 'office-plastic-$i',
          groupId: groupId,
          wasteType: 'nhựa',
          district: 'Cầu Giấy',
          ward: i.isEven ? 'Dịch Vọng' : 'Quan Hoa',
          isCorrect: i % 5 != 0,
          disposalStatus: i % 3 == 0 ? 'collection_point_used' : 'classified',
          weightGram: 180,
          createdAt: now.subtract(Duration(days: i % 5)),
        ),
    ];
  }
  if (groupId == 'neighborhood_clean') {
    return [
      for (var i = 0; i < 11; i++)
        _mockScan(
          id: 'hood-battery-$i',
          groupId: groupId,
          wasteType: 'pin',
          district: 'Đống Đa',
          ward: i.isEven ? 'Láng Hạ' : 'Ô Chợ Dừa',
          isCorrect: i % 4 != 0,
          disposalStatus: 'collection_point_used',
          weightGram: 30,
          createdAt: now.subtract(Duration(days: i % 4)),
        ),
    ];
  }
  return [
    for (var i = 0; i < 18; i++)
      _mockScan(
        id: 'school-battery-$i',
        groupId: groupId,
        wasteType: 'pin',
        district: 'Cầu Giấy',
        ward: i.isEven ? 'Dịch Vọng' : 'Nghĩa Đô',
        isCorrect: i % 6 != 0,
        disposalStatus: 'collection_point_used',
        weightGram: 25,
        createdAt: now.subtract(Duration(days: i % 6)),
      ),
    for (var i = 0; i < 8; i++)
      _mockScan(
        id: 'school-plastic-$i',
        groupId: groupId,
        wasteType: 'nhựa',
        district: 'Cầu Giấy',
        ward: 'Dịch Vọng',
        isCorrect: true,
        disposalStatus: i % 2 == 0 ? 'collection_point_used' : 'classified',
        weightGram: 220,
        createdAt: now.subtract(Duration(days: i % 3)),
      ),
  ];
}

WasteScan _mockScan({
  required String id,
  required String groupId,
  required String wasteType,
  required String district,
  required String ward,
  required bool isCorrect,
  required String disposalStatus,
  required int weightGram,
  required DateTime createdAt,
}) {
  return WasteScan(
    id: id,
    userId: 'mock-user',
    groupId: groupId,
    wasteType: wasteType,
    district: district,
    ward: ward,
    isCorrect: isCorrect,
    disposalStatus: disposalStatus,
    weightGram: weightGram,
    createdAt: createdAt,
  );
}
