import 'package:flutter/material.dart';

import 'waste_knowledge.dart';

/// General handling guides (no per-user customization).
///
/// The classifier predicts 6 keys (alphabetical order, Ultralytics YOLO cls):
/// hazardous, metal, organic, paper_carton, plastic, rubber_tire.
///
/// This file provides one guide per key with step-by-step cards.
/// Some steps include *all* branches in the same card ("Nếu... thì...")
/// so the user does not need to choose.

enum WasteCategory {
  hazardous,
  metal,
  organic,
  paperCarton,
  plastic,
  rubberTire,
}

class GuideStep {
  final String title;

  /// Multi-line text is supported. Use "\n" for line breaks.
  /// Prefer bullets "•" and conditional lines "Nếu ...:".
  final String body;
  final int points;
  final IconData? icon;
  final Color? iconBg;

  /// Asset ảnh minh hoạ cho bước này (vd: 'assets/images/organic_step1.png').
  /// Nếu null, UI sẽ hiển thị placeholder.
  final String? imageAsset;

  const GuideStep({
    required this.title,
    required this.body,
    this.points = 1,
    this.icon,
    this.iconBg,
    this.imageAsset,
  });
}

class WasteGuide {
  final String id; // stable id for points tracking
  final WasteCategory category;
  final String title;
  final String summary;
  final List<String> includes;
  final List<GuideStep> steps;

  const WasteGuide({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.includes,
    required this.steps,
  });

  String get subtitle => wasteInfoForKey(_keyForCategory(category)).subtitle;
}

String _keyForCategory(WasteCategory category) {
  return switch (category) {
    WasteCategory.hazardous => 'hazardous',
    WasteCategory.metal => 'metal',
    WasteCategory.organic => 'organic',
    WasteCategory.paperCarton => 'paper_carton',
    WasteCategory.plastic => 'plastic',
    WasteCategory.rubberTire => 'rubber_tire',
  };
}

WasteCategory categoryForKey(String key) {
  switch (key) {
    case 'hazardous':
      return WasteCategory.hazardous;
    case 'metal':
      return WasteCategory.metal;
    case 'organic':
      return WasteCategory.organic;
    case 'paper_carton':
      return WasteCategory.paperCarton;
    case 'plastic':
      return WasteCategory.plastic;
    case 'rubber_tire':
    default:
      return WasteCategory.rubberTire;
  }
}

WasteGuide guideForKey(String key) {
  return switch (categoryForKey(key)) {
    WasteCategory.hazardous => kHazardousGuide,
    WasteCategory.metal => kMetalGuide,
    WasteCategory.organic => kOrganicGuide,
    WasteCategory.paperCarton => kPaperCartonGuide,
    WasteCategory.plastic => kPlasticGuide,
    WasteCategory.rubberTire => kRubberTireGuide,
  };
}

int totalPointsForGuide(WasteGuide guide) =>
    guide.steps.fold<int>(0, (sum, s) => sum + s.points);

// -----------------------------
// Guides (6 categories)
// -----------------------------

const kOrganicGuide = WasteGuide(
  id: 'guide_organic_v2',
  category: WasteCategory.organic,
  title: 'Rác hữu cơ (Organic)',
  summary:
      'Tách riêng – loại bỏ bớt nước – đóng gói kín. Mục tiêu: giảm mùi, giảm nước rỉ và giữ vệ sinh khi thu gom.',
  includes: ['Thức ăn thừa', 'Vỏ trái cây', 'Rau củ hỏng', 'Lá cây'],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách riêng',
      body:
          'Gom rác hữu cơ vào một túi/thùng riêng.'
          'Không để lẫn với rác tái chế (nhựa/giấy/kim loại) hay rác nguy hại.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/organic_separate.png',
    ),
    GuideStep(
      title: 'Bước 2: Loại bỏ nước – giảm mùi',
      body:
          'Nếu rác nhiều nước (canh, nước sốt, trái cây ướt): hãy chắt bỏ nước hoặc để ráo trước khi cho vào túi.'
          'Nếu rác ít nước: vẫn nên để ráo nhanh, rồi buộc kín để hạn chế mùi.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/organic_drain.png',
    ),
    GuideStep(
      title: 'Bước 3: Đóng gói kín, ưu tiên túi thân thiện',
      body:
          'Buộc chặt miệng túi.'
          'Nếu có điều kiện, dùng túi phân hủy sinh học để giảm rác nhựa phát sinh.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/organic_tie_bag.png',
    ),
    GuideStep(
      title: 'Bước 4: Đưa ra thu gom đúng lịch (hoặc ủ compost)',
      body:
          'Mang ra điểm tập kết theo lịch xe rác sinh hoạt tại khu vực.'
          'Tránh để rác hữu cơ trong nhà quá lâu.'
          'Tuỳ chọn: Nếu nhà có sân vườn hoặc thùng ủ, bạn có thể ủ compost để làm phân bón.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/organic_collect.png',
    ),
  ],
);

const kPlasticGuide = WasteGuide(
  id: 'guide_plastic_v2',
  category: WasteCategory.plastic,
  title: 'Rác nhựa (Plastic)',
  summary: 'Sạch – khô – gọn. Mục tiêu: tăng khả năng tái chế và giảm mùi/bẩn.',
  includes: [
    'Chai nhựa, can nhựa',
    'Hộp/khay nhựa, ly nhựa',
    'Túi nilon, màng bọc, bao bì mềm',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Loại bỏ chất lỏng bên trong trước khi gom',
      body:
          'Đổ hết chất lỏng, gạt bỏ phần thức ăn còn sót trong chai/hộp.'
          'Việc này giúp rác nhựa bớt mùi và dễ được tái chế hơn.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/plastic_empty.png',
    ),
    GuideStep(
      title: 'Bước 2: Tráng sơ và để khô',
      body:
          'Nếu nhựa dính đồ ăn/đồ uống: tráng nhanh bằng nước sạch.'
          'Sau đó: để khô trước khi gom (nhựa ẩm dễ gây mốc và hay bị loại khỏi dòng tái chế).',
      points: 1,
      imageAsset: 'assets/images/guide_steps/plastic_rinse.png',
    ),
    GuideStep(
      title: 'Bước 3: Giảm thể tích',
      body:
          'Nhựa mềm (túi nilon, màng bọc, bao bì mềm): gấp/cuộn gọn, có thể gom vào 1 túi lớn rồi buộc miệng.'
          'Chai nhựa (chai nước, chai dầu gội…): bóp/ép bẹp để giảm thể tích.'
          'Hộp/khay nhựa cứng: xếp chồng hoặc lồng vào nhau cho gọn.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/plastic_crush.png',
    ),
    GuideStep(
      title: 'Bước 4: Đưa ra thu gom đúng lịch',
      body:
          'Ưu tiên mang đến điểm tập kết theo lịch xe rác sinh hoạt tại khu vực.'
          'Nếu khu vực có thùng "rác tái chế", hãy bỏ đúng thùng.'
          'Nhựa càng khô và sạch, khả năng được tái chế càng cao.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/plastic_recycle.png',
    ),
  ],
);

const kPaperCartonGuide = WasteGuide(
  id: 'guide_paper_carton_v2',
  category: WasteCategory.paperCarton,
  title: 'Giấy / Carton (Paper & Cardboard)',
  summary:
      'Giữ giấy khô – phẳng – sạch. Mục tiêu: tránh ẩm/mốc làm hỏng cả bó giấy.',
  includes: [
    'Giấy báo, giấy văn phòng',
    'Bìa carton, thùng carton',
    'Hộp giấy, giấy gói',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách giấy khỏi rác ướt',
      body:
          'Giấy nên để riêng, tránh lẫn với rác hữu cơ hoặc chai lọ còn nước.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/paper_separate_dry.png',
    ),
    GuideStep(
      title: 'Bước 2: Lọc giấy "có thể tái chế"',
      body:
          'Giấy khô, sạch: giữ lại để tái chế.'
          'Giấy dính dầu mỡ / mốc / ướt nát: thường khó tái chế → để chung với rác còn lại.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/paper_clean_stack.png',
    ),
    GuideStep(
      title: 'Bước 3: Làm phẳng và xếp gọn',
      body:
          'Carton: gập phẳng.'
          'Giấy vụn: gom gọn vào túi/bao sạch.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/paper_flatten.png',
    ),
    GuideStep(
      title: 'Bước 4: Giữ khô đến lúc giao và gom lại để tái chế',
      body:
          'Cất ở nơi khô ráo, tránh mưa/ẩm.'
          'Có thể buộc thành bó để dễ mang và dễ cân/thu mua.'
          'Bỏ vào thùng "tái chế" nếu khu vực có.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/paper_recycle.png',
    ),
  ],
);

const kMetalGuide = WasteGuide(
  id: 'guide_metal_v2',
  category: WasteCategory.metal,
  title: 'Kim loại (Metal)',
  summary:
      'Sạch – khô – an toàn. Mục tiêu: tránh đứt tay và tăng khả năng tái chế kim loại.',
  includes: [
    'Lon kim loại (nước ngọt, bia)',
    'Hộp thiếc, hộp sắt',
    'Dao kéo hỏng, đồ kim loại nhỏ',
    'Linh kiện, dây đồng/nhôm',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Làm rỗng và tráng sơ',
      body: 'Đổ hết chất lỏng bên trong, tráng nhanh nếu có cặn bẩn bám lại.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/metal_clean.png',
    ),
    GuideStep(
      title: 'Bước 2: Để khô trước khi gom',
      body: 'Để ráo giúp giảm mùi và tránh rò rỉ trong quá trình vận chuyển.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/metal_clean.png',
    ),
    GuideStep(
      title: 'Bước 3: Giảm thể tích theo từng trường hợp',
      body:
          'Lon kim loại: bóp/ép bẹp để giảm thể tích.\n'
          'Đồ sắc nhọn (dao kéo hỏng…): bọc nhiều lớp giấy/vải dày, dán băng keo chắc chắn.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/metal_crush.png',
    ),
    GuideStep(
      title: 'Bước 4: Gắn cảnh báo an toàn (nếu có cạnh sắc)',
      body: 'Với đồ vỡ/nhọn, ghi chú "Đứt tay" để người thu gom chú ý.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/metal_wrap_sharp.png',
    ),
    GuideStep(
      title: 'Bước 5: Gom lại để tái chế',
      body: 'Để vào thùng "tái chế" hoặc điểm thu gom kim loại nếu khu vực có.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/metal_recycle.png',
    ),
  ],
);

const kRubberTireGuide = WasteGuide(
  id: 'guide_rubber_tire_v2',
  category: WasteCategory.rubberTire,
  title: 'Cao su / Lốp xe (Rubber & Tires)',
  summary:
      'Cao su / lốp xe có thể tái chế qua kênh chuyên dụng (làm thảm, đường nhựa…). Cần thu gom riêng — tuyệt đối không đốt.',
  includes: [
    'Lốp xe đạp, xe máy, ô tô',
    'Giày dép cao su hỏng',
    'Dây cao su, băng chặn cao su',
    'Đệm cao su, gioăng cao su',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách riêng khỏi rác sinh hoạt',
      body:
          'Cao su / lốp xe KHÔNG bỏ vào thùng rác sinh hoạt thông thường.\n'
          'Đây là loại rác khó phân huỷ và cần quy trình xử lý riêng.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/tire_ground.png',
    ),
    GuideStep(
      title: 'Bước 2: Làm sạch sơ bộ',
      body:
          'Đổ bỏ nước đọng trong lốp xe (tránh muỗi sinh sản).\n'
          'Gỡ bỏ bụi, bùn bám bên ngoài nếu có thể.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/tire_drain.png',
    ),
    GuideStep(
      title: 'Bước 3: Lưu trữ gọn và an toàn',
      body:
          'Lốp xe: xếp chồng hoặc dựng đứng, tránh chặt bít không thoáng khí.\n'
          'Cao su nhỏ (dây, gioăng, đệm): gom vào túi hoặc thùng riêng.\n'
          'Tuyệt đối không đốt cao su — khói rất độc hại cho sức khoẻ và môi trường.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/tire_stack.png',
    ),
    GuideStep(
      title: 'Bước 4: Chuyển đến điểm thu gom chuyên dụng',
      body:
          'Mang tới:\n'
          '• Garage / tiệm sửa xe (thường có kênh thu gom lốp cũ)\n'
          '• Cơ sở tái chế cao su tại địa phương\n'
          '• Điểm thu gom rác cồng kềnh / rác đặc biệt theo lịch địa phương.\n'
          'Cao su tái chế được dùng làm thảm sân chơi, đường nhựa, và nhiều sản phẩm hữu ích khác.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/tire_collect.png',
    ),
  ],
);

const kHazardousGuide = WasteGuide(
  id: 'guide_hazardous_v2',
  category: WasteCategory.hazardous,
  title: 'Rác nguy hại (Hazardous) — Cực kỳ quan trọng',
  summary:
      'Tách riêng – đóng gói an toàn – mang đến nơi tiếp nhận. Mục tiêu: tránh độc hại, cháy nổ và thương tích.',
  includes: [
    'Dầu nhớt thải, xăng thải',
    'Pin, ắc quy (xe máy, ô tô, điện thoại)',
    'Bóng đèn, đèn huỳnh quang',
    'Hóa chất, bình xịt',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tuyệt đối tách riêng',
      body:
          'Không bỏ chung với rác sinh hoạt thường.\n'
          'Việc trộn lẫn có thể gây nhiễm độc đất/nước hoặc cháy nổ xe rác.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_separate.png',
    ),
    GuideStep(
      title: 'Bước 2: Giữ nguyên trạng — không đập, không khui',
      body:
          'Pin, ắc quy, bóng đèn, bình xịt… tuyệt đối không đập vỡ hay chọc thủng.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_no_break.png',
    ),
    GuideStep(
      title: 'Bước 3: Đóng gói theo từng tình huống',
      body:
          'Dầu nhớt thải / xăng thải: đựng trong can/chai kín, không bị rò rỉ.\n'
          'Pin/ắc quy: cho vào hộp khô ráo có nắp; dán băng keo hai đầu cực pin để tránh chập.\n'
          'Bóng đèn: bọc giấy/bìa chống vỡ, cho vào hộp cứng.\n'
          'Hóa chất/bình xịt: để nguyên vỏ, đặt trong túi/hộp chắc chắn, tránh nhiệt và va đập.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_pack.png',
    ),
    GuideStep(
      title: 'Bước 4: Dán nhãn cảnh báo',
      body: 'Ghi rõ "RÁC NGUY HẠI" để tránh người khác mở nhầm hoặc xử lý sai.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_label.png',
    ),
    GuideStep(
      title: 'Bước 5: Cất tạm an toàn',
      body: 'Đặt xa tầm tay trẻ em, xa nguồn nhiệt, tránh nơi ẩm ướt.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_store.png',
    ),
    GuideStep(
      title: 'Bước 6: Mang tới điểm tiếp nhận phù hợp',
      body:
          'Ưu tiên mang đến điểm tiếp nhận rác nguy hại/điện tử khi có điều kiện.\n'
          'Không đổ dầu/xăng thải xuống cống hay đất trống.',
      points: 1,
      imageAsset: 'assets/images/guide_steps/hazard_collect.png',
    ),
  ],
);

// Models and functions for backwards compatibility with WasteResultScreen
class WasteGuidePreset {
  final String id;
  final String label;
  final String subtitle;
  final WasteCondition condition;

  const WasteGuidePreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.condition,
  });
}

class PersonalizedWasteGuide {
  final String title;
  final String summary;
  final String recommendedBin;
  final List<String> warnings;
  final List<WasteStep> steps;

  const PersonalizedWasteGuide({
    required this.title,
    required this.summary,
    required this.recommendedBin,
    required this.warnings,
    required this.steps,
  });
}

List<WasteGuidePreset> presetsForKey(String key) {
  return [];
}

PersonalizedWasteGuide personalizedGuideFor(
  String key,
  WasteCondition condition, {
  String? presetLabel,
}) {
  final info = wasteInfoForKey(key);
  return PersonalizedWasteGuide(
    title: presetLabel ?? 'Tuỳ chỉnh: ${info.title}',
    summary: 'Hướng dẫn được tinh chỉnh dựa trên tình trạng rác.',
    recommendedBin: info.title,
    warnings: [],
    steps: buildDetailedSteps(key, condition),
  );
}
