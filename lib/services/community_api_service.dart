import 'dart:convert';

import 'package:http/http.dart' as http;

import 'user_profile_service.dart';

class CommunityApiService {
  CommunityApiService._();

  static final CommunityApiService instance = CommunityApiService._();

  /// Default targets the current development machine LAN IP for MuMu/bridged emulators.
  /// Override per environment with:
  /// --dart-define=ECOSORT_API_BASE_URL=http://HOST:8080/api
  static const String baseUrl = String.fromEnvironment(
    'ECOSORT_API_BASE_URL',
    defaultValue: 'http://10.16.190.58:8080/api',
  );
  static const String demoUserEmail = String.fromEnvironment(
    'ECOSORT_DEMO_USER_EMAIL',
  );
  static const Duration _requestTimeout = Duration(seconds: 12);

  Future<Map<String, String>> _headers() async {
    if (demoUserEmail.isNotEmpty) {
      return {
        'Content-Type': 'application/json; charset=utf-8',
        'X-Demo-User-Email': demoUserEmail,
      };
    }
    final profile = await UserProfileService.instance.getProfile();
    if (!profile.isGoogleLinked ||
        profile.email == null ||
        profile.email!.isEmpty) {
      throw CommunityApiException('Bạn cần đăng nhập trước khi dùng hội nhóm.');
    }
    return {
      'Content-Type': 'application/json; charset=utf-8',
      'X-Demo-User-Email': profile.email!,
    };
  }

  Future<UserDto> syncCurrentUser() async {
    final profile = await UserProfileService.instance.getProfile();
    if (demoUserEmail.isEmpty &&
        (!profile.isGoogleLinked ||
            profile.email == null ||
            profile.email!.isEmpty)) {
      throw CommunityApiException(
        'Bạn cần đăng nhập trước khi đồng bộ tài khoản.',
      );
    }
    final email = demoUserEmail.isNotEmpty ? demoUserEmail : profile.email!;
    final res = await http
        .post(
          Uri.parse('$baseUrl/auth/sync'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'displayName': demoUserEmail.isNotEmpty
                ? demoUserEmail
                : profile.displayName,
            'email': email,
            'firebaseUid': email,
            'photoUrl': profile.photoUrl,
          }),
        )
        .timeout(_requestTimeout);
    _handle(res);
    return UserDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<CommunityDto>> getCommunities() async {
    final res = await _get('/communities');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => CommunityDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommunityDto> createCommunity({
    required String name,
    String? description,
    String? category,
    String visibility = 'PUBLIC',
  }) async {
    final res = await _post(
      '/communities',
      body: {
        'name': name.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (category != null && category.trim().isNotEmpty)
          'category': category.trim(),
        'visibility': visibility,
      },
    );
    return CommunityDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<CommunityDto> updateCommunity({
    required int communityId,
    required String name,
    String? description,
    String? category,
    String visibility = 'PUBLIC',
  }) async {
    final res = await _put(
      '/communities/$communityId',
      body: {
        'name': name.trim(),
        'description': description?.trim(),
        'category': category?.trim(),
        'visibility': visibility,
      },
    );
    return CommunityDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deleteCommunity(int communityId) async {
    await _delete('/communities/$communityId');
  }

  Future<CommunityDto> joinCommunity(int communityId) async {
    final res = await _post('/communities/$communityId/join');
    return CommunityDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> leaveCommunity(int communityId) async {
    await _post('/communities/$communityId/leave');
  }

  Future<List<CommunityMemberDto>> getMembers(int communityId) async {
    final res = await _get('/communities/$communityId/members');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => CommunityMemberDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<CommunityMemberDto>> getAdmins(int communityId) async {
    final res = await _getPublic('/communities/$communityId/admins');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => CommunityMemberDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommunityMemberDto> updateMemberRole({
    required int communityId,
    required int memberId,
    required String role,
  }) async {
    final res = await _put(
      '/communities/$communityId/members/$memberId/role',
      body: {'role': role},
    );
    return CommunityMemberDto.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<void> removeMember({
    required int communityId,
    required int memberId,
  }) async {
    await _delete('/communities/$communityId/members/$memberId');
  }

  Future<List<JoinRequestDto>> getJoinRequests(int communityId) async {
    final res = await _get('/communities/$communityId/join-requests');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => JoinRequestDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approveJoinRequest({
    required int communityId,
    required int requestId,
  }) async {
    await _post('/communities/$communityId/join-requests/$requestId/approve');
  }

  Future<void> rejectJoinRequest({
    required int communityId,
    required int requestId,
    String? reason,
  }) async {
    await _post(
      '/communities/$communityId/join-requests/$requestId/reject',
      body: {'reason': reason},
    );
  }

  Future<List<PostDto>> getPosts(
    int communityId, {
    int? page,
    int? size,
  }) async {
    final query = _pageQuery(page: page, size: size);
    final res = await _get('/communities/$communityId/posts$query');
    final decoded = jsonDecode(res.body);
    final data = decoded is List
        ? decoded
        : (decoded['items'] ?? decoded['content'] ?? []) as List<dynamic>;
    return data
        .map((e) => PostDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PostDto>> getPendingPosts(int communityId) async {
    final res = await _get('/communities/$communityId/posts/pending');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => PostDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PostDto> createPost({
    required int communityId,
    String? type,
    String? title,
    required String content,
    List<String> tags = const [],
  }) async {
    final res = await _post(
      '/communities/$communityId/posts',
      body: {
        if (type != null && type.isNotEmpty) 'type': type,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        'content': content,
        'tags': tags,
      },
    );
    return PostDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<PostDto> updatePost({
    required int postId,
    String? type,
    String? title,
    required String content,
    List<String> tags = const [],
  }) async {
    final res = await _put(
      '/posts/$postId',
      body: {
        if (type != null && type.isNotEmpty) 'type': type,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        'content': content,
        'tags': tags,
      },
    );
    return PostDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deletePost(int postId) async {
    await _delete('/posts/$postId');
  }

  Future<PostDto> approvePost(int postId) async {
    final res = await _post('/posts/$postId/approve');
    return PostDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<PostDto> rejectPost(int postId, {String? reason}) async {
    final res = await _post('/posts/$postId/reject', body: {'reason': reason});
    return PostDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<PostReactionDto> reactPost({
    required int postId,
    required String reactionType,
  }) async {
    final res = await _post(
      '/posts/$postId/reactions',
      body: {'type': reactionType},
    );
    return PostReactionDto.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<void> removePostReaction(int postId) async {
    await _delete('/posts/$postId/reactions/me');
  }

  Future<ReportDto> reportPost({
    required int postId,
    required String reason,
    String? details,
  }) async {
    final res = await _post(
      '/posts/$postId/reports',
      body: {'reason': reason, 'details': details},
    );
    return ReportDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<CommentDto>> getComments(
    int postId, {
    int? page,
    int? size,
  }) async {
    final query = _pageQuery(page: page, size: size);
    final res = await _get('/posts/$postId/comments$query');
    final decoded = jsonDecode(res.body);
    final data = decoded is List
        ? decoded
        : (decoded['items'] ?? decoded['content'] ?? []) as List<dynamic>;
    return data
        .map((e) => CommentDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CommentDto> addComment({
    required int postId,
    required String content,
  }) async {
    final res = await _post(
      '/posts/$postId/comments',
      body: {'content': content},
    );
    return CommentDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deleteComment(int commentId) async {
    await _delete('/comments/$commentId');
  }

  Future<ReportDto> reportComment({
    required int commentId,
    required String reason,
    String? details,
  }) async {
    final res = await _post(
      '/comments/$commentId/reports',
      body: {'reason': reason, 'details': details},
    );
    return ReportDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<EventDto>> getEvents(
    int communityId, {
    int? page,
    int? size,
  }) async {
    final query = _pageQuery(page: page, size: size);
    final res = await _get('/communities/$communityId/events$query');
    final decoded = jsonDecode(res.body);
    final data = decoded is List
        ? decoded
        : (decoded['items'] ?? decoded['content'] ?? []) as List<dynamic>;
    return data
        .map((e) => EventDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<EventDto> createEvent({
    required int communityId,
    required String title,
    String? description,
    String? location,
    required String startTime,
    int? maxParticipants,
    int rewardPoints = 0,
  }) async {
    final res = await _post(
      '/communities/$communityId/events',
      body: {
        'title': title.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
        if (location != null && location.trim().isNotEmpty)
          'location': location.trim(),
        'startTime': startTime.trim(),
        if (maxParticipants != null && maxParticipants > 0)
          'maxParticipants': maxParticipants,
        'rewardPoints': rewardPoints,
      },
    );
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<EventDto> updateEvent({
    required int eventId,
    required String title,
    String? description,
    String? location,
    required String startTime,
    int? maxParticipants,
    int rewardPoints = 0,
    String? status,
  }) async {
    final res = await _put(
      '/events/$eventId',
      body: {
        'title': title.trim(),
        'description': description?.trim(),
        'location': location?.trim(),
        'startTime': startTime.trim(),
        'maxParticipants': maxParticipants,
        'rewardPoints': rewardPoints,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deleteEvent(int eventId) async {
    await _delete('/events/$eventId');
  }

  Future<EventDto> registerEvent(int eventId) async {
    final res = await _post('/events/$eventId/register');
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<EventDto> confirmAttendance({
    required int eventId,
    required int participantId,
  }) async {
    final res = await _post(
      '/events/$eventId/confirm-attendance',
      body: {'participantId': participantId},
    );
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<EventParticipantDto>> getEventParticipants(int eventId) async {
    final res = await _get('/events/$eventId/participants');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => EventParticipantDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<CommunityRankingDto>> getCommunityRanking(
    int communityId, {
    String range = 'all',
  }) async {
    final res = await _get('/communities/$communityId/ranking?range=$range');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => CommunityRankingDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ReportDto>> getReports(int communityId) async {
    final res = await _get('/communities/$communityId/reports');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => ReportDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> resolveReport({
    required int reportId,
    required String action,
    String? note,
  }) async {
    await _post(
      '/reports/$reportId/resolve',
      body: {'action': action, 'note': note},
    );
  }

  String _pageQuery({int? page, int? size}) {
    if (page == null && size == null) return '';
    final params = <String>[];
    if (page != null) params.add('page=$page');
    if (size != null) params.add('size=$size');
    return '?${params.join('&')}';
  }

  Future<http.Response> _get(String path) async {
    final res = await http
        .get(Uri.parse('$baseUrl$path'), headers: await _headers())
        .timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _getPublic(String path) async {
    final res = await http
        .get(Uri.parse('$baseUrl$path'))
        .timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _post(String path, {Map<String, dynamic>? body}) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl$path'),
          headers: await _headers(),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _put(String path, {Map<String, dynamic>? body}) async {
    final res = await http
        .put(
          Uri.parse('$baseUrl$path'),
          headers: await _headers(),
          body: body == null ? null : jsonEncode(body),
        )
        .timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _delete(String path) async {
    final res = await http
        .delete(Uri.parse('$baseUrl$path'), headers: await _headers())
        .timeout(_requestTimeout);
    return _handle(res);
  }

  http.Response _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return res;
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final message = (data['message'] ?? 'API error ${res.statusCode}')
          .toString();
      throw CommunityApiException(message);
    } on CommunityApiException {
      rethrow;
    } catch (_) {
      throw CommunityApiException('API error ${res.statusCode}: ${res.body}');
    }
  }
}

class CommunityApiException implements Exception {
  final String message;
  CommunityApiException(this.message);

  @override
  String toString() => message;
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

class UserDto {
  final int id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final int totalPoints;

  const UserDto({
    required this.id,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.totalPoints,
  });

  factory UserDto.fromJson(Map<String, dynamic> json) {
    return UserDto(
      id: _toInt(json['id']),
      displayName: (json['displayName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      photoUrl: json['photoUrl']?.toString(),
      totalPoints: _toInt(json['totalPoints']),
    );
  }
}

class CommunityDto {
  final int id;
  final String name;
  final String? description;
  final String? category;
  final String visibility;
  final bool joined;
  final String? role;
  final int memberCount;

  const CommunityDto({
    required this.id,
    required this.name,
    this.description,
    this.category,
    required this.visibility,
    required this.joined,
    this.role,
    required this.memberCount,
  });

  bool get canModerate =>
      role == 'OWNER' || role == 'ADMIN' || role == 'MODERATOR';
  bool get canManage => role == 'OWNER' || role == 'ADMIN';
  bool get isOwner => role == 'OWNER';

  factory CommunityDto.fromJson(Map<String, dynamic> json) {
    return CommunityDto(
      id: _toInt(json['id']),
      name: (json['name'] ?? '').toString(),
      description: json['description']?.toString(),
      category: json['category']?.toString(),
      visibility: (json['visibility'] ?? 'PUBLIC').toString(),
      joined: json['joined'] == true,
      role: json['role']?.toString(),
      memberCount: _toInt(json['memberCount']),
    );
  }
}

class CommunityMemberDto {
  final int id;
  final int userId;
  final String displayName;
  final String email;
  final String? photoUrl;
  final String role;
  final int contributionPoints;
  final String joinedAt;

  const CommunityMemberDto({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.role,
    required this.contributionPoints,
    required this.joinedAt,
  });

  factory CommunityMemberDto.fromJson(Map<String, dynamic> json) =>
      CommunityMemberDto(
        id: _toInt(json['id'] ?? json['memberId']),
        userId: _toInt(json['userId']),
        displayName: (json['displayName'] ?? json['userName'] ?? 'Người dùng')
            .toString(),
        email: (json['email'] ?? '').toString(),
        photoUrl: json['photoUrl']?.toString(),
        role: (json['role'] ?? 'MEMBER').toString(),
        contributionPoints: _toInt(
          json['contributionPoints'] ?? json['points'],
        ),
        joinedAt: (json['joinedAt'] ?? '').toString(),
      );
}

class JoinRequestDto {
  final int id;
  final int userId;
  final String displayName;
  final String email;
  final String? message;
  final String status;
  final String createdAt;

  const JoinRequestDto({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.email,
    this.message,
    required this.status,
    required this.createdAt,
  });

  factory JoinRequestDto.fromJson(Map<String, dynamic> json) => JoinRequestDto(
    id: _toInt(json['id']),
    userId: _toInt(json['userId']),
    displayName: (json['displayName'] ?? json['userName'] ?? 'Người dùng')
        .toString(),
    email: (json['email'] ?? '').toString(),
    message: json['message']?.toString(),
    status: (json['status'] ?? 'PENDING').toString(),
    createdAt: (json['createdAt'] ?? '').toString(),
  );
}

class PostDto {
  final int id;
  final int communityId;
  final int authorId;
  final String authorName;
  final String type;
  final String title;
  final String content;
  final String status;
  final String createdAt;
  final List<String> tags;
  final int reactionCount;
  final int commentCount;
  final String? myReaction;

  const PostDto({
    required this.id,
    required this.communityId,
    required this.authorId,
    required this.authorName,
    required this.type,
    required this.title,
    required this.content,
    required this.status,
    required this.createdAt,
    this.tags = const [],
    this.reactionCount = 0,
    this.commentCount = 0,
    this.myReaction,
  });

  factory PostDto.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return PostDto(
      id: _toInt(json['id']),
      communityId: _toInt(json['communityId']),
      authorId: _toInt(json['authorId']),
      authorName: (json['authorName'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [],
      reactionCount: _toInt(json['reactionCount']),
      commentCount: _toInt(json['commentCount']),
      myReaction: json['myReaction']?.toString(),
    );
  }
}

class PostReactionDto {
  final int postId;
  final String type;
  final int reactionCount;

  const PostReactionDto({
    required this.postId,
    required this.type,
    required this.reactionCount,
  });

  factory PostReactionDto.fromJson(Map<String, dynamic> json) =>
      PostReactionDto(
        postId: _toInt(json['postId']),
        type: (json['type'] ?? '').toString(),
        reactionCount: _toInt(json['reactionCount']),
      );
}

class CommentDto {
  final int id;
  final int postId;
  final int authorId;
  final String authorName;
  final String content;
  final String createdAt;

  const CommentDto({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    required this.content,
    required this.createdAt,
  });

  factory CommentDto.fromJson(Map<String, dynamic> json) {
    return CommentDto(
      id: _toInt(json['id']),
      postId: _toInt(json['postId']),
      authorId: _toInt(json['authorId']),
      authorName: (json['authorName'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class EventDto {
  final int id;
  final int communityId;
  final String title;
  final String? description;
  final String? location;
  final String startTime;
  final int? maxParticipants;
  final int rewardPoints;
  final String status;
  final String? participantStatus;
  final int? participantId;

  const EventDto({
    required this.id,
    required this.communityId,
    required this.title,
    this.description,
    this.location,
    required this.startTime,
    this.maxParticipants,
    required this.rewardPoints,
    required this.status,
    this.participantStatus,
    this.participantId,
  });

  bool get registered =>
      participantStatus == 'REGISTERED' || participantStatus == 'ATTENDED';
  bool get attended => participantStatus == 'ATTENDED';

  factory EventDto.fromJson(Map<String, dynamic> json) {
    return EventDto(
      id: _toInt(json['id']),
      communityId: _toInt(json['communityId']),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      location: json['location']?.toString(),
      startTime: (json['startTime'] ?? '').toString(),
      maxParticipants: json['maxParticipants'] == null
          ? null
          : _toInt(json['maxParticipants']),
      rewardPoints: _toInt(json['rewardPoints']),
      status: (json['status'] ?? '').toString(),
      participantStatus: json['participantStatus']?.toString(),
      participantId: json['participantId'] == null
          ? null
          : _toInt(json['participantId']),
    );
  }
}

class CommunityRankingDto {
  final int userId;
  final String displayName;
  final String? photoUrl;
  final int points;
  final int rank;

  const CommunityRankingDto({
    required this.userId,
    required this.displayName,
    this.photoUrl,
    required this.points,
    required this.rank,
  });

  factory CommunityRankingDto.fromJson(Map<String, dynamic> json) =>
      CommunityRankingDto(
        userId: _toInt(json['userId']),
        displayName: (json['displayName'] ?? 'Người dùng').toString(),
        photoUrl: json['photoUrl']?.toString(),
        points: _toInt(json['points'] ?? json['totalPoints']),
        rank: _toInt(json['rank']),
      );
}

class EventParticipantDto {
  final int id;
  final int userId;
  final String displayName;
  final String email;
  final String status;

  const EventParticipantDto({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.status,
  });

  factory EventParticipantDto.fromJson(Map<String, dynamic> json) =>
      EventParticipantDto(
        id: _toInt(json['id']),
        userId: _toInt(json['userId']),
        displayName: (json['displayName'] ?? 'NgÆ°á»i dÃ¹ng').toString(),
        email: (json['email'] ?? '').toString(),
        status: (json['status'] ?? 'REGISTERED').toString(),
      );
}

class ReportDto {
  final int id;
  final String targetType;
  final int targetId;
  final String reason;
  final String? details;
  final String status;
  final String reporterName;
  final String createdAt;

  const ReportDto({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    this.details,
    required this.status,
    required this.reporterName,
    required this.createdAt,
  });

  factory ReportDto.fromJson(Map<String, dynamic> json) => ReportDto(
    id: _toInt(json['id']),
    targetType: (json['targetType'] ?? '').toString(),
    targetId: _toInt(json['targetId']),
    reason: (json['reason'] ?? '').toString(),
    details: json['details']?.toString(),
    status: (json['status'] ?? 'PENDING').toString(),
    reporterName: (json['reporterName'] ?? 'Người dùng').toString(),
    createdAt: (json['createdAt'] ?? '').toString(),
  );
}
