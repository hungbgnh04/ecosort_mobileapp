import 'package:ecosort/services/local_waste_mission_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('group impact logic', () {
    final now = DateTime(2026, 5, 26, 12);

    test('creates missions from last 7 days scan statistics', () {
      final scans = [
        for (var i = 0; i < 14; i++)
          _scan(
            id: 'plastic-$i',
            groupId: 'group-a',
            wasteType: 'nhựa',
            district: 'Cầu Giấy',
            createdAt: now.subtract(Duration(days: i % 3)),
          ),
        for (var i = 0; i < 9; i++)
          _scan(
            id: 'paper-$i',
            groupId: 'group-a',
            wasteType: 'giấy',
            district: 'Cầu Giấy',
            createdAt: now.subtract(Duration(days: i % 2)),
          ),
        _scan(
          id: 'old-scan',
          groupId: 'group-a',
          wasteType: 'pin',
          district: 'Ba Đình',
          createdAt: now.subtract(const Duration(days: 8)),
        ),
        _scan(
          id: 'other-group',
          groupId: 'group-b',
          wasteType: 'nhựa',
          district: 'Cầu Giấy',
          createdAt: now,
        ),
      ];

      final missions = generateLocalWasteMissions(scans, 'group-a', now: now);

      expect(missions, hasLength(1));
      expect(missions.first.groupId, 'group-a');
      expect(missions.first.title, 'Xử lý đúng nhựa tại Cầu Giấy');
      expect(missions.first.targetWasteType, 'nhựa');
      expect(missions.first.district, 'Cầu Giấy');
      expect(missions.first.targetCount, 20);
      expect(missions.first.currentCount, 0);
      expect(missions.first.status, 'active');
      expect(missions.first.description, contains('Nhóm ghi nhận nhiều nhựa tại Cầu Giấy'));
    });

    test('does not create duplicate active mission for same group waste type and district', () {
      final scans = [
        for (var i = 0; i < 12; i++)
          _scan(
            id: 'battery-$i',
            groupId: 'group-a',
            wasteType: 'pin',
            district: 'Đống Đa',
            createdAt: now,
          ),
      ];
      final existing = [
        LocalWasteMission(
          id: 'existing',
          groupId: 'group-a',
          title: 'Xử lý đúng pin tại Đống Đa',
          description: 'Existing active mission',
          targetWasteType: 'pin',
          district: 'Đống Đa',
          targetCount: 20,
          currentCount: 3,
          startDate: now,
          endDate: now.add(const Duration(days: 7)),
          status: 'active',
        ),
      ];

      final missions = generateLocalWasteMissions(
        scans,
        'group-a',
        existingMissions: existing,
        now: now,
      );

      expect(missions, isEmpty);
    });

    test('updates mission progress when scan matches waste type and district', () {
      final mission = LocalWasteMission(
        id: 'mission',
        groupId: 'group-a',
        title: 'Xử lý đúng pin tại Cầu Giấy',
        description: 'Mission',
        targetWasteType: 'pin',
        district: 'Cầu Giấy',
        targetCount: 2,
        currentCount: 1,
        startDate: now,
        endDate: now.add(const Duration(days: 7)),
        status: 'active',
      );

      final updated = updateLocalWasteMissionProgress(
        [mission],
        _scan(
          id: 'scan',
          groupId: 'group-a',
          wasteType: 'pin',
          district: 'Cầu Giấy',
          createdAt: now,
        ),
      );

      expect(updated.first.currentCount, 2);
      expect(updated.first.status, 'completed');
    });

    test('generates weekly impact receipt from group scan data', () {
      final scans = [
        _scan(
          id: 'plastic-1',
          groupId: 'group-a',
          wasteType: 'nhựa',
          district: 'Cầu Giấy',
          ward: 'Dịch Vọng',
          isCorrect: true,
          disposalStatus: 'collection_point_used',
          weightGram: 1500,
          createdAt: now,
        ),
        _scan(
          id: 'plastic-2',
          groupId: 'group-a',
          wasteType: 'nhựa',
          district: 'Cầu Giấy',
          ward: 'Dịch Vọng',
          isCorrect: false,
          disposalStatus: 'collection_point_used',
          weightGram: 900,
          createdAt: now,
        ),
        _scan(
          id: 'battery',
          groupId: 'group-a',
          wasteType: 'pin',
          district: 'Ba Đình',
          ward: 'Ngọc Hà',
          isCorrect: true,
          disposalStatus: 'collection_point_used',
          createdAt: now,
        ),
        _scan(
          id: 'other-group',
          groupId: 'group-b',
          wasteType: 'nhựa',
          district: 'Cầu Giấy',
          createdAt: now,
        ),
      ];

      final receipt = generateImpactReceipt(scans, 'group-a', now: now);

      expect(receipt.totalScans, 3);
      expect(receipt.correctScans, 2);
      expect(receipt.hazardousWasteCount, 1);
      expect(receipt.plasticWeightKg, closeTo(2.4, 0.001));
      expect(receipt.usedCollectionPointCount, 2);
    });

    test('contributes points and completes weekly goal', () {
      final goal = createWeeklyGroupGoal(
        groupId: 'group-a',
        now: now,
        targetPoints: 1000,
        currentPoints: 900,
      );

      final updated = contributeToGroupGoal(goal: goal, points: 100, now: now);

      expect(updated.currentPoints, 1000);
      expect(updated.status, 'completed');
    });
  });
}

WasteScan _scan({
  required String id,
  required String groupId,
  required String wasteType,
  required String district,
  String ward = 'Dịch Vọng',
  bool isCorrect = true,
  String disposalStatus = 'classified',
  int weightGram = 0,
  required DateTime createdAt,
}) {
  return WasteScan(
    id: id,
    userId: 'user-1',
    groupId: groupId,
    wasteType: wasteType,
    district: district,
    ward: ward,
    isCorrect: isCorrect,
    disposalStatus: disposalStatus,
    weightGram: weightGram,
    createdAt: createdAt,
  );
}
