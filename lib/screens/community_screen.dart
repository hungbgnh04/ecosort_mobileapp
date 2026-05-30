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
    return communities.where((c) => c.id == currentId).firstOrNull ?? communities.first;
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
    if (!community.joined) return;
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

  Future<void> _runAction(Future<void> Function() action, {String? successMessage}) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      await action();
      await _load();
      if (successMessage != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
      }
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
    }, successMessage: community.joined ? 'Đã rời hội nhóm.' : 'Đã tham gia hội nhóm.');
  }

  Future<void> _openCreateCommunity() async {
    final result = await showModalBottomSheet<_CommunityFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => const _CommunityFormSheet(),
    );
    if (result == null) return;
    await _runAction(() async {
      final created = await _api.createCommunity(
        name: result.name,
        description: result.description,
        category: result.category,
        visibility: result.visibility,
      );
      _selected = created;
      _tab = _CommunityTab.overview;
    }, successMessage: 'Đã tạo hội nhóm mới.');
  }

  Future<void> _openEditCommunity() async {
    final community = _selected;
    if (community == null || !community.canManage) return;
    final result = await showModalBottomSheet<_CommunityFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => _CommunityFormSheet(initial: community),
    );
    if (result == null) return;
    await _runAction(() async {
      await _api.updateCommunity(
        communityId: community.id,
        name: result.name,
        description: result.description,
        category: result.category,
        visibility: result.visibility,
      );
    }, successMessage: 'Đã cập nhật hội nhóm.');
  }

  Future<void> _deleteCommunity() async {
    final community = _selected;
    if (community == null || !community.isOwner) return;
    final ok = await _confirmDialog(
      title: 'Xóa hội nhóm?',
      message: 'Hành động này sẽ xóa hội nhóm "${community.name}" nếu server cho phép. Bạn chắc chắn muốn tiếp tục?',
      confirmText: 'Xóa',
    );
    if (ok != true) return;
    await _runAction(() async {
      await _api.deleteCommunity(community.id);
      _selected = null;
    }, successMessage: 'Đã xóa hội nhóm.');
  }

  Future<void> _openCreateOrEditPost({PostDto? post}) async {
    final community = _selected;
    if (community == null || !community.joined) return;
    final result = await showModalBottomSheet<_ComposeResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _PostComposerSheet(community: community, initial: post),
    );
    if (result == null || result.content.trim().isEmpty) return;
    await _runAction(() async {
      if (post == null) {
        await _api.createPost(communityId: community.id, type: result.type, title: result.title, content: result.content, tags: result.tags);
      } else {
        await _api.updatePost(postId: post.id, type: result.type, title: result.title, content: result.content, tags: result.tags);
      }
      _tab = community.canModerate ? _CommunityTab.posts : _CommunityTab.overview;
    }, successMessage: post == null ? (community.canModerate ? 'Đã đăng bài lên hội nhóm.' : 'Đã gửi bài cho quản trị viên duyệt.') : 'Đã cập nhật bài viết.');
  }

  Future<void> _deletePost(PostDto post) async {
    final ok = await _confirmDialog(title: 'Xóa bài viết?', message: 'Bạn chắc chắn muốn xóa bài viết này?', confirmText: 'Xóa');
    if (ok != true) return;
    await _runAction(() async => _api.deletePost(post.id), successMessage: 'Đã xóa bài viết.');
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
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SingleChildScrollView(
          padding: EdgeInsets.only(left: 18, right: 18, bottom: MediaQuery.of(ctx).viewInsets.bottom + 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [_TypeBadge(type: post.type), ...post.tags.map((tag) => _TagBadge(tag: tag))])), PopupMenuButton<String>(itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Sửa bài')), PopupMenuItem(value: 'delete', child: Text('Xóa bài'))], onSelected: (v) async { Navigator.pop(ctx); if (v == 'edit') await _openCreateOrEditPost(post: post); if (v == 'delete') await _deletePost(post); })]),
            const SizedBox(height: 10),
            Text(post.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(post.content, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600, height: 1.35)),
            const SizedBox(height: 16),
            const Text('Bình luận', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w700))
            else if (comments.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('Chưa có bình luận.', style: TextStyle(color: _muted, fontWeight: FontWeight.w700)))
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
    );
    ctrl.dispose();
  }

  Future<void> _approve(PostDto post) => _runAction(() async => _api.approvePost(post.id), successMessage: 'Đã duyệt bài.');

  Future<void> _reject(PostDto post) async {
    final reason = await _textDialog(title: 'Lý do từ chối', hint: 'Ví dụ: Nội dung chưa phù hợp với hội nhóm');
    if (reason == null) return;
    await _runAction(() async => _api.rejectPost(post.id, reason: reason.trim().isEmpty ? 'Không phù hợp' : reason.trim()), successMessage: 'Đã từ chối bài viết.');
  }

  Future<void> _openCreateOrEditEvent({EventDto? event}) async {
    final community = _selected;
    if (community == null || !community.canModerate) return;
    final result = await showModalBottomSheet<_EventFormResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => _EventFormSheet(initial: event),
    );
    if (result == null) return;
    await _runAction(() async {
      if (event == null) {
        await _api.createEvent(communityId: community.id, title: result.title, description: result.description, location: result.location, startTime: result.startTime, maxParticipants: result.maxParticipants, rewardPoints: result.rewardPoints);
      } else {
        await _api.updateEvent(eventId: event.id, title: result.title, description: result.description, location: result.location, startTime: result.startTime, maxParticipants: result.maxParticipants, rewardPoints: result.rewardPoints, status: event.status);
      }
      _tab = _CommunityTab.events;
    }, successMessage: event == null ? 'Đã tạo sự kiện.' : 'Đã cập nhật sự kiện.');
  }

  Future<void> _deleteEvent(EventDto event) async {
    final ok = await _confirmDialog(title: 'Xóa sự kiện?', message: 'Bạn chắc chắn muốn xóa sự kiện này?', confirmText: 'Xóa');
    if (ok != true) return;
    await _runAction(() async => _api.deleteEvent(event.id), successMessage: 'Đã xóa sự kiện.');
  }

  Future<void> _register(EventDto event) => _runAction(() async => _api.registerEvent(event.id), successMessage: 'Đã đăng ký sự kiện.');

  Future<void> _confirm(EventDto event) async {
    final participantId = event.participantId;
    if (participantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thành viên cần đăng ký trước khi xác nhận.')));
      return;
    }
    await _runAction(() async => _api.confirmAttendance(eventId: event.id, participantId: participantId), successMessage: 'Đã xác nhận tham gia.');
  }

  Future<bool?> _confirmDialog({required String title, required String message, required String confirmText}) {
    return showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: Text(title), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmText))]));
  }

  Future<String?> _textDialog({required String title, required String hint}) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: Text(title), content: TextField(controller: ctrl, minLines: 2, maxLines: 4, decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder())), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')), FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Xác nhận'))]));
    ctrl.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final canModerate = selected?.canModerate == true;

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFC),
      appBar: AppBar(
        title: const Text('Hội nhóm xanh', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh_rounded)),
          IconButton(onPressed: _actionLoading ? null : _openCreateCommunity, icon: const Icon(Icons.add_business_rounded), tooltip: 'Tạo hội nhóm'),
        ],
      ),
      floatingActionButton: selected?.joined == true
          ? FloatingActionButton.extended(
              onPressed: _actionLoading ? null : () => _openCreateOrEditPost(),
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
            if (_error != null) ...[const SizedBox(height: 12), _ErrorCard(message: _error!, onRetry: _load)],
            const SizedBox(height: 16),
            _SectionTitle(title: 'Chọn hội nhóm', trailing: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : FilledButton.icon(onPressed: _openCreateCommunity, icon: const Icon(Icons.add_rounded), label: const Text('Tạo nhóm'))),
            const SizedBox(height: 10),
            if (_loggedIn && _communities.isEmpty && !_loading)
              const _EmptyState(icon: Icons.groups_2_outlined, title: 'Chưa có hội nhóm', message: 'Bạn có thể tạo hội nhóm đầu tiên hoặc kiểm tra seed data trong SQL Server.')
            else if (_communities.isNotEmpty)
              SizedBox(
                height: 116,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _communities.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _CommunityMiniCard(community: _communities[i], selected: _communities[i].id == selected?.id, onTap: () => _selectCommunity(_communities[i])),
                ),
              ),
            const SizedBox(height: 14),
            if (selected == null && _loggedIn)
              const _EmptyState(icon: Icons.touch_app_rounded, title: 'Chọn hội nhóm', message: 'Chọn một hội nhóm để xem nội dung.')
            else if (selected != null) ...[
              _CommunityHeader(community: selected, actionLoading: _actionLoading, onJoinLeave: _joinOrLeave, onEdit: selected.canManage ? _openEditCommunity : null, onDelete: selected.isOwner ? _deleteCommunity : null),
              const SizedBox(height: 12),
              _RoleCapabilityCard(community: selected),
              const SizedBox(height: 14),
              if (!selected.joined)
                const _EmptyState(icon: Icons.lock_open_rounded, title: 'Tham gia để tương tác', message: 'Sau khi tham gia, bạn có thể xem bài, gửi bài, bình luận và đăng ký sự kiện.')
              else ...[
                _FunctionTabs(selected: _tab, canModerate: canModerate, postCount: _posts.length, eventCount: _events.length, pendingCount: _pendingPosts.length, onChanged: (tab) => setState(() => _tab = tab)),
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
        return _PostsPane(key: const ValueKey('posts'), posts: _posts, onOpen: _openPost, onEdit: (p) => _openCreateOrEditPost(post: p), onDelete: _deletePost);
      case _CommunityTab.events:
        return _EventsPane(key: const ValueKey('events'), events: _events, canManage: community.canModerate, onCreate: () => _openCreateOrEditEvent(), onEdit: (e) => _openCreateOrEditEvent(event: e), onDelete: _deleteEvent, onRegister: _register, onConfirm: _confirm);
      case _CommunityTab.overview:
        return _OverviewPane(key: const ValueKey('overview'), community: community, posts: _posts.length, events: _events.length, pending: _pendingPosts.length);
      case _CommunityTab.moderation:
        if (!community.canModerate) return const SizedBox.shrink();
        return _ModerationPane(key: const ValueKey('moderation'), posts: _pendingPosts, onApprove: _approve, onReject: _reject);
    }
  }
}

extension _FirstOrNullX<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

class _CommunityFormResult {
  final String name;
  final String? description;
  final String? category;
  final String visibility;
  const _CommunityFormResult({required this.name, this.description, this.category, required this.visibility});
}

class _CommunityFormSheet extends StatefulWidget {
  final CommunityDto? initial;
  const _CommunityFormSheet({this.initial});

  @override
  State<_CommunityFormSheet> createState() => _CommunityFormSheetState();
}

class _CommunityFormSheetState extends State<_CommunityFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _categoryCtrl;
  late String _visibility;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initial?.name ?? '');
    _descCtrl = TextEditingController(text: widget.initial?.description ?? '');
    _categoryCtrl = TextEditingController(text: widget.initial?.category ?? '');
    _visibility = widget.initial?.visibility ?? 'PUBLIC';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _categoryCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tên hội nhóm cần ít nhất 3 ký tự.')));
      return;
    }
    Navigator.pop(context, _CommunityFormResult(name: name, description: _descCtrl.text.trim(), category: _categoryCtrl.text.trim(), visibility: _visibility));
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 4, 18, bottom + 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.initial == null ? 'Tạo hội nhóm' : 'Sửa hội nhóm', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Tên hội nhóm', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _descCtrl, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Mô tả', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _categoryCtrl, decoration: const InputDecoration(labelText: 'Chủ đề, ví dụ: Thu gom pin, Tái chế nhựa', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: ['PUBLIC', 'PRIVATE'].map((v) => ChoiceChip(label: Text(v == 'PUBLIC' ? 'Công khai' : 'Riêng tư'), selected: _visibility == v, onSelected: (_) => setState(() => _visibility = v))).toList()),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.check_rounded), label: Text(widget.initial == null ? 'Tạo hội nhóm' : 'Lưu thay đổi'))),
      ]),
    );
  }
}

class _ComposeResult {
  final String? title;
  final String content;
  final String type;
  final List<String> tags;
  const _ComposeResult({required this.title, required this.content, required this.type, required this.tags});
}

class _PostComposerSheet extends StatefulWidget {
  final CommunityDto community;
  final PostDto? initial;
  const _PostComposerSheet({required this.community, this.initial});

  @override
  State<_PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends State<_PostComposerSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final Set<String> _tags;
  String? _manualType;

  bool get _canModerate => widget.community.canModerate;
  String get _suggestedType => _manualType ?? widget.initial?.type ?? _inferType(_contentCtrl.text, _canModerate);
  List<String> get _suggestedTags => _tags.isEmpty ? _inferTags(_contentCtrl.text) : _tags.toList();

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initial?.title ?? '');
    _contentCtrl = TextEditingController(text: widget.initial?.content ?? '');
    _manualType = widget.initial?.type;
    _tags = {...?widget.initial?.tags};
    _contentCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hãy viết nội dung bài trước khi gửi.')));
      return;
    }
    Navigator.pop(context, _ComposeResult(title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(), content: content, type: _suggestedType, tags: _suggestedTags));
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final content = _contentCtrl.text.trim();
    final type = _suggestedType;
    final tags = _suggestedTags;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 4, 18, bottom + 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.initial == null ? (_canModerate ? 'Đăng bài hội nhóm' : 'Bạn muốn chia sẻ điều gì?') : 'Sửa bài viết', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Text(_canModerate ? 'Bài của bạn được đăng ngay. Hệ thống vẫn gợi ý loại bài và chủ đề.' : 'Bài của thành viên sẽ được gửi cho quản trị viên duyệt trước khi hiển thị.', style: const TextStyle(color: _muted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề, có thể để trống', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _contentCtrl, minLines: 5, maxLines: 8, textInputAction: TextInputAction.newline, decoration: const InputDecoration(labelText: 'Nội dung bài viết', hintText: 'Ví dụ: Mọi người cho mình hỏi chai nhựa còn dính dầu ăn thì xử lý thế nào?', border: OutlineInputBorder())),
        const SizedBox(height: 14),
        _ComposerSection(title: 'Gợi ý phân loại', child: Wrap(spacing: 8, runSpacing: 8, children: _availableTypes(_canModerate).map((item) { final active = item.key == type; return ChoiceChip(selected: active, label: Text(item.label), avatar: Icon(item.icon, size: 17, color: active ? Colors.white : _primary), selectedColor: _primary, labelStyle: TextStyle(color: active ? Colors.white : const Color(0xFF374151), fontWeight: FontWeight.w800), onSelected: (_) => setState(() => _manualType = item.key)); }).toList())),
        const SizedBox(height: 12),
        _ComposerSection(title: 'Chủ đề liên quan', child: Wrap(spacing: 8, runSpacing: 8, children: _tagOptions.map((item) { final active = tags.contains(item.key); return FilterChip(selected: active, label: Text(item.label), selectedColor: _primary.withValues(alpha: 0.14), checkmarkColor: _primary, onSelected: (value) => setState(() { if (value) { _tags.add(item.key); } else { _tags.remove(item.key); } })); }).toList())),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: _canModerate ? const Color(0xFFEAF7EF) : const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(16), border: Border.all(color: _canModerate ? const Color(0xFFC9EED6) : const Color(0xFFFFE7B3))), child: Row(children: [Icon(_canModerate ? Icons.verified_rounded : Icons.hourglass_top_rounded, color: _canModerate ? const Color(0xFF1F8A5B) : const Color(0xFFEF6C00)), const SizedBox(width: 10), Expanded(child: Text(_canModerate ? 'Bài sẽ được đăng ngay với loại: ${_typeLabel(type)}.' : 'Bài sẽ được gửi tới quản trị viên duyệt nhanh trước khi hiển thị.', style: const TextStyle(fontWeight: FontWeight.w800)))])),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: content.isEmpty ? null : _submit, icon: const Icon(Icons.send_rounded), label: Text(widget.initial == null ? (_canModerate ? 'Đăng bài' : 'Gửi bài') : 'Lưu bài'))),
      ]),
    );
  }
}

class _EventFormResult {
  final String title;
  final String? description;
  final String? location;
  final String startTime;
  final int? maxParticipants;
  final int rewardPoints;
  const _EventFormResult({required this.title, this.description, this.location, required this.startTime, this.maxParticipants, required this.rewardPoints});
}

class _EventFormSheet extends StatefulWidget {
  final EventDto? initial;
  const _EventFormSheet({this.initial});
  @override
  State<_EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends State<_EventFormSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _pointCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initial?.title ?? '');
    _descCtrl = TextEditingController(text: widget.initial?.description ?? '');
    _locationCtrl = TextEditingController(text: widget.initial?.location ?? '');
    _timeCtrl = TextEditingController(text: widget.initial?.startTime ?? DateTime.now().add(const Duration(days: 1)).toIso8601String());
    _maxCtrl = TextEditingController(text: widget.initial?.maxParticipants?.toString() ?? '');
    _pointCtrl = TextEditingController(text: (widget.initial?.rewardPoints ?? 0).toString());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _timeCtrl.dispose();
    _maxCtrl.dispose();
    _pointCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleCtrl.text.trim();
    if (title.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tên sự kiện cần ít nhất 3 ký tự.')));
      return;
    }
    Navigator.pop(context, _EventFormResult(title: title, description: _descCtrl.text.trim(), location: _locationCtrl.text.trim(), startTime: _timeCtrl.text.trim(), maxParticipants: int.tryParse(_maxCtrl.text.trim()), rewardPoints: int.tryParse(_pointCtrl.text.trim()) ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 4, 18, bottom + 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.initial == null ? 'Tạo sự kiện' : 'Sửa sự kiện', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Tên sự kiện', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _descCtrl, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Mô tả', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _locationCtrl, decoration: const InputDecoration(labelText: 'Địa điểm', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _timeCtrl, decoration: const InputDecoration(labelText: 'Thời gian ISO, ví dụ 2026-06-01T08:00:00', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: TextField(controller: _maxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Số người tối đa', border: OutlineInputBorder()))), const SizedBox(width: 10), Expanded(child: TextField(controller: _pointCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Điểm thưởng', border: OutlineInputBorder())))]),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.event_available_rounded), label: Text(widget.initial == null ? 'Tạo sự kiện' : 'Lưu sự kiện'))),
      ]),
    );
  }
}

class _ComposerSection extends StatelessWidget {
  final String title;
  final Widget child;
  const _ComposerSection({required this.title, required this.child});
  @override
  Widget build(BuildContext context) => Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFFAFAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 10), child]));
}

class _PostTypeOption {
  final String key;
  final String label;
  final IconData icon;
  const _PostTypeOption(this.key, this.label, this.icon);
}

const _tagOptions = <_PostTypeOption>[
  _PostTypeOption('plastic', 'Nhựa', Icons.local_drink_outlined),
  _PostTypeOption('paper', 'Giấy', Icons.description_outlined),
  _PostTypeOption('organic', 'Hữu cơ', Icons.eco_outlined),
  _PostTypeOption('hazardous', 'Nguy hại', Icons.warning_amber_rounded),
  _PostTypeOption('event', 'Sự kiện', Icons.event_available_outlined),
  _PostTypeOption('question', 'Hỏi đáp', Icons.help_outline_rounded),
];

List<_PostTypeOption> _availableTypes(bool canModerate) => [
  const _PostTypeOption('QUESTION', 'Hỏi đáp', Icons.help_outline_rounded),
  const _PostTypeOption('TIP', 'Mẹo xanh', Icons.lightbulb_outline_rounded),
  const _PostTypeOption('DISCUSSION', 'Thảo luận', Icons.forum_outlined),
  if (canModerate) const _PostTypeOption('ANNOUNCEMENT', 'Thông báo', Icons.campaign_outlined),
];

String _inferType(String text, bool canModerate) {
  final s = text.toLowerCase();
  if (canModerate && (s.contains('thông báo') || s.contains('lịch') || s.contains('sự kiện'))) return 'ANNOUNCEMENT';
  if (s.contains('?') || s.contains('hỏi') || s.contains('không biết')) return 'QUESTION';
  if (s.contains('mẹo') || s.contains('cách') || s.contains('kinh nghiệm')) return 'TIP';
  return 'DISCUSSION';
}

List<String> _inferTags(String text) {
  final s = text.toLowerCase();
  final tags = <String>{};
  if (s.contains('nhựa') || s.contains('chai') || s.contains('plastic')) tags.add('plastic');
  if (s.contains('giấy') || s.contains('carton') || s.contains('bìa')) tags.add('paper');
  if (s.contains('hữu cơ') || s.contains('thức ăn') || s.contains('rau')) tags.add('organic');
  if (s.contains('pin') || s.contains('đèn') || s.contains('nguy hại')) tags.add('hazardous');
  if (tags.isEmpty) tags.add('question');
  return tags.toList();
}

String _typeLabel(String type) {
  switch (type) {
    case 'ANNOUNCEMENT': return 'Thông báo';
    case 'TIP': return 'Mẹo xanh';
    case 'QUESTION': return 'Hỏi đáp';
    case 'DISCUSSION': return 'Thảo luận';
    default: return type.isEmpty ? 'Bài viết' : type;
  }
}

String _tagLabel(String tag) {
  switch (tag) {
    case 'plastic': return 'Nhựa';
    case 'paper': return 'Giấy';
    case 'organic': return 'Hữu cơ';
    case 'hazardous': return 'Nguy hại';
    case 'event': return 'Sự kiện';
    case 'question': return 'Hỏi đáp';
    default: return tag;
  }
}

class _TopSummaryCard extends StatelessWidget {
  final bool loggedIn;
  final bool loading;
  const _TopSummaryCard({required this.loggedIn, required this.loading});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [Color(0xFFF2EFFA), Color(0xFFEAF6FF)])), child: Row(children: [const Icon(Icons.groups_rounded, color: _primary, size: 34), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Cộng đồng ECOSort', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), Text(loading ? 'Đang tải dữ liệu...' : loggedIn ? 'Tham gia nhóm, chia sẻ kinh nghiệm và tổ chức sự kiện xanh.' : 'Đăng nhập để dùng chức năng hội nhóm.', style: const TextStyle(color: _muted, fontWeight: FontWeight.w700))]))]));
}

class _LoginRequiredCard extends StatelessWidget {
  final VoidCallback onLogin;
  const _LoginRequiredCard({required this.onLogin});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Row(children: [const Expanded(child: Text('Bạn cần đăng nhập Google để đồng bộ hội nhóm với server.', style: TextStyle(fontWeight: FontWeight.w800))), FilledButton(onPressed: onLogin, child: const Text('Đăng nhập'))]));
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFECEB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFC7C2))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Không tải được dữ liệu server', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB42318))), const SizedBox(height: 6), Text(message, style: const TextStyle(color: Color(0xFF7A271A), fontWeight: FontWeight.w600)), const SizedBox(height: 8), OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Thử lại'))]));
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionTitle({required this.title, this.trailing});
  @override
  Widget build(BuildContext context) => Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), if (trailing != null) trailing!]);
}

class _CommunityMiniCard extends StatelessWidget {
  final CommunityDto community;
  final bool selected;
  final VoidCallback onTap;
  const _CommunityMiniCard({required this.community, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final color = selected ? _primary : const Color(0xFF9CA3AF);
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Container(width: 188, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? _primary : _border, width: selected ? 1.4 : 1)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(Icons.groups_rounded, color: color, size: 20), const Spacer(), _MiniBadge(label: community.role ?? 'GUEST', color: color)]), const Spacer(), Text(community.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 5), Text('${community.memberCount} thành viên • ${community.category ?? 'Khác'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontWeight: FontWeight.w700, fontSize: 12))])));
  }
}

class _CommunityHeader extends StatelessWidget {
  final CommunityDto community;
  final bool actionLoading;
  final VoidCallback onJoinLeave;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _CommunityHeader({required this.community, required this.actionLoading, required this.onJoinLeave, this.onEdit, this.onDelete});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Container(width: 52, height: 52, decoration: BoxDecoration(color: _primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.groups_rounded, color: _primary)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(community.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)), const SizedBox(height: 3), Text(community.description ?? 'Chưa có mô tả.', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontWeight: FontWeight.w600))])), if (onEdit != null || onDelete != null) PopupMenuButton<String>(itemBuilder: (_) => [if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Sửa hội nhóm')), if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('Xóa hội nhóm'))], onSelected: (v) { if (v == 'edit') onEdit?.call(); if (v == 'delete') onDelete?.call(); })]), const SizedBox(height: 14), Row(children: [Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.person_rounded, label: '${community.memberCount} thành viên'), _MetricPill(icon: Icons.public_rounded, label: community.visibility), _MetricPill(icon: Icons.verified_user_rounded, label: community.role ?? 'GUEST')])), const SizedBox(width: 10), community.joined ? OutlinedButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Rời')) : FilledButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Tham gia'))])]));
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
    final tabs = <_TabItem>[_TabItem(_CommunityTab.posts, Icons.article_outlined, 'Bài viết', postCount), _TabItem(_CommunityTab.events, Icons.event_available_outlined, 'Sự kiện', eventCount), _TabItem(_CommunityTab.overview, Icons.insights_outlined, 'Tổng quan', null), if (canModerate) _TabItem(_CommunityTab.moderation, Icons.fact_check_rounded, 'Duyệt bài', pendingCount)];
    return Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _border)), child: Wrap(spacing: 6, runSpacing: 6, children: tabs.map((tab) { final active = tab.value == selected; return InkWell(onTap: () => onChanged(tab.value), borderRadius: BorderRadius.circular(16), child: AnimatedContainer(duration: const Duration(milliseconds: 150), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: active ? _primary : const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(16)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(tab.icon, size: 16, color: active ? Colors.white : _primary), const SizedBox(width: 6), Text(tab.label, style: TextStyle(color: active ? Colors.white : const Color(0xFF374151), fontWeight: FontWeight.w900, fontSize: 12)), if (tab.count != null) ...[const SizedBox(width: 6), Text('${tab.count}', style: TextStyle(color: active ? Colors.white : _primary, fontWeight: FontWeight.w900, fontSize: 11))]]))); }).toList()));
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
  final void Function(PostDto post) onEdit;
  final void Function(PostDto post) onDelete;
  const _PostsPane({super.key, required this.posts, required this.onOpen, required this.onEdit, required this.onDelete});
  @override
  Widget build(BuildContext context) => posts.isEmpty ? const _EmptyState(icon: Icons.article_outlined, title: 'Chưa có bài viết', message: 'Bài đã duyệt từ server sẽ hiển thị tại đây.') : Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, onTap: () => onOpen(post), onEdit: () => onEdit(post), onDelete: () => onDelete(post)))).toList());
}

class _ModerationPane extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onApprove;
  final Future<void> Function(PostDto post) onReject;
  const _ModerationPane({super.key, required this.posts, required this.onApprove, required this.onReject});
  @override
  Widget build(BuildContext context) => posts.isEmpty ? const _EmptyState(icon: Icons.fact_check_rounded, title: 'Không có bài cần duyệt', message: 'Bài member gửi sẽ xuất hiện ở đây.') : Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, showActions: true, onApprove: () => onApprove(post), onReject: () => onReject(post)))).toList());
}

class _EventsPane extends StatelessWidget {
  final List<EventDto> events;
  final bool canManage;
  final VoidCallback onCreate;
  final void Function(EventDto event) onEdit;
  final void Function(EventDto event) onDelete;
  final Future<void> Function(EventDto event) onRegister;
  final Future<void> Function(EventDto event) onConfirm;
  const _EventsPane({super.key, required this.events, required this.canManage, required this.onCreate, required this.onEdit, required this.onDelete, required this.onRegister, required this.onConfirm});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (canManage) Padding(padding: const EdgeInsets.only(bottom: 10), child: FilledButton.icon(onPressed: onCreate, icon: const Icon(Icons.add_rounded), label: const Text('Tạo sự kiện'))), if (events.isEmpty) const _EmptyState(icon: Icons.event_busy_rounded, title: 'Chưa có sự kiện', message: 'Sự kiện từ server sẽ hiển thị tại đây.') else ...events.map((event) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventCard(event: event, canManage: canManage, onEdit: () => onEdit(event), onDelete: () => onDelete(event), onRegister: () => onRegister(event), onConfirm: () => onConfirm(event))))]);
}

class _OverviewPane extends StatelessWidget {
  final CommunityDto community;
  final int posts;
  final int events;
  final int pending;
  const _OverviewPane({super.key, required this.community, required this.posts, required this.events, required this.pending});
  @override
  Widget build(BuildContext context) => Column(children: [Row(children: [Expanded(child: _StatCard(icon: Icons.article_outlined, label: 'Bài viết', value: '$posts')), const SizedBox(width: 10), Expanded(child: _StatCard(icon: Icons.event_outlined, label: 'Sự kiện', value: '$events'))]), const SizedBox(height: 10), Row(children: [Expanded(child: _StatCard(icon: Icons.person_outline, label: 'Thành viên', value: '${community.memberCount}')), const SizedBox(width: 10), Expanded(child: _StatCard(icon: Icons.fact_check_outlined, label: 'Chờ duyệt', value: '$pending'))]), const SizedBox(height: 12), Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Thông tin hội nhóm', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), const SizedBox(height: 8), Text(community.description ?? 'Chưa có mô tả.', style: const TextStyle(color: _muted, fontWeight: FontWeight.w600)), const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.numbers_rounded, label: 'ID: ${community.id}'), _MetricPill(icon: Icons.category_rounded, label: community.category ?? 'Khác'), _MetricPill(icon: Icons.verified_user_rounded, label: community.role ?? 'GUEST')])]))]);
}

class _RoleCapabilityCard extends StatelessWidget {
  final CommunityDto community;
  const _RoleCapabilityCard({required this.community});
  @override
  Widget build(BuildContext context) {
    final permissions = community.canModerate ? ['Đăng bài trực tiếp', 'Duyệt/từ chối bài', 'Tạo và quản lý sự kiện'] : community.joined ? ['Gửi bài chờ duyệt', 'Bình luận', 'Đăng ký sự kiện'] : ['Xem thông tin cơ bản', 'Tham gia để mở chức năng'];
    return Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Vai trò: ${community.role ?? 'GUEST'}', style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 8), Wrap(spacing: 8, runSpacing: 8, children: permissions.map((p) => _MiniBadge(label: p, color: _primary)).toList())]));
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatCard({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: _primary), const SizedBox(height: 8), Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), Text(label, style: const TextStyle(color: _muted, fontWeight: FontWeight.w700, fontSize: 12))]));
}

class _PostCard extends StatelessWidget {
  final PostDto post;
  final VoidCallback? onTap;
  final bool showActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _PostCard({required this.post, this.onTap, this.showActions = false, this.onApprove, this.onReject, this.onEdit, this.onDelete});
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18), child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [_TypeBadge(type: post.type), if (post.status == 'PENDING') const _MiniBadge(label: 'Chờ duyệt', color: Color(0xFFEF6C00)), ...post.tags.take(3).map((tag) => _TagBadge(tag: tag))])), if (!showActions && (onEdit != null || onDelete != null)) PopupMenuButton<String>(itemBuilder: (_) => [if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Sửa')), if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('Xóa'))], onSelected: (v) { if (v == 'edit') onEdit?.call(); if (v == 'delete') onDelete?.call(); })]), const SizedBox(height: 8), Text(post.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 5), Text(post.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)), const SizedBox(height: 10), Row(children: [const Icon(Icons.person_rounded, size: 15, color: _muted), const SizedBox(width: 4), Expanded(child: Text(post.authorName, style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w800)))]), if (showActions) ...[const SizedBox(height: 12), Row(children: [Expanded(child: OutlinedButton.icon(onPressed: onReject, icon: const Icon(Icons.close_rounded), label: const Text('Từ chối'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: onApprove, icon: const Icon(Icons.check_rounded), label: const Text('Duyệt')))])]])));
}

class _EventCard extends StatelessWidget {
  final EventDto event;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onRegister;
  final VoidCallback onConfirm;
  const _EventCard({required this.event, required this.canManage, required this.onEdit, required this.onDelete, required this.onRegister, required this.onConfirm});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: event.attended ? const Color(0xFFEAF7EF) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [const Icon(Icons.event_available_rounded, color: _primary), const SizedBox(width: 8), Expanded(child: Text(event.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), _MiniBadge(label: '+${event.rewardPoints} điểm', color: const Color(0xFF1F8A5B)), if (canManage) PopupMenuButton<String>(itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Sửa')), PopupMenuItem(value: 'delete', child: Text('Xóa'))], onSelected: (v) { if (v == 'edit') onEdit(); if (v == 'delete') onDelete(); })]), const SizedBox(height: 8), Text(event.description ?? 'Không có mô tả.', style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)), const SizedBox(height: 10), Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.schedule_rounded, label: event.startTime), if (event.location != null) _MetricPill(icon: Icons.place_rounded, label: event.location!), if (event.maxParticipants != null) _MetricPill(icon: Icons.group_rounded, label: 'Tối đa ${event.maxParticipants}')]), const SizedBox(height: 12), Row(children: [Expanded(child: FilledButton.icon(onPressed: event.registered ? null : onRegister, icon: Icon(event.attended ? Icons.verified_rounded : event.registered ? Icons.how_to_reg_rounded : Icons.person_add_rounded), label: Text(event.attended ? 'Đã xác nhận' : event.registered ? 'Đã đăng ký' : 'Đăng ký'))), if (canManage) ...[const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: event.attended ? null : onConfirm, icon: const Icon(Icons.fact_check_rounded), label: const Text('Xác nhận')))]] )]));
}

class _TypeBadge extends StatelessWidget {
  final String type;
  const _TypeBadge({required this.type});
  @override
  Widget build(BuildContext context) => _MiniBadge(label: _typeLabel(type), color: _primary);
}

class _TagBadge extends StatelessWidget {
  final String tag;
  const _TagBadge({required this.tag});
  @override
  Widget build(BuildContext context) => _MiniBadge(label: _tagLabel(tag), color: const Color(0xFF1F8A5B));
}

class _CommentRow extends StatelessWidget {
  final CommentDto comment;
  const _CommentRow({required this.comment});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12), child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const CircleAvatar(radius: 15, child: Icon(Icons.person_rounded, size: 16)), title: Text(comment.authorName, style: const TextStyle(fontWeight: FontWeight.w900)), subtitle: Text(comment.content)));
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const _EmptyState({required this.icon, required this.title, required this.message});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _border)), child: Column(children: [Icon(icon, size: 38, color: _primary), const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontWeight: FontWeight.w600))]));
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetricPill({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(999), border: Border.all(color: _border)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: _primary), const SizedBox(width: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]));
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniBadge({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)), child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11)));
}
