import 'package:flutter/material.dart';

import '../services/community_api_service.dart';
import '../services/user_profile_service.dart';
import 'login_screen.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final _api = CommunityApiService.instance;

  bool _loading = true;
  bool _actionLoading = false;
  bool _loggedIn = false;
  String? _error;
  List<CommunityDto> _communities = const [];
  List<PostDto> _posts = const [];
  List<PostDto> _pendingPosts = const [];
  List<EventDto> _events = const [];
  CommunityDto? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  CommunityDto? _pickSelectedCommunity(List<CommunityDto> communities) {
    if (communities.isEmpty) return null;
    final currentId = _selected?.id;
    if (currentId == null) return communities.first;
    for (final community in communities) {
      if (community.id == currentId) return community;
    }
    return communities.first;
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await UserProfileService.instance.getProfile();
      if (!profile.isGoogleLinked) {
        if (!mounted) return;
        setState(() {
          _loggedIn = false;
          _communities = const [];
          _posts = const [];
          _pendingPosts = const [];
          _events = const [];
          _selected = null;
        });
        return;
      }

      await _api.syncCurrentUser();
      final communities = await _api.getCommunities();
      final selected = _pickSelectedCommunity(communities);

      List<PostDto> posts = const [];
      List<EventDto> events = const [];
      List<PostDto> pendingPosts = const [];

      if (selected != null && selected.joined) {
        final results = await Future.wait<dynamic>([
          _api.getPosts(selected.id),
          _api.getEvents(selected.id),
          if (selected.canModerate) _api.getPendingPosts(selected.id) else Future.value(<PostDto>[]),
        ]);
        posts = results[0] as List<PostDto>;
        events = results[1] as List<EventDto>;
        pendingPosts = results[2] as List<PostDto>;
      }

      if (!mounted) return;
      setState(() {
        _loggedIn = true;
        _communities = communities;
        _selected = selected;
        _posts = posts;
        _events = events;
        _pendingPosts = pendingPosts;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectCommunity(CommunityDto community) async {
    if (_actionLoading) return;
    setState(() {
      _selected = community;
      _posts = const [];
      _events = const [];
      _pendingPosts = const [];
      _error = null;
    });
    await _loadSelectedCommunityData(community);
  }

  Future<void> _loadSelectedCommunityData(CommunityDto community) async {
    if (!community.joined) return;
    try {
      final results = await Future.wait<dynamic>([
        _api.getPosts(community.id),
        _api.getEvents(community.id),
        if (community.canModerate) _api.getPendingPosts(community.id) else Future.value(<PostDto>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _posts = results[0] as List<PostDto>;
        _events = results[1] as List<EventDto>;
        _pendingPosts = results[2] as List<PostDto>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<void> _joinOrLeave() async {
    final community = _selected;
    if (community == null) return;
    await _runAction(() async {
      if (community.joined) {
        await _api.leaveCommunity(community.id);
      } else {
        await _api.joinCommunity(community.id);
      }
    });
  }

  Future<void> _openCreatePost() async {
    final community = _selected;
    if (community == null || !community.joined) return;

    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    var type = community.canModerate ? 'ANNOUNCEMENT' : 'SHARE';

    final shouldCreate = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SingleChildScrollView(
          padding: EdgeInsets.only(left: 18, right: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(community.canModerate ? 'Đăng bài hội nhóm' : 'Gửi bài chờ duyệt', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'Loại bài', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'ANNOUNCEMENT', child: Text('Thông báo')),
                  DropdownMenuItem(value: 'SHARE', child: Text('Chia sẻ')),
                  DropdownMenuItem(value: 'QUESTION', child: Text('Câu hỏi')),
                ],
                onChanged: (value) => setSheetState(() => type = value ?? type),
              ),
              const SizedBox(height: 10),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: contentCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Nội dung', border: OutlineInputBorder())),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: const Icon(Icons.send_rounded),
                  label: Text(community.canModerate ? 'Đăng' : 'Gửi duyệt'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final content = contentCtrl.text.trim();
    titleCtrl.dispose();
    contentCtrl.dispose();
    if (shouldCreate != true || title.isEmpty || content.isEmpty) return;

    await _runAction(() async {
      await _api.createPost(communityId: community.id, type: type, title: title, content: content);
    });
  }

  Future<void> _openPost(PostDto post) async {
    List<CommentDto> comments = const [];
    String? error;
    try {
      comments = await _api.getComments(post.id);
    } catch (e) {
      error = e.toString();
    }

    if (!mounted) return;
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(left: 18, right: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(post.content, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                const Text('Bình luận', style: TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w700))
                else if (comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('Chưa có bình luận.', style: TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700)),
                  )
                else
                  ...comments.map(
                    (comment) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(radius: 15, child: Icon(Icons.person_rounded, size: 16)),
                        title: Text(comment.authorName, style: const TextStyle(fontWeight: FontWeight.w900)),
                        subtitle: Text(comment.content),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'Viết bình luận...', border: OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () async {
                        final text = ctrl.text.trim();
                        if (text.isEmpty) return;
                        try {
                          final created = await _api.addComment(postId: post.id, content: text);
                          ctrl.clear();
                          setSheetState(() => comments = [created, ...comments]);
                        } catch (e) {
                          if (!ctx.mounted) return;
                          ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      },
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _approve(PostDto post) => _runAction(() async => _api.approvePost(post.id));
  Future<void> _reject(PostDto post) => _runAction(() async => _api.rejectPost(post.id, reason: 'Không phù hợp'));
  Future<void> _register(EventDto event) => _runAction(() async => _api.registerEvent(event.id));

  Future<void> _confirm(EventDto event) async {
    final participantId = event.participantId;
    if (participantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thành viên cần đăng ký trước khi xác nhận.')));
      return;
    }
    await _runAction(() async => _api.confirmAttendance(eventId: event.id, participantId: participantId));
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final canModerate = selected?.canModerate == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Hội nhóm xanh', style: TextStyle(fontWeight: FontWeight.w900))),
      floatingActionButton: selected?.joined == true
          ? FloatingActionButton.extended(
              onPressed: _actionLoading ? null : _openCreatePost,
              icon: const Icon(Icons.edit_rounded),
              label: Text(canModerate ? 'Đăng bài' : 'Gửi bài'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 88),
          children: [
            _HeroCard(loggedIn: _loggedIn),
            const SizedBox(height: 12),
            if (!_loggedIn) _LoginRequiredCard(onLogin: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())).then((_) => _load())),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorCard(message: _error!, onRetry: _load),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Hội nhóm từ server', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                if (_loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 10),
            if (_loggedIn && _communities.isEmpty && !_loading)
              const _EmptyState(icon: Icons.groups_2_outlined, title: 'Chưa có hội nhóm', message: 'Hãy kiểm tra seed data trong SQL Server.')
            else if (_communities.isNotEmpty)
              SizedBox(
                height: 154,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _communities.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => _CommunityChoiceCard(
                    community: _communities[i],
                    selected: _communities[i].id == selected?.id,
                    onTap: () => _selectCommunity(_communities[i]),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            if (selected != null) _CommunityHeader(community: selected, actionLoading: _actionLoading, onJoinLeave: _joinOrLeave),
            const SizedBox(height: 14),
            if (selected == null && _loggedIn)
              const _EmptyState(icon: Icons.touch_app_rounded, title: 'Chọn hội nhóm', message: 'Chọn một hội nhóm để xem bài viết và sự kiện.')
            else if (selected != null && !selected.joined)
              const _EmptyState(icon: Icons.lock_open_rounded, title: 'Tham gia để tương tác', message: 'Sau khi tham gia, bạn có thể xem bài, gửi bài, bình luận và đăng ký sự kiện.')
            else if (selected != null) ...[
              _SectionHeader(title: 'Bài viết đã duyệt', count: _posts.length),
              _PostsSection(posts: _posts, onOpen: _openPost),
              const SizedBox(height: 14),
              _SectionHeader(title: 'Sự kiện', count: _events.length),
              _EventsSection(events: _events, canConfirm: canModerate, onRegister: _register, onConfirm: _confirm),
              const SizedBox(height: 14),
              _OverviewTab(community: selected),
              if (canModerate) ...[
                const SizedBox(height: 14),
                _SectionHeader(title: 'Bài chờ duyệt', count: _pendingPosts.length),
                _ModerationSection(posts: _pendingPosts, onApprove: _approve, onReject: _reject),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final bool loggedIn;
  const _HeroCard({required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF2D1676), Color(0xFF6D4ACF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Hội nhóm server-client', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(
          loggedIn ? 'Dữ liệu hội nhóm, bài viết, sự kiện và điểm đang được xử lý qua Spring Boot + SQL Server.' : 'Đăng nhập để tải dữ liệu hội nhóm từ server.',
          style: const TextStyle(color: Color(0xFFEDE9FE), fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: const [
          _WhitePill(icon: Icons.storage_rounded, label: 'SQL Server'),
          _WhitePill(icon: Icons.api_rounded, label: 'REST API'),
          _WhitePill(icon: Icons.admin_panel_settings_rounded, label: 'Kiểm duyệt'),
        ]),
      ]),
    );
  }
}

class _LoginRequiredCard extends StatelessWidget {
  final VoidCallback onLogin;
  const _LoginRequiredCard({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFE7B3))),
      child: Row(children: [
        const Icon(Icons.lock_rounded, color: Color(0xFFEF6C00)),
        const SizedBox(width: 10),
        const Expanded(child: Text('Bạn cần đăng nhập để gọi API hội nhóm.', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B4E16)))),
        FilledButton(onPressed: onLogin, child: const Text('Đăng nhập')),
      ]),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFFECEB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFC7C2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Không tải được dữ liệu server', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB42318))),
        const SizedBox(height: 6),
        Text(message, style: const TextStyle(color: Color(0xFF7A271A), fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Thử lại')),
      ]),
    );
  }
}

class _CommunityChoiceCard extends StatelessWidget {
  final CommunityDto community;
  final bool selected;
  final VoidCallback onTap;
  const _CommunityChoiceCard({required this.community, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF2D1676);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: selected ? color.withValues(alpha: 0.10) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? color : const Color(0xFFE7E1F4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.groups_rounded, color: color)),
            const Spacer(),
            if (community.joined) _MiniBadge(label: community.role ?? 'MEMBER', color: color),
          ]),
          const SizedBox(height: 10),
          Text(community.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(community.category ?? 'Chưa phân loại', style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700, fontSize: 12)),
          const Spacer(),
          Row(children: [
            const Icon(Icons.person_rounded, size: 15, color: color),
            const SizedBox(width: 4),
            Text('${community.memberCount} thành viên', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}

class _CommunityHeader extends StatelessWidget {
  final CommunityDto community;
  final bool actionLoading;
  final VoidCallback onJoinLeave;
  const _CommunityHeader({required this.community, required this.actionLoading, required this.onJoinLeave});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: const Color(0xFF2D1676).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.eco_rounded, color: Color(0xFF2D1676))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(community.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text(community.visibility, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700)),
          ])),
          community.joined ? OutlinedButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Rời')) : FilledButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Tham gia')),
        ]),
        const SizedBox(height: 10),
        Text(community.description ?? 'Chưa có mô tả.', style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _MetricPill(icon: Icons.person_rounded, label: '${community.memberCount} thành viên'),
          _MetricPill(icon: Icons.category_rounded, label: community.category ?? 'Khác'),
          if (community.role != null) _MetricPill(icon: Icons.verified_user_rounded, label: community.role!),
        ]),
      ]),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
        _MiniBadge(label: '$count', color: const Color(0xFF2D1676)),
      ]),
    );
  }
}

class _PostsSection extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onOpen;
  const _PostsSection({required this.posts, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const _EmptyState(icon: Icons.article_outlined, title: 'Chưa có bài viết', message: 'Bài đã duyệt từ server sẽ hiển thị tại đây.');
    return Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, onTap: () => onOpen(post)))).toList());
  }
}

class _ModerationSection extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onApprove;
  final Future<void> Function(PostDto post) onReject;
  const _ModerationSection({required this.posts, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const _EmptyState(icon: Icons.verified_rounded, title: 'Không có bài chờ duyệt', message: 'Bài member gửi sẽ xuất hiện ở đây.');
    return Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, showActions: true, onApprove: () => onApprove(post), onReject: () => onReject(post)))).toList());
  }
}

class _EventsSection extends StatelessWidget {
  final List<EventDto> events;
  final bool canConfirm;
  final Future<void> Function(EventDto event) onRegister;
  final Future<void> Function(EventDto event) onConfirm;
  const _EventsSection({required this.events, required this.canConfirm, required this.onRegister, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const _EmptyState(icon: Icons.event_busy_rounded, title: 'Chưa có sự kiện', message: 'Sự kiện từ server sẽ hiển thị tại đây.');
    return Column(children: events.map((event) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventCard(event: event, canConfirm: canConfirm, onRegister: () => onRegister(event), onConfirm: () => onConfirm(event)))).toList());
  }
}

class _OverviewTab extends StatelessWidget {
  final CommunityDto community;
  const _OverviewTab({required this.community});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Tổng quan hệ thống', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 8),
        const Text('Màn này đã chuyển sang server-client. Trang đã bỏ scroll lồng nhau để tránh treo khi kéo màn hình.', style: TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        _MetricPill(icon: Icons.numbers_rounded, label: 'Community ID: ${community.id}'),
        const SizedBox(height: 8),
        _MetricPill(icon: Icons.security_rounded, label: 'Role: ${community.role ?? 'Chưa tham gia'}'),
      ]),
    );
  }
}

class _PostCard extends StatelessWidget {
  final PostDto post;
  final VoidCallback? onTap;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  const _PostCard({required this.post, this.onTap, this.showActions = false, this.onApprove, this.onReject});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [_MiniBadge(label: _postTypeLabel(post.type), color: const Color(0xFF2D1676)), const SizedBox(width: 8), _MiniBadge(label: post.status, color: post.status == 'PENDING' ? const Color(0xFFEF6C00) : const Color(0xFF1F8A5B))]),
          const SizedBox(height: 8),
          Text(post.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(post.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [const Icon(Icons.person_rounded, size: 15, color: Color(0xFF6B7280)), const SizedBox(width: 4), Expanded(child: Text(post.authorName, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w800)))]),
          if (showActions) ...[
            const SizedBox(height: 12),
            Row(children: [Expanded(child: OutlinedButton.icon(onPressed: onReject, icon: const Icon(Icons.close_rounded), label: const Text('Từ chối'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: onApprove, icon: const Icon(Icons.check_rounded), label: const Text('Duyệt')))]),
          ],
        ]),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final EventDto event;
  final bool canConfirm;
  final VoidCallback onRegister;
  final VoidCallback onConfirm;
  const _EventCard({required this.event, required this.canConfirm, required this.onRegister, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: event.attended ? const Color(0xFFEAF7EF) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.event_available_rounded, color: Color(0xFF2D1676)), const SizedBox(width: 8), Expanded(child: Text(event.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), _MiniBadge(label: '+${event.rewardPoints} điểm', color: const Color(0xFF1F8A5B))]),
        const SizedBox(height: 8),
        Text(event.description ?? 'Không có mô tả.', style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.schedule_rounded, label: event.startTime), if (event.location != null) _MetricPill(icon: Icons.place_rounded, label: event.location!), if (event.maxParticipants != null) _MetricPill(icon: Icons.group_rounded, label: 'Tối đa ${event.maxParticipants}')]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: event.registered ? null : onRegister, icon: Icon(event.attended ? Icons.verified_rounded : event.registered ? Icons.how_to_reg_rounded : Icons.person_add_rounded), label: Text(event.attended ? 'Đã xác nhận' : event.registered ? 'Đã đăng ký' : 'Đăng ký'))),
          if (canConfirm) ...[const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: event.attended ? null : onConfirm, icon: const Icon(Icons.fact_check_rounded), label: const Text('Xác nhận')))],
        ]),
      ]),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const _EmptyState({required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))), child: Column(children: [Icon(icon, size: 38, color: const Color(0xFF2D1676)), const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600))]));
  }
}

class _WhitePill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _WhitePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white24)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: Colors.white, size: 15), const SizedBox(width: 6), Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))]));
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetricPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFFE7E1F4))), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: const Color(0xFF2D1676)), const SizedBox(width: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]));
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)), child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11)));
  }
}

String _postTypeLabel(String type) {
  return switch (type) {
    'ANNOUNCEMENT' => 'Thông báo',
    'QUESTION' => 'Câu hỏi',
    'SHARE' => 'Chia sẻ',
    _ => type,
  };
}
