import 'package:flutter/material.dart';

import '../services/community_api_service.dart';
import '../services/user_profile_service.dart';
import '../utils/user_facing_error.dart';
import 'community_admin_screen.dart';
import 'login_screen.dart';

enum _CommunityTab { posts, events, overview, moderation }

class CommunityScreen extends StatefulWidget {
  final int? initialCommunityId;
  final bool detailOnly;

  const CommunityScreen({
    super.key,
    this.initialCommunityId,
    this.detailOnly = false,
  });

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const _primary = Color(0xFF2D1676);
  static const _primaryDark = Color(0xFF180055);
  static const _green = Color(0xFF10B981);
  static const _bg = Color(0xFFFAFAFC);
  static const _surface = Colors.white;
  static const _soft = Color(0xFFF8F9FF);
  static const _border = Color(0xFFE2E8F0);
  static const _muted = Color(0xFF6B7280);
  static const _ink = Color(0xFF0B1C30);

  final _api = CommunityApiService.instance;

  bool _loading = true;
  bool _actionLoading = false;
  bool _loggedIn = false;
  String? _error;
  List<CommunityDto> _communities = const [];
  List<PostDto> _posts = const [];
  List<PostDto> _pendingPosts = const [];
  List<EventDto> _events = const [];
  UserDto? _currentUser;
  CommunityDto? _selected;
  Future<void>? _loadFuture;
  _CommunityTab _tab = _CommunityTab.posts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  CommunityDto? _pickSelectedCommunity(List<CommunityDto> communities) {
    if (communities.isEmpty) return null;
    final currentId = _selected?.id ?? widget.initialCommunityId;
    if (currentId == null) return communities.first;
    for (final community in communities) {
      if (community.id == currentId) return community;
    }
    return communities.first;
  }

  Future<void> _load() {
    final existing = _loadFuture;
    if (existing != null) return existing;
    final future = _loadInternal();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) _loadFuture = null;
    });
    return future;
  }

  Future<void> _reloadAfterMutation() async {
    final existing = _loadFuture;
    if (existing != null) await existing;
    if (!mounted) return;
    final future = _loadInternal();
    _loadFuture = future;
    try {
      await future;
    } finally {
      if (identical(_loadFuture, future)) _loadFuture = null;
    }
  }

  Future<void> _loadInternal() async {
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
          _currentUser = null;
          _selected = null;
          _tab = _CommunityTab.posts;
        });
        return;
      }

      final currentUser = await _api.syncCurrentUser();
      final communities = await _api.getCommunities();
      final selected = _pickSelectedCommunity(communities);

      List<PostDto> posts = const [];
      List<EventDto> events = const [];
      List<PostDto> pendingPosts = const [];

      if (selected != null && selected.joined) {
        final results = await Future.wait<dynamic>([
          _api.getPosts(selected.id),
          _api.getEvents(selected.id),
          if (selected.canModerate)
            _api.getPendingPosts(selected.id)
          else
            Future.value(<PostDto>[]),
        ]);
        posts = results[0] as List<PostDto>;
        events = results[1] as List<EventDto>;
        pendingPosts = results[2] as List<PostDto>;
      }

      if (!mounted) return;
      setState(() {
        _loggedIn = true;
        _currentUser = currentUser;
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
      setState(() => _error = userFacingError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCommunityDetail(CommunityDto community) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CommunityScreen(initialCommunityId: community.id, detailOnly: true),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openMembers(CommunityDto community) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CommunityMembersSheet(
        community: community,
        loadMembers: () => community.joined
            ? _api.getMembers(community.id)
            : _api.getAdmins(community.id),
      ),
    );
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      await action();
      await _reloadAfterMutation();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userFacingError(e))));
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<void> _joinOrLeave() async {
    final community = _selected;
    if (community == null || _loading || _actionLoading) return;
    await _runAction(() async {
      if (community.joined) {
        await _api.leaveCommunity(community.id);
      } else {
        await _api.joinCommunity(community.id);
      }
    });
  }

  Future<void> _openLogin() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _disposeControllersAfterRouteTransition(
    Iterable<TextEditingController> controllers,
  ) async {
    // Route futures can complete before the closing animation has fully
    // detached text fields from the widget tree.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  Future<bool> _confirmAction(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Huy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Xac nhan'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<String?> _prompt({
    required String title,
    required String label,
    String initial = '',
  }) async {
    final ctrl = TextEditingController(text: initial);
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Xac nhan'),
          ),
        ],
      ),
    );
    await _disposeControllersAfterRouteTransition([ctrl]);
    return value;
  }

  Future<void> _editCommunity() async {
    final community = _selected;
    if (community == null || !community.canManage) return;
    final name = await _prompt(
      title: 'Sua hoi nhom',
      label: 'Ten nhom',
      initial: community.name,
    );
    if (name == null || name.isEmpty) return;
    await _runAction(
      () async => _api.updateCommunity(
        communityId: community.id,
        name: name,
        description: community.description,
        category: community.category,
        visibility: community.visibility,
      ),
    );
  }

  Future<void> _deleteCommunity() async {
    final community = _selected;
    if (community == null || !community.isOwner) return;
    if (!await _confirmAction('Xoa hoi nhom?', 'Chi xoa duoc nhom rong.')) {
      return;
    }
    await _runAction(() async => _api.deleteCommunity(community.id));
  }

  Future<void> _editPost(PostDto post) async {
    final content = await _prompt(
      title: 'Sua bai viet',
      label: 'Noi dung',
      initial: post.content,
    );
    if (content == null || content.isEmpty) return;
    await _runAction(
      () async => _api.updatePost(
        postId: post.id,
        type: post.type,
        title: post.title,
        content: content,
        tags: post.tags,
      ),
    );
  }

  Future<void> _deletePost(PostDto post) async {
    if (!await _confirmAction(
      'Xoa bai viet?',
      'Bai viet se khong con hien thi.',
    )) {
      return;
    }
    await _runAction(() async => _api.deletePost(post.id));
  }

  Future<void> _reportPost(PostDto post) async {
    final reason = await _prompt(title: 'Bao cao bai viet', label: 'Ly do');
    if (reason == null || reason.isEmpty) return;
    await _runAction(
      () async => _api.reportPost(postId: post.id, reason: reason),
    );
  }

  Future<void> _reportComment(CommentDto comment) async {
    final reason = await _prompt(title: 'Bao cao binh luan', label: 'Ly do');
    if (reason == null || reason.isEmpty) return;
    await _api.reportComment(commentId: comment.id, reason: reason);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Da gui bao cao.')));
  }

  Future<void> _openCreatePost() async {
    final community = _selected;
    if (community == null || !community.joined || _actionLoading) return;

    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    var type = community.canModerate ? 'ANNOUNCEMENT' : 'SHARE';

    final shouldCreate = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  community.canModerate
                      ? 'Đăng bài hội nhóm'
                      : 'Gửi bài chờ duyệt',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(
                    labelText: 'Loại bài',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'ANNOUNCEMENT',
                      child: Text('Thông báo'),
                    ),
                    DropdownMenuItem(value: 'SHARE', child: Text('Chia sẻ')),
                    DropdownMenuItem(value: 'QUESTION', child: Text('Hỏi đáp')),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => type = value ?? type),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tiêu đề',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Nội dung',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(ctx, true),
                    icon: const Icon(Icons.send_rounded),
                    label: Text(
                      community.canModerate ? 'Đăng bài' : 'Gửi duyệt',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final content = contentCtrl.text.trim();
    await _disposeControllersAfterRouteTransition([titleCtrl, contentCtrl]);
    if (shouldCreate != true || title.isEmpty || content.isEmpty) return;

    await _runAction(() async {
      await _api.createPost(
        communityId: community.id,
        type: type,
        title: title,
        content: content,
      );
      _tab = community.canModerate
          ? _CommunityTab.posts
          : _CommunityTab.overview;
    });
  }

  Future<void> _openCreateCommunity() async {
    final nameCtrl = TextEditingController();
    final descriptionCtrl = TextEditingController();
    final create = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tao hoi nhom'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Ten nhom'),
            ),
            TextField(
              controller: descriptionCtrl,
              decoration: const InputDecoration(labelText: 'Mo ta'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tao'),
          ),
        ],
      ),
    );
    final name = nameCtrl.text.trim();
    final description = descriptionCtrl.text.trim();
    await _disposeControllersAfterRouteTransition([nameCtrl, descriptionCtrl]);
    if (create != true || name.isEmpty) return;
    await _runAction(
      () async => _api.createCommunity(name: name, description: description),
    );
  }

  Future<void> _openAdmin() async {
    final community = _selected;
    if (community == null || !community.canModerate) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityAdminScreen(community: community),
      ),
    );
    if (!mounted) return;
    await _reloadAfterMutation();
  }

  Future<void> _openPost(PostDto post) async {
    List<CommentDto> comments = const [];
    String? error;
    try {
      comments = await _api.getComments(post.id);
    } catch (e) {
      error = userFacingError(e);
    }

    if (!mounted) return;
    final canModerate = _selected?.canModerate == true;
    final canEditPost = canModerate || _currentUser?.id == post.authorId;
    final ctrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 18,
              right: 18,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _StatusRow(type: post.type, status: post.status),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () async => _reportPost(post),
                      icon: const Icon(Icons.flag_outlined),
                      label: const Text('Bao cao'),
                    ),
                    if (canEditPost)
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _editPost(post);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Sua'),
                      ),
                    if (canEditPost)
                      TextButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await _deletePost(post);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Xoa'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  post.content,
                  style: const TextStyle(
                    color: Color(0xFF374151),
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Bình luận',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (error != null)
                  Text(
                    error,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else if (comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Chưa có bình luận.',
                      style: TextStyle(
                        color: _muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  ...comments.map(
                    (comment) => _CommentRow(
                      comment: comment,
                      canDelete:
                          canModerate || _currentUser?.id == comment.authorId,
                      onReport: () => _reportComment(comment),
                      onDelete: () async {
                        if (!await _confirmAction(
                          'Xoa binh luan?',
                          'Binh luan se khong con hien thi.',
                        )) {
                          return;
                        }
                        await _api.deleteComment(comment.id);
                        setSheetState(
                          () => comments = comments
                              .where((item) => item.id != comment.id)
                              .toList(),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(
                          hintText: 'Viết bình luận...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () async {
                        final text = ctrl.text.trim();
                        if (text.isEmpty) return;
                        try {
                          final created = await _api.addComment(
                            postId: post.id,
                            content: text,
                          );
                          ctrl.clear();
                          setSheetState(
                            () => comments = [created, ...comments],
                          );
                        } catch (e) {
                          if (!ctx.mounted) return;
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(userFacingError(e))),
                          );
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
    await _disposeControllersAfterRouteTransition([ctrl]);
  }

  Future<void> _approve(PostDto post) =>
      _runAction(() async => _api.approvePost(post.id));
  Future<void> _reject(PostDto post) =>
      _runAction(() async => _api.rejectPost(post.id, reason: 'Không phù hợp'));
  Future<void> _register(EventDto event) =>
      _runAction(() async => _api.registerEvent(event.id));

  // Kept for the self-registration flow; moderator confirmation uses the participant list.
  // ignore: unused_element
  Future<void> _confirm(EventDto event) async {
    final participantId = event.participantId;
    if (participantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Thành viên cần đăng ký trước khi xác nhận.'),
        ),
      );
      return;
    }
    await _runAction(
      () async => _api.confirmAttendance(
        eventId: event.id,
        participantId: participantId,
      ),
    );
  }

  Future<void> _openCreateEvent() async {
    final community = _selected;
    if (community == null || !community.canModerate) return;
    final titleCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final create = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tao su kien'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Ten su kien'),
            ),
            TextField(
              controller: locationCtrl,
              decoration: const InputDecoration(labelText: 'Dia diem'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tao'),
          ),
        ],
      ),
    );
    final title = titleCtrl.text.trim();
    final location = locationCtrl.text.trim();
    await _disposeControllersAfterRouteTransition([titleCtrl, locationCtrl]);
    if (create != true || title.isEmpty) return;
    await _runAction(
      () async => _api.createEvent(
        communityId: community.id,
        title: title,
        location: location,
        startTime: DateTime.now()
            .add(const Duration(days: 1))
            .toIso8601String(),
      ),
    );
  }

  Future<void> _editEvent(EventDto event) async {
    final title = await _prompt(
      title: 'Sua su kien',
      label: 'Ten su kien',
      initial: event.title,
    );
    if (title == null || title.isEmpty) return;
    await _runAction(
      () async => _api.updateEvent(
        eventId: event.id,
        title: title,
        description: event.description,
        location: event.location,
        startTime: event.startTime,
        maxParticipants: event.maxParticipants,
        rewardPoints: event.rewardPoints,
        status: event.status,
      ),
    );
  }

  Future<void> _deleteEvent(EventDto event) async {
    if (!await _confirmAction('Huy su kien?', 'Su kien se dong dang ky.')) {
      return;
    }
    await _runAction(() async => _api.deleteEvent(event.id));
  }

  Future<void> _confirmParticipantList(EventDto event) async {
    try {
      final participants = await _api.getEventParticipants(event.id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Xac nhan tham du',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              if (participants.isEmpty) const Text('Chua co nguoi dang ky.'),
              ...participants.map(
                (participant) => ListTile(
                  title: Text(participant.displayName),
                  subtitle: Text(participant.email),
                  trailing: participant.status == 'ATTENDED'
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.green,
                        )
                      : FilledButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _runAction(
                              () async => _api.confirmAttendance(
                                eventId: event.id,
                                participantId: participant.id,
                              ),
                            );
                          },
                          child: const Text('Xac nhan'),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userFacingError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final canModerate = selected?.canModerate == true;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _soft,
        foregroundColor: _primaryDark,
        elevation: 0,
        centerTitle: true,
        leading: widget.detailOnly || Navigator.of(context).canPop()
            ? IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : const Icon(Icons.eco_rounded),
        title: Text(
          widget.detailOnly
              ? selected?.name ?? 'Chi tiết hội nhóm'
              : 'ECOMeSort',
          style: TextStyle(
            fontSize: widget.detailOnly ? 18 : 24,
            fontWeight: FontWeight.w900,
            color: _primaryDark,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: selected?.joined == true
          ? FloatingActionButton.extended(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              onPressed: _actionLoading
                  ? null
                  : _tab == _CommunityTab.events && canModerate
                  ? _openCreateEvent
                  : _openCreatePost,
              icon: Icon(
                _tab == _CommunityTab.events && canModerate
                    ? Icons.event_available_rounded
                    : Icons.edit_rounded,
              ),
              label: const Text(
                'Gửi bài',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 96),
          children: [
            if (!widget.detailOnly) ...[
              _HeroPanel(loggedIn: _loggedIn),
              const SizedBox(height: 20),
            ],
            if (!_loggedIn) _LoginRequiredCard(onLogin: _openLogin),
            if (_error != null) ...[
              const SizedBox(height: 12),
              _ErrorCard(message: _error!, onRetry: _load),
            ],
            if (!widget.detailOnly) ...[
              const SizedBox(height: 18),
              _SectionHeader(
                title: 'Chọn hội nhóm',
                trailing: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : _loggedIn
                    ? IconButton(
                        onPressed: _actionLoading ? null : _openCreateCommunity,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              if (_loggedIn && _communities.isEmpty && !_loading)
                const _EmptyState(
                  icon: Icons.groups_2_outlined,
                  title: 'Chưa có hội nhóm',
                  message: 'Hãy kiểm tra seed data trong SQL Server.',
                )
              else if (_communities.isNotEmpty)
                SizedBox(
                  height: 116,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _communities.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, i) => _CommunityChoiceCard(
                      community: _communities[i],
                      selected: _communities[i].id == selected?.id,
                      onTap: () => _openCommunityDetail(_communities[i]),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
            ],
            if (selected == null && _loggedIn)
              _EmptyState(
                icon: widget.detailOnly
                    ? Icons.groups_2_outlined
                    : Icons.touch_app_rounded,
                title: widget.detailOnly
                    ? 'Không tìm thấy hội nhóm'
                    : 'Chọn hội nhóm',
                message: widget.detailOnly
                    ? 'Hội nhóm này có thể đã bị xóa hoặc bạn không còn quyền truy cập.'
                    : 'Chọn một hội nhóm để xem bài viết và sự kiện.',
              )
            else if (selected != null) ...[
              _GroupDashboard(
                community: selected,
                busy: _loading || _actionLoading,
                onJoinLeave: _joinOrLeave,
                onMembers: () => _openMembers(selected),
                onPost: selected.joined ? _openCreatePost : null,
                onManage: selected.canModerate ? _openAdmin : null,
                onEdit: selected.canManage ? _editCommunity : null,
                onDelete: selected.isOwner ? _deleteCommunity : null,
              ),
              const SizedBox(height: 18),
              if (!selected.joined)
                const _EmptyState(
                  icon: Icons.lock_open_rounded,
                  title: 'Tham gia để tương tác',
                  message:
                      'Sau khi tham gia, bạn có thể xem bài, gửi bài, bình luận và đăng ký sự kiện.',
                )
              else ...[
                _SegmentTabs(
                  selected: _tab,
                  canModerate: canModerate,
                  postCount: _posts.length,
                  eventCount: _events.length,
                  pendingCount: _pendingPosts.length,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _buildTabContent(selected),
                ),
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
        return _PostsPane(
          key: const ValueKey('posts'),
          posts: _posts,
          onOpen: _openPost,
        );
      case _CommunityTab.events:
        return _EventsPane(
          key: const ValueKey('events'),
          events: _events,
          canConfirm: community.canModerate,
          onRegister: _register,
          onConfirm: _confirmParticipantList,
          onEdit: _editEvent,
          onDelete: _deleteEvent,
        );
      case _CommunityTab.overview:
        return _OverviewPane(
          key: const ValueKey('overview'),
          community: community,
          posts: _posts.length,
          events: _events.length,
          pending: _pendingPosts.length,
        );
      case _CommunityTab.moderation:
        if (!community.canModerate) return const SizedBox.shrink();
        return _ModerationPane(
          key: const ValueKey('moderation'),
          posts: _pendingPosts,
          onApprove: _approve,
          onReject: _reject,
        );
    }
  }
}

class _HeroPanel extends StatelessWidget {
  final bool loggedIn;
  const _HeroPanel({required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _CommunityScreenState._surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE6DEFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -26,
            top: -48,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                color: const Color(0xFFCABEFF).withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cộng đồng\nECOMeSort',
                style: TextStyle(
                  fontSize: 28,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: _CommunityScreenState._primaryDark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                loggedIn
                    ? 'Tham gia hội nhóm, chia sẻ hành động xanh và đăng ký sự kiện môi trường để cùng nhau xây dựng một tương lai bền vững.'
                    : 'Đăng nhập để tham gia hội nhóm, xem bài viết và nhận điểm xanh từ các sự kiện cộng đồng.',
                style: const TextStyle(
                  color: Color(0xFF484551),
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoginRequiredCard extends StatelessWidget {
  final VoidCallback onLogin;
  const _LoginRequiredCard({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      child: Row(
        children: [
          const Icon(Icons.lock_person_rounded, color: Color(0xFFF59E0B)),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Bạn cần đăng nhập để dùng hội nhóm.',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF653E00),
              ),
            ),
          ),
          FilledButton(onPressed: onLogin, child: const Text('Đăng nhập')),
        ],
      ),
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
      decoration: BoxDecoration(
        color: const Color(0xFFFFECEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFC7C2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chưa thể kết nối hội nhóm',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFFB42318),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const TextStyle(
              color: Color(0xFF7A271A),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: _CommunityScreenState._ink,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _CommunityChoiceCard extends StatelessWidget {
  final CommunityDto community;
  final bool selected;
  final VoidCallback onTap;
  const _CommunityChoiceCard({
    required this.community,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? _CommunityScreenState._primary
        : const Color(0xFF94A3B8);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 292,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? _CommunityScreenState._primaryDark
                : _CommunityScreenState._border,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _CommunityScreenState._primary.withValues(
                      alpha: 0.06,
                    ),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            _GroupAvatar(community: community, selected: selected),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (community.joined)
                    _RoleBadge(role: community.role ?? 'MEMBER'),
                  const SizedBox(height: 4),
                  Text(
                    community.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _CommunityScreenState._ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${community.memberCount} thành viên',
                    style: const TextStyle(
                      color: _CommunityScreenState._muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    );
  }
}

class _GroupAvatar extends StatelessWidget {
  final CommunityDto community;
  final bool selected;
  const _GroupAvatar({required this.community, required this.selected});

  @override
  Widget build(BuildContext context) {
    final icon = switch ((community.category ?? '').toLowerCase()) {
      'water' || 'clean' => Icons.water_drop_rounded,
      'tree' || 'organic' => Icons.eco_rounded,
      'recycle' || 'plastic' => Icons.recycling_rounded,
      _ => Icons.groups_rounded,
    };
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? const Color(0xFFE6DEFF) : const Color(0xFFEFF4FF),
        border: Border.all(
          color: selected
              ? _CommunityScreenState._primary
              : _CommunityScreenState._border,
        ),
      ),
      child: Icon(
        icon,
        color: selected
            ? _CommunityScreenState._primary
            : _CommunityScreenState._green,
        size: 30,
      ),
    );
  }
}

class _GroupDashboard extends StatelessWidget {
  final CommunityDto community;
  final bool busy;
  final VoidCallback onJoinLeave;
  final VoidCallback onMembers;
  final VoidCallback? onPost;
  final VoidCallback? onManage;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const _GroupDashboard({
    required this.community,
    required this.busy,
    required this.onJoinLeave,
    required this.onMembers,
    required this.onPost,
    required this.onManage,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Text(
                          community.name,
                          style: const TextStyle(
                            fontSize: 24,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: _CommunityScreenState._ink,
                          ),
                        ),
                        _OutlineBadge(label: community.visibility),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      community.description ?? 'Chưa có mô tả.',
                      style: const TextStyle(
                        color: Color(0xFF484551),
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') onEdit?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Sua nhom'),
                      ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Xoa nhom'),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: onMembers,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.group_outlined,
                    size: 20,
                    color: _CommunityScreenState._muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    community.joined
                        ? '${community.memberCount} thành viên • Xem danh sách'
                        : '${community.memberCount} thành viên • Xem quản trị viên',
                    style: const TextStyle(
                      color: _CommunityScreenState._primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _CommunityScreenState._primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: community.joined
                    ? OutlinedButton(
                        onPressed: busy ? null : onJoinLeave,
                        child: Text(busy ? 'Đang xử lý...' : 'Rời nhóm'),
                      )
                    : FilledButton(
                        onPressed: busy ? null : onJoinLeave,
                        child: Text(busy ? 'Đang xử lý...' : 'Tham gia'),
                      ),
              ),
              if (onPost != null) ...[
                const SizedBox(width: 12),
                SizedBox(
                  height: 48,
                  width: 58,
                  child: FilledButton(
                    onPressed: busy ? null : onPost,
                    style: FilledButton.styleFrom(
                      backgroundColor: _CommunityScreenState._primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Icon(Icons.add_rounded),
                  ),
                ),
              ],
              if (onManage != null) ...[
                const SizedBox(width: 12),
                IconButton.filledTonal(
                  onPressed: busy ? null : onManage,
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CommunityMembersSheet extends StatefulWidget {
  final CommunityDto community;
  final Future<List<CommunityMemberDto>> Function() loadMembers;

  const _CommunityMembersSheet({
    required this.community,
    required this.loadMembers,
  });

  @override
  State<_CommunityMembersSheet> createState() => _CommunityMembersSheetState();
}

class _CommunityMembersSheetState extends State<_CommunityMembersSheet> {
  List<CommunityMemberDto> _members = const [];
  bool _loading = true;
  String? _error;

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
      final members = await widget.loadMembers();
      if (!mounted) return;
      setState(() {
        _members = members;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = userFacingError(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final adminsOnly = !widget.community.joined;
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            title: Text(
              adminsOnly ? 'Quản trị viên hội nhóm' : 'Thành viên hội nhóm',
              style: const TextStyle(
                color: _CommunityScreenState._ink,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            subtitle: Text(
              adminsOnly
                  ? 'Bạn có thể xem quản trị viên trước khi tham gia.'
                  : '${widget.community.memberCount} thành viên',
            ),
            trailing: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? _ErrorCard(message: _error!, onRetry: _load)
                : _members.isEmpty
                ? _EmptyState(
                    icon: Icons.group_off_outlined,
                    title: adminsOnly
                        ? 'Chưa có quản trị viên'
                        : 'Chưa có thành viên',
                    message: adminsOnly
                        ? 'Hội nhóm chưa công khai thông tin quản trị viên.'
                        : 'Danh sách thành viên hiện đang trống.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    itemCount: _members.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) =>
                        _CommunityMemberTile(member: _members[index]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CommunityMemberTile extends StatelessWidget {
  final CommunityMemberDto member;

  const _CommunityMemberTile({required this.member});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _CommunityScreenState._border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFE6DEFF),
            foregroundImage:
                member.photoUrl != null && member.photoUrl!.isNotEmpty
                ? NetworkImage(member.photoUrl!)
                : null,
            child: member.photoUrl == null || member.photoUrl!.isEmpty
                ? Text(
                    member.displayName.isEmpty
                        ? '?'
                        : member.displayName[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _CommunityScreenState._ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${member.contributionPoints} điểm xanh',
                  style: const TextStyle(
                    color: _CommunityScreenState._muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          _RoleBadge(role: member.role),
        ],
      ),
    );
  }
}

class _SegmentTabs extends StatelessWidget {
  final _CommunityTab selected;
  final bool canModerate;
  final int postCount;
  final int eventCount;
  final int pendingCount;
  final ValueChanged<_CommunityTab> onChanged;
  const _SegmentTabs({
    required this.selected,
    required this.canModerate,
    required this.postCount,
    required this.eventCount,
    required this.pendingCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tabs = <_TabSpec>[
      _TabSpec(_CommunityTab.posts, 'Bài viết', postCount),
      _TabSpec(_CommunityTab.events, 'Sự kiện', eventCount),
      _TabSpec(_CommunityTab.overview, 'Tổng quan', null),
      if (canModerate)
        _TabSpec(_CommunityTab.moderation, 'Duyệt bài', pendingCount),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            _TabChip(
              spec: tabs[i],
              active: selected == tabs[i].tab,
              onTap: () => onChanged(tabs[i].tab),
            ),
            if (i != tabs.length - 1) const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

class _TabSpec {
  final _CommunityTab tab;
  final String label;
  final int? count;
  const _TabSpec(this.tab, this.label, this.count);
}

class _TabChip extends StatelessWidget {
  final _TabSpec spec;
  final bool active;
  final VoidCallback onTap;
  const _TabChip({
    required this.spec,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = spec.count == null
        ? spec.label
        : '${spec.label} (${spec.count})';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: active ? _CommunityScreenState._primary : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? _CommunityScreenState._primary
                : const Color(0xFFC9C4D3),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: active ? Colors.white : const Color(0xFF484551),
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _PostsPane extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onOpen;
  const _PostsPane({super.key, required this.posts, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return const _EmptyState(
        icon: Icons.article_outlined,
        title: 'Chưa có bài viết',
        message: 'Bài đã duyệt từ server sẽ hiển thị tại đây.',
      );
    }
    return Column(
      children: posts
          .map(
            (post) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _PostCard(post: post, onTap: () => onOpen(post)),
            ),
          )
          .toList(),
    );
  }
}

class _ModerationPane extends StatelessWidget {
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onApprove;
  final Future<void> Function(PostDto post) onReject;
  const _ModerationPane({
    super.key,
    required this.posts,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) {
      return const _EmptyState(
        icon: Icons.verified_rounded,
        title: 'Không có bài chờ duyệt',
        message: 'Bài member gửi sẽ xuất hiện ở đây.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Duyệt bài chờ duyệt',
                style: TextStyle(
                  fontSize: 28,
                  height: 1.08,
                  fontWeight: FontWeight.w900,
                  color: _CommunityScreenState._primaryDark,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFD6A3),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 16,
                    color: Color(0xFF402600),
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Admin',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF402600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ...posts.map(
          (post) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _ModerationCard(
              post: post,
              onApprove: () => onApprove(post),
              onReject: () => onReject(post),
            ),
          ),
        ),
      ],
    );
  }
}

class _EventsPane extends StatelessWidget {
  final List<EventDto> events;
  final bool canConfirm;
  final Future<void> Function(EventDto event) onRegister;
  final Future<void> Function(EventDto event) onConfirm;
  final Future<void> Function(EventDto event) onEdit;
  final Future<void> Function(EventDto event) onDelete;
  const _EventsPane({
    super.key,
    required this.events,
    required this.canConfirm,
    required this.onRegister,
    required this.onConfirm,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const _EmptyState(
        icon: Icons.event_busy_rounded,
        title: 'Chưa có sự kiện',
        message: 'Sự kiện từ server sẽ hiển thị tại đây.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sự kiện cộng đồng',
          style: TextStyle(
            fontSize: 32,
            height: 1.05,
            fontWeight: FontWeight.w900,
            color: _CommunityScreenState._primaryDark,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Tham gia các hoạt động bảo vệ môi trường, tích lũy điểm xanh và kết nối với những người cùng chung chí hướng.',
          style: TextStyle(
            color: _CommunityScreenState._muted,
            height: 1.45,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 18),
        ...events.map(
          (event) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _EventCard(
              event: event,
              canConfirm: canConfirm,
              onRegister: () => onRegister(event),
              onConfirm: () => onConfirm(event),
              onEdit: () => onEdit(event),
              onDelete: () => onDelete(event),
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewPane extends StatelessWidget {
  final CommunityDto community;
  final int posts;
  final int events;
  final int pending;
  const _OverviewPane({
    super.key,
    required this.community,
    required this.posts,
    required this.events,
    required this.pending,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.article_outlined,
                label: 'Bài viết',
                value: '$posts',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.event_outlined,
                label: 'Sự kiện',
                value: '$events',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.person_outline,
                label: 'Thành viên',
                value: '${community.memberCount}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                icon: Icons.fact_check_outlined,
                label: 'Chờ duyệt',
                value: '$pending',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thông tin hội nhóm',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: _CommunityScreenState._ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                community.description ?? 'Chưa có mô tả.',
                style: const TextStyle(
                  color: _CommunityScreenState._muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _MetaPill(
                    icon: Icons.numbers_rounded,
                    label: 'ID: ${community.id}',
                  ),
                  _MetaPill(
                    icon: Icons.category_rounded,
                    label: community.category ?? 'Khác',
                  ),
                  _MetaPill(
                    icon: Icons.security_rounded,
                    label: community.role ?? 'Chưa tham gia',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _CommunityScreenState._primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: _CommunityScreenState._ink,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: _CommunityScreenState._muted,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final PostDto post;
  final VoidCallback? onTap;
  const _PostCard({required this.post, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: _SoftCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusRow(type: post.type, status: post.status),
            const SizedBox(height: 16),
            Text(
              post.title,
              style: const TextStyle(
                fontSize: 23,
                height: 1.18,
                fontWeight: FontWeight.w900,
                color: _CommunityScreenState._ink,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              post.content,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF484551),
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            const Divider(height: 1, color: _CommunityScreenState._border),
            const SizedBox(height: 14),
            _AuthorLine(
              name: post.authorName,
              subtitle: _relativeLabel(post.createdAt),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModerationCard extends StatelessWidget {
  final PostDto post;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  const _ModerationCard({
    required this.post,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return _SoftCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _AuthorLine(
                  name: post.authorName,
                  subtitle: _relativeLabel(post.createdAt),
                ),
              ),
              _OutlineBadge(
                label: 'PENDING',
                color: const Color(0xFFEA580C),
                background: const Color(0xFFFFEDD5),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            post.title,
            style: const TextStyle(
              fontSize: 23,
              height: 1.18,
              fontWeight: FontWeight.w900,
              color: _CommunityScreenState._ink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            post.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF484551),
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: _CommunityScreenState._border),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  child: const Text('Từ chối'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: onApprove,
                  child: const Text('Duyệt'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final EventDto event;
  final bool canConfirm;
  final VoidCallback onRegister;
  final VoidCallback onConfirm;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _EventCard({
    required this.event,
    required this.canConfirm,
    required this.onRegister,
    required this.onConfirm,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dateParts = _dateParts(event.startTime);
    return _SoftCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: event.registered
                      ? const Color(0xFFEFF4FF)
                      : _CommunityScreenState._primary,
                  borderRadius: BorderRadius.circular(8),
                  border: event.registered
                      ? Border.all(color: const Color(0xFFD3E4FE))
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      dateParts.$1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: event.registered
                            ? _CommunityScreenState._muted
                            : const Color(0xFF9685E5),
                      ),
                    ),
                    Text(
                      dateParts.$2,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: event.registered
                            ? const Color(0xFF484551)
                            : const Color(0xFF9685E5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        fontSize: 22,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: _CommunityScreenState._ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _IconLine(
                      icon: Icons.schedule_rounded,
                      text: event.startTime,
                    ),
                    if (event.location != null) ...[
                      const SizedBox(height: 6),
                      _IconLine(
                        icon: Icons.location_on_outlined,
                        text: event.location!,
                      ),
                    ],
                  ],
                ),
              ),
              if (canConfirm)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Sua su kien')),
                    PopupMenuItem(value: 'delete', child: Text('Huy su kien')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: _CommunityScreenState._border),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              _RewardBadge(points: event.rewardPoints),
              if (canConfirm)
                FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('Nguoi tham du'),
                )
              else if (event.registered)
                FilledButton.icon(
                  onPressed: event.attended || !canConfirm ? null : onConfirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: _CommunityScreenState._green,
                    foregroundColor: const Color(0xFF005236),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: Text(event.attended ? 'Đã xác nhận' : 'Đã đăng ký'),
                )
              else
                FilledButton(
                  onPressed: onRegister,
                  child: const Text('Đăng ký'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final String type;
  final String status;
  const _StatusRow({required this.type, required this.status});

  @override
  Widget build(BuildContext context) {
    final approved = status == 'APPROVED';
    return Row(
      children: [
        _SolidBadge(
          label: _postTypeLabel(type),
          color: _CommunityScreenState._green,
          textColor: const Color(0xFF005236),
        ),
        const Spacer(),
        Icon(
          approved
              ? Icons.check_circle_outline_rounded
              : Icons.pending_outlined,
          size: 18,
          color: approved ? const Color(0xFF00714D) : const Color(0xFFEA580C),
        ),
        const SizedBox(width: 6),
        Text(
          status,
          style: TextStyle(
            color: approved ? const Color(0xFF00714D) : const Color(0xFFEA580C),
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _AuthorLine extends StatelessWidget {
  final String name;
  final String subtitle;
  const _AuthorLine({required this.name, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().substring(0, 1).toUpperCase();
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: const Color(0xFFD3E4FE),
          child: Text(
            initial,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: _CommunityScreenState._primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: _CommunityScreenState._ink,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _CommunityScreenState._muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommentRow extends StatelessWidget {
  final CommentDto comment;
  final bool canDelete;
  final VoidCallback onReport;
  final VoidCallback onDelete;
  const _CommentRow({
    required this.comment,
    required this.canDelete,
    required this.onReport,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: _AuthorLine(
              name: comment.authorName,
              subtitle: comment.content,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'report') onReport();
              if (value == 'delete') onDelete();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'report', child: Text('Bao cao')),
              if (canDelete)
                const PopupMenuItem(value: 'delete', child: Text('Xoa')),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _IconLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: _CommunityScreenState._muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: _CommunityScreenState._muted,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _RewardBadge extends StatelessWidget {
  final int points;
  const _RewardBadge({required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF6FFBBE),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.eco_rounded, size: 16, color: Color(0xFF005236)),
          const SizedBox(width: 6),
          Text(
            '+$points điểm xanh',
            style: const TextStyle(
              color: Color(0xFF005236),
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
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
  Widget build(BuildContext context) {
    return _SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 36),
      child: Column(
        children: [
          Icon(icon, size: 42, color: const Color(0xFFA3A3B2)),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: _CommunityScreenState._ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _CommunityScreenState._muted,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _SoftCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _CommunityScreenState._border),
      ),
      child: child,
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetaPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF4FF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD3E4FE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: _CommunityScreenState._primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: Color(0xFF484551),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    return _SolidBadge(
      label: role,
      color: _CommunityScreenState._primary,
      textColor: const Color(0xFFCABEFF),
    );
  }
}

class _SolidBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  const _SolidBadge({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: color == _CommunityScreenState._green ? 0.55 : 1,
        ),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _OutlineBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color background;
  const _OutlineBadge({
    required this.label,
    this.color = const Color(0xFF484551),
    this.background = const Color(0xFFEFF4FF),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC9C4D3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

(String, String) _dateParts(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return ('THG', '--');
  return (
    'THG ${parsed.month.toString().padLeft(2, '0')}',
    parsed.day.toString().padLeft(2, '0'),
  );
}

String _relativeLabel(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value.isEmpty ? 'Vừa xong' : value;
  final diff = DateTime.now().difference(parsed.toLocal());
  if (diff.inMinutes < 1) return 'Vừa xong';
  if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
  if (diff.inDays < 1) return '${diff.inHours} giờ trước';
  if (diff.inDays == 1) return 'Hôm qua';
  return '${diff.inDays} ngày trước';
}

String _postTypeLabel(String type) {
  return switch (type) {
    'ANNOUNCEMENT' => 'Thông báo',
    'QUESTION' => 'Hỏi đáp',
    'SHARE' => 'Chia sẻ',
    _ => type,
  };
}
