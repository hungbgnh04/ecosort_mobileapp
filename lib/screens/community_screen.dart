import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/points_service.dart';
import '../services/user_profile_service.dart';
import 'login_screen.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const _joinedGroupsKey = 'community_joined_groups_v2';
  static const _postsKey = 'community_posts_v2';
  static const _hiddenSeedPostsKey = 'community_hidden_seed_posts_v2';
  static const _registeredEventsKey = 'community_registered_events_v2';
  static const _attendedEventsKey = 'community_attended_events_v2';
  static const _commentsPrefix = 'community_comments_v2_';

  final List<_CommunityGroup> _groups = const [
    _CommunityGroup(
      id: 'eco_crew',
      name: 'ECOMeSort Green Crew',
      organization: 'ECOMeSort Club',
      description: 'Nhóm do đại diện tổ chức quản lý: thông báo, duyệt bài và tổ chức hoạt động xanh.',
      category: 'Môi trường',
      members: 86,
      icon: Icons.verified_rounded,
      color: Color(0xFF2D1676),
      isManagedByMe: true,
    ),
    _CommunityGroup(
      id: 'school_green',
      name: 'Trường học xanh',
      organization: 'CLB học sinh xanh',
      description: 'Cộng đồng phân loại rác, thu pin và tổ chức hoạt động tại trường.',
      category: 'Học tập',
      members: 128,
      icon: Icons.school_rounded,
      color: Color(0xFF1976D2),
    ),
    _CommunityGroup(
      id: 'neighborhood_clean',
      name: 'Khu phố sạch',
      organization: 'Tổ dân phố xanh',
      description: 'Kết nối cư dân cùng theo dõi lịch thu gom và chiến dịch dọn rác.',
      category: 'Cộng đồng',
      members: 96,
      icon: Icons.location_city_rounded,
      color: Color(0xFF1F8A5B),
    ),
  ];

  Set<String> _joinedGroupIds = {};
  Set<String> _hiddenSeedPostIds = {};
  Set<String> _registeredEventIds = {};
  Set<String> _attendedEventIds = {};
  List<_CommunityPost> _userPosts = const [];
  String _selectedGroupId = 'eco_crew';
  String _displayName = 'Bạn';
  int _points = 0;
  int _streak = 0;
  bool _loading = true;
  bool _isLoggedIn = false;

  _CommunityGroup get _selectedGroup => _groups.firstWhere((g) => g.id == _selectedGroupId);

  List<_CommunityPost> get _posts {
    final all = [..._seedPosts, ..._userPosts];
    return all.where((p) => !_hiddenSeedPostIds.contains(p.id)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  List<_CommunityEvent> get _events => const [
        _CommunityEvent(
          id: 'event_clean_park',
          groupId: 'eco_crew',
          title: 'Dọn rác công viên cuối tuần',
          description: 'Tập trung phân loại nhựa, giấy và rác nguy hại sau buổi dọn vệ sinh.',
          location: 'Công viên trung tâm',
          startsAtLabel: 'Chủ nhật, 08:00',
          maxParticipants: 30,
          rewardPoints: 10,
        ),
        _CommunityEvent(
          id: 'event_battery_box',
          groupId: 'eco_crew',
          title: 'Đặt hộp thu pin tại lớp học',
          description: 'Cần thành viên hỗ trợ chuẩn bị hộp thu pin và poster hướng dẫn.',
          location: 'Sảnh tầng 1',
          startsAtLabel: 'Thứ ba, 15:30',
          maxParticipants: 12,
          rewardPoints: 8,
        ),
        _CommunityEvent(
          id: 'event_school_recycle',
          groupId: 'school_green',
          title: 'Ngày hội đổi rác lấy cây',
          description: 'Mang chai nhựa sạch, giấy carton hoặc pin cũ đến điểm thu gom.',
          location: 'Sân trường',
          startsAtLabel: 'Thứ bảy, 07:30',
          maxParticipants: 60,
          rewardPoints: 12,
        ),
        _CommunityEvent(
          id: 'event_hood_clean',
          groupId: 'neighborhood_clean',
          title: 'Tổng vệ sinh khu phố',
          description: 'Chia nhóm dọn rác, ghi nhận điểm nóng và nhắc lịch thu gom.',
          location: 'Nhà văn hóa khu phố',
          startsAtLabel: 'Chủ nhật, 16:00',
          maxParticipants: 40,
          rewardPoints: 10,
        ),
      ];

  List<_CommunityPost> get _seedPosts {
    final now = DateTime.now();
    return [
      _CommunityPost(
        id: 'seed_admin_announcement',
        groupId: 'eco_crew',
        author: 'ECOMeSort Club',
        type: _PostType.announcement,
        title: 'Lịch hoạt động xanh tuần này',
        content: 'Nhóm sẽ có 2 hoạt động: dọn rác công viên và đặt hộp thu pin. Thành viên đăng ký ở tab Sự kiện.',
        status: _PostStatus.approved,
        commentCount: 3,
        createdAt: now.subtract(const Duration(hours: 4)),
        isSeed: true,
      ),
      _CommunityPost(
        id: 'seed_member_pending',
        groupId: 'eco_crew',
        author: 'Minh Anh',
        type: _PostType.share,
        title: 'Đề xuất thêm điểm thu gom pin ở thư viện',
        content: 'Mình thấy thư viện có nhiều bạn dùng pin tiểu. Nhóm có thể đặt thêm hộp thu pin ở đây không?',
        status: _PostStatus.pending,
        commentCount: 0,
        createdAt: now.subtract(const Duration(hours: 1)),
        isSeed: true,
      ),
      _CommunityPost(
        id: 'seed_question_school',
        groupId: 'school_green',
        author: 'CLB học sinh xanh',
        type: _PostType.question,
        title: 'Chai nhựa còn nước có được bỏ vào thùng tái chế không?',
        content: 'Nên đổ hết nước, làm sạch tương đối rồi mới bỏ vào thùng tái chế để tránh bẩn các vật liệu khác.',
        status: _PostStatus.approved,
        commentCount: 5,
        createdAt: now.subtract(const Duration(days: 1)),
        isSeed: true,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final profile = await UserProfileService.instance.getProfile();
    final loggedIn = profile.isGoogleLinked;
    final storedJoined = prefs.getStringList(_joinedGroupsKey);
    final storedPosts = prefs.getString(_postsKey);
    final points = loggedIn ? await PointsService.instance.getTotal() : 0;
    final streak = loggedIn ? await PointsService.instance.getStreak() : 0;

    final parsedPosts = <_CommunityPost>[];
    if (loggedIn && storedPosts != null && storedPosts.isNotEmpty) {
      try {
        final raw = jsonDecode(storedPosts);
        if (raw is List) {
          parsedPosts.addAll(
            raw.whereType<Map>().map((m) => _CommunityPost.fromJson(m.map((k, v) => MapEntry(k.toString(), v)))),
          );
        }
      } catch (_) {
        // Keep the screen usable if old local data is malformed.
      }
    }

    if (!mounted) return;
    setState(() {
      _isLoggedIn = loggedIn;
      _displayName = profile.displayName;
      _joinedGroupIds = loggedIn ? {...?storedJoined, 'eco_crew'} : <String>{};
      _hiddenSeedPostIds = loggedIn ? {...?prefs.getStringList(_hiddenSeedPostsKey)} : <String>{};
      _registeredEventIds = loggedIn ? {...?prefs.getStringList(_registeredEventsKey)} : <String>{};
      _attendedEventIds = loggedIn ? {...?prefs.getStringList(_attendedEventsKey)} : <String>{};
      _userPosts = parsedPosts;
      _points = points;
      _streak = streak;
      if (loggedIn && !_joinedGroupIds.contains(_selectedGroupId)) {
        _selectedGroupId = 'eco_crew';
      }
      _loading = false;
    });
  }

  Future<bool> _requireLogin([String action = 'sử dụng chức năng hội nhóm']) async {
    if (_isLoggedIn) return true;
    if (!mounted) return false;
    final goLogin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cần đăng nhập'),
        content: Text('Bạn cần đăng nhập Google để $action. Điều này giúp xác định thành viên, kiểm duyệt bài viết và ghi nhận điểm đóng góp.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Để sau')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Đăng nhập')),
        ],
      ),
    );
    if (goLogin == true && mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
    return false;
  }

  Future<void> _savePosts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_postsKey, jsonEncode(_userPosts.map((p) => p.toJson()).toList()));
  }

  Future<void> _saveHiddenSeedPosts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_hiddenSeedPostsKey, _hiddenSeedPostIds.toList());
  }

  Future<void> _joinGroup(String groupId) async {
    if (!await _requireLogin('tham gia hội nhóm')) return;
    final prefs = await SharedPreferences.getInstance();
    final next = {..._joinedGroupIds, groupId};
    await prefs.setStringList(_joinedGroupsKey, next.toList());
    if (!mounted) return;
    setState(() {
      _joinedGroupIds = next;
      _selectedGroupId = groupId;
    });
    final group = _groups.firstWhere((g) => g.id == groupId);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã tham gia ${group.name}')));
  }

  Future<void> _leaveGroup(String groupId) async {
    if (!await _requireLogin('rời hội nhóm')) return;
    if (_groups.firstWhere((g) => g.id == groupId).isManagedByMe) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bạn là đại diện tổ chức nên không thể rời nhóm này.')));
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final next = {..._joinedGroupIds}..remove(groupId);
    await prefs.setStringList(_joinedGroupsKey, next.toList());
    if (!mounted) return;
    setState(() {
      _joinedGroupIds = next;
      _selectedGroupId = 'eco_crew';
    });
  }

  Future<void> _submitPost({required bool asAdmin}) async {
    if (!await _requireLogin(asAdmin ? 'đăng bài trong hội nhóm' : 'gửi bài chờ duyệt')) return;
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    var selectedType = asAdmin ? _PostType.announcement : _PostType.share;

    final created = await showModalBottomSheet<_CommunityPost>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(asAdmin ? 'Đăng bài với tư cách quản trị viên' : 'Gửi bài chờ duyệt', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<_PostType>(
                    value: selectedType,
                    decoration: const InputDecoration(labelText: 'Loại bài viết', border: OutlineInputBorder()),
                    items: _PostType.values.map((t) => DropdownMenuItem(value: t, child: Text(t.label))).toList(),
                    onChanged: (value) => setSheetState(() => selectedType = value ?? selectedType),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Tiêu đề', border: OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: contentCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Nội dung', border: OutlineInputBorder())),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: Icon(asAdmin ? Icons.campaign_rounded : Icons.send_rounded),
                      label: Text(asAdmin ? 'Đăng ngay' : 'Gửi duyệt'),
                      onPressed: () {
                        final title = titleCtrl.text.trim();
                        final content = contentCtrl.text.trim();
                        if (title.isEmpty || content.isEmpty) return;
                        Navigator.pop(
                          ctx,
                          _CommunityPost(
                            id: 'post_${DateTime.now().millisecondsSinceEpoch}',
                            groupId: _selectedGroupId,
                            author: asAdmin ? _selectedGroup.organization : _displayName,
                            type: selectedType,
                            title: title,
                            content: content,
                            status: asAdmin ? _PostStatus.approved : _PostStatus.pending,
                            commentCount: 0,
                            createdAt: DateTime.now(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    contentCtrl.dispose();

    if (created == null) return;
    setState(() => _userPosts = [created, ..._userPosts]);
    await _savePosts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(asAdmin ? 'Bài viết đã được đăng.' : 'Bài viết đã gửi vào hàng chờ duyệt.')),
    );
  }

  Future<void> _approvePost(_CommunityPost post) async {
    if (!await _requireLogin('duyệt bài viết')) return;
    if (post.isSeed) {
      _hiddenSeedPostIds = {..._hiddenSeedPostIds, post.id};
      _userPosts = [post.copyWith(id: 'approved_${DateTime.now().millisecondsSinceEpoch}', status: _PostStatus.approved, isSeed: false), ..._userPosts];
      await _saveHiddenSeedPosts();
    } else {
      _userPosts = _userPosts.map((p) => p.id == post.id ? p.copyWith(status: _PostStatus.approved) : p).toList();
    }
    await _savePosts();
    await PointsService.instance.addExternalReward(id: 'community_post_approved:${post.id}', title: 'Bài viết được duyệt: ${post.title}', points: 5);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã duyệt bài và cộng 5 điểm đóng góp.')));
  }

  Future<void> _rejectPost(_CommunityPost post) async {
    if (!await _requireLogin('từ chối bài viết')) return;
    if (post.isSeed) {
      _hiddenSeedPostIds = {..._hiddenSeedPostIds, post.id};
      await _saveHiddenSeedPosts();
    } else {
      _userPosts = _userPosts.map((p) => p.id == post.id ? p.copyWith(status: _PostStatus.rejected) : p).toList();
      await _savePosts();
    }
    await _load();
  }

  Future<void> _registerEvent(_CommunityEvent event) async {
    if (!await _requireLogin('đăng ký sự kiện')) return;
    final prefs = await SharedPreferences.getInstance();
    final next = {..._registeredEventIds, event.id};
    await prefs.setStringList(_registeredEventsKey, next.toList());
    if (!mounted) return;
    setState(() => _registeredEventIds = next);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã đăng ký: ${event.title}')));
  }

  Future<void> _confirmAttendance(_CommunityEvent event) async {
    if (!await _requireLogin('xác nhận tham gia sự kiện')) return;
    if (!_registeredEventIds.contains(event.id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thành viên cần đăng ký trước khi xác nhận tham gia.')));
      return;
    }
    if (_attendedEventIds.contains(event.id)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sự kiện này đã được xác nhận trước đó.')));
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final next = {..._attendedEventIds, event.id};
    await prefs.setStringList(_attendedEventsKey, next.toList());
    await PointsService.instance.addExternalReward(id: 'community_event_attended:${event.id}', title: 'Tham gia sự kiện: ${event.title}', points: event.rewardPoints);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã xác nhận tham gia và cộng ${event.rewardPoints} điểm.')));
  }

  Future<void> _openPostDetail(_CommunityPost post) async {
    final prefs = await SharedPreferences.getInstance();
    final ctrl = TextEditingController();
    final key = '$_commentsPrefix${post.id}';
    final comments = prefs.getStringList(key) ?? _defaultComments(post);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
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
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: comments.length,
                      separatorBuilder: (_, __) => const Divider(height: 16),
                      itemBuilder: (_, i) => Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(radius: 14, child: Icon(Icons.person_rounded, size: 16)),
                          const SizedBox(width: 8),
                          Expanded(child: Text(comments[i], style: const TextStyle(fontWeight: FontWeight.w600))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: ctrl, enabled: _isLoggedIn, decoration: InputDecoration(hintText: _isLoggedIn ? 'Viết bình luận...' : 'Đăng nhập để bình luận', border: const OutlineInputBorder()))),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: !_isLoggedIn
                            ? () => _requireLogin('bình luận trong hội nhóm')
                            : () async {
                                final text = ctrl.text.trim();
                                if (text.isEmpty) return;
                                comments.insert(0, '$_displayName: $text');
                                ctrl.clear();
                                await prefs.setStringList(key, comments);
                                setSheetState(() {});
                              },
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    ctrl.dispose();
  }

  List<String> _defaultComments(_CommunityPost post) {
    if (post.status != _PostStatus.approved) return const [];
    return ['Quản trị viên: Cảm ơn bạn đã chia sẻ, nhóm sẽ ghi nhận.', 'Thành viên: Mình muốn tham gia hoạt động này.'];
  }

  @override
  Widget build(BuildContext context) {
    final group = _selectedGroup;
    final isJoined = _isLoggedIn && _joinedGroupIds.contains(group.id);
    final canModerate = _isLoggedIn && group.isManagedByMe;
    final groupPosts = _posts.where((p) => p.groupId == group.id && p.status == _PostStatus.approved).toList();
    final pendingPosts = _posts.where((p) => p.groupId == group.id && p.status == _PostStatus.pending).toList();
    final groupEvents = _events.where((e) => e.groupId == group.id).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Hội nhóm xanh', style: TextStyle(fontWeight: FontWeight.w900))),
      floatingActionButton: isJoined
          ? FloatingActionButton.extended(
              onPressed: () => _submitPost(asAdmin: canModerate),
              icon: Icon(canModerate ? Icons.campaign_rounded : Icons.edit_rounded),
              label: Text(canModerate ? 'Đăng bài' : 'Gửi bài'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 88),
          children: [
            _HeroCard(points: _points, streak: _streak, loading: _loading, loggedIn: _isLoggedIn),
            if (!_isLoggedIn) ...[
              const SizedBox(height: 12),
              _LoginRequiredCard(onLogin: () => _requireLogin('tham gia và tương tác trong hội nhóm')),
            ],
            const SizedBox(height: 14),
            const Text('Khám phá hội nhóm', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            SizedBox(
              height: 158,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _groups.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final g = _groups[index];
                  return _GroupChoiceCard(
                    group: g,
                    selected: g.id == _selectedGroupId,
                    joined: _isLoggedIn && _joinedGroupIds.contains(g.id),
                    onTap: () => setState(() => _selectedGroupId = g.id),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            _GroupHeaderCard(
              group: group,
              joined: isJoined,
              postCount: groupPosts.length,
              eventCount: groupEvents.length,
              pendingCount: canModerate ? pendingPosts.length : 0,
              loginRequired: !_isLoggedIn,
              onJoin: () => _joinGroup(group.id),
              onLeave: () => _leaveGroup(group.id),
            ),
            const SizedBox(height: 14),
            if (!isJoined)
              _EmptyState(
                icon: _isLoggedIn ? Icons.lock_open_rounded : Icons.login_rounded,
                title: _isLoggedIn ? 'Tham gia để tương tác' : 'Bạn chưa đăng nhập',
                message: _isLoggedIn ? 'Sau khi tham gia, bạn có thể bình luận, gửi bài chờ duyệt và đăng ký sự kiện.' : 'Bạn chỉ có thể xem giới thiệu hội nhóm. Hãy đăng nhập để tham gia, đăng bài, bình luận và đăng ký sự kiện.',
              )
            else
              DefaultTabController(
                length: canModerate ? 4 : 3,
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE7E1F4))),
                      child: TabBar(
                        labelColor: group.color,
                        unselectedLabelColor: const Color(0xFF6B7280),
                        indicatorColor: group.color,
                        tabs: [
                          const Tab(text: 'Bài viết'),
                          const Tab(text: 'Sự kiện'),
                          const Tab(text: 'Xếp hạng'),
                          if (canModerate) Tab(text: 'Duyệt (${pendingPosts.length})'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: canModerate ? 560 : 510,
                      child: TabBarView(
                        children: [
                          _PostsTab(posts: groupPosts, onOpen: _openPostDetail),
                          _EventsTab(events: groupEvents, registeredIds: _registeredEventIds, attendedIds: _attendedEventIds, canConfirm: canModerate, onRegister: _registerEvent, onConfirm: _confirmAttendance),
                          _LeaderboardTab(group: group, points: _points, attendedCount: _attendedEventIds.where((id) => groupEvents.any((e) => e.id == id)).length),
                          if (canModerate) _ModerationTab(pendingPosts: pendingPosts, onApprove: _approvePost, onReject: _rejectPost),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final int points;
  final int streak;
  final bool loading;
  final bool loggedIn;

  const _HeroCard({required this.points, required this.streak, required this.loading, required this.loggedIn});

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF2D1676);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF2D1676), Color(0xFF6D4ACF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: primary.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Cộng đồng tạo tác động thật', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(
            loggedIn ? 'Tham gia hội nhóm, gửi bài chờ duyệt, đăng ký sự kiện và nhận điểm đóng góp khi được xác nhận.' : 'Đăng nhập để tham gia hội nhóm, kiểm duyệt nội dung và ghi nhận đóng góp.',
            style: const TextStyle(color: Color(0xFFEDE9FE), fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _WhitePill(icon: Icons.eco_rounded, label: loading ? 'Đang tải' : loggedIn ? '$points điểm' : 'Chưa đăng nhập'),
              _WhitePill(icon: Icons.local_fire_department_rounded, label: loading ? 'Đang tải' : loggedIn ? '$streak ngày liên tục' : 'Cần tài khoản'),
              const _WhitePill(icon: Icons.admin_panel_settings_rounded, label: 'Có kiểm duyệt'),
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFFF8E8), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFFFE7B3))),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, color: Color(0xFFEF6C00)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Bạn cần đăng nhập trước khi tham gia hội nhóm hoặc tương tác.', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF6B4E16)))),
          FilledButton(onPressed: onLogin, child: const Text('Đăng nhập')),
        ],
      ),
    );
  }
}

class _GroupChoiceCard extends StatelessWidget {
  final _CommunityGroup group;
  final bool selected;
  final bool joined;
  final VoidCallback onTap;

  const _GroupChoiceCard({required this.group, required this.selected, required this.joined, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: selected ? group.color.withValues(alpha: 0.10) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: selected ? group.color : const Color(0xFFE7E1F4), width: selected ? 1.4 : 1)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: group.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)), child: Icon(group.icon, color: group.color)),
              const Spacer(),
              if (group.isManagedByMe) _MiniBadge(label: 'Tổ chức', color: group.color) else if (joined) _MiniBadge(label: 'Đã tham gia', color: group.color),
            ]),
            const SizedBox(height: 10),
            Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(group.organization, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700, fontSize: 12)),
            const Spacer(),
            Row(children: [
              Icon(Icons.person_rounded, size: 15, color: group.color),
              const SizedBox(width: 4),
              Text('${group.members}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const SizedBox(width: 10),
              Icon(Icons.category_rounded, size: 15, color: group.color),
              const SizedBox(width: 4),
              Expanded(child: Text(group.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
            ]),
          ],
        ),
      ),
    );
  }
}

class _GroupHeaderCard extends StatelessWidget {
  final _CommunityGroup group;
  final bool joined;
  final int postCount;
  final int eventCount;
  final int pendingCount;
  final bool loginRequired;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  const _GroupHeaderCard({required this.group, required this.joined, required this.postCount, required this.eventCount, required this.pendingCount, required this.loginRequired, required this.onJoin, required this.onLeave});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: group.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)), child: Icon(group.icon, color: group.color)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(group.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)), Text(group.organization, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700))])),
          joined ? OutlinedButton(onPressed: onLeave, child: const Text('Rời')) : FilledButton(onPressed: onJoin, child: Text(loginRequired ? 'Đăng nhập' : 'Tham gia')),
        ]),
        const SizedBox(height: 10),
        Text(group.description, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _MetricPill(icon: Icons.article_rounded, label: '$postCount bài'),
          _MetricPill(icon: Icons.event_available_rounded, label: '$eventCount sự kiện'),
          _MetricPill(icon: Icons.pending_actions_rounded, label: '$pendingCount chờ duyệt'),
          if (group.isManagedByMe) const _MetricPill(icon: Icons.verified_user_rounded, label: 'Tổ chức quản lý'),
        ]),
      ]),
    );
  }
}

class _PostsTab extends StatelessWidget {
  final List<_CommunityPost> posts;
  final Future<void> Function(_CommunityPost post) onOpen;

  const _PostsTab({required this.posts, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    if (posts.isEmpty) return const _EmptyState(icon: Icons.article_outlined, title: 'Chưa có bài viết', message: 'Quản trị viên hoặc thành viên sau khi được duyệt sẽ xuất hiện tại đây.');
    return ListView.separated(padding: EdgeInsets.zero, itemCount: posts.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (context, index) => _PostCard(post: posts[index], onTap: () => onOpen(posts[index])));
  }
}

class _EventsTab extends StatelessWidget {
  final List<_CommunityEvent> events;
  final Set<String> registeredIds;
  final Set<String> attendedIds;
  final bool canConfirm;
  final Future<void> Function(_CommunityEvent event) onRegister;
  final Future<void> Function(_CommunityEvent event) onConfirm;

  const _EventsTab({required this.events, required this.registeredIds, required this.attendedIds, required this.canConfirm, required this.onRegister, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const _EmptyState(icon: Icons.event_busy_rounded, title: 'Chưa có sự kiện', message: 'Quản trị viên có thể tạo sự kiện ở bản nâng cấp tiếp theo.');
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: events.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final e = events[index];
        return _EventCard(event: e, registered: registeredIds.contains(e.id), attended: attendedIds.contains(e.id), canConfirm: canConfirm, onRegister: () => onRegister(e), onConfirm: () => onConfirm(e));
      },
    );
  }
}

class _ModerationTab extends StatelessWidget {
  final List<_CommunityPost> pendingPosts;
  final Future<void> Function(_CommunityPost post) onApprove;
  final Future<void> Function(_CommunityPost post) onReject;

  const _ModerationTab({required this.pendingPosts, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    if (pendingPosts.isEmpty) return const _EmptyState(icon: Icons.verified_rounded, title: 'Không có bài chờ duyệt', message: 'Bài thành viên gửi sẽ xuất hiện ở đây để quản trị viên xử lý.');
    return ListView.separated(padding: EdgeInsets.zero, itemCount: pendingPosts.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (context, index) => _PostCard(post: pendingPosts[index], showModerationActions: true, onApprove: () => onApprove(pendingPosts[index]), onReject: () => onReject(pendingPosts[index])));
  }
}

class _LeaderboardTab extends StatelessWidget {
  final _CommunityGroup group;
  final int points;
  final int attendedCount;

  const _LeaderboardTab({required this.group, required this.points, required this.attendedCount});

  @override
  Widget build(BuildContext context) {
    final rows = [('Bạn', points, attendedCount, true), ('Minh Anh', 185, 3, false), ('Quang Huy', 142, 2, false), ('Lan Chi', 96, 1, false)]..sort((a, b) => b.$2.compareTo(a.$2));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Thành viên tích cực - ${group.name}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 6),
        const Text('Điểm được cộng khi bài được duyệt hoặc tham gia sự kiện được xác nhận.', style: TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        for (var i = 0; i < rows.length; i++) ...[
          _RankTile(rank: i + 1, name: rows[i].$1, points: rows[i].$2, attendedCount: rows[i].$3, highlight: rows[i].$4, color: group.color),
          if (i != rows.length - 1) const Divider(height: 16),
        ],
      ]),
    );
  }
}

class _PostCard extends StatelessWidget {
  final _CommunityPost post;
  final VoidCallback? onTap;
  final bool showModerationActions;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _PostCard({this.onTap, required this.post, this.showModerationActions = false, this.onApprove, this.onReject});

  @override
  Widget build(BuildContext context) {
    final statusColor = post.status == _PostStatus.pending ? const Color(0xFFEF6C00) : const Color(0xFF1F8A5B);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [_MiniBadge(label: post.type.label, color: const Color(0xFF2D1676)), const SizedBox(width: 8), if (post.status != _PostStatus.approved) _MiniBadge(label: post.status.label, color: statusColor), const Spacer(), Text(_relativeTime(post.createdAt), style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w700))]),
          const SizedBox(height: 8),
          Text(post.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          Text(post.content, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [const Icon(Icons.person_rounded, size: 15, color: Color(0xFF6B7280)), const SizedBox(width: 4), Expanded(child: Text(post.author, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w800))), const Icon(Icons.mode_comment_rounded, size: 15, color: Color(0xFF6B7280)), const SizedBox(width: 4), Text('${post.commentCount}', style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w800))]),
          if (showModerationActions) ...[
            const SizedBox(height: 12),
            Row(children: [Expanded(child: OutlinedButton.icon(onPressed: onReject, icon: const Icon(Icons.close_rounded), label: const Text('Từ chối'))), const SizedBox(width: 10), Expanded(child: FilledButton.icon(onPressed: onApprove, icon: const Icon(Icons.check_rounded), label: const Text('Duyệt')))]),
          ],
        ]),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final _CommunityEvent event;
  final bool registered;
  final bool attended;
  final bool canConfirm;
  final VoidCallback onRegister;
  final VoidCallback onConfirm;

  const _EventCard({required this.event, required this.registered, required this.attended, required this.canConfirm, required this.onRegister, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: attended ? const Color(0xFFEAF7EF) : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: attended ? const Color(0xFFCBE8D6) : const Color(0xFFE7E1F4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.event_available_rounded, color: Color(0xFF2D1676)), const SizedBox(width: 8), Expanded(child: Text(event.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))), _MiniBadge(label: '+${event.rewardPoints} điểm', color: const Color(0xFF1F8A5B))]),
        const SizedBox(height: 8),
        Text(event.description, style: const TextStyle(color: Color(0xFF4B5563), fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [_MetricPill(icon: Icons.schedule_rounded, label: event.startsAtLabel), _MetricPill(icon: Icons.place_rounded, label: event.location), _MetricPill(icon: Icons.group_rounded, label: 'Tối đa ${event.maxParticipants}')]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: registered ? null : onRegister, icon: Icon(attended ? Icons.verified_rounded : registered ? Icons.how_to_reg_rounded : Icons.person_add_rounded), label: Text(attended ? 'Đã xác nhận' : registered ? 'Đã đăng ký' : 'Đăng ký'))),
          if (canConfirm) ...[const SizedBox(width: 10), Expanded(child: OutlinedButton.icon(onPressed: attended ? null : onConfirm, icon: const Icon(Icons.fact_check_rounded), label: const Text('Xác nhận')))],
        ]),
      ]),
    );
  }
}

class _RankTile extends StatelessWidget {
  final int rank;
  final String name;
  final int points;
  final int attendedCount;
  final bool highlight;
  final Color color;

  const _RankTile({required this.rank, required this.name, required this.points, required this.attendedCount, required this.highlight, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: highlight ? color.withValues(alpha: 0.10) : Colors.transparent, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [CircleAvatar(radius: 16, backgroundColor: color.withValues(alpha: 0.14), child: Text('$rank', style: TextStyle(color: color, fontWeight: FontWeight.w900))), const SizedBox(width: 10), Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w900))), Text('$attendedCount sự kiện', style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w700, fontSize: 12)), const SizedBox(width: 10), Text('$points điểm', style: TextStyle(color: color, fontWeight: FontWeight.w900))]),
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Column(children: [Icon(icon, size: 38, color: const Color(0xFF2D1676)), const SizedBox(height: 8), Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF6B7280), fontWeight: FontWeight.w600))]),
    );
  }
}

class _WhitePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _WhitePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white24)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: Colors.white, size: 15), const SizedBox(width: 6), Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))]),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetricPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(color: const Color(0xFFF8F6FD), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFFE7E1F4))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: const Color(0xFF2D1676)), const SizedBox(width: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 11)),
    );
  }
}

class _CommunityGroup {
  final String id;
  final String name;
  final String organization;
  final String description;
  final String category;
  final int members;
  final IconData icon;
  final Color color;
  final bool isManagedByMe;

  const _CommunityGroup({required this.id, required this.name, required this.organization, required this.description, required this.category, required this.members, required this.icon, required this.color, this.isManagedByMe = false});
}

class _CommunityEvent {
  final String id;
  final String groupId;
  final String title;
  final String description;
  final String location;
  final String startsAtLabel;
  final int maxParticipants;
  final int rewardPoints;

  const _CommunityEvent({required this.id, required this.groupId, required this.title, required this.description, required this.location, required this.startsAtLabel, required this.maxParticipants, required this.rewardPoints});
}

class _CommunityPost {
  final String id;
  final String groupId;
  final String author;
  final _PostType type;
  final String title;
  final String content;
  final _PostStatus status;
  final int commentCount;
  final DateTime createdAt;
  final bool isSeed;

  const _CommunityPost({required this.id, required this.groupId, required this.author, required this.type, required this.title, required this.content, required this.status, required this.commentCount, required this.createdAt, this.isSeed = false});

  _CommunityPost copyWith({String? id, _PostStatus? status, bool? isSeed}) {
    return _CommunityPost(id: id ?? this.id, groupId: groupId, author: author, type: type, title: title, content: content, status: status ?? this.status, commentCount: commentCount, createdAt: createdAt, isSeed: isSeed ?? this.isSeed);
  }

  Map<String, dynamic> toJson() => {'id': id, 'groupId': groupId, 'author': author, 'type': type.name, 'title': title, 'content': content, 'status': status.name, 'commentCount': commentCount, 'createdAt': createdAt.toIso8601String()};

  static _CommunityPost fromJson(Map<String, dynamic> json) {
    return _CommunityPost(
      id: (json['id'] ?? '').toString(),
      groupId: (json['groupId'] ?? '').toString(),
      author: (json['author'] ?? 'Bạn').toString(),
      type: _PostType.values.firstWhere((e) => e.name == json['type'], orElse: () => _PostType.share),
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      status: _PostStatus.values.firstWhere((e) => e.name == json['status'], orElse: () => _PostStatus.pending),
      commentCount: int.tryParse('${json['commentCount'] ?? 0}') ?? 0,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

enum _PostType { announcement, share, question }

extension _PostTypeX on _PostType {
  String get label => switch (this) {_PostType.announcement => 'Thông báo', _PostType.share => 'Chia sẻ', _PostType.question => 'Câu hỏi'};
}

enum _PostStatus { pending, approved, rejected }

extension _PostStatusX on _PostStatus {
  String get label => switch (this) {_PostStatus.pending => 'Chờ duyệt', _PostStatus.approved => 'Đã duyệt', _PostStatus.rejected => 'Từ chối'};
}

String _relativeTime(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'vừa xong';
  if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
  if (diff.inDays < 1) return '${diff.inHours} giờ trước';
  return '${diff.inDays} ngày trước';
}
