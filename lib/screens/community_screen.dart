import 'package:flutter/material.dart';

import '../services/community_api_service.dart';
import '../services/user_profile_service.dart';
import 'login_screen.dart';

enum _CommunityTab { posts, events, overview, moderation }

enum _RoleTier { owner, admin, moderator, member, guest }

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

    final result = await showModalBottomSheet<_ComposeResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _PostComposerSheet(community: community),
    );

    if (result == null || result.content.trim().isEmpty) return;

    await _runAction(() async {
      await _api.createPost(
        communityId: community.id,
        type: result.type,
        title: result.title,
        content: result.content,
        tags: result.tags,
      );
      _tab = community.canModerate ? _CommunityTab.posts : _CommunityTab.overview;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(community.canModerate ? 'Đã đăng bài lên hội nhóm.' : 'Đã gửi bài cho quản trị viên duyệt.')),
    );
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
            Wrap(spacing: 8, runSpacing: 8, children: [_TypeBadge(type: post.type), ...post.tags.map((tag) => _TagBadge(tag: tag))]),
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
              icon: Icon(_roleTier(selected).icon),
              label: Text(_composeButtonLabel(selected)),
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
              const SizedBox(height: 12),
              _RoleCapabilityCard(community: selected),
              const SizedBox(height: 14),
              if (!selected.joined)
                const _EmptyState(icon: Icons.lock_open_rounded, title: 'Tham gia để tương tác', message: 'Sau khi tham gia, bạn có thể xem bài, gửi bài, bình luận và đăng ký sự kiện.')
              else ...[
                _FunctionTabs(
                  selected: _tab,
                  canModerate: canModerate,
                  tier: _roleTier(selected),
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
        return _ModerationPane(key: const ValueKey('moderation'), tier: _roleTier(community), posts: _pendingPosts, onApprove: _approve, onReject: _reject);
    }
  }
}

class _RoleInfo {
  final String label;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final List<String> permissions;

  const _RoleInfo({required this.label, required this.title, required this.description, required this.icon, required this.color, required this.permissions});
}

_RoleTier _roleTier(CommunityDto community) {
  if (!community.joined) return _RoleTier.guest;
  return switch (community.role) {
    'OWNER' => _RoleTier.owner,
    'ADMIN' => _RoleTier.admin,
    'MODERATOR' => _RoleTier.moderator,
    _ => _RoleTier.member,
  };
}

extension _RoleTierX on _RoleTier {
  _RoleInfo get info {
    return switch (this) {
      _RoleTier.owner => const _RoleInfo(
          label: 'OWNER',
          title: 'Chủ hội nhóm',
          description: 'Bạn có toàn quyền quản lý nội dung, duyệt bài, xác nhận sự kiện và định hướng cộng đồng.',
          icon: Icons.workspace_premium_rounded,
          color: Color(0xFF7C3AED),
          permissions: ['Đăng thông báo chính thức', 'Duyệt/từ chối bài viết', 'Xác nhận tham gia sự kiện', 'Quản lý định hướng nhóm'],
        ),
      _RoleTier.admin => const _RoleInfo(
          label: 'ADMIN',
          title: 'Quản trị viên',
          description: 'Bạn có thể đăng nội dung chính thức, kiểm duyệt bài viết và hỗ trợ vận hành hội nhóm.',
          icon: Icons.admin_panel_settings_rounded,
          color: Color(0xFF2D1676),
          permissions: ['Đăng bài trực tiếp', 'Duyệt/từ chối bài viết', 'Xác nhận tham gia sự kiện', 'Theo dõi bài chờ duyệt'],
        ),
      _RoleTier.moderator => const _RoleInfo(
          label: 'MODERATOR',
          title: 'Kiểm duyệt viên',
          description: 'Bạn tập trung vào kiểm duyệt nội dung và xác nhận hoạt động của thành viên.',
          icon: Icons.fact_check_rounded,
          color: Color(0xFF1976D2),
          permissions: ['Duyệt/từ chối bài viết', 'Xác nhận tham gia sự kiện', 'Theo dõi nội dung chờ duyệt'],
        ),
      _RoleTier.member => const _RoleInfo(
          label: 'MEMBER',
          title: 'Thành viên',
          description: 'Bạn có thể đọc bài, bình luận, đăng ký sự kiện và gửi bài để quản trị viên duyệt.',
          icon: Icons.person_rounded,
          color: Color(0xFF1F8A5B),
          permissions: ['Gửi bài chờ duyệt', 'Bình luận bài viết', 'Đăng ký sự kiện', 'Nhận điểm khi tham gia hoạt động'],
        ),
      _RoleTier.guest => const _RoleInfo(
          label: 'GUEST',
          title: 'Chưa tham gia',
          description: 'Bạn cần tham gia hội nhóm để xem nội dung, gửi bài, bình luận và đăng ký sự kiện.',
          icon: Icons.lock_open_rounded,
          color: Color(0xFFEF6C00),
          permissions: ['Xem thông tin cơ bản', 'Bấm tham gia để mở chức năng cộng đồng'],
        ),
    };
  }

  IconData get icon => info.icon;
}

String _composeButtonLabel(CommunityDto community) {
  return switch (_roleTier(community)) {
    _RoleTier.owner || _RoleTier.admin => 'Đăng bài',
    _RoleTier.moderator => 'Đăng/Duyệt',
    _RoleTier.member => 'Gửi bài',
    _RoleTier.guest => 'Tham gia',
  };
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
  const _PostComposerSheet({required this.community});

  @override
  State<_PostComposerSheet> createState() => _PostComposerSheetState();
}

class _PostComposerSheetState extends State<_PostComposerSheet> {
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  final Set<String> _tags = <String>{};
  String? _manualType;

  bool get _canModerate => widget.community.canModerate;
  _RoleTier get _tier => _roleTier(widget.community);
  String get _suggestedType => _manualType ?? _inferType(_contentCtrl.text, _canModerate);
  List<String> get _suggestedTags => _tags.isEmpty ? _inferTags(_contentCtrl.text) : _tags.toList();

  @override
  void initState() {
    super.initState();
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
    Navigator.pop(
      context,
      _ComposeResult(title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(), content: content, type: _suggestedType, tags: _suggestedTags),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final content = _contentCtrl.text.trim();
    final type = _suggestedType;
    final tags = _suggestedTags;
    final role = _tier.info;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(18, 4, 18, bottom + 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: role.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)), child: Icon(role.icon, color: role.color)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_canModerate ? 'Đăng bài hội nhóm' : 'Bạn muốn chia sẻ điều gì?', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            Text(role.title, style: TextStyle(color: role.color, fontWeight: FontWeight.w900, fontSize: 12)),
          ])),
        ]),
        const SizedBox(height: 8),
        Text(
          _canModerate ? 'Bài của bạn được đăng ngay. Hệ thống vẫn gợi ý loại bài và chủ đề để feed dễ đọc hơn.' : 'Viết tự nhiên trước, ECOMeSort sẽ gợi ý loại bài và chủ đề. Bài của bạn sẽ được duyệt trước khi hiển thị.',
          style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề, có thể để trống', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(
          controller: _contentCtrl,
          minLines: 5,
          maxLines: 8,
          textInputAction: TextInputAction.newline,
          decoration: const InputDecoration(labelText: 'Nội dung bài viết', hintText: 'Ví dụ: Mọi người cho mình hỏi chai nhựa còn dính dầu ăn thì xử lý thế nào?', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        _ComposerSection(
          title: 'Gợi ý phân loại',
          child: Wrap(spacing: 8, runSpacing: 8, children: _availableTypes(_canModerate).map((item) {
            final active = item.key == type;
            return ChoiceChip(
              selected: active,
              label: Text(item.label),
              avatar: Icon(item.icon, size: 17, color: active ? Colors.white : _CommunityScreenState._primary),
              selectedColor: _CommunityScreenState._primary,
              labelStyle: TextStyle(color: active ? Colors.white : const Color(0xFF374151), fontWeight: FontWeight.w800),
              onSelected: (_) => setState(() => _manualType = item.key),
            );
          }).toList()),
        ),
        const SizedBox(height: 12),
        _ComposerSection(
          title: 'Chủ đề liên quan',
          child: Wrap(spacing: 8, runSpacing: 8, children: _tagOptions.map((item) {
            final active = tags.contains(item.key);
            return FilterChip(
              selected: active,
              label: Text(item.label),
              selectedColor: _CommunityScreenState._primary.withValues(alpha: 0.14),
              checkmarkColor: _CommunityScreenState._primary,
              onSelected: (value) => setState(() {
                if (value) {
                  _tags.add(item.key);
                } else {
                  _tags.remove(item.key);
                }
              }),
            );
          }).toList()),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: _canModerate ? const Color(0xFFEAF7EF) : const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(16), border: Border.all(color: _canModerate ? const Color(0xFFC9EED6) : const Color(0xFFFFE7B3))),
          child: Row(children: [
            Icon(_canModerate ? Icons.verified_rounded : Icons.hourglass_top_rounded, color: _canModerate ? const Color(0xFF1F8A5B) : const Color(0xFFEF6C00)),
            const SizedBox(width: 10),
            Expanded(child: Text(_canModerate ? 'Bài sẽ được đăng ngay với loại: ${_typeLabel(type)}.' : 'Bài sẽ được gửi tới quản trị viên duyệt nhanh trước khi hiển thị.', style: const TextStyle(fontWeight: FontWeight.w800))),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 52, child: FilledButton.icon(onPressed: content.isEmpty ? null : _submit, icon: const Icon(Icons.send_rounded), label: Text(_canModerate ? 'Đăng bài' : 'Gửi bài'))),
      ]),
    );
  }
}

class _ComposerSection extends StatelessWidget {
  final String title;
  final Widget child;
  const _ComposerSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFFAFAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 10), child]));
  }
}

class _PostTypeOption {
  final String key;
  final String label;
  final IconData icon;
  const _PostTypeOption(this.key, this.label, this.icon);
}

class _TagOption {
  final String key;
  final String label;
  const _TagOption(this.key, this.label);
}

const _tagOptions = <_TagOption>[
  _TagOption('plastic', 'Nhựa'),
  _TagOption('paper_carton', 'Giấy/carton'),
  _TagOption('metal', 'Kim loại'),
  _TagOption('organic', 'Hữu cơ'),
  _TagOption('hazardous', 'Rác nguy hại'),
  _TagOption('battery', 'Pin'),
  _TagOption('e_waste', 'Rác điện tử'),
  _TagOption('collection_point', 'Điểm thu gom'),
  _TagOption('event', 'Sự kiện'),
  _TagOption('volunteer', 'Tình nguyện'),
  _TagOption('tip', 'Mẹo phân loại'),
  _TagOption('feedback', 'Góp ý'),
];

List<_PostTypeOption> _availableTypes(bool canModerate) => [
      const _PostTypeOption('QUESTION', 'Câu hỏi', Icons.help_outline_rounded),
      const _PostTypeOption('EXPERIENCE', 'Kinh nghiệm', Icons.lightbulb_outline_rounded),
      const _PostTypeOption('HELP_REQUEST', 'Nhờ hỗ trợ', Icons.support_agent_rounded),
      const _PostTypeOption('CALL_TO_ACTION', 'Kêu gọi', Icons.campaign_outlined),
      const _PostTypeOption('EVENT_RECAP', 'Báo cáo', Icons.summarize_outlined),
      const _PostTypeOption('FEEDBACK', 'Góp ý', Icons.forum_outlined),
      if (canModerate) const _PostTypeOption('ANNOUNCEMENT', 'Thông báo', Icons.notifications_active_outlined),
    ];

String _inferType(String text, bool canModerate) {
  final c = text.toLowerCase();
  if (canModerate && (c.contains('thông báo') || c.contains('lịch'))) return 'ANNOUNCEMENT';
  if (c.contains('?') || c.contains('cho mình hỏi') || c.contains('làm sao') || c.contains('có nên') || c.contains('ai biết')) return 'QUESTION';
  if (c.contains('cần người') || c.contains('tham gia') || c.contains('đăng ký') || c.contains('tình nguyện') || c.contains('cuối tuần')) return 'CALL_TO_ACTION';
  if (c.contains('đã hoàn thành') || c.contains('kết quả') || c.contains('thu gom được') || c.contains('tổng kết')) return 'EVENT_RECAP';
  if (c.contains('góp ý') || c.contains('đề xuất') || c.contains('nên thêm') || c.contains('cải thiện')) return 'FEEDBACK';
  if (c.contains('giúp') || c.contains('hỗ trợ') || c.contains('cần hỗ trợ')) return 'HELP_REQUEST';
  return 'EXPERIENCE';
}

List<String> _inferTags(String text) {
  final c = text.toLowerCase();
  final result = <String>[];
  void add(String key) {
    if (!result.contains(key)) result.add(key);
  }

  if (c.contains('nhựa') || c.contains('chai') || c.contains('ly nhựa')) add('plastic');
  if (c.contains('giấy') || c.contains('carton') || c.contains('bìa')) add('paper_carton');
  if (c.contains('kim loại') || c.contains('lon')) add('metal');
  if (c.contains('hữu cơ') || c.contains('compost') || c.contains('thức ăn')) add('organic');
  if (c.contains('pin')) add('battery');
  if (c.contains('nguy hại') || c.contains('hóa chất')) add('hazardous');
  if (c.contains('điểm thu') || c.contains('thu gom')) add('collection_point');
  if (c.contains('sự kiện') || c.contains('tình nguyện')) add('event');
  if (c.contains('mẹo') || c.contains('kinh nghiệm') || c.contains('cách')) add('tip');
  if (c.contains('góp ý') || c.contains('đề xuất')) add('feedback');
  return result.take(5).toList();
}

String _typeLabel(String type) {
  return switch (type) {
    'QUESTION' => 'Câu hỏi',
    'EXPERIENCE' => 'Kinh nghiệm',
    'HELP_REQUEST' => 'Nhờ hỗ trợ',
    'CALL_TO_ACTION' => 'Kêu gọi',
    'EVENT_RECAP' => 'Báo cáo',
    'FEEDBACK' => 'Góp ý',
    'ANNOUNCEMENT' => 'Thông báo',
    'SHARE' => 'Chia sẻ',
    _ => type,
  };
}

String _tagLabel(String tag) {
  for (final option in _tagOptions) {
    if (option.key == tag) return option.label;
  }
  return tag;
}

class _TopSummaryCard extends StatelessWidget {
  final bool loggedIn;
  final bool loading;
  const _TopSummaryCard({required this.loggedIn, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _CommunityScreenState._border)), child: Row(children: [
      Container(width: 48, height: 48, decoration: BoxDecoration(color: _CommunityScreenState._primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.groups_2_rounded, color: _CommunityScreenState._primary)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Cộng đồng ECOMeSort', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(loggedIn ? 'Giao diện tự điều chỉnh theo quyền: OWNER, ADMIN, MODERATOR hoặc MEMBER.' : 'Đăng nhập để tham gia các hội nhóm xanh.', style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700))])),
      if (loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
    ]));
  }
}

class _RoleCapabilityCard extends StatelessWidget {
  final CommunityDto community;
  const _RoleCapabilityCard({required this.community});

  @override
  Widget build(BuildContext context) {
    final info = _roleTier(community).info;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: info.color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20), border: Border.all(color: info.color.withValues(alpha: 0.20))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: info.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)), child: Icon(info.icon, color: info.color)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(info.title, style: TextStyle(color: info.color, fontSize: 15, fontWeight: FontWeight.w900)), Text(info.description, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w700, fontSize: 12))])),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: info.permissions.map((p) => _PermissionChip(label: p, color: info.color)).toList()),
      ]),
    );
  }
}

class _PermissionChip extends StatelessWidget {
  final String label;
  final Color color;
  const _PermissionChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.80), borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.16))), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.check_circle_rounded, size: 14, color: color), const SizedBox(width: 5), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11))]));
  }
}

class _LoginRequiredCard extends StatelessWidget {
  final VoidCallback onLogin;
  const _LoginRequiredCard({required this.onLogin});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFE7B3))), child: Row(children: [const Icon(Icons.lock_rounded, color: Color(0xFFEF6C00)), const SizedBox(width: 10), const Expanded(child: Text('Bạn cần đăng nhập để gọi API hội nhóm.', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B4E16)))), FilledButton(onPressed: onLogin, child: const Text('Đăng nhập'))]));
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFECEB), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFC7C2))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Không tải được dữ liệu server', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB42318))), const SizedBox(height: 6), Text(message, style: const TextStyle(color: Color(0xFF7A271A), fontWeight: FontWeight.w600)), const SizedBox(height: 8), OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Thử lại'))]));
  }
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
    final tier = _roleTier(community);
    final info = tier.info;
    final color = selected ? info.color : const Color(0xFF9CA3AF);
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Container(width: 188, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? info.color : _CommunityScreenState._border, width: selected ? 1.4 : 1)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(info.icon, color: color, size: 20), const Spacer(), _MiniBadge(label: info.label, color: info.color)]),
      const Spacer(),
      Text(community.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      Text('${community.memberCount} thành viên • ${community.category ?? 'Khác'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700, fontSize: 12)),
    ])));
  }
}

class _CommunityHeader extends StatelessWidget {
  final CommunityDto community;
  final bool actionLoading;
  final VoidCallback onJoinLeave;
  const _CommunityHeader({required this.community, required this.actionLoading, required this.onJoinLeave});

  @override
  Widget build(BuildContext context) {
    final info = _roleTier(community).info;
    return Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 52, height: 52, decoration: BoxDecoration(color: info.color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(18)), child: Icon(info.icon, color: info.color)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(community.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)), const SizedBox(height: 3), Text(community.description ?? 'Chưa có mô tả.', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600))])),
      ]),
      const SizedBox(height: 14),
      Row(children: [Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.person_rounded, label: '${community.memberCount} thành viên'), _MetricPill(icon: Icons.public_rounded, label: community.visibility), _MetricPill(icon: info.icon, label: info.label)])), const SizedBox(width: 10), community.joined ? OutlinedButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Rời')) : FilledButton(onPressed: actionLoading ? null : onJoinLeave, child: const Text('Tham gia'))]),
    ]));
  }
}

class _FunctionTabs extends StatelessWidget {
  final _CommunityTab selected;
  final bool canModerate;
  final _RoleTier tier;
  final int postCount;
  final int eventCount;
  final int pendingCount;
  final ValueChanged<_CommunityTab> onChanged;
  const _FunctionTabs({required this.selected, required this.canModerate, required this.tier, required this.postCount, required this.eventCount, required this.pendingCount, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final moderationLabel = switch (tier) {
      _RoleTier.owner || _RoleTier.admin => 'Quản trị',
      _RoleTier.moderator => 'Duyệt bài',
      _ => 'Duyệt bài',
    };
    final tabs = <_TabItem>[
      _TabItem(_CommunityTab.posts, Icons.article_outlined, 'Bài viết', postCount),
      _TabItem(_CommunityTab.events, Icons.event_available_outlined, 'Sự kiện', eventCount),
      _TabItem(_CommunityTab.overview, Icons.insights_outlined, 'Tổng quan', null),
      if (canModerate) _TabItem(_CommunityTab.moderation, tier.info.icon, moderationLabel, pendingCount),
    ];
    return Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _CommunityScreenState._border)), child: Wrap(spacing: 6, runSpacing: 6, children: tabs.map((tab) {
      final active = tab.value == selected;
      return InkWell(onTap: () => onChanged(tab.value), borderRadius: BorderRadius.circular(16), child: AnimatedContainer(duration: const Duration(milliseconds: 150), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: active ? _CommunityScreenState._primary : const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(16)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(tab.icon, size: 16, color: active ? Colors.white : _CommunityScreenState._primary), const SizedBox(width: 6), Text(tab.label, style: TextStyle(color: active ? Colors.white : const Color(0xFF374151), fontWeight: FontWeight.w900, fontSize: 12)), if (tab.count != null) ...[const SizedBox(width: 6), Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: active ? Colors.white.withValues(alpha: 0.18) : _CommunityScreenState._primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)), child: Text('${tab.count}', style: TextStyle(color: active ? Colors.white : _CommunityScreenState._primary, fontWeight: FontWeight.w900, fontSize: 11)))]])));
    }).toList()));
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
  Widget build(BuildContext context) => posts.isEmpty ? const _EmptyState(icon: Icons.article_outlined, title: 'Chưa có bài viết', message: 'Bài đã duyệt từ server sẽ hiển thị tại đây.') : Column(children: posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, onTap: () => onOpen(post)))).toList());
}

class _ModerationPane extends StatelessWidget {
  final _RoleTier tier;
  final List<PostDto> posts;
  final Future<void> Function(PostDto post) onApprove;
  final Future<void> Function(PostDto post) onReject;
  const _ModerationPane({super.key, required this.tier, required this.posts, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    final info = tier.info;
    if (posts.isEmpty) return _EmptyState(icon: info.icon, title: tier == _RoleTier.moderator ? 'Không có bài cần duyệt' : 'Khu quản trị đang sạch', message: 'Bài member gửi sẽ xuất hiện ở đây để ${tier == _RoleTier.moderator ? 'kiểm duyệt' : 'quản trị viên xử lý'}.');
    return Column(children: [
      Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: info.color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(16), border: Border.all(color: info.color.withValues(alpha: 0.16))), child: Row(children: [Icon(info.icon, color: info.color), const SizedBox(width: 8), Expanded(child: Text('${posts.length} bài đang chờ ${tier == _RoleTier.moderator ? 'kiểm duyệt' : 'quản trị'}', style: TextStyle(color: info.color, fontWeight: FontWeight.w900)))])),
      ...posts.map((post) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _PostCard(post: post, showActions: true, onApprove: () => onApprove(post), onReject: () => onReject(post)))),
    ]);
  }
}

class _EventsPane extends StatelessWidget {
  final List<EventDto> events;
  final bool canConfirm;
  final Future<void> Function(EventDto event) onRegister;
  final Future<void> Function(EventDto event) onConfirm;
  const _EventsPane({super.key, required this.events, required this.canConfirm, required this.onRegister, required this.onConfirm});
  @override
  Widget build(BuildContext context) => events.isEmpty ? const _EmptyState(icon: Icons.event_busy_rounded, title: 'Chưa có sự kiện', message: 'Sự kiện từ server sẽ hiển thị tại đây.') : Column(children: events.map((event) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _EventCard(event: event, canConfirm: canConfirm, onRegister: () => onRegister(event), onConfirm: () => onConfirm(event)))).toList());
}

class _OverviewPane extends StatelessWidget {
  final CommunityDto community;
  final int posts;
  final int events;
  final int pending;
  const _OverviewPane({super.key, required this.community, required this.posts, required this.events, required this.pending});
  @override
  Widget build(BuildContext context) {
    final info = _roleTier(community).info;
    return Column(children: [
      Row(children: [Expanded(child: _StatCard(icon: Icons.article_outlined, label: 'Bài viết', value: '$posts')), const SizedBox(width: 10), Expanded(child: _StatCard(icon: Icons.event_outlined, label: 'Sự kiện', value: '$events'))]),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: _StatCard(icon: Icons.person_outline, label: 'Thành viên', value: '${community.memberCount}')), const SizedBox(width: 10), Expanded(child: _StatCard(icon: Icons.fact_check_outlined, label: 'Chờ duyệt', value: '$pending'))]),
      const SizedBox(height: 12),
      Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Thông tin hội nhóm', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)), const SizedBox(height: 8), Text(community.description ?? 'Chưa có mô tả.', style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600)), const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.numbers_rounded, label: 'ID: ${community.id}'), _MetricPill(icon: Icons.category_rounded, label: community.category ?? 'Khác'), _MetricPill(icon: info.icon, label: info.title)])])),
    ]);
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatCard({required this.icon, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: _CommunityScreenState._primary), const SizedBox(height: 8), Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), Text(label, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w700, fontSize: 12))]));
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
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18), child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [_TypeBadge(type: post.type), if (post.status == 'PENDING') _MiniBadge(label: 'Chờ duyệt', color: const Color(0xFFEF6C00)), ...post.tags.take(3).map((tag) => _TagBadge(tag: tag))]),
      const SizedBox(height: 8),
      Text(post.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 5),
      Text(post.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
      const SizedBox(height: 10),
      Row(children: [const Icon(Icons.person_rounded, size: 15, color: _CommunityScreenState._muted), const SizedBox(width: 4), Expanded(child: Text(post.authorName, style: const TextStyle(fontSize: 12, color: _CommunityScreenState._muted, fontWeight: FontWeight.w800)))]),
      if (showActions) ...[const SizedBox(height: 12), Row(children: [Expanded(child: OutlinedButton.icon(onPressed: onReject, icon: const Icon(Icons.close_rounded), label: const Text('Từ chối'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: onApprove, icon: const Icon(Icons.check_rounded), label: const Text('Duyệt')))])],
    ])));
  }
}

class _EventCard extends StatelessWidget {
  final EventDto event;
  final bool canConfirm;
  final VoidCallback onRegister;
  final VoidCallback onConfirm;
  const _EventCard({required this.event, required this.canConfirm, required this.onRegister, required this.onConfirm});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: event.attended ? const Color(0xFFEAF7EF) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.event_available_rounded, color: _CommunityScreenState._primary), const SizedBox(width: 8), Expanded(child: Text(event.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), _MiniBadge(label: '+${event.rewardPoints} điểm', color: const Color(0xFF1F8A5B))]),
        const SizedBox(height: 8),
        Text(event.description ?? 'Không có mô tả.', style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.schedule_rounded, label: event.startTime), if (event.location != null) _MetricPill(icon: Icons.place_rounded, label: event.location!), if (event.maxParticipants != null) _MetricPill(icon: Icons.group_rounded, label: 'Tối đa ${event.maxParticipants}')]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: FilledButton.icon(onPressed: event.registered ? null : onRegister, icon: Icon(event.attended ? Icons.verified_rounded : event.registered ? Icons.how_to_reg_rounded : Icons.person_add_rounded), label: Text(event.attended ? 'Đã xác nhận' : event.registered ? 'Đã đăng ký' : 'Đăng ký'))), if (canConfirm) ...[const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: event.attended ? null : onConfirm, icon: const Icon(Icons.fact_check_rounded), label: const Text('Xác nhận')))]]),
      ]));
}

class _TypeBadge extends StatelessWidget {
  final String type;
  const _TypeBadge({required this.type});
  @override
  Widget build(BuildContext context) => _MiniBadge(label: _typeLabel(type), color: _CommunityScreenState._primary);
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
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _CommunityScreenState._border)), child: Column(children: [Icon(icon, size: 38, color: _CommunityScreenState._primary), const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _CommunityScreenState._muted, fontWeight: FontWeight.w600))]));
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetricPill({required this.icon, required this.label});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(999), border: Border.all(color: _CommunityScreenState._border)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: _CommunityScreenState._primary), const SizedBox(width: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]));
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _MiniBadge({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)), child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11)));
}
