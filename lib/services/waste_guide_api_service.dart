import 'dart:convert';

import 'package:http/http.dart' as http;

import 'community_api_service.dart';
import 'user_profile_service.dart';

class WasteGuideApiService {
  WasteGuideApiService._();

  static final WasteGuideApiService instance = WasteGuideApiService._();

  static const String baseUrl = CommunityApiService.baseUrl;
  static const Duration _requestTimeout = Duration(seconds: 12);

  Future<Map<String, String>> _headers() async {
    if (CommunityApiService.demoUserEmail.isNotEmpty) {
      return {
        'Content-Type': 'application/json; charset=utf-8',
        'X-Demo-User-Email': CommunityApiService.demoUserEmail,
      };
    }
    final profile = await UserProfileService.instance.getProfile();
    if (!profile.isGoogleLinked ||
        profile.email == null ||
        profile.email!.isEmpty) {
      throw CommunityApiException(
        'Bạn cần đăng nhập để dùng hướng dẫn từ server.',
      );
    }
    return {
      'Content-Type': 'application/json; charset=utf-8',
      'X-Demo-User-Email': profile.email!,
    };
  }

  Future<List<WasteCategoryDto>> getCategories() async {
    final res = await http
        .get(Uri.parse('$baseUrl/waste/categories'))
        .timeout(_requestTimeout);
    _handle(res);
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => WasteCategoryDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<WasteGuideDto> getGuide(String categoryKey) async {
    final res = await http
        .get(Uri.parse('$baseUrl/waste/guides/$categoryKey'))
        .timeout(_requestTimeout);
    _handle(res);
    return WasteGuideDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<CompleteGuideResultDto> completeGuide(int guideId) async {
    final res = await http
        .post(
          Uri.parse('$baseUrl/waste/guides/$guideId/complete'),
          headers: await _headers(),
        )
        .timeout(_requestTimeout);
    _handle(res);
    return CompleteGuideResultDto.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<UserPointDto> getMyPoints() async {
    final res = await http
        .get(Uri.parse('$baseUrl/points/me'), headers: await _headers())
        .timeout(_requestTimeout);
    _handle(res);
    return UserPointDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<List<PointTransactionDto>> getPointHistory() async {
    final res = await http
        .get(Uri.parse('$baseUrl/points/history'), headers: await _headers())
        .timeout(_requestTimeout);
    _handle(res);
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => PointTransactionDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<UserPointDto>> getLeaderboard() async {
    final res = await http
        .get(Uri.parse('$baseUrl/points/leaderboard'))
        .timeout(_requestTimeout);
    _handle(res);
    final data = jsonDecode(res.body) as List<dynamic>;
    return data
        .map((e) => UserPointDto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  void _handle(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw CommunityApiException(
        (data['message'] ?? 'API error ${res.statusCode}').toString(),
      );
    } on CommunityApiException {
      rethrow;
    } catch (_) {
      throw CommunityApiException('API error ${res.statusCode}: ${res.body}');
    }
  }
}

class WasteCategoryDto {
  final int id;
  final String key;
  final String label;
  final String? description;
  final String? binLabel;
  final bool recyclable;

  const WasteCategoryDto({
    required this.id,
    required this.key,
    required this.label,
    this.description,
    this.binLabel,
    required this.recyclable,
  });

  factory WasteCategoryDto.fromJson(Map<String, dynamic> json) {
    return WasteCategoryDto(
      id: (json['id'] as num).toInt(),
      key: (json['key'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      description: json['description']?.toString(),
      binLabel: json['binLabel']?.toString(),
      recyclable: json['recyclable'] == true,
    );
  }
}

class WasteGuideDto {
  final int id;
  final String categoryKey;
  final String title;
  final String? summary;
  final String? recommendedBin;
  final bool recyclable;
  final List<WasteGuideStepDto> steps;

  const WasteGuideDto({
    required this.id,
    required this.categoryKey,
    required this.title,
    this.summary,
    this.recommendedBin,
    required this.recyclable,
    required this.steps,
  });

  int get totalPoints => steps.fold<int>(0, (sum, step) => sum + step.points);

  factory WasteGuideDto.fromJson(Map<String, dynamic> json) {
    final rawSteps = (json['steps'] as List<dynamic>? ?? const []);
    return WasteGuideDto(
      id: (json['id'] as num).toInt(),
      categoryKey: (json['categoryKey'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      summary: json['summary']?.toString(),
      recommendedBin: json['recommendedBin']?.toString(),
      recyclable: json['recyclable'] == true,
      steps: rawSteps
          .map((e) => WasteGuideStepDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class WasteGuideStepDto {
  final int id;
  final int order;
  final String title;
  final String body;
  final int points;
  final String? iconName;
  final String? imageAsset;

  const WasteGuideStepDto({
    required this.id,
    required this.order,
    required this.title,
    required this.body,
    required this.points,
    this.iconName,
    this.imageAsset,
  });

  factory WasteGuideStepDto.fromJson(Map<String, dynamic> json) {
    return WasteGuideStepDto(
      id: (json['id'] as num).toInt(),
      order: ((json['order'] ?? 0) as num).toInt(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      points: ((json['points'] ?? 0) as num).toInt(),
      iconName: json['iconName']?.toString(),
      imageAsset: json['imageAsset']?.toString(),
    );
  }
}

class CompleteGuideResultDto {
  final int guideId;
  final int earnedPoints;
  final int totalPoints;

  const CompleteGuideResultDto({
    required this.guideId,
    required this.earnedPoints,
    required this.totalPoints,
  });

  factory CompleteGuideResultDto.fromJson(Map<String, dynamic> json) {
    return CompleteGuideResultDto(
      guideId: (json['guideId'] as num).toInt(),
      earnedPoints: ((json['earnedPoints'] ?? 0) as num).toInt(),
      totalPoints: ((json['totalPoints'] ?? 0) as num).toInt(),
    );
  }
}

class PointTransactionDto {
  final int id;
  final String sourceType;
  final int? sourceId;
  final int points;
  final String? description;
  final String createdAt;

  const PointTransactionDto({
    required this.id,
    required this.sourceType,
    this.sourceId,
    required this.points,
    this.description,
    required this.createdAt,
  });

  factory PointTransactionDto.fromJson(Map<String, dynamic> json) {
    return PointTransactionDto(
      id: (json['id'] as num).toInt(),
      sourceType: (json['sourceType'] ?? '').toString(),
      sourceId: json['sourceId'] == null
          ? null
          : (json['sourceId'] as num).toInt(),
      points: ((json['points'] ?? 0) as num).toInt(),
      description: json['description']?.toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
    );
  }
}

class UserPointDto {
  final int userId;
  final String displayName;
  final int totalPoints;

  const UserPointDto({
    required this.userId,
    required this.displayName,
    required this.totalPoints,
  });

  factory UserPointDto.fromJson(Map<String, dynamic> json) {
    return UserPointDto(
      userId: (json['userId'] as num).toInt(),
      displayName: (json['displayName'] ?? '').toString(),
      totalPoints: ((json['totalPoints'] ?? 0) as num).toInt(),
    );
  }
}
