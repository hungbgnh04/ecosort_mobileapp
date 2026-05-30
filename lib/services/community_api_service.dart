import 'dart:convert';

import 'package:http/http.dart' as http;

import 'user_profile_service.dart';

class CommunityApiService {
  CommunityApiService._();

  static final CommunityApiService instance = CommunityApiService._();

  /// Android emulator: http://10.0.2.2:8080/api
  /// iOS simulator/web/desktop local: http://localhost:8080/api
  /// Physical device: replace with your PC LAN IP, e.g. http://192.168.1.10:8080/api
  static const String baseUrl = String.fromEnvironment(
    'ECOSORT_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api',
  );
  static const Duration _requestTimeout = Duration(seconds: 12);

  Future<Map<String, String>> _headers() async {
    final profile = await UserProfileService.instance.getProfile();
    if (!profile.isGoogleLinked || profile.email == null || profile.email!.isEmpty) {
      throw CommunityApiException('Bạn cần đăng nhập trước khi dùng hội nhóm.');
    }
    return {
      'Content-Type': 'application/json; charset=utf-8',
      'X-Demo-User-Email': profile.email!,
    };
  }

  Future<UserDto> syncCurrentUser() async {
    final profile = await UserProfileService.instance.getProfile();
    if (!profile.isGoogleLinked || profile.email == null || profile.email!.isEmpty) {
      throw CommunityApiException('Bạn cần đăng nhập trước khi đồng bộ tài khoản.');
    }
    final res = await http.post(
      Uri.parse('$baseUrl/auth/sync'),
      headers: {'Content-Type': 'application/json; charset=utf-8'},
      body: jsonEncode({
        'displayName': profile.displayName,
        'email': profile.email,
        'firebaseUid': profile.email,
        'photoUrl': profile.photoUrl,
      }),
    ).timeout(_requestTimeout);
    _handle(res);
    return UserDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<CommunityDto>> getCommunities() async {
    final res = await _get('/communities');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) => CommunityDto.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<CommunityDto> createCommunity({
    required String name,
    String? description,
    String? category,
    String visibility = 'PUBLIC',
  }) async {
    final res = await _post('/communities', body: {
      'name': name.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      if (category != null && category.trim().isNotEmpty) 'category': category.trim(),
      'visibility': visibility,
    });
    return CommunityDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<CommunityDto> updateCommunity({
    required int communityId,
    required String name,
    String? description,
    String? category,
    String visibility = 'PUBLIC',
  }) async {
    final res = await _put('/communities/$communityId', body: {
      'name': name.trim(),
      'description': description?.trim(),
      'category': category?.trim(),
      'visibility': visibility,
    });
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

  Future<List<PostDto>> getPosts(int communityId) async {
    final res = await _get('/communities/$communityId/posts');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) => PostDto.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<PostDto>> getPendingPosts(int communityId) async {
    final res = await _get('/communities/$communityId/posts/pending');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) => PostDto.fromJson(e as Map<String, dynamic>)).toList();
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
    final res = await _put('/posts/$postId', body: {
      if (type != null && type.isNotEmpty) 'type': type,
      if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
      'content': content,
      'tags': tags,
    });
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

  Future<List<CommentDto>> getComments(int postId) async {
    final res = await _get('/posts/$postId/comments');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) => CommentDto.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<CommentDto> addComment({required int postId, required String content}) async {
    final res = await _post('/posts/$postId/comments', body: {'content': content});
    return CommentDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deleteComment(int commentId) async {
    await _delete('/comments/$commentId');
  }

  Future<List<EventDto>> getEvents(int communityId) async {
    final res = await _get('/communities/$communityId/events');
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) => EventDto.fromJson(e as Map<String, dynamic>)).toList();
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
    final res = await _post('/communities/$communityId/events', body: {
      'title': title.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      if (location != null && location.trim().isNotEmpty) 'location': location.trim(),
      'startTime': startTime.trim(),
      if (maxParticipants != null && maxParticipants > 0) 'maxParticipants': maxParticipants,
      'rewardPoints': rewardPoints,
    });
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
    final res = await _put('/events/$eventId', body: {
      'title': title.trim(),
      'description': description?.trim(),
      'location': location?.trim(),
      'startTime': startTime.trim(),
      'maxParticipants': maxParticipants,
      'rewardPoints': rewardPoints,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> deleteEvent(int eventId) async {
    await _delete('/events/$eventId');
  }

  Future<EventDto> registerEvent(int eventId) async {
    final res = await _post('/events/$eventId/register');
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<EventDto> confirmAttendance({required int eventId, required int participantId}) async {
    final res = await _post('/events/$eventId/confirm-attendance', body: {'participantId': participantId});
    return EventDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<http.Response> _get(String path) async {
    final res = await http.get(Uri.parse('$baseUrl$path'), headers: await _headers()).timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _post(String path, {Map<String, dynamic>? body}) async {
    final res = await http.post(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(),
      body: body == null ? null : jsonEncode(body),
    ).timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _put(String path, {Map<String, dynamic>? body}) async {
    final res = await http.put(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(),
      body: body == null ? null : jsonEncode(body),
    ).timeout(_requestTimeout);
    return _handle(res);
  }

  Future<http.Response> _delete(String path) async {
    final res = await http.delete(Uri.parse('$baseUrl$path'), headers: await _headers()).timeout(_requestTimeout);
    return _handle(res);
  }

  http.Response _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return res;
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final message = (data['message'] ?? 'API error ${res.statusCode}').toString();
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

class UserDto {
  final int id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final int totalPoints;

  const UserDto({required this.id, required this.displayName, required this.email, this.photoUrl, required this.totalPoints});

  factory UserDto.fromJson(Map<String, dynamic> json) {
    return UserDto(
      id: (json['id'] as num).toInt(),
      displayName: (json['displayName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      photoUrl: json['photoUrl']?.toString(),
      totalPoints: ((json['totalPoints'] ?? 0) as num).toInt(),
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

  const CommunityDto({required this.id, required this.name, this.description, this.category, required this.visibility, required this.joined, this.role, required this.memberCount});

  bool get canModerate => role == 'OWNER' || role == 'ADMIN' || role == 'MODERATOR';
  bool get canManage => role == 'OWNER' || role == 'ADMIN';
  bool get isOwner => role == 'OWNER';

  factory CommunityDto.fromJson(Map<String, dynamic> json) {
    return CommunityDto(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '').toString(),
      description: json['description']?.toString(),
      category: json['category']?.toString(),
      visibility: (json['visibility'] ?? 'PUBLIC').toString(),
      joined: json['joined'] == true,
      role: json['role']?.toString(),
      memberCount: ((json['memberCount'] ?? 0) as num).toInt(),
    );
  }
}

class PostDto {
  final int id;
  final int communityId;
  final String authorName;
  final String type;
  final String title;
  final String content;
  final String status;
  final String createdAt;
  final List<String> tags;

  const PostDto({required this.id, required this.communityId, required this.authorName, required this.type, required this.title, required this.content, required this.status, required this.createdAt, this.tags = const []});

  factory PostDto.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return PostDto(
      id: (json['id'] as num).toInt(),
      communityId: (json['communityId'] as num).toInt(),
      authorName: (json['authorName'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      tags: rawTags is List ? rawTags.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [],
    );
  }
}

class CommentDto {
  final int id;
  final int postId;
  final String authorName;
  final String content;
  final String createdAt;

  const CommentDto({required this.id, required this.postId, required this.authorName, required this.content, required this.createdAt});

  factory CommentDto.fromJson(Map<String, dynamic> json) {
    return CommentDto(
      id: (json['id'] as num).toInt(),
      postId: (json['postId'] as num).toInt(),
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

  const EventDto({required this.id, required this.communityId, required this.title, this.description, this.location, required this.startTime, this.maxParticipants, required this.rewardPoints, required this.status, this.participantStatus, this.participantId});

  bool get registered => participantStatus == 'REGISTERED' || participantStatus == 'ATTENDED';
  bool get attended => participantStatus == 'ATTENDED';

  factory EventDto.fromJson(Map<String, dynamic> json) {
    return EventDto(
      id: (json['id'] as num).toInt(),
      communityId: (json['communityId'] as num).toInt(),
      title: (json['title'] ?? '').toString(),
      description: json['description']?.toString(),
      location: json['location']?.toString(),
      startTime: (json['startTime'] ?? '').toString(),
      maxParticipants: json['maxParticipants'] == null ? null : (json['maxParticipants'] as num).toInt(),
      rewardPoints: ((json['rewardPoints'] ?? 0) as num).toInt(),
      status: (json['status'] ?? '').toString(),
      participantStatus: json['participantStatus']?.toString(),
      participantId: json['participantId'] == null ? null : (json['participantId'] as num).toInt(),
    );
  }
}