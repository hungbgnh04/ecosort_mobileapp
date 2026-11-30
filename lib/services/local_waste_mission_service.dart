class WasteScan {
  final String id;
  final String userId;
  final String groupId;
  final String wasteType;
  final String district;
  final String ward;
  final bool isCorrect;
  final String disposalStatus;
  final int weightGram;
  final DateTime createdAt;

  const WasteScan({
    required this.id,
    required this.userId,
    required this.groupId,
    required this.wasteType,
    required this.district,
    required this.ward,
    required this.isCorrect,
    required this.disposalStatus,
    required this.weightGram,
    required this.createdAt,
  });
}

class GroupGoal {
  final String id;
  final String groupId;
  final String title;
  final String description;
  final int targetPoints;
  final int currentPoints;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  const GroupGoal({
    required this.id,
    required this.groupId,
    required this.title,
    required this.description,
    required this.targetPoints,
    required this.currentPoints,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  bool get isCompleted =>
      status == 'completed' || currentPoints >= targetPoints;

  bool isExpired(DateTime now) => now.isAfter(endDate);

  GroupGoal copyWith({int? currentPoints, String? status}) {
    return GroupGoal(
      id: id,
      groupId: groupId,
      title: title,
      description: description,
      targetPoints: targetPoints,
      currentPoints: currentPoints ?? this.currentPoints,
      startDate: startDate,
      endDate: endDate,
      status: status ?? this.status,
    );
  }
}

class ImpactReceipt {
  final String id;
  final String groupId;
  final DateTime weekStart;
  final DateTime weekEnd;
  final int totalScans;
  final int correctScans;
  final int hazardousWasteCount;
  final double plasticWeightKg;
  final int usedCollectionPointCount;
  final DateTime generatedAt;

  const ImpactReceipt({
    required this.id,
    required this.groupId,
    required this.weekStart,
    required this.weekEnd,
    required this.totalScans,
    required this.correctScans,
    required this.hazardousWasteCount,
    required this.plasticWeightKg,
    required this.usedCollectionPointCount,
    required this.generatedAt,
  });
}

class LocalWasteMission {
  final String id;
  final String groupId;
  final String title;
  final String description;
  final String targetWasteType;
  final String district;
  final int targetCount;
  final int currentCount;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  const LocalWasteMission({
    required this.id,
    required this.groupId,
    required this.title,
    required this.description,
    required this.targetWasteType,
    required this.district,
    required this.targetCount,
    required this.currentCount,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  bool get isCompleted => status == 'completed' || currentCount >= targetCount;

  LocalWasteMission copyWith({int? currentCount, String? status}) {
    return LocalWasteMission(
      id: id,
      groupId: groupId,
      title: title,
      description: description,
      targetWasteType: targetWasteType,
      district: district,
      targetCount: targetCount,
      currentCount: currentCount ?? this.currentCount,
      startDate: startDate,
      endDate: endDate,
      status: status ?? this.status,
    );
  }
}

GroupGoal createWeeklyGroupGoal({
  required String groupId,
  required DateTime now,
  int targetPoints = 1000,
  int currentPoints = 0,
}) {
  final startDate = _weekStart(now);
  final endDate = startDate.add(const Duration(days: 7));
  final status = currentPoints >= targetPoints ? 'completed' : 'active';
  return GroupGoal(
    id: 'goal_${groupId}_${_dateKey(startDate)}',
    groupId: groupId,
    title: 'Góp điểm đổi hộp thu pin cho lớp',
    description:
        'Cả nhóm cùng góp điểm từ hoạt động phân loại rác để đạt mục tiêu tuần.',
    targetPoints: targetPoints,
    currentPoints: currentPoints,
    startDate: startDate,
    endDate: endDate,
    status: status,
  );
}

GroupGoal contributeToGroupGoal({
  required GroupGoal goal,
  required int points,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  if (points <= 0 || goal.isCompleted || goal.isExpired(today)) {
    return goal;
  }
  final nextPoints = goal.currentPoints + points;
  return goal.copyWith(
    currentPoints: nextPoints,
    status: nextPoints >= goal.targetPoints ? 'completed' : 'active',
  );
}

ImpactReceipt generateImpactReceipt(
  List<WasteScan> scans,
  String groupId, {
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final weekStart = _weekStart(today);
  final weekEnd = weekStart.add(const Duration(days: 7));
  final weeklyScans = scans
      .where((scan) {
        return scan.groupId == groupId &&
            !scan.createdAt.isBefore(weekStart) &&
            scan.createdAt.isBefore(weekEnd);
      })
      .toList(growable: false);
  final collectionPointKeys = <String>{};
  var correctScans = 0;
  var hazardousWasteCount = 0;
  var plasticWeightGram = 0;

  for (final scan in weeklyScans) {
    if (scan.isCorrect) correctScans += 1;
    if (_isHazardous(scan.wasteType)) hazardousWasteCount += 1;
    if (_isPlastic(scan.wasteType)) plasticWeightGram += scan.weightGram;
    if (scan.disposalStatus == 'collection_point_used') {
      collectionPointKeys.add('${scan.district}|${scan.ward}');
    }
  }

  return ImpactReceipt(
    id: 'receipt_${groupId}_${_dateKey(weekStart)}',
    groupId: groupId,
    weekStart: weekStart,
    weekEnd: weekEnd,
    totalScans: weeklyScans.length,
    correctScans: correctScans,
    hazardousWasteCount: hazardousWasteCount,
    plasticWeightKg: plasticWeightGram / 1000,
    usedCollectionPointCount: collectionPointKeys.length,
    generatedAt: today,
  );
}

List<LocalWasteMission> generateLocalWasteMissions(
  List<WasteScan> scans,
  String groupId, {
  List<LocalWasteMission> existingMissions = const [],
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final windowStart = today.subtract(const Duration(days: 7));
  final startDate = DateTime(today.year, today.month, today.day);
  final endDate = startDate.add(const Duration(days: 7));
  final activeKeys = existingMissions
      .where(
        (mission) => mission.groupId == groupId && mission.status == 'active',
      )
      .map((mission) => _missionKey(mission.targetWasteType, mission.district))
      .toSet();

  final counts = <String, _WasteDistrictBucket>{};
  for (final scan in scans) {
    if (scan.groupId != groupId) continue;
    if (scan.createdAt.isBefore(windowStart) || scan.createdAt.isAfter(today))
      continue;
    if (scan.wasteType.trim().isEmpty || scan.district.trim().isEmpty) continue;

    final wasteType = scan.wasteType.trim();
    final district = scan.district.trim();
    final key = _missionKey(wasteType, district);
    final bucket = counts.putIfAbsent(
      key,
      () => _WasteDistrictBucket(wasteType: wasteType, district: district),
    );
    bucket.count += 1;
  }

  final missions = <LocalWasteMission>[];
  for (final bucket in counts.values) {
    if (bucket.count < 10) continue;
    final key = _missionKey(bucket.wasteType, bucket.district);
    if (activeKeys.contains(key)) continue;

    final targetCount = _roundUpToNearest10(bucket.count);
    missions.add(
      LocalWasteMission(
        id: 'local_${groupId}_${_slug(bucket.wasteType)}_${_slug(bucket.district)}_${_dateKey(startDate)}',
        groupId: groupId,
        title: 'Xử lý đúng ${bucket.wasteType} tại ${bucket.district}',
        description:
            'Nhóm ghi nhận nhiều ${bucket.wasteType} tại ${bucket.district} trong 7 ngày qua. '
            'Nhiệm vụ này giúp cả nhóm tập trung phân loại đúng loại rác đang xuất hiện nhiều ở khu vực này.',
        targetWasteType: bucket.wasteType,
        district: bucket.district,
        targetCount: targetCount,
        currentCount: 0,
        startDate: startDate,
        endDate: endDate,
        status: 'active',
      ),
    );
  }

  missions.sort((a, b) {
    final byDistrict = a.district.compareTo(b.district);
    if (byDistrict != 0) return byDistrict;
    return a.targetWasteType.compareTo(b.targetWasteType);
  });
  return missions;
}

List<LocalWasteMission> updateLocalWasteMissionProgress(
  List<LocalWasteMission> missions,
  WasteScan scan,
) {
  return missions
      .map((mission) {
        if (mission.status != 'active') return mission;
        if (mission.groupId != scan.groupId) return mission;
        if (_missionKey(mission.targetWasteType, mission.district) !=
            _missionKey(scan.wasteType, scan.district)) {
          return mission;
        }
        final nextCount = mission.currentCount + 1;
        return mission.copyWith(
          currentCount: nextCount,
          status: nextCount >= mission.targetCount ? 'completed' : 'active',
        );
      })
      .toList(growable: false);
}

bool hasGroupScanData(List<WasteScan> scans, String groupId, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final weekStart = today.subtract(const Duration(days: 7));
  return scans.any((scan) {
    return scan.groupId == groupId &&
        !scan.createdAt.isBefore(weekStart) &&
        !scan.createdAt.isAfter(today);
  });
}

String _missionKey(String wasteType, String district) {
  return '${wasteType.trim().toLowerCase()}|${district.trim().toLowerCase()}';
}

int _roundUpToNearest10(int value) {
  return ((value + 9) ~/ 10) * 10;
}

DateTime _weekStart(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: day.weekday - 1));
}

String _dateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year$month$day';
}

String _slug(String value) {
  final lower = value.trim().toLowerCase();
  final buffer = StringBuffer();
  var previousDash = false;
  for (final codeUnit in lower.codeUnits) {
    final isLetterOrDigit =
        (codeUnit >= 48 && codeUnit <= 57) ||
        (codeUnit >= 97 && codeUnit <= 122);
    if (isLetterOrDigit) {
      buffer.writeCharCode(codeUnit);
      previousDash = false;
    } else if (codeUnit > 127) {
      if (!previousDash && buffer.isNotEmpty) buffer.write('-');
      buffer.write(codeUnit.toRadixString(16));
      previousDash = false;
    } else if (!previousDash) {
      buffer.write('-');
      previousDash = true;
    }
  }
  final slug = buffer.toString().replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'unknown' : slug;
}

bool _isHazardous(String wasteType) {
  final value = wasteType.toLowerCase();
  return value.contains('pin') ||
      value.contains('ắc quy') ||
      value.contains('ac quy') ||
      value.contains('nguy hại') ||
      value.contains('hazard');
}

bool _isPlastic(String wasteType) {
  final value = wasteType.toLowerCase();
  return value.contains('nhựa') || value.contains('plastic');
}

class _WasteDistrictBucket {
  final String wasteType;
  final String district;
  int count = 0;

  _WasteDistrictBucket({required this.wasteType, required this.district});
}
