import 'package:flutter/material.dart';

import '../services/community_api_service.dart';
import '../utils/user_facing_error.dart';

const _primary = Color(0xFF2D1676);
const _border = Color(0xFFE7E1F4);
const _muted = Color(0xFF6B7280);

class CommunityAdminScreen extends StatefulWidget {
  final CommunityDto community;

  const CommunityAdminScreen({super.key, required this.community});

  @override
  State<CommunityAdminScreen> createState() => _CommunityAdminScreenState();
}

class _CommunityAdminScreenState extends State<CommunityAdminScreen> {
  final _api = CommunityApiService.instance;
  bool _loading = true;
  String? _error;
  List<CommunityMemberDto> _members = const [];
  List<JoinRequestDto> _requests = const [];
  List<CommunityRankingDto> _ranking = const [];
  List<ReportDto> _reports = const [];
  String _rankingRange = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        _api.getMembers(widget.community.id),
        if (widget.community.canManage)
          _api.getJoinRequests(widget.community.id)
        else
          Future.value(<JoinRequestDto>[]),
        _api.getCommunityRanking(widget.community.id, range: _rankingRange),
        if (widget.community.canModerate)
          _api.getReports(widget.community.id)
        else
          Future.value(<ReportDto>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _members = results[0] as List<CommunityMemberDto>;
        _requests = results[1] as List<JoinRequestDto>;
        _ranking = results[2] as List<CommunityRankingDto>;
        _reports = results[3] as List<ReportDto>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = userFacingError(e);
        _loading = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action, String message) async {
    try {
      await action();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userFacingError(e))));
    }
  }

  Future<void> _changeRole(CommunityMemberDto member) async {
    final role = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Chọn vai trò',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            for (final r in const ['MEMBER', 'MODERATOR', 'ADMIN'])
              RadioListTile<String>(
                value: r,
                groupValue: member.role,
                title: Text(r),
                onChanged: (v) => Navigator.pop(context, v),
              ),
          ],
        ),
      ),
    );
    if (role == null || role == member.role) return;
    await _run(
      () async => _api.updateMemberRole(
        communityId: widget.community.id,
        memberId: member.id,
        role: role,
      ),
      'Đã cập nhật vai trò.',
    );
  }

  Future<void> _removeMember(CommunityMemberDto member) async {
    final ok = await _confirm(
      'Xóa thành viên?',
      'Bạn chắc chắn muốn xóa ${member.displayName} khỏi hội nhóm?',
    );
    if (ok != true) return;
    await _run(
      () async => _api.removeMember(
        communityId: widget.community.id,
        memberId: member.id,
      ),
      'Đã xóa thành viên.',
    );
  }

  Future<void> _rejectRequest(JoinRequestDto request) async {
    final reason = await _input(
      'Lý do từ chối',
      'Ví dụ: Không đúng đối tượng tham gia',
    );
    if (reason == null) return;
    await _run(
      () async => _api.rejectJoinRequest(
        communityId: widget.community.id,
        requestId: request.id,
        reason: reason,
      ),
      'Đã từ chối yêu cầu.',
    );
  }

  Future<void> _resolveReport(ReportDto report) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Xử lý báo cáo',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.check_rounded),
              title: const Text('Đánh dấu đã xử lý'),
              onTap: () => Navigator.pop(context, 'RESOLVED'),
            ),
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: const Text('Bỏ qua báo cáo'),
              onTap: () => Navigator.pop(context, 'DISMISSED'),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;
    final note = await _input('Ghi chú xử lý', 'Có thể để trống');
    await _run(
      () async =>
          _api.resolveReport(reportId: report.id, action: action, note: note),
      'Đã xử lý báo cáo.',
    );
  }

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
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

  Future<String?> _input(String title, String hint) async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return value;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length:
          2 +
          (widget.community.canManage ? 1 : 0) +
          (widget.community.canModerate ? 1 : 0),
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'Quản lý ${widget.community.name}',
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              const Tab(text: 'Thành viên'),
              const Tab(text: 'Ranking'),
              if (widget.community.canManage)
                const Tab(text: 'Yêu cầu tham gia'),
              if (widget.community.canModerate) const Tab(text: 'Báo cáo'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _ErrorState(message: _error!, onRetry: _load)
            : TabBarView(
                children: [
                  _MembersTab(
                    members: _members,
                    canManage: widget.community.canManage,
                    onRole: _changeRole,
                    onRemove: _removeMember,
                  ),
                  _RankingTab(
                    ranking: _ranking,
                    range: _rankingRange,
                    onRange: (v) {
                      setState(() => _rankingRange = v);
                      _load();
                    },
                  ),
                  if (widget.community.canManage)
                    _RequestsTab(
                      requests: _requests,
                      onApprove: (r) => _run(
                        () async => _api.approveJoinRequest(
                          communityId: widget.community.id,
                          requestId: r.id,
                        ),
                        'Đã duyệt yêu cầu.',
                      ),
                      onReject: _rejectRequest,
                    ),
                  if (widget.community.canModerate)
                    _ReportsTab(reports: _reports, onResolve: _resolveReport),
                ],
              ),
      ),
    );
  }
}

class _MembersTab extends StatelessWidget {
  final List<CommunityMemberDto> members;
  final bool canManage;
  final ValueChanged<CommunityMemberDto> onRole;
  final ValueChanged<CommunityMemberDto> onRemove;
  const _MembersTab({
    required this.members,
    required this.canManage,
    required this.onRole,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: members.isEmpty
        ? [
            const _EmptyState(
              icon: Icons.people_outline,
              title: 'Chưa có thành viên',
              message: 'Danh sách thành viên sẽ hiển thị tại đây.',
            ),
          ]
        : members
              .map(
                (m) => _MemberTile(
                  member: m,
                  canManage: canManage,
                  onRole: () => onRole(m),
                  onRemove: () => onRemove(m),
                ),
              )
              .toList(),
  );
}

class _MemberTile extends StatelessWidget {
  final CommunityMemberDto member;
  final bool canManage;
  final VoidCallback onRole;
  final VoidCallback onRemove;
  const _MemberTile({
    required this.member,
    required this.canManage,
    required this.onRole,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: CircleAvatar(
        backgroundImage: member.photoUrl == null
            ? null
            : NetworkImage(member.photoUrl!),
        child: member.photoUrl == null
            ? const Icon(Icons.person_rounded)
            : null,
      ),
      title: Text(
        member.displayName,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        '${member.email}\n${member.contributionPoints} điểm đóng góp',
        maxLines: 2,
      ),
      trailing: canManage
          ? PopupMenuButton<String>(
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'role', child: Text('Đổi vai trò')),
                PopupMenuItem(value: 'remove', child: Text('Xóa khỏi nhóm')),
              ],
              onSelected: (v) {
                if (v == 'role') onRole();
                if (v == 'remove') onRemove();
              },
            )
          : _Badge(label: member.role),
    ),
  );
}

class _RequestsTab extends StatelessWidget {
  final List<JoinRequestDto> requests;
  final ValueChanged<JoinRequestDto> onApprove;
  final ValueChanged<JoinRequestDto> onReject;
  const _RequestsTab({
    required this.requests,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: requests.isEmpty
        ? [
            const _EmptyState(
              icon: Icons.mark_email_read_outlined,
              title: 'Không có yêu cầu',
              message: 'Yêu cầu tham gia nhóm riêng tư sẽ xuất hiện tại đây.',
            ),
          ]
        : requests
              .map(
                (r) => Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_add_alt_1_rounded),
                    ),
                    title: Text(
                      r.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${r.email}\n${r.message ?? 'Không có lời nhắn'}',
                    ),
                    trailing: Wrap(
                      spacing: 6,
                      children: [
                        IconButton(
                          onPressed: () => onReject(r),
                          icon: const Icon(Icons.close_rounded),
                        ),
                        IconButton.filled(
                          onPressed: () => onApprove(r),
                          icon: const Icon(Icons.check_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
  );
}

class _RankingTab extends StatelessWidget {
  final List<CommunityRankingDto> ranking;
  final String range;
  final ValueChanged<String> onRange;
  const _RankingTab({
    required this.ranking,
    required this.range,
    required this.onRange,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Tuần'),
            selected: range == 'week',
            onSelected: (_) => onRange('week'),
          ),
          ChoiceChip(
            label: const Text('Tháng'),
            selected: range == 'month',
            onSelected: (_) => onRange('month'),
          ),
          ChoiceChip(
            label: const Text('Tất cả'),
            selected: range == 'all',
            onSelected: (_) => onRange('all'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (ranking.isEmpty)
        const _EmptyState(
          icon: Icons.leaderboard_outlined,
          title: 'Chưa có ranking',
          message: 'Điểm đóng góp trong nhóm sẽ hiển thị tại đây.',
        )
      else
        ...ranking.map(
          (u) => Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  '#${u.rank == 0 ? ranking.indexOf(u) + 1 : u.rank}',
                ),
              ),
              title: Text(
                u.displayName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              trailing: Text(
                '${u.points} điểm',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ),
    ],
  );
}

class _ReportsTab extends StatelessWidget {
  final List<ReportDto> reports;
  final ValueChanged<ReportDto> onResolve;
  const _ReportsTab({required this.reports, required this.onResolve});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: reports.isEmpty
        ? [
            const _EmptyState(
              icon: Icons.report_gmailerrorred_outlined,
              title: 'Không có báo cáo',
              message: 'Báo cáo vi phạm sẽ xuất hiện tại đây.',
            ),
          ]
        : reports
              .map(
                (r) => Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.report_rounded,
                      color: Colors.orange,
                    ),
                    title: Text(
                      '${r.targetType} #${r.targetId} • ${r.reason}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      '${r.details ?? ''}\nNgười báo cáo: ${r.reporterName}\nTrạng thái: ${r.status}',
                    ),
                    trailing: r.status == 'PENDING'
                        ? FilledButton(
                            onPressed: () => onResolve(r),
                            child: const Text('Xử lý'),
                          )
                        : null,
                  ),
                ),
              )
              .toList(),
  );
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 42,
            color: Colors.redAccent,
          ),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _border),
    ),
    child: Column(
      children: [
        Icon(icon, size: 38, color: _primary),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  final String label;
  const _Badge({required this.label});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: _primary.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: _primary,
        fontWeight: FontWeight.w900,
        fontSize: 11,
      ),
    ),
  );
}
