import 'package:flutter/material.dart';

import '../services/community_api_service.dart';
import '../services/user_profile_service.dart';
import 'login_screen.dart';

enum _CommunityTab { posts, events, overview, moderation }

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const _primary = Color(0xFF2D1676);
  static const _border = Color(0xFFE7E1F4);
  static const _muted = Color(0xFF6B7280);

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
  _CommunityTab _tab = _CommunityTab.posts;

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
        if (_tab == _CommunityTab.moderation && selected?.canModerate != true) {
          _tab = _CommunityTab.posts;
        }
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
      _tab = _CommunityTab.posts;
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
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(left: 18, right: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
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
            ]),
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
      _tab = community.canModerate ? _CommunityTab.posts : _CommunityTab.moderation;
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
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
                  child: Text('Chưa có bình luận.', style: TextStyle(color: _muted, fontWeight: FontWeight.w700)),
                )
              else
                ...comments.map((comment) => _CommentRow(comment: comment)),
              const SizedBox(height: 10),
              Row(children: [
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
              ]),
            ]),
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
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        title: const Text('Hội nhóm xanh', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded))],
      ),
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
            _TopSummaryCard(loggedIn: _loggedIn, loading: _loading),
            const SizedBox(height: 14),
            if (!_loggedIn) _LoginRequiredCard(onLogin: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())).then((_) => _load())),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorCard(message: _error!, onRetry: _load),
            ],
            const SizedBox(height: 16),
            _SectionTitle(title: 'Chọn hội nhóm', trailing: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null),
            const SizedBox(height: 10),
            if (_loggedIn && _communities.isEmpty && !_loading)
              const _EmptyState(icon: Icons.groups_2_outlined, title: 'Chưa có hội nhóm', message: 'Hãy kiểm tra seed data trong SQL Server.')
            else if (_communities.isNotEmpty)
              SizedBox(
                height: 116,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _communities.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _CommunityMiniCard(
                    community: _communities[i],
                    selected: _communities[i].id == selected?.id,
                    onTap: () => _selectCommunity(_communities[i]),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            if (selected == null && _loggedIn)
              const _EmptyState(icon: Icons.touch_app_rounded, title: 'Chọn hội nhóm', message: 'Chọn một hội nhóm để xem nội dung.')
            else if (selected != null) ...[
              _CommunityHeader(community: selected, actionLoading: _actionLoading, onJoinLeave: _joinOrLeave),
              const SizedBox(height: 14),
              if (!selected.joined)
                const _EmptyState(icon: Icons.lock_open_rounded, title: 'Tham gia để tương tác', message: 'Sau khi tham gia, bạn có thể xem bài, gửi bài, bình luận và đăng ký sự kiện.')
              else ...[
                _FunctionTabs(
                  selected: _tab,
                  canModerate: canModerate,
                  postCount: _posts.length,
                  eventCount: _events.length,
                  pendingCount: _pendingPosts.length,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
                const SizedBox(height: 14),
                AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: _buildTabContent(selected)),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(CommunityDto community) {
    switch (_tab) {
      case _CommunityTab.posts:
        return _PostsPane(key: const ValueKey('posts'), posts: _posts, onOpen: _openPost);
      case _CommunityTab.events:
        return _EventsPane(key: const ValueKey('events'), events: _events, canConfirm: community.canModerate, onRegister: _register, onConfirm: _confirm);
      case _CommunityTab.overview:
        return _OverviewPane(key: const ValueKey('overview'), community: community, posts: _posts.length, events: _events.length, pending: _pendingPosts.length);
      case _CommunityTab.moderation:
        if (!community.canModerate) return const SizedBox.shrink();
        return _ModerationPane(key: const ValueKey('moderation'), posts: _pendingPosts, onApprove: _approve, onReject: _reject);
    }
  }
}

class _TopSummaryCard extends StatelessWidget {
  final bool loggedIn;
  final bool loading;
  const _TopSummaryCard({required this.loggedIn, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _CommunityScreenState._border)),
      child: Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: _CommunityScreenState._primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.groups_2_rounded, color: _CommunityScreenState._primary)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Cộng đồng ECOMeSort', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(loggedIn ? 'Bài viết, sự kiện và kiểm duyệt qua Spring Boot + SQL Server.' : 'Đăng nhập để tham gia các hội nhóm xanh.', style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700)),
        ])),
        if (loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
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

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionTitle({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), if (trailing != null) trailing!]);
  }
}

class _CommunityMiniCard extends StatelessWidget {
  final CommunityDto community;
  final bool selected;
  final VoidCallback onTap;
  const _CommunityMiniCard({required this.community, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? _CommunityScreenState._primary : const Color(0xFF9CA3AF);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 188,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? _CommunityScreenState._primary : _CommunityScreenState._border, width: selected ? 1.4 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.eco_rounded, color: color, size: 20),
            const Spacer(),
            if (community.joined) _MiniBadge(label: community.role ?? 'MEMBER', color: _CommunityScreenState._primary),
          ]),
          const Spacer(),
          Text(community.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text('${community.memberCount} thành viên • ${community.category ?? 'Khác'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700, fontSize: 12)),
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
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _CommunityScreenState._border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(color: _CommunityScreenState._primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.groups_rounded, color: _CommunityScreenState._primary)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(community.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Text(community.description ?? 'Chưa có mô tả.', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600)),
          ])),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [
            _MetricPill(icon: Icons.person_rounded, label: '${community.memberCount} thành viên'),
            _MetricPill(icon: Icons.public_rounded, label: community.visibility),
            if (community.role != null) _MetricPill(icon: Icons.verified_user_rounded, label: community.role!),
          ])),
          const SizedBox(width: 10),
          community.joined
              ? OutlinedButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Rời'))
              : FilledButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Tham gia')),
        ]),
      ]),
    );
  }
}

class _FunctionTabs extends StatelessWidget {
  final _CommunityTab selected;
  final bool canModerate;
  final int postCount;
  final int eventCount;
  final int pendingCount;
  final ValueChanged<_CommunityTab> onChanged;
  const _FunctionTabs({required this.selected, required this.canModerate, required this.postCount, required this.eventCount, required this.pendingCount, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tabs = <_TabItem>[
      _TabItem(_CommunityTab.posts, Icons.article_outlined, 'Bài viết', postCount),
      _TabItem(_CommunityTab.events, Icons.event_available_outlined, 'Sự kiện', eventCount),
      _TabItem(_CommunityTab.overview, Icons.insights_outlined, 'Tổng quan', null),
      if (canModerate) _TabItem(_CommunityTab.moderation, Icons.verified_outlined, 'Duyệt bài', pendingCount),
    ];

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _CommunityScreenState._border)),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: tabs.map((tab) {
          final active = tab.value == selected;
          return InkWell(
            onTap: () => onChanged(tab.value),
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: active ? _CommunityScreenState._primary : const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(16)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(tab.icon, size: 16, color: active ? Colors.white : _CommunityScreenState._primary),
                const SizedBox(width: 6),
                Text(tab.label, style: TextStyle(color: active ? Colors.white : const Color(0xFF374151), fontWeight: FontWeight.w900, fontSize: 12)),
                if (tab.count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: active ? Colors.white.withValues(alpha: 0.18) : _CommunityScreenState._primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
                    child: Text('${tab.count}', style: TextStyle(color: active ? Colors.white : _CommunityScreenState._primary, fontWeight: FontWeight.w900, fontSize: 11)),
                  ),
                ],
              ]),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TabItem {
  final _CommunityTab value;
  final IconData icon;
  final String label;
  final int? count;
  const _TabItem(this.value, this.icon, this.label, this.count);
}

class _PostsPane extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onOpen;
  const _PostsPane({super.key, required this.posts, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const _EmptyState(icon: Icons.article_outlined, title: 'Chưa có bài viết', message: 'Bài đã duyệt từ server sẽ hiển thị tại đây.');
    return Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, onTap: () => onOpen(post)))).toList());
  }
}

class _ModerationPane extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onApprove;
  final Future<void> Function(PostDto post) onReject;
  const _ModerationPane({super.key, required this.posts, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const _EmptyState(icon: Icons.verified_rounded, title: 'Không có bài chờ duyệt', message: 'Bài member gửi sẽ xuất hiện ở đây.');
    return Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, showActions: true, onApprove: () => onApprove(post), onReject: () => onReject(post)))).toList());
  }
}

class _EventsPane extends StatelessWidget {
  final List<EventDto> events;
  final bool canConfirm;
  final Future<void> Function(EventDto event) onRegister;
  final Future<void> Function(EventDto event) onConfirm;
  const _EventsPane({super.key, required this.events, required this.canConfirm, required this.onRegister, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const _EmptyState(icon: Icons.event_busy_rounded, title: 'Chưa có sự kiện', message: 'Sự kiện từ server sẽ hiển thị tại đây.');
    return Column(children: events.map((event) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventCard(event: event, canConfirm: canConfirm, onRegister: () => onRegister(event), onConfirm: () => onConfirm(event)))).toList());
  }
}

class _OverviewPane extends StatelessWidget {
  final CommunityDto community;
  final int posts;
  final int events;
  final int pending;
  const _OverviewPane({super.key, required this.community, required this.posts, required this.events, required this.pending});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        Expanded(child: _StatCard(icon: Icons.article_outlined, label: 'Bài viết', value: '$posts')),
        const SizedBox(width: 10),
        Expanded(child: _StatCard(icon: Icons.event_outlined, label: 'Sự kiện', value: '$events')),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _StatCard(icon: Icons.person_outline, label: 'Thành viên', value: '${community.memberCount}')),
        const SizedBox(width: 10),
        Expanded(child: _StatCard(icon: Icons.fact_check_outlined, label: 'Chờ duyệt', value: '$pending')),
      ]),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Thông tin hội nhóm', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 8),
          Text(community.description ?? 'Chưa có mô tả.', style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _MetricPill(icon: Icons.numbers_rounded, label: 'ID: ${community.id}'),
            _MetricPill(icon: Icons.category_rounded, label: community.category ?? 'Khác'),
            _MetricPill(icon: Icons.security_rounded, label: community.role ?? 'Chưa tham gia'),
          ]),
        ]),
      ),
    ]);
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatCard({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: _CommunityScreenState._primary),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700, fontSize: 12)),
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
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _MiniBadge(label: _postTypeLabel(post.type), color: _CommunityScreenState._primary),
            const SizedBox(width: 8),
            _MiniBadge(label: post.status, color: post.status == 'PENDING' ? const Color(0xFFEF6C00) : const Color(0xFF1F8A5B)),
          ]),
          const SizedBox(height: 8),
          Text(post.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(post.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [const Icon(Icons.person_rounded, size: 15, color: _CommunityScreenState._muted), const SizedBox(width: 4), Expanded(child: Text(post.authorName, style: const TextStyle(fontSize: 12, color: _CommunityScreenState._muted, fontWeight: FontWeight.w800)))]),
          if (showActions) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: onReject, icon: const Icon(Icons.close_rounded), label: const Text('Từ chối'))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(onPressed: onApprove, icon: const Icon(Icons.check_rounded), label: const Text('Duyệt'))),
            ]),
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
      decoration: BoxDecoration(color: event.attended ? const Color(0xFFEAF7EF) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.event_available_rounded, color: _CommunityScreenState._primary),
          const SizedBox(width: 8),
          Expanded(child: Text(event.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
          _MiniBadge(label: '+${event.rewardPoints} điểm', color: const Color(0xFF1F8A5B)),
        ]),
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

class _CommentRow extends StatelessWidget {
  final CommentDto comment;
  const _CommentRow({required this.comment});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: const CircleAvatar(radius: 15, child: Icon(Icons.person_rounded, size: 16)),
        title: Text(comment.authorName, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(comment.content),
      ),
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
    return Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(children: [Icon(icon, size: 38, color: _CommunityScreenState._primary), const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600))]));
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetricPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(999), border: Border.all(color: _CommunityScreenState._border)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: _CommunityScreenState._primary), const SizedBox(width: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]));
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
