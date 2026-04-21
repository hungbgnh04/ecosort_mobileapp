/// General handling guides (no per-user customization).
///
/// The classifier predicts 6 keys:
/// organic, plastic, paper, metal_glass, inorganic_other, hazardous.
///
/// This file provides one guide per key with step-by-step cards.
/// Some steps include *all* branches in the same card ("Nếu... thì...")
/// so the user does not need to choose.

enum WasteCategory {
  organic,
  plastic,
  paper,
  metalGlass,
  inorganicOther,
  hazardous,
}

class GuideStep {
  final String title;
  /// Multi-line text is supported. Use "\n" for line breaks.
  /// Prefer bullets "•" and conditional lines "Nếu ...:".
  final String body;
  final int points;

  /// Asset ảnh minh hoạ cho bước này (vd: 'assets/images/organic_step1.png').
  /// Nếu null, UI sẽ hiển thị placeholder.
  final String? imageAsset;

  const GuideStep({
    required this.title,
    required this.body,
    this.points = 1,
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
}

WasteCategory categoryForKey(String key) {
  switch (key) {
    case 'organic':
      return WasteCategory.organic;
    case 'plastic':
      return WasteCategory.plastic;
    case 'paper':
      return WasteCategory.paper;
    case 'metal_glass':
      return WasteCategory.metalGlass;
    case 'inorganic_other':
      return WasteCategory.inorganicOther;
    case 'hazardous':
    default:
      return WasteCategory.hazardous;
  }
}

WasteGuide guideForKey(String key) {
  return switch (categoryForKey(key)) {
    WasteCategory.organic => kOrganicGuide,
    WasteCategory.plastic => kPlasticGuide,
    WasteCategory.paper => kPaperGuide,
    WasteCategory.metalGlass => kMetalGlassGuide,
    WasteCategory.inorganicOther => kInorganicOtherGuide,
    WasteCategory.hazardous => kHazardousGuide,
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
  summary: 'Tách riêng – loại bỏ bớt nước – đóng gói kín. Mục tiêu: giảm mùi, giảm nước rỉ và giữ vệ sinh khi thu gom.',
  includes: [
    'Thức ăn thừa',
    'Vỏ trái cây',
    'Rau củ hỏng',
    'Lá cây',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách riêng',
      body: 'Gom rác hữu cơ vào một túi/thùng riêng.'
          'Không để lẫn với rác tái chế (nhựa/giấy/kim loại & thủy tinh) hay rác nguy hại.',
      points: 2,
      imageAsset: 'assets/images/organic_step1.png',
    ),
    GuideStep(
      title: 'Bước 2: lọi bỏ nước – giảm mùi',
      body: 'Nếu rác nhiều nước (canh, nước sốt, trái cây ướt): hãy chắt bỏ nước hoặc để ráo trước khi cho vào túi.'
          'Nếu rác ít nước: vẫn nên để ráo nhanh, rồi buộc kín để hạn chế mùi.',
      points: 3,
      imageAsset: 'assets/images/organic_step2.png',
    ),
    GuideStep(
      title: 'Bước 3: Đóng gói kín, ưu tiên túi thân thiện',
      body: 'Buộc chặt miệng túi.'
          'Nếu có điều kiện, dùng túi phân hủy sinh học để giảm rác nhựa phát sinh.',
      points: 2,
      imageAsset: 'assets/images/organic_step3.png',
    ),
    // Gộp bước cuối để khớp 4 ảnh minh hoạ
    GuideStep(
      title: 'Bước 4: Đưa ra thu gom đúng lịch (hoặc ủ compost)',
      body: 'Mang ra điểm tập kết theo lịch xe rác sinh hoạt tại khu vực.'
          'Tránh để rác hữu cơ trong nhà quá lâu.'
          'Tuỳ chọn: Nếu nhà có sân vườn hoặc thùng ủ, bạn có thể ủ compost để làm phân bón.',
      points: 3,
      imageAsset: 'assets/images/organic_step4.png',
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
      body: 'Đổ hết chất lỏng, gạt bỏ phần thức ăn còn sót trong chai/hộp.'
          'Việc này giúp rác nhựa bớt mùi và dễ được tái chế hơn.',
      points: 2,
      imageAsset: 'assets/images/plastic_step1.png',
    ),
    GuideStep(
      title: 'Bước 2: Tráng sơ và để khô',
      body: 'Nếu nhựa dính đồ ăn/đồ uống: tráng nhanh bằng nước sạch.'
          'Sau đó: để khô trước khi gom (nhựa ẩm dễ gây mốc và hay bị loại khỏi dòng tái chế).',
      points: 3,
      imageAsset: 'assets/images/plastic_step2.png',
    ),
    GuideStep(
      title: 'Bước 3: Giảm thể tích',
      body: 'Nhựa mềm (túi nilon, màng bọc, bao bì mềm): gấp/cuộn gọn, có thể gom vào 1 túi lớn rồi buộc miệng.'
          'Chai nhựa (chai nước, chai dầu gội…): bóp/ép bẹp để giảm thể tích.'
          'Hộp/khay nhựa cứng: xếp chồng hoặc lồng vào nhau cho gọn.',
      points: 3,
      imageAsset: 'assets/images/plastic_step3.png',
    ),
    // Gộp bước cuối để khớp 4 ảnh minh hoạ
    GuideStep(
      title: 'Bước 4: Đưa ra thu gom đúng lịch',
      body: 'Ưu tiên mang đến điểm tập kết theo lịch xe rác sinh hoạt tại khu vực.'
          'Nếu khu vực có thùng “rác tái chế”, hãy bỏ đúng thùng.'
          'Nhựa càng khô và sạch, khả năng được tái chế càng cao.',
      points: 3,
      imageAsset: 'assets/images/plastic_step4.png',
    ),
  ],
);


const kPaperGuide = WasteGuide(
  id: 'guide_paper_v2',
  category: WasteCategory.paper,
  title: 'Rác giấy (Paper)',
  summary: 'Giữ giấy khô – phẳng – sạch. Mục tiêu: tránh ẩm/mốc làm hỏng cả bó giấy.',
  includes: [
    'Giấy báo, giấy văn phòng',
    'Bìa carton, thùng carton',
    'Hộp giấy, giấy gói',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách giấy khỏi rác ướt',
      body: 'Giấy nên để riêng, tránh lẫn với rác hữu cơ hoặc chai lọ còn nước.',
      points: 2,
      imageAsset: 'assets/images/paper_step1.png',
    ),
    GuideStep(
      title: 'Bước 2: Lọc giấy “có thể tái chế”',
      body: 'Giấy khô, sạch: giữ lại để tái chế.'
          'Giấy dính dầu mỡ / mốc / ướt nát: thường khó tái chế → để chung với rác vô cơ khác.',
      points: 3,
      imageAsset: 'assets/images/paper_step2.png',
    ),
    GuideStep(
      title: 'Bước 3: Làm phẳng và xếp gọn',
      body: 'Carton: gập phẳng.'
          'Giấy vụn: gom gọn vào túi/bao sạch.',
      points: 2,
      imageAsset: 'assets/images/paper_step3.png',
    ),
    // Gộp bước cuối để khớp 4 ảnh minh hoạ
    GuideStep(
      title: 'Bước 4: Giữ khô đến lúc giao và gom lại để tái chế',
      body: 'Cất ở nơi khô ráo, tránh mưa/ẩm.'
          'Có thể buộc thành bó để dễ mang và dễ cân/thu mua.'
          'bỏ vào thùng “tái chế” nếu khu vực có.',
      points: 3,
      imageAsset: 'assets/images/paper_step4.png',
    ),
  ],
);


const kMetalGlassGuide = WasteGuide(
  id: 'guide_metal_glass_v2',
  category: WasteCategory.metalGlass,
  title: 'Kim loại & Thủy tinh (Metal/Glass)',
  summary: 'Sạch – khô – an toàn. Mục tiêu: tránh đứt tay và tăng khả năng tái chế.',
  includes: [
    'Lon kim loại, hộp thiếc',
    'Chai/lọ thủy tinh',
    'Dao kéo hỏng, đồ kim loại nhỏ',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Làm rỗng và tráng sơ',
      body: 'Đổ hết chất lỏng bên trong, tráng nhanh nếu có cặn bẩn bám lại.',
      points: 2,
      imageAsset: 'assets/images/metal_glass_step1.png',
    ),
    GuideStep(
      title: 'Bước 2: Để khô trước khi gom',
      body: 'Để ráo giúp giảm mùi và tránh rò rỉ trong quá trình vận chuyển.',
      points: 2,
      imageAsset: 'assets/images/metal_glass_step2.png',
    ),
    GuideStep(
      title: 'Bước 3: Giảm thể tích theo từng trường hợp',
      body: 'Lon kim loại: bóp/ép bẹp để giảm thể tích.\n'
          'Chai/lọ thủy tinh còn nguyên: xếp gọn, để riêng để hạn chế va đập.\n'
          'Thủy tinh vỡ / đồ sắc nhọn (dao kéo…): bọc nhiều lớp giấy/vải dày, dán băng keo chắc chắn.',
      points: 3,
      imageAsset: 'assets/images/metal_glass_step3.png',
    ),
    GuideStep(
      title: 'Bước 4: Gắn cảnh báo an toàn',
      body: 'Với đồ vỡ/nhọn, ghi chú “Dễ vỡ/Đứt tay” để người thu gom chú ý.',
      points: 2,
      imageAsset: 'assets/images/metal_glass_step5.png',
    ),
    GuideStep(
      title: 'Bước 5: Gom lại để tái chế',
      body: 'Để vào thùng “tái chế” nếu khu vực có.',
      points: 1,
      imageAsset: 'assets/images/metal_glass_step6.png',
    ),
  ],
);

const kInorganicOtherGuide = WasteGuide(
  id: 'guide_inorganic_other_v2',
  category: WasteCategory.inorganicOther,
  title: 'Rác vô cơ khác (Inorganic Other)',
  summary: 'Nhóm khó tái chế/không phân huỷ. Mục tiêu: phân biệt đúng “rác vô cơ” và “xà bần”.',
  includes: [
    'Xốp, cao su',
    'Sành sứ vỡ',
    'Gạch đá, xà bần xây dựng',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tách khỏi hữu cơ và tái chế',
      body: 'Nhóm này đa phần khó tái chế.\n'
          'Tách riêng để không “làm bẩn” rác tái chế.',
      points: 2,
      imageAsset: 'assets/images/other_step1.png',
    ),
    // GuideStep(
    //   title: 'Bước 2: Nhận diện nhanh loại vô cơ',
    //   body: 'Đồ nhỏ/lặt vặt (xốp, cao su, sành sứ ít): xử lý như “rác còn lại”.\n'
    //       'Khối lượng lớn (gạch đá, xà bần): xử lý riêng theo rác xây dựng.',
    //   points: 3,
    //   imageAsset: 'assets/images/other_step2.png',
    // ),
    GuideStep(
      title: 'Bước 2: Đóng gói an toàn',
      body: 'Đồ nhỏ: cho vào túi rác còn lại và buộc kín.\n'
          'Nếu có cạnh sắc/vỡ: bọc thêm giấy dày để tránh rách túi.',
      points: 2,
      imageAsset: 'assets/images/other_step3.png',
    ),
    GuideStep(
      title: 'Bước 3: Đưa đi đúng nơi thu gom',
      body: 'Xà bần/gạch đá nhiều: không bỏ vào thùng rác sinh hoạt — hãy thuê dịch vụ chở xà bần.'
          'Rác còn lại: theo xe rác sinh hoạt.\n',
      points: 2,
      imageAsset: 'assets/images/other_step4.png',
    ),
  ],
);

const kHazardousGuide = WasteGuide(
  id: 'guide_hazardous_v2',
  category: WasteCategory.hazardous,
  title: 'Rác nguy hại (Hazardous) — Cực kỳ quan trọng',
  summary: 'Tách riêng – đóng gói an toàn – mang đến nơi tiếp nhận. Mục tiêu: tránh độc hại, cháy nổ và thương tích.',
  includes: [
    'Pin, bóng đèn',
    'Kim tiêm/đồ sắc nhọn',
    'Hóa chất, bình xịt',
  ],
  steps: [
    GuideStep(
      title: 'Bước 1: Tuyệt đối tách riêng',
      body: 'Không bỏ chung với rác sinh hoạt thường.\n'
          'Việc trộn lẫn có thể gây nhiễm độc đất/nước hoặc cháy nổ xe rác.',
      points: 3,
      imageAsset: 'assets/images/hazardous_step1.png',
    ),
    GuideStep(
      title: 'Bước 2: Giữ nguyên trạng — không đập, không khui',
      body: 'Pin, bóng đèn, bình xịt… tuyệt đối không đập vỡ hay chọc thủng.',
      points: 2,
      imageAsset: 'assets/images/hazardous_step2.png',
    ),
    GuideStep(
      title: 'Bước 3: Đóng gói theo từng tình huống',
      body: 'Pin/bóng đèn: cho vào hộp khô ráo có nắp (nhựa hoặc thủy tinh).\n'
          'Kim tiêm/đồ nhọn: cho vào hộp cứng có nắp (chai nhựa dày/hộp nhựa), không để lộ đầu nhọn.\n'
          'Hóa chất/bình xịt: để nguyên vỏ, đặt trong túi/hộp chắc chắn, tránh nhiệt và va đập.',
      points: 3,
      imageAsset: 'assets/images/hazardous_step3.png',
    ),
    GuideStep(
      title: 'Bước 4: Dán nhãn cảnh báo',
      body: 'Ghi rõ “RÁC NGUY HẠI” để tránh người khác mở nhầm hoặc xử lý sai.',
      points: 1,
      imageAsset: 'assets/images/hazardous_step4.png',
    ),
    GuideStep(
      title: 'Bước 5: Cất tạm an toàn',
      body: 'Đặt xa tầm tay trẻ em, xa nguồn nhiệt, tránh nơi ẩm ướt.',
      points: 2,
      imageAsset: 'assets/images/hazardous_step5.png',
    ),
    GuideStep(
      title: 'Bước 6: Mang tới điểm tiếp nhận phù hợp',
      body: 'Ưu tiên mang đến điểm tiếp nhận rác nguy hại/điện tử khi có điều kiện.\n'
          'Không đổ bừa ra môi trường.',
      points: 3,
      imageAsset: 'assets/images/hazardous_step6.png',
    ),
  ],
);
