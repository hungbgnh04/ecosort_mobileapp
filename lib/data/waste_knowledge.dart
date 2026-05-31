import 'package:flutter/material.dart';

/// Knowledge Base (KB) hướng dẫn xử lý rác theo 6 lớp.
///
/// Keys: organic, plastic, paper, metal_glass, inorganic_other, hazardous
/// (khớp guideline chụp ảnh & gán nhãn dữ liệu).
class WasteInfo {
  final String key;
  final String title;
  final String subtitle;
  final bool recyclable;
  final List<String> chips;
  final List<WasteStep> steps;
  final Color accent;

  const WasteInfo({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.recyclable,
    required this.chips,
    required this.steps,
    required this.accent,
  });
}

class WasteStep {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String desc;
  final String? imageAsset;

  const WasteStep({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.desc,
    this.imageAsset,
  });
}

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

/// Tình trạng (condition) để app tinh chỉnh hướng dẫn mà không cần đổi nhãn 6 nhóm.
///
/// Lưu ý: Đây KHÔNG phải nhãn mới của model. Model vẫn chỉ trả 6 keys:
/// organic, plastic, paper, metal_glass, inorganic_other, hazardous.
/// Condition chỉ dùng để chọn nội dung hướng dẫn phù hợp hơn.
class WasteCondition {
  /// "auto" nghĩa là app tự suy luận (hoặc chưa tinh chỉnh).
  /// Với plastic/paper/... thì các field tương ứng sẽ được dùng.
  final String form; // auto|soft|hard
  final String cleanliness; // auto|dirty|clean
  final String compressible; // auto|yes|no (chỉ meaningful khi plastic + hard)

  final String wetness; // auto|wet|dry (organic)
  final String kind; // auto|food|yard (organic)

  final String dryness; // auto|wet|dry (paper)
  final String stain; // auto|oily|clean (paper)
  final String thickness; // auto|thin|thick (paper)

  final String intactness; // auto|intact|broken (metal_glass)
  final String materialHint; // auto|metal|glass (metal_glass)

  final String hazardType; // auto|battery|bulb|sharp_medical|chemical|aerosol
  final String leaking; // auto|normal|leaking

  const WasteCondition({
    this.form = 'auto',
    this.cleanliness = 'auto',
    this.compressible = 'auto',
    this.wetness = 'auto',
    this.kind = 'auto',
    this.dryness = 'auto',
    this.stain = 'auto',
    this.thickness = 'auto',
    this.intactness = 'auto',
    this.materialHint = 'auto',
    this.hazardType = 'auto',
    this.leaking = 'auto',
  });

  bool get isDefaultAuto {
    // Chỉ cần 1 field khác auto là coi như đã tinh chỉnh.
    return form == 'auto' &&
        cleanliness == 'auto' &&
        compressible == 'auto' &&
        wetness == 'auto' &&
        kind == 'auto' &&
        dryness == 'auto' &&
        stain == 'auto' &&
        thickness == 'auto' &&
        intactness == 'auto' &&
        materialHint == 'auto' &&
        hazardType == 'auto' &&
        leaking == 'auto';
  }

  WasteCondition copyWith({
    String? form,
    String? cleanliness,
    String? compressible,
    String? wetness,
    String? kind,
    String? dryness,
    String? stain,
    String? thickness,
    String? intactness,
    String? materialHint,
    String? hazardType,
    String? leaking,
  }) {
    return WasteCondition(
      form: form ?? this.form,
      cleanliness: cleanliness ?? this.cleanliness,
      compressible: compressible ?? this.compressible,
      wetness: wetness ?? this.wetness,
      kind: kind ?? this.kind,
      dryness: dryness ?? this.dryness,
      stain: stain ?? this.stain,
      thickness: thickness ?? this.thickness,
      intactness: intactness ?? this.intactness,
      materialHint: materialHint ?? this.materialHint,
      hazardType: hazardType ?? this.hazardType,
      leaking: leaking ?? this.leaking,
    );
  }
}

/// Hướng dẫn nhanh (chung cho cả nhóm) để hiển thị ngay sau khi quét.
/// 3 bullet ngắn, không gộp sai ngữ cảnh.
final Map<String, List<String>> kQuickGuide = {
  'hazardous': const [
    'Không cầm tay trần; tránh làm vỡ hoặc rò rỉ.',
    'Đựng riêng, dán nhãn “nguy hại”.',
    'Mang tới điểm tiếp nhận rác nguy hại.',
  ],
  'metal': const [
    'Tách kim loại sạch khỏi phụ tùng dính dầu, bụi phanh hoặc cạnh sắc.',
    'Bu lông, ốc vít, vòng bi, phanh và chi tiết máy cần gom riêng trong hộp/túi dày.',
    'Chuyển đến thùng phế liệu kim loại, cơ sở thu mua hoặc điểm tiếp nhận phù hợp.',
  ],
  'organic': const [
    'Tách đồ ăn thừa, vỏ trái cây, lá cây khỏi bao bì, nhựa và kim loại.',
    'Đổ bớt nước, buộc kín để giảm mùi và nước rỉ.',
    'Rác dính dầu nhớt hoặc hóa chất phải chuyển sang khu rác nguy hại.',
  ],
  'paper_carton': const [
    'Chỉ gom giấy/thùng carton còn khô và sạch.',
    'Bỏ nilon, xốp, băng keo lớn và vật kim loại ra trước.',
    'Giấy dính dầu nhớt hoặc hóa chất phải để riêng.',
  ],
  'plastic': const [
    'Tách nhựa sạch khỏi can/chai dầu nhớt và nhựa dính hóa chất.',
    'Chai/ly nhựa sạch: đổ hết nước, để ráo, ép hoặc xếp gọn.',
    'Can/chai dầu nhớt phải chuyển sang rác nguy hại, không gom tái chế nhựa.',
  ],
  'rubber_tire': const [
    'Không bỏ lốp, săm, ống cao su vào thùng rác sinh hoạt.',
    'Tách dầu nhớt, kim loại, nước đọng và bùn đất trước khi gom.',
    'Chuyển về gara, điểm thu hồi lốp/cao su kỹ thuật hoặc cơ sở tái chế.',
  ],
};

List<String> quickGuideForKey(String key) =>
    kQuickGuide[key] ?? kQuickGuide['rubber_tire']!;

List<WasteGuidePreset> presetsForKey(String key) {
  switch (key) {
    case 'plastic':
      return const [
        WasteGuidePreset(
          id: 'plastic_oil_container',
          label: 'Can/chai dầu nhớt',
          subtitle: 'Vỏ can dầu, chai phụ gia - xử lý như rác nguy hại',
          condition: WasteCondition(
            form: 'hard',
            cleanliness: 'dirty',
            compressible: 'no',
            materialHint: 'oil_container',
          ),
        ),
        WasteGuidePreset(
          id: 'plastic_body_panel',
          label: 'Nhựa xe',
          subtitle: 'Cản xe, ốp nội thất, vỏ đèn bằng nhựa',
          condition: WasteCondition(
            form: 'hard',
            cleanliness: 'clean',
            compressible: 'no',
            materialHint: 'body_panel',
          ),
        ),
        WasteGuidePreset(
          id: 'plastic_passenger_bottle',
          label: 'Chai nhựa đi đường',
          subtitle: 'Chai nước suối, chai trà, ly nhựa của hành khách/tài xế',
          condition: WasteCondition(
            form: 'hard',
            cleanliness: 'dirty',
            compressible: 'yes',
            materialHint: 'passenger_bottle',
          ),
        ),
        WasteGuidePreset(
          id: 'plastic_packaging',
          label: 'Bao bì phụ tùng',
          subtitle: 'Màng bọc, túi nilon, xốp/bao gói phụ tùng',
          condition: WasteCondition(
            form: 'soft',
            cleanliness: 'clean',
            materialHint: 'parts_packaging',
          ),
        ),
      ];
    case 'paper_carton':
      return const [
        WasteGuidePreset(
          id: 'paper_parts_carton',
          label: 'Thùng phụ tùng',
          subtitle: 'Thùng carton đựng phụ tùng, linh kiện, hàng giao nhận',
          condition: WasteCondition(
            dryness: 'dry',
            stain: 'clean',
            thickness: 'thick',
            materialHint: 'parts_carton',
          ),
        ),
        WasteGuidePreset(
          id: 'paper_service_doc',
          label: 'Giấy tờ / vé',
          subtitle: 'Vé xe, hóa đơn, phiếu sửa chữa, giấy hướng dẫn',
          condition: WasteCondition(
            dryness: 'dry',
            stain: 'clean',
            thickness: 'thin',
            materialHint: 'service_doc',
          ),
        ),
        WasteGuidePreset(
          id: 'paper_oily',
          label: 'Giấy dính dầu',
          subtitle: 'Giấy lau, bìa carton dính dầu nhớt hoặc hóa chất',
          condition: WasteCondition(
            dryness: 'wet',
            stain: 'oily',
            thickness: 'thin',
            materialHint: 'oily_paper',
          ),
        ),
      ];
    case 'metal':
      return const [
        WasteGuidePreset(
          id: 'metal_engine_part',
          label: 'Chi tiết máy / phanh',
          subtitle:
              'Piston, trục, vỏ hộp số, đĩa phanh, má phanh, cụm kim loại',
          condition: WasteCondition(
            intactness: 'broken',
            materialHint: 'engine_part',
          ),
        ),
        WasteGuidePreset(
          id: 'metal_can',
          label: 'Lon đồ uống',
          subtitle: 'Lon nước, lon bia, vỏ hộp kim loại của người đi đường',
          condition: WasteCondition(
            intactness: 'intact',
            materialHint: 'beverage_can',
          ),
        ),
        WasteGuidePreset(
          id: 'metal_fastener',
          label: 'Bu lông / ốc vít / vòng bi',
          subtitle: 'Bu lông, ốc vít, vòng đệm, vòng bi, phế liệu nhỏ',
          condition: WasteCondition(
            intactness: 'intact',
            materialHint: 'fastener',
          ),
        ),
      ];
    case 'organic':
      return const [
        WasteGuidePreset(
          id: 'organic_passenger_food',
          label: 'Đồ ăn thừa',
          subtitle: 'Cơm, bánh, đồ ăn thừa trên xe/bến xe',
          condition: WasteCondition(
            wetness: 'wet',
            kind: 'food',
            materialHint: 'passenger_food',
          ),
        ),
        WasteGuidePreset(
          id: 'organic_fruit_peel',
          label: 'Vỏ trái cây / đồ khô',
          subtitle: 'Vỏ trái cây, bánh mì, đồ ăn khô ít nước',
          condition: WasteCondition(
            wetness: 'dry',
            kind: 'food',
            materialHint: 'fruit_peel',
          ),
        ),
        WasteGuidePreset(
          id: 'organic_station_yard',
          label: 'Lá cây / bùn đất',
          subtitle: 'Lá cây, cỏ, bùn đất khi quét dọn xe/bến xe',
          condition: WasteCondition(
            wetness: 'dry',
            kind: 'yard',
            materialHint: 'station_yard',
          ),
        ),
        WasteGuidePreset(
          id: 'organic_contaminated',
          label: 'Dính dầu/hóa chất',
          subtitle: 'Đồ ăn, lá cây, bùn đất bị dính dầu nhớt/hóa chất',
          condition: WasteCondition(
            wetness: 'wet',
            kind: 'food',
            materialHint: 'contaminated_organic',
          ),
        ),
      ];
    case 'hazardous':
      return const [
        WasteGuidePreset(
          id: 'hazard_battery',
          label: 'Ắc quy / pin xe',
          subtitle: 'Ắc quy chì-axit, pin xe điện, module pin',
          condition: WasteCondition(
            hazardType: 'battery',
            leaking: 'normal',
            materialHint: 'vehicle_battery',
          ),
        ),
        WasteGuidePreset(
          id: 'hazard_used_oil',
          label: 'Dầu nhớt thải',
          subtitle: 'Dầu động cơ, dầu phanh, dầu hộp số, dung môi',
          condition: WasteCondition(
            hazardType: 'chemical',
            leaking: 'normal',
            materialHint: 'used_oil',
          ),
        ),
        WasteGuidePreset(
          id: 'hazard_oil_filter',
          label: 'Lọc dầu / giẻ lau',
          subtitle: 'Lọc dầu, giẻ lau dính dầu, vật liệu thấm dầu',
          condition: WasteCondition(
            hazardType: 'chemical',
            leaking: 'normal',
            materialHint: 'oil_filter',
          ),
        ),
        WasteGuidePreset(
          id: 'hazard_aerosol',
          label: 'Bình xịt',
          subtitle: 'Bình sơn, bình vệ sinh phanh, bình khí nén',
          condition: WasteCondition(
            hazardType: 'aerosol',
            leaking: 'normal',
            materialHint: 'aerosol_can',
          ),
        ),
      ];
    case 'rubber_tire':
      return const [
        WasteGuidePreset(
          id: 'rubber_tire',
          label: 'Lốp xe',
          subtitle: 'Lốp xe đạp, xe máy, ô tô, xe tải',
          condition: WasteCondition(materialHint: 'tire'),
        ),
        WasteGuidePreset(
          id: 'rubber_inner_tube',
          label: 'Săm / ruột xe',
          subtitle: 'Săm xe, ruột lốp, miếng vá cao su',
          condition: WasteCondition(materialHint: 'inner_tube'),
        ),
        WasteGuidePreset(
          id: 'rubber_hose',
          label: 'Ống / gioăng cao su',
          subtitle: 'Ống dẫn, gioăng, cao su chân máy, cao su chặn',
          condition: WasteCondition(materialHint: 'hose'),
        ),
        WasteGuidePreset(
          id: 'rubber_belt',
          label: 'Dây curoa',
          subtitle: 'Dây curoa, dây truyền động, cao su cốt sợi',
          condition: WasteCondition(materialHint: 'belt'),
        ),
        WasteGuidePreset(
          id: 'rubber_contaminated',
          label: 'Cao su dính dầu',
          subtitle: 'Lốp/cao su dính dầu nhớt, xăng, hóa chất',
          condition: WasteCondition(materialHint: 'contaminated_rubber'),
        ),
      ];
    default:
      return const [];
  }
}

PersonalizedWasteGuide personalizedGuideFor(
  String key,
  WasteCondition condition, {
  String? presetLabel,
}) {
  return PersonalizedWasteGuide(
    title: _personalizedTitleFor(key, condition, presetLabel: presetLabel),
    summary: _personalizedSummaryFor(key, condition, presetLabel: presetLabel),
    recommendedBin: _recommendedBinFor(key, condition),
    warnings: _warningsFor(key, condition),
    steps: buildDetailedSteps(key, condition),
  );
}

String _personalizedTitleFor(
  String key,
  WasteCondition c, {
  String? presetLabel,
}) {
  if (presetLabel != null && presetLabel.trim().isNotEmpty) {
    return 'Hướng dẫn cho $presetLabel';
  }

  switch (key) {
    case 'plastic':
      if (c.materialHint == 'oil_container')
        return 'Hướng dẫn cho can/chai dầu nhớt';
      if (c.materialHint == 'body_panel')
        return 'Hướng dẫn cho nhựa xe / ốp nội thất';
      if (c.materialHint == 'parts_packaging')
        return 'Hướng dẫn cho bao bì phụ tùng';
      if (c.materialHint == 'passenger_bottle')
        return 'Hướng dẫn cho chai/ly nhựa đi đường';
      if (c.form == 'soft') return 'Hướng dẫn cho túi nilon / bao bì mềm';
      if (c.form == 'hard' && c.compressible == 'yes')
        return 'Hướng dẫn cho chai nhựa';
      if (c.form == 'hard') return 'Hướng dẫn cho hộp/ly nhựa';
      return 'Hướng dẫn cho rác nhựa';
    case 'paper_carton':
      if (c.materialHint == 'parts_carton')
        return 'Hướng dẫn cho thùng carton phụ tùng';
      if (c.materialHint == 'service_doc')
        return 'Hướng dẫn cho giấy tờ / vé xe';
      if (c.materialHint == 'oily_paper' || c.stain == 'oily')
        return 'Hướng dẫn cho giấy dính dầu';
      if (c.thickness == 'thick') return 'Hướng dẫn cho thùng carton';
      return 'Hướng dẫn cho giấy / thùng carton';
    case 'metal':
      if (c.materialHint == 'engine_part')
        return 'Hướng dẫn cho chi tiết máy / phanh';
      if (c.materialHint == 'beverage_can') return 'Hướng dẫn cho lon đồ uống';
      if (c.materialHint == 'fastener')
        return 'Hướng dẫn cho bu lông / ốc vít / vòng bi';
      return 'Hướng dẫn cho kim loại';
    case 'organic':
      if (c.materialHint == 'passenger_food') return 'Hướng dẫn cho đồ ăn thừa';
      if (c.materialHint == 'fruit_peel')
        return 'Hướng dẫn cho vỏ trái cây / đồ khô';
      if (c.materialHint == 'station_yard')
        return 'Hướng dẫn cho lá cây / bùn đất';
      if (c.materialHint == 'contaminated_organic')
        return 'Hướng dẫn cho rác dính dầu/hóa chất';
      return 'Hướng dẫn cho rác hữu cơ';
    case 'hazardous':
      if (c.materialHint == 'vehicle_battery')
        return 'Hướng dẫn cho ắc quy / pin xe';
      if (c.materialHint == 'used_oil') return 'Hướng dẫn cho dầu nhớt thải';
      if (c.materialHint == 'oil_filter')
        return 'Hướng dẫn cho lọc dầu / giẻ lau dính dầu';
      if (c.materialHint == 'aerosol_can')
        return 'Hướng dẫn cho bình xịt / bình áp suất';
      return 'Hướng dẫn cho rác nguy hại';
    case 'rubber_tire':
      if (c.materialHint == 'tire') return 'Hướng dẫn cho lốp xe';
      if (c.materialHint == 'inner_tube') return 'Hướng dẫn cho săm / ruột xe';
      if (c.materialHint == 'hose') return 'Hướng dẫn cho ống/gioăng cao su';
      if (c.materialHint == 'belt') return 'Hướng dẫn cho dây curoa';
      if (c.materialHint == 'contaminated_rubber')
        return 'Hướng dẫn cho cao su dính dầu';
      return 'Hướng dẫn cho cao su / lốp xe';
    default:
      return 'Hướng dẫn xử lý rác';
  }
}

String _personalizedSummaryFor(
  String key,
  WasteCondition c, {
  String? presetLabel,
}) {
  switch (key) {
    case 'hazardous':
      if (c.materialHint == 'vehicle_battery') {
        return 'Ắc quy và pin xe có nguy cơ rò rỉ, chập điện hoặc cháy nổ. Cần giữ thẳng đứng, cách ly cực điện và bàn giao đúng điểm tiếp nhận.';
      }
      if (c.materialHint == 'used_oil') {
        return 'Dầu nhớt thải, dầu phanh và dung môi là rác nguy hại. Cần chứa kín, dán nhãn và bàn giao cho khu lưu chứa hoặc đơn vị xử lý phù hợp.';
      }
      if (c.materialHint == 'oil_filter') {
        return 'Lọc dầu, giẻ lau và vật liệu thấm dầu phải đi theo nhóm chất thải nguy hại vì còn dầu/hợp chất bám dính.';
      }
      if (c.materialHint == 'aerosol_can') {
        return 'Bình xịt sơn, bình vệ sinh phanh và bình khí nén có áp suất, không được đâm thủng, đốt hoặc để gần nguồn nhiệt.';
      }
      return 'Rác nguy hại cần tách riêng, đóng gói an toàn, dán nhãn rõ và đưa đến điểm tiếp nhận chuyên dụng.';
    case 'plastic':
      if (c.materialHint == 'oil_container') {
        return 'Can dầu nhớt, chai phụ gia và bao bì nhựa dính dầu phải xử lý như rác nguy hại, không bỏ vào thùng nhựa tái chế.';
      }
      if (c.materialHint == 'passenger_bottle') {
        return 'Chai nước, chai trà, ly nhựa phát sinh trên xe/bến xe cần đổ hết nước, gạt đồ ăn thừa, để ráo rồi đưa vào thùng nhựa tái chế.';
      }
      if (c.materialHint == 'body_panel') {
        return 'Cản xe, ốp nhựa và vỏ đèn cần tháo bớt kim loại, dây điện, kính hoặc đèn trước khi gom theo nhóm nhựa phụ tùng.';
      }
      if (c.materialHint == 'parts_packaging') {
        return 'Bao bì phụ tùng cần tách khỏi giấy carton, ốc vít và dầu nhớt. Giữ khô, gom gọn để dễ thu hồi.';
      }
      return 'Rác nhựa cần được tách theo tình trạng: nhựa sạch để tái chế; can/chai dầu nhớt hoặc nhựa dính hóa chất đưa sang rác nguy hại.';
    case 'paper_carton':
      if (c.materialHint == 'parts_carton') {
        return 'Thùng carton đựng phụ tùng có thể tái chế nếu còn khô, không dính dầu nhớt và đã lấy hết nilon, xốp, băng keo lớn, ốc vít hoặc mảnh kim loại bên trong.';
      }
      if (c.materialHint == 'service_doc') {
        return 'Vé xe, hóa đơn, phiếu sửa chữa và giấy hướng dẫn nên để khô, gom gọn. Nếu có thông tin cá nhân hoặc thông tin xe, nên xé hoặc che trước khi bỏ.';
      }
      if (c.materialHint == 'oily_paper' || c.stain == 'oily') {
        return 'Giấy lau, bìa carton hoặc giấy lót hàng đã dính dầu nhớt, xăng hay hóa chất thì không bỏ chung với giấy sạch.';
      }
      return 'Giấy chỉ nên gom tái chế khi còn khô, sạch, không dính dầu nhớt, đồ ăn, hóa chất hoặc nước mưa.';
    case 'metal':
      if (c.materialHint == 'engine_part') {
        return 'Chi tiết máy, cụm phanh và đĩa thắng chỉ nên đưa vào nhóm kim loại sau khi tách dầu, tháo vật liệu lẫn và đóng gói an toàn.';
      }
      if (c.materialHint == 'beverage_can') {
        return 'Lon đồ uống của người tham gia giao thông nên được đổ hết chất lỏng, làm sạch tối thiểu và ép gọn trước khi đưa vào thùng tái chế kim loại.';
      }
      if (c.materialHint == 'fastener') {
        return 'Bu lông, ốc vít, vòng bi và vật kim loại nhỏ cần gom vào hộp/túi dày để không rơi thất lạc khi vận chuyển.';
      }
      return 'Kim loại cần được tách riêng, xử lý cạnh sắc và chuyển đến thùng phế liệu hoặc cơ sở thu mua phù hợp.';
    case 'organic':
      if (c.materialHint == 'passenger_food') {
        return 'Đồ ăn thừa trên xe, bến xe hoặc trạm dừng nghỉ cần bỏ bao bì ra trước, đổ bớt nước và đóng kín sớm để giảm mùi.';
      }
      if (c.materialHint == 'contaminated_organic') {
        return 'Đồ ăn, lá cây hoặc bùn đất đã dính dầu nhớt, xăng, nước rửa xe hoặc hóa chất thì không bỏ vào thùng rác đồ ăn/lá cây.';
      }
      return 'Rác hữu cơ nên tách riêng khỏi nhựa, giấy và kim loại để tránh làm bẩn nhóm tái chế.';
    case 'rubber_tire':
      if (c.materialHint == 'contaminated_rubber') {
        return 'Cao su hoặc lốp dính dầu nhớt, xăng, dung môi hay hóa chất không đưa vào dòng cao su tái chế sạch.';
      }
      return 'Cao su và lốp xe không bỏ vào rác sinh hoạt. Cần tách nước đọng, dầu nhớt, kim loại rồi đưa đến điểm tiếp nhận chuyên dụng.';
    default:
      return presetLabel ??
          'Hướng dẫn đã được tối ưu theo tình trạng vật phẩm.';
  }
}

String _recommendedBinFor(String key, WasteCondition c) {
  switch (key) {
    case 'hazardous':
      if (c.materialHint == 'vehicle_battery')
        return 'Khu lưu chứa ắc quy/pin xe hoặc điểm tiếp nhận pin - ắc quy';
      if (c.materialHint == 'used_oil' || c.materialHint == 'oil_filter')
        return 'Khu lưu chứa chất thải nguy hại của gara/trạm bảo dưỡng';
      if (c.materialHint == 'aerosol_can')
        return 'Khu lưu chứa bình áp suất/bình xịt nguy hại';
      return 'Điểm tiếp nhận rác nguy hại / rác điện tử';
    case 'plastic':
      if (c.materialHint == 'oil_container')
        return 'Khu rác nguy hại / điểm tiếp nhận bao bì dính dầu';
      if (c.materialHint == 'body_panel')
        return 'Điểm tiếp nhận nhựa phụ tùng / gara / cơ sở thu hồi nhựa kỹ thuật';
      if (c.materialHint == 'parts_packaging')
        return 'Thùng nhựa tái chế hoặc điểm tiếp nhận bao bì phụ tùng';
      if (c.materialHint == 'passenger_bottle')
        return 'Thùng tái chế nhựa tại xe, bến xe hoặc trạm dừng nghỉ';
      return 'Thùng tái chế nhựa hoặc điểm tiếp nhận bao bì';
    case 'paper_carton':
      if (c.materialHint == 'oily_paper' || c.stain == 'oily')
        return 'Túi/thùng riêng cho giấy dính dầu hoặc khu rác nguy hại';
      return 'Thùng giấy tái chế / điểm tiếp nhận giấy';
    case 'metal':
      if (c.materialHint == 'beverage_can')
        return 'Thùng tái chế kim loại / điểm tiếp nhận rác tại trạm dừng nghỉ';
      return 'Thùng phế liệu kim loại phụ tùng / cơ sở thu mua phế liệu';
    case 'organic':
      if (c.materialHint == 'contaminated_organic')
        return 'Khu rác dính dầu/hóa chất';
      if (c.materialHint == 'station_yard')
        return 'Điểm tiếp nhận lá cây, cỏ, bùn đất sạch';
      return 'Thùng rác đồ ăn / thùng rác hữu cơ';
    case 'rubber_tire':
      if (c.materialHint == 'contaminated_rubber')
        return 'Khu rác dính dầu / khu rác nguy hại';
      return 'Gara, tiệm sửa xe, điểm thu hồi lốp hoặc điểm tiếp nhận cao su kỹ thuật';
    default:
      return 'Thùng phù hợp theo hướng dẫn địa phương';
  }
}

List<String> _warningsFor(String key, WasteCondition c) {
  switch (key) {
    case 'hazardous':
      if (c.materialHint == 'oil_filter') {
        return const [
          'Lọc dầu và giẻ lau dính dầu vẫn là chất thải nguy hại sau khi tháo khỏi xe.',
        ];
      }
      if (c.materialHint == 'used_oil') {
        return const [
          'Tuyệt đối không đổ dầu thải xuống cống, đất trống hoặc trộn với rác sinh hoạt.',
        ];
      }
      if (c.materialHint == 'vehicle_battery') {
        return const [
          'Không để hai cực chạm vào kim loại hoặc đặt chung với phế liệu kim loại.',
        ];
      }
      return const ['Không bỏ chung với rác sinh hoạt thông thường.'];
    case 'plastic':
      if (c.materialHint == 'oil_container') {
        return const [
          'Can/chai dầu nhớt phải đưa sang rác nguy hại, không đi chung với nhựa sạch.',
        ];
      }
      if (c.materialHint == 'passenger_bottle') {
        return const [
          'Không bỏ chai/ly còn đầy nước hoặc còn đồ ăn vào thùng tái chế nhựa.',
        ];
      }
      return const [];
    case 'paper_carton':
      if (c.materialHint == 'oily_paper' || c.stain == 'oily') {
        return const [
          'Không bỏ giấy dính dầu nhớt hoặc hóa chất vào thùng giấy sạch.',
        ];
      }
      return const [];
    case 'rubber_tire':
      return const ['Không đốt cao su và không để nước đọng trong lốp xe.'];
    default:
      return const [];
  }
}

/// Sinh hướng dẫn chi tiết theo nhóm + tình trạng.
List<WasteStep> buildDetailedSteps(String key, WasteCondition c) {
  switch (key) {
    case 'plastic':
      if (c.materialHint == 'oil_container') {
        return const [
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không đổ dầu thừa ra ngoài',
            desc:
                'Can/chai dầu nhớt dù đã cạn vẫn còn dầu bám bên trong. Đậy nắp lại, không súc rửa rồi đổ nước bẩn xuống cống.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Để vào nhóm rác nguy hại',
            desc:
                'Bao bì dầu nhớt không xử lý như chai nhựa uống nước. Hãy để riêng cùng dầu thải, lọc dầu, giẻ lau dính dầu.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ghi rõ loại rác',
            desc:
                'Nếu có thể, ghi “bao bì dầu nhớt” hoặc buộc riêng trong túi/hộp để nhân viên gara, bến xe hoặc điểm tiếp nhận nhận biết nhanh.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Chuyển tới khu rác nguy hại',
            desc:
                'Đưa về khu lưu chứa chất thải nguy hại của gara, trạm bảo dưỡng, cây xăng hoặc đơn vị xử lý được phép tiếp nhận.',
          ),
        ];
      }

      if (c.materialHint == 'passenger_bottle') {
        return const [
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đổ hết nước còn lại',
            desc:
                'Mở nắp và đổ hết nước, trà, cà phê hoặc nước ngọt còn trong chai/ly để không làm ướt rác tái chế khác.',
          ),
          WasteStep(
            icon: Icons.cleaning_services_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Gạt bỏ đồ ăn lẫn vào',
            desc:
                'Bỏ ống hút, khăn giấy, túi đồ ăn hoặc cặn thức ăn ra ngoài. Nếu quá bẩn, tráng nhanh rồi để ráo.',
          ),
          WasteStep(
            icon: Icons.compress,
            iconBg: Color(0xFFFFF2DE),
            title: 'Làm gọn đúng cách',
            desc:
                'Chai nhựa mỏng có thể ép gọn. Ly, hộp hoặc chai nhựa cứng thì xếp chồng/lồng vào nhau, không cố bẻ vỡ.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Bỏ vào thùng nhựa tái chế',
            desc:
                'Đưa vào thùng nhựa tái chế tại bến xe, trạm dừng, nhà chờ, trên xe hoặc điểm tiếp nhận rác tái chế gần nhất.',
          ),
        ];
      }

      if (c.materialHint == 'body_panel') {
        return const [
          WasteStep(
            icon: Icons.build_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tháo phần không phải nhựa',
            desc:
                'Gỡ ốc vít, kẹp kim loại, gioăng cao su, dây điện hoặc miếng dán lớn nếu tháo được an toàn.',
          ),
          WasteStep(
            icon: Icons.cleaning_services_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Gạt bùn đất và kiểm tra dầu mỡ',
            desc:
                'Lau bớt bùn đất. Nếu dính dầu nhớt nhiều, để riêng để xử lý như rác nhiễm dầu, không nhập chung nhựa sạch.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Không trộn với nhựa sinh hoạt',
            desc:
                'Cản xe, ốp nhựa, chắn bùn và tấm nhựa phụ tùng nên gom riêng vì thường dày, bẩn và có lẫn vật liệu khác.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Đưa về điểm tiếp nhận phụ tùng nhựa',
            desc:
                'Chuyển cho gara, trạm bảo dưỡng hoặc cơ sở tái chế nhựa kỹ thuật thay vì bỏ vào thùng nhựa thông thường.',
          ),
        ];
      }

      if (c.materialHint == 'parts_packaging') {
        return const [
          WasteStep(
            icon: Icons.layers_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách khỏi carton và phụ tùng',
            desc:
                'Bóc túi nhựa, màng bọc, xốp mỏng ra khỏi thùng carton, tem giấy và chi tiết phụ tùng.',
          ),
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Kiểm tra dầu nhớt hoặc hóa chất',
            desc:
                'Nếu bao bì dính dầu nhớt, dung môi hoặc mỡ bôi trơn nhiều, để sang nhóm rác nguy hại/nhiễm dầu.',
          ),
          WasteStep(
            icon: Icons.compress,
            iconBg: Color(0xFFFFF2DE),
            title: 'Gấp hoặc nén nhẹ cho gọn',
            desc:
                'Túi và màng bọc nên gấp/cuộn lại. Hộp nhựa cứng thì xếp chồng, không cần ép dẹt.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Đưa đúng điểm tiếp nhận nhựa',
            desc:
                'Gom cùng nhựa sạch từ kho phụ tùng hoặc khu bảo dưỡng để chuyển cho đơn vị tái chế phù hợp.',
          ),
        ];
      }

      final isSoft = c.form == 'soft';
      final isHard = c.form == 'hard';
      final compressYes = c.compressible == 'yes';
      final compressNo = c.compressible == 'no';
      final dirty = c.cleanliness == 'dirty';

      final step1 = WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: const Color(0xFFEAF2FF),
        title: dirty ? 'Tráng sạch nhanh' : 'Đảm bảo sạch/khô',
        desc: dirty
            ? 'Vì đang ở trạng thái bẩn, hãy tráng 3–5 giây để loại bỏ cặn bẩn rồi để ráo.'
            : 'Nếu đã sạch, chỉ cần để ráo/khô trước khi gom để không làm bẩn rác tái chế khác.',
      );

      WasteStep step2;
      if (isSoft) {
        step2 = const WasteStep(
          icon: Icons.layers_outlined,
          iconBg: Color(0xFFFFF2DE),
          title: 'Gấp/cuộn gọn',
          desc:
              'Nhựa mềm (túi/màng) nên gấp hoặc cuộn gọn, không cần ép dẹt như chai.',
        );
      } else if (isHard && compressNo) {
        step2 = const WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFFFF2DE),
          title: 'Xếp chồng / lồng gọn',
          desc:
              'Đồ nhựa cứng dày (cốc/hộp) thường không ép được: xếp chồng hoặc lồng gọn để tiết kiệm chỗ.',
        );
      } else if (isHard && compressYes) {
        step2 = const WasteStep(
          icon: Icons.compress,
          iconBg: Color(0xFFFFF2DE),
          title: 'Ép gọn nếu có thể',
          desc:
              'Nếu là chai mỏng ép được, ép dẹt giúp tiết kiệm diện tích lưu trữ và vận chuyển.',
        );
      } else {
        // auto/fallback
        step2 = const WasteStep(
          icon: Icons.tune,
          iconBg: Color(0xFFFFF2DE),
          title: 'Gom gọn phù hợp',
          desc:
              'Nếu là túi/màng: gấp/cuộn. Nếu là chai mỏng: có thể ép dẹt. Nếu là cốc/hộp dày: xếp chồng.',
        );
      }

      final step3 = const WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Bỏ đúng điểm tái chế',
        desc:
            'Gom vào thùng tái chế hoặc điểm tiếp nhận nhựa phù hợp tại địa phương.',
      );

      return [step1, step2, step3];

    case 'paper_carton':
      if (c.materialHint == 'parts_carton') {
        return const [
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Lấy hết phụ tùng và vật chèn',
            desc:
                'Kiểm tra trong thùng, lấy phụ tùng, túi nhựa, xốp chèn, dây rút và tem nhãn rời ra trước khi gom giấy.',
          ),
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Kiểm tra vết dầu mỡ',
            desc:
                'Phần carton dính dầu nhớt hoặc mỡ nhiều cần tách riêng, gói gọn và đưa về khu rác nhiễm dầu của gara/trạm bảo dưỡng.',
          ),
          WasteStep(
            icon: Icons.content_cut,
            iconBg: Color(0xFFFFF2DE),
            title: 'Xé bỏ phần bẩn nếu ít',
            desc:
                'Nếu chỉ bẩn một góc nhỏ, xé riêng phần bẩn; phần carton còn sạch và khô vẫn có thể gom để tái chế.',
          ),
          WasteStep(
            icon: Icons.unfold_more,
            iconBg: Color(0xFFEAF2FF),
            title: 'Gấp phẳng thùng carton',
            desc:
                'Mở đáy thùng, gấp phẳng và buộc thành bó để không chiếm chỗ tại kho phụ tùng hoặc điểm tập kết.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Chuyển tới điểm tiếp nhận giấy sạch',
            desc:
                'Chỉ đưa phần giấy/carton sạch, khô vào điểm tiếp nhận tái chế giấy. Không trộn giấy dính dầu vào bó giấy sạch.',
          ),
        ];
      }

      if (c.materialHint == 'service_doc') {
        return const [
          WasteStep(
            icon: Icons.fact_check_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách giấy còn dùng được',
            desc:
                'Phiếu sửa xe, vé xe, biên nhận và giấy văn phòng còn sạch nên gom riêng với giấy tái chế.',
          ),
          WasteStep(
            icon: Icons.privacy_tip_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Che hoặc xé thông tin riêng',
            desc:
                'Xé nhỏ phần có biển số, số điện thoại, địa chỉ, mã đơn hoặc thông tin khách hàng trước khi bỏ đi.',
          ),
          WasteStep(
            icon: Icons.remove_circle_outline,
            iconBg: Color(0xFFEAF2FF),
            title: 'Gỡ vật không phải giấy',
            desc:
                'Tháo kẹp kim loại, bìa nhựa, băng keo lớn hoặc túi nilon lẫn trong tập giấy nếu làm được nhanh.',
          ),
          WasteStep(
            icon: Icons.dry,
            iconBg: Color(0xFFF2EFFA),
            title: 'Giữ khô, không để lẫn đồ ăn',
            desc:
                'Không bỏ chung giấy sạch với ly nước, hộp cơm, khăn giấy bẩn hoặc giấy thấm dầu.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFE9F7EE),
            title: 'Gom vào thùng giấy tái chế',
            desc:
                'Xếp gọn và chuyển đến thùng giấy/carton tại văn phòng, bến xe, gara hoặc điểm tiếp nhận tái chế.',
          ),
        ];
      }

      if (c.materialHint == 'oily_paper') {
        return const [
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không trộn với giấy sạch',
            desc:
                'Giấy, khăn lau hoặc bìa dính dầu nhớt sẽ làm bẩn cả bó giấy tái chế. Hãy tách riêng ngay từ đầu.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Gói kín để tránh lem dầu',
            desc:
                'Cho vào túi/hộp riêng, đóng lại để dầu không thấm sang sàn, xe đẩy hoặc rác khác.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ghi rõ “giấy dính dầu”',
            desc:
                'Dán nhãn hoặc để trong khu có biển báo để người thu gom không nhầm với giấy tái chế.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đưa về khu rác nhiễm dầu',
            desc:
                'Chuyển cho gara, trạm bảo dưỡng hoặc đơn vị xử lý chất thải phù hợp; không bỏ vào thùng giấy tái chế.',
          ),
        ];
      }

      final oily = c.stain == 'oily';
      final wet = c.dryness == 'wet';
      final thick = c.thickness == 'thick';

      if (oily) {
        return const [
          WasteStep(
            icon: Icons.no_food_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Giấy dính dầu thường không tái chế',
            desc:
                'Nếu dính dầu/đồ ăn nhiều, giấy thường bị loại khỏi tái chế. Hãy xử lý theo rác còn lại hoặc theo hướng dẫn địa phương.',
          ),
          WasteStep(
            icon: Icons.shopping_bag_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Đóng gói gọn',
            desc: 'Gói gọn để tránh bẩn lây sang giấy sạch khác.',
          ),
          WasteStep(
            icon: Icons.delete_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Xử lý theo rác còn lại',
            desc:
                'Nếu địa phương không có điểm tiếp nhận riêng, hãy bỏ theo rác sinh hoạt còn lại và đóng gói gọn để tránh bẩn.',
          ),
        ];
      }

      return [
        WasteStep(
          icon: Icons.dry,
          iconBg: const Color(0xFFF2EFFA),
          title: wet ? 'Làm khô nếu có thể' : 'Giữ giấy khô',
          desc: wet
              ? 'Giấy ẩm/ướt khó tái chế. Nếu có thể, phơi/để khô trước khi gom.'
              : 'Giữ giấy khô và sạch để tái chế được.',
        ),
        WasteStep(
          icon: thick ? Icons.unfold_more : Icons.content_cut,
          iconBg: const Color(0xFFFFF2DE),
          title: thick ? 'Gấp phẳng carton' : 'Loại bỏ tạp chất',
          desc: thick
              ? 'Gấp phẳng bìa carton để tiết kiệm chỗ.'
              : 'Bỏ băng keo/nilon bọc ngoài/ghim kẹp nếu tiện.',
        ),
        const WasteStep(
          icon: Icons.recycling,
          iconBg: Color(0xFFEAF2FF),
          title: 'Gom riêng để dễ thu gom',
          desc:
              'Xếp gọn giấy/carton và chuyển theo tuyến thu gom/tái chế tại địa phương (nếu có).',
        ),
      ];

    case 'metal':
      if (c.materialHint == 'engine_part' || c.materialHint == 'brake_part') {
        return const [
          WasteStep(
            icon: Icons.search,
            iconBg: Color(0xFFF2F6F4),
            title: 'Kiểm tra dầu, mỡ và dung dịch còn bám',
            desc:
                'Chi tiết máy, má phanh, đĩa phanh, cùm phanh hoặc pát kim loại thường có dầu mỡ, bụi phanh. Không bỏ lẫn với lon kim loại sạch.',
          ),
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Để ráo dầu trước khi gom',
            desc:
                'Nếu còn chảy dầu, đặt trên khay hứng hoặc giẻ thấm chuyên dụng. Phần dầu/giẻ thấm dầu đưa sang nhóm rác nguy hại.',
          ),
          WasteStep(
            icon: Icons.build_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Tháo phần không phải kim loại',
            desc:
                'Gỡ cao su, nhựa, dây điện, gioăng hoặc vỏ bọc nếu tháo được an toàn để giảm lẫn tạp chất.',
          ),
          WasteStep(
            icon: Icons.shield_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Xử lý cạnh sắc và vật nặng',
            desc:
                'Bọc cạnh sắc, đặt chi tiết nặng vào khay/thùng chắc chắn. Không để rơi tự do trong túi mỏng.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Gom vào nhóm kim loại phụ tùng',
            desc:
                'Chuyển cho kho phế liệu kim loại, gara hoặc đơn vị tái chế phụ tùng. Ghi rõ nếu còn dính dầu hoặc bụi phanh nhiều.',
          ),
        ];
      }

      if (c.materialHint == 'beverage_can') {
        return const [
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đổ hết nước trong lon',
            desc:
                'Lon nước phát sinh trên xe, bến xe hoặc trạm dừng cần đổ hết nước còn lại để tránh mùi và kiến.',
          ),
          WasteStep(
            icon: Icons.cleaning_services_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Làm sạch tối thiểu',
            desc:
                'Nếu lon dính đồ uống ngọt, tráng nhanh hoặc để ráo. Không bỏ lẫn khăn giấy, ống hút hoặc thức ăn vào trong lon.',
          ),
          WasteStep(
            icon: Icons.compress,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ép gọn rồi bỏ vào thùng tái chế',
            desc:
                'Ép nhẹ nếu có thể và bỏ vào thùng kim loại/tái chế. Không để chung với phụ tùng dính dầu.',
          ),
        ];
      }

      if (c.materialHint == 'fastener') {
        return const [
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Cho vào khay hoặc hộp nhỏ',
            desc:
                'Bu lông, ốc vít, đinh, vòng đệm, vòng bi nhỏ dễ rơi vãi và gây thủng túi. Hãy gom vào hộp hoặc khay chắc chắn.',
          ),
          WasteStep(
            icon: Icons.check_circle_outline,
            iconBg: Color(0xFFE9F7EE),
            title: 'Tách loại còn dùng được',
            desc:
                'Bu lông, ốc vít, vòng bi hoặc chi tiết còn tốt nên để vào hộp tái sử dụng của xưởng trước khi xem là phế liệu.',
          ),
          WasteStep(
            icon: Icons.cleaning_services_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Lau bớt dầu mỡ và tạp chất',
            desc:
                'Nếu dính nhiều dầu mỡ, lau bằng giẻ chuyên dụng. Giẻ lau dính dầu phải đưa về nhóm rác nguy hại.',
          ),
          WasteStep(
            icon: Icons.category_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Phân nhóm kim loại khi có thể',
            desc:
                'Tách thép, nhôm, đồng hoặc inox nếu xưởng có quy định riêng. Không trộn lẫn nhựa, cao su và thủy tinh.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFF2EFFA),
            title: 'Đóng hộp và ghi nhãn',
            desc:
                'Đậy hộp, ghi “bu lông/ốc vít/vòng bi phế liệu” rồi chuyển đến khu kim loại phụ tùng hoặc cơ sở thu mua phế liệu.',
          ),
        ];
      }

      final broken = c.intactness == 'broken';
      return [
        const WasteStep(
          icon: Icons.water_drop_outlined,
          iconBg: Color(0xFFEAF2FF),
          title: 'Tráng sạch và để khô',
          desc: 'Tráng nhanh và để khô trước khi gom để tránh mùi/bẩn.',
        ),
        WasteStep(
          icon: Icons.shield_outlined,
          iconBg: const Color(0xFFF2F6F4),
          title: broken ? 'Bọc kín đồ vỡ/sắc' : 'An toàn khi thu gom',
          desc: broken
              ? 'Nếu vỡ/sắc: bọc giấy dày, cho vào hộp cứng và dán “đồ vỡ”.'
              : 'Nếu có cạnh sắc (dao kéo hỏng), bọc lại để tránh gây thương tích.',
        ),
        const WasteStep(
          icon: Icons.recycling,
          iconBg: Color(0xFFF2EFFA),
          title: 'Gom riêng và chuyển đi',
          desc:
              'Gom riêng kim loại và chuyển đến điểm tái chế hoặc cơ sở thu mua phù hợp tại địa phương.',
        ),
      ];

    case 'hazardous':
      if (c.materialHint == 'vehicle_battery') {
        return const [
          WasteStep(
            icon: Icons.battery_charging_full,
            iconBg: Color(0xFFFFE8E8),
            title: 'Đặt đứng và tránh va đập',
            desc:
                'Ắc quy, pin xe điện hoặc module pin cần đặt đứng, không ném, không đè vật nặng lên trên.',
          ),
          WasteStep(
            icon: Icons.electrical_services_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Cách ly hai cực pin',
            desc:
                'Dán băng keo vào đầu cực hoặc che cực kim loại để giảm nguy cơ chập điện khi vận chuyển.',
          ),
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Xử lý ngay nếu rò rỉ',
            desc:
                'Nếu có nước axit, mùi lạ, phồng hoặc nóng bất thường, tránh chạm tay trực tiếp và báo người phụ trách an toàn.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Đựng trong khay chống tràn',
            desc:
                'Không bỏ vào túi nilon mỏng. Dùng khay/hộp cứng để hạn chế đổ, chảy hoặc va đập.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Chuyển cho điểm thu hồi pin/ắc quy',
            desc:
                'Đưa về khu rác nguy hại của gara, đại lý ắc quy, trạm bảo dưỡng hoặc đơn vị được phép xử lý pin/ắc quy.',
          ),
        ];
      }

      if (c.materialHint == 'used_oil') {
        return const [
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Hứng dầu vào can kín',
            desc:
                'Dầu động cơ, dầu phanh, dầu hộp số hoặc dầu trợ lực phải hứng bằng khay sạch rồi rót vào can có nắp.',
          ),
          WasteStep(
            icon: Icons.block,
            iconBg: Color(0xFFFFF2DE),
            title: 'Không đổ xuống cống hoặc nền đất',
            desc:
                'Dầu thải gây ô nhiễm nước và đất. Không pha loãng, không đổ chung với nước rửa xe.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFF2F6F4),
            title: 'Ghi rõ loại dầu nếu biết',
            desc:
                'Ghi “dầu động cơ”, “dầu phanh”, “dầu hộp số” hoặc “dầu thải” để tránh trộn nhầm với hóa chất khác.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đặt trong khu chống tràn',
            desc:
                'Để can dầu ở khu có khay hứng hoặc nền chống thấm, xa nguồn nhiệt và lối đi đông người.',
          ),
          WasteStep(
            icon: Icons.local_shipping_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Bàn giao cho đơn vị xử lý được phép',
            desc:
                'Dầu nhớt thải cần được thu hồi/tái sinh hoặc xử lý bởi đơn vị có chức năng, không giao cho điểm thu mua không rõ nguồn.',
          ),
        ];
      }

      if (c.materialHint == 'oil_filter') {
        return const [
          WasteStep(
            icon: Icons.filter_alt_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Để lọc dầu chảy ráo trong khay',
            desc:
                'Sau khi tháo khỏi xe, đặt lọc dầu lên khay hứng để dầu còn lại chảy xuống, không vứt ngay vào thùng rác.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Gom giẻ lau dính dầu riêng',
            desc:
                'Giẻ lau, vật liệu thấm dầu và bao tay dính dầu phải đi cùng nhóm rác nhiễm dầu, không bỏ với giấy hoặc vải thường.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Đóng gói và ghi nhãn',
            desc:
                'Cho lọc dầu/giẻ lau vào hộp hoặc túi chịu dầu, ghi “lọc dầu - giẻ lau dính dầu”.',
          ),
          WasteStep(
            icon: Icons.block,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không ép, không đốt',
            desc:
                'Không ép vỡ lọc dầu và không đốt giẻ lau vì có thể phát tán dầu, khói độc hoặc gây cháy.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đưa về khu rác nguy hại',
            desc:
                'Chuyển cho khu lưu chứa chất thải nguy hại của gara/trạm bảo dưỡng để bàn giao cho đơn vị xử lý.',
          ),
        ];
      }

      if (c.materialHint == 'aerosol_can') {
        return const [
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không đục thủng hoặc đốt bình',
            desc:
                'Bình sơn, bình vệ sinh phanh, bình khí nén còn áp suất có thể nổ nếu bị chọc thủng hoặc gặp nhiệt.',
          ),
          WasteStep(
            icon: Icons.air_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Để nơi thoáng, tránh nguồn nhiệt',
            desc:
                'Đặt bình ở khu thoáng, tránh nắng trực tiếp, tia lửa, máy hàn và khu vực có nhiệt cao.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách bình còn chất và bình đã hết',
            desc:
                'Bình còn nặng, còn xì hoặc còn mùi hóa chất cần để riêng với vỏ bình đã hết hoàn toàn.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ghi rõ loại bình',
            desc:
                'Ghi “bình xịt sơn”, “vệ sinh phanh” hoặc “bình khí nén” để người xử lý nhận biết nguy cơ.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Chuyển tới điểm tiếp nhận rác nguy hại',
            desc:
                'Không bỏ vào thùng kim loại thường. Hãy đưa về khu rác nguy hại hoặc điểm tiếp nhận bình áp suất/hóa chất.',
          ),
        ];
      }

      final ht = c.hazardType;
      final leaking = c.leaking == 'leaking';
      String title;
      String desc;
      switch (ht) {
        case 'battery':
          title = 'Nguy cơ chập điện: cách ly hai cực';
          desc =
              'Dán băng keo hai đầu cực để giảm nguy cơ chập và tránh chạm vào kim loại khác.';
          break;
        case 'bulb':
          title = 'Nguy cơ dễ vỡ: bọc chống vỡ';
          desc = 'Bọc giấy/bìa chống vỡ để hạn chế vỡ vụn, tránh va đập.';
          break;
        case 'sharp_medical':
          title = 'Nguy cơ sắc nhọn: bỏ vào chai cứng';
          desc =
              'Bỏ vào chai nhựa cứng có nắp (không xuyên thủng) để tránh đâm kim.';
          break;
        case 'chemical':
          title = 'Nguy cơ hoá chất: giữ nguyên bao bì';
          desc =
              'Giữ nguyên bao bì, không đổ ra môi trường. Đóng kín và xử lý tại điểm tiếp nhận rác nguy hại.';
          break;
        case 'aerosol':
          title = 'Nguy cơ áp suất: không đâm thủng/đốt';
          desc =
              'Không đâm thủng hoặc đốt. Để nơi thoáng, tránh nhiệt và xử lý tại điểm tiếp nhận rác nguy hại.';
          break;
        default:
          title = 'An toàn trước';
          desc = 'Không cầm tay trần; tránh làm vỡ, rò rỉ hoặc chọc thủng.';
      }

      return [
        WasteStep(
          icon: Icons.warning_amber_rounded,
          iconBg: const Color(0xFFFFE8E8),
          title: title,
          desc: leaking
              ? '$desc Nếu đang rò rỉ, bọc kín thêm và ưu tiên xử lý sớm.'
              : desc,
        ),
        const WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFF2F6F4),
          title: 'Cách ly & dán nhãn cảnh báo',
          desc:
              'Dán nhãn “nguy hại” (hoặc “sắc nhọn”, “dễ vỡ”… tuỳ trường hợp) để người thu gom dễ nhận biết.',
        ),
        const WasteStep(
          icon: Icons.location_on_outlined,
          iconBg: Color(0xFFEAF2FF),
          title: 'Mang tới điểm thu gom',
          desc: 'Đem tới điểm thu gom rác nguy hại gần nhất.',
        ),
      ];

    case 'organic':
      if (c.materialHint == 'passenger_food') {
        return const [
          WasteStep(
            icon: Icons.remove_circle_outline,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách bao bì trước',
            desc:
                'Đồ ăn thừa ở bến xe, trạm dừng hoặc trên xe cần tách khỏi hộp nhựa, túi nilon, lon, chai và thìa dĩa dùng một lần.',
          ),
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Gạn bớt nước nếu quá ướt',
            desc:
                'Canh, nước sốt hoặc đồ uống đổ lẫn vào thức ăn nên gạn bớt để giảm nước rỉ và mùi.',
          ),
          WasteStep(
            icon: Icons.delete_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Bỏ vào thùng hữu cơ có nắp',
            desc:
                'Đóng nắp thùng hoặc buộc túi để tránh mùi, ruồi và nước rỉ trong khu chờ, trên xe hoặc khu vệ sinh.',
          ),
          WasteStep(
            icon: Icons.schedule_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Đưa đi trong ngày',
            desc:
                'Rác đồ ăn nên được gom cuối ca hoặc trong ngày, không để qua đêm trong không gian kín.',
          ),
        ];
      }

      if (c.materialHint == 'fruit_peel') {
        return const [
          WasteStep(
            icon: Icons.remove_circle_outline,
            iconBg: Color(0xFFF2F6F4),
            title: 'Bỏ tem, túi và dây buộc',
            desc:
                'Vỏ trái cây, lõi bắp, bã mía hoặc đồ khô cần tách khỏi túi nilon, tem nhãn và que xiên.',
          ),
          WasteStep(
            icon: Icons.delete_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Đựng kín nếu có mùi',
            desc:
                'Vỏ trái cây ướt hoặc có mùi nên cho vào thùng có nắp để không thu hút ruồi kiến.',
          ),
          WasteStep(
            icon: Icons.compost,
            iconBg: Color(0xFFE9F7EE),
            title: 'Có thể ủ nếu sạch',
            desc:
                'Nếu không dính dầu mỡ, hóa chất hoặc nhựa, loại rác này có thể đưa vào thùng ủ hoặc điểm tiếp nhận rác hữu cơ.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Không trộn với rác tái chế',
            desc:
                'Không để vỏ trái cây lẫn vào giấy, nhựa, lon vì sẽ làm bẩn rác tái chế.',
          ),
        ];
      }

      if (c.materialHint == 'station_yard') {
        return const [
          WasteStep(
            icon: Icons.grass_outlined,
            iconBg: Color(0xFFE9F7EE),
            title: 'Giũ bớt đất cát',
            desc:
                'Lá cây, cỏ, cành nhỏ hoặc bùn đất quanh bãi xe nên giũ bớt đất đá trước khi gom.',
          ),
          WasteStep(
            icon: Icons.remove_circle_outline,
            iconBg: Color(0xFFF2F6F4),
            title: 'Nhặt rác lẫn vào',
            desc:
                'Tách túi nilon, đầu lọc thuốc, chai nhựa, mảnh kính hoặc kim loại lẫn trong lá/cỏ.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Buộc hoặc chứa trong bao chắc',
            desc:
                'Cành lá khô dễ bay, nên buộc thành bó hoặc chứa trong bao để không rơi vãi trên đường nội bộ.',
          ),
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Tách riêng nếu dính dầu',
            desc:
                'Lá, đất hoặc giẻ lẫn dầu nhớt quanh khu sửa xe không còn là rác hữu cơ sạch; cần đưa về nhóm rác nhiễm dầu.',
          ),
          WasteStep(
            icon: Icons.compost,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đưa tới điểm xử lý hữu cơ',
            desc:
                'Rác sân bãi sạch có thể đưa đi ủ, làm phân hoặc chuyển cho đơn vị vệ sinh theo lịch thu gom.',
          ),
        ];
      }

      if (c.materialHint == 'contaminated_organic') {
        return const [
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không đưa vào thùng hữu cơ sạch',
            desc:
                'Đồ ăn, lá cây hoặc vật liệu tự nhiên đã dính dầu nhớt, xăng, dung môi hay hóa chất không phù hợp để ủ.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Gói kín để tránh chảy bẩn',
            desc:
                'Cho vào túi/hộp riêng, buộc kín để dầu hoặc hóa chất không thấm sang rác khác.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ghi rõ “dính dầu/hóa chất”',
            desc:
                'Dán nhãn đơn giản để người thu gom biết đây không phải rác hữu cơ thông thường.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đưa về khu rác nguy hại hoặc nhiễm dầu',
            desc:
                'Chuyển theo quy trình rác nhiễm dầu/hóa chất của gara, bến xe hoặc trạm bảo dưỡng.',
          ),
        ];
      }

      final wet = c.wetness == 'wet';
      final yard = c.kind == 'yard';
      return [
        const WasteStep(
          icon: Icons.remove_circle_outline,
          iconBg: Color(0xFFE9F7EE),
          title: 'Tách rác khác',
          desc: 'Loại bỏ túi nilon, hộp nhựa/kim loại lẫn trong rác hữu cơ.',
        ),
        WasteStep(
          icon: Icons.delete_outline,
          iconBg: const Color(0xFFF2F6F4),
          title: yard
              ? 'Giũ đất và buộc gọn'
              : (wet ? 'Gạt nước và đựng kín' : 'Đựng kín'),
          desc: yard
              ? 'Lá/cây nên giũ đất cát và buộc gọn trước khi bỏ.'
              : (wet
                    ? 'Gạt bớt nước để giảm mùi, sau đó cho vào túi/thùng kín.'
                    : 'Cho vào túi/thùng kín để tránh mùi và nước rỉ.'),
        ),
        const WasteStep(
          icon: Icons.compost,
          iconBg: Color(0xFFEAF2FF),
          title: 'Ủ compost (nếu có)',
          desc:
              'Có thể ủ compost tại nhà; nếu không, bỏ đúng thùng rác hữu cơ.',
        ),
      ];

    case 'rubber_tire':
      if (c.materialHint == 'tire') {
        return const [
          WasteStep(
            icon: Icons.tire_repair_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách lốp khỏi rác sinh hoạt',
            desc:
                'Lốp xe cũ là rác cồng kềnh, khó phân hủy và không được bỏ vào thùng rác thông thường.',
          ),
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Đổ hết nước đọng trong lốp',
            desc:
                'Nước đọng trong lốp dễ gây mùi và muỗi. Lật nghiêng, đổ nước và để ráo trước khi tập kết.',
          ),
          WasteStep(
            icon: Icons.search,
            iconBg: Color(0xFFFFF2DE),
            title: 'Kiểm tra lẫn kim loại hoặc bùn đất',
            desc:
                'Gỡ bớt đá, bùn, dây thép lòi ra hoặc vật sắc nếu xử lý được an toàn.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Xếp gọn theo cỡ lốp',
            desc:
                'Xếp lốp xe máy, ô tô, xe tải riêng nếu có nhiều loại để dễ bàn giao và vận chuyển.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFE9F7EE),
            title: 'Chuyển cho điểm thu hồi lốp',
            desc:
                'Đưa về gara, tiệm lốp, trạm bảo dưỡng hoặc cơ sở tái chế cao su/lốp xe. Không đốt lốp.',
          ),
        ];
      }

      if (c.materialHint == 'inner_tube') {
        return const [
          WasteStep(
            icon: Icons.tire_repair_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách săm khỏi lốp và van kim loại',
            desc:
                'Nếu tháo được, tách ruột xe/săm khỏi lốp ngoài, van kim loại hoặc miếng vá cứng.',
          ),
          WasteStep(
            icon: Icons.cleaning_services_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Gạt bùn đất và để khô',
            desc:
                'Săm ướt, bẩn nên lau/gạt sơ để không làm bẩn khu tập kết cao su.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFFFF2DE),
            title: 'Cuộn gọn và buộc lại',
            desc:
                'Cuộn săm thành vòng nhỏ, buộc lại để không vướng lối đi hoặc móc vào thiết bị.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Gom cùng cao su kỹ thuật',
            desc:
                'Chuyển cho gara, tiệm sửa xe hoặc điểm tiếp nhận cao su; không bỏ cùng nhựa mềm.',
          ),
        ];
      }

      if (c.materialHint == 'hose') {
        return const [
          WasteStep(
            icon: Icons.water_drop_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Kiểm tra chất còn trong ống',
            desc:
                'Ống cao su có thể còn dầu, nước làm mát, xăng hoặc hóa chất. Không cắt/đổ bừa nếu chưa biết bên trong.',
          ),
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFF2DE),
            title: 'Để riêng nếu dính dầu hoặc hóa chất',
            desc:
                'Ống/gioăng dính dầu nhớt, xăng hoặc dung môi cần đi theo nhóm rác nhiễm dầu/nguy hại.',
          ),
          WasteStep(
            icon: Icons.build_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tháo kẹp kim loại nếu an toàn',
            desc:
                'Gỡ cổ dê, kẹp, đầu nối kim loại để giảm lẫn tạp chất. Không cố tháo nếu có nguy cơ đứt tay.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Cuộn hoặc bó gọn',
            desc:
                'Cuộn ống dài, buộc lại và tránh để vướng lối đi trong khu sửa chữa.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFF2EFFA),
            title: 'Chuyển đúng nhóm cao su phụ tùng',
            desc:
                'Ống/gioăng sạch gom cùng cao su kỹ thuật; loại nhiễm dầu chuyển theo quy trình rác nguy hại.',
          ),
        ];
      }

      if (c.materialHint == 'belt') {
        return const [
          WasteStep(
            icon: Icons.build_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Tách khỏi cụm máy',
            desc:
                'Dây curoa, dây đai cao su cần tháo khỏi puly, kim loại hoặc ốp nhựa trước khi gom.',
          ),
          WasteStep(
            icon: Icons.search,
            iconBg: Color(0xFFFFF2DE),
            title: 'Kiểm tra dầu mỡ bám trên dây',
            desc:
                'Nếu dính dầu mỡ nhiều, để riêng theo nhóm cao su nhiễm dầu thay vì gom cùng cao su sạch.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Buộc gọn thành bó',
            desc:
                'Dây dài nên cuộn hoặc buộc lại để không quấn vào bánh xe, xe đẩy hoặc thiết bị trong xưởng.',
          ),
          WasteStep(
            icon: Icons.recycling,
            iconBg: Color(0xFFF2EFFA),
            title: 'Gom vào cao su kỹ thuật',
            desc:
                'Chuyển cho điểm tiếp nhận cao su phụ tùng hoặc cơ sở xử lý phù hợp, không bỏ vào thùng nhựa.',
          ),
        ];
      }

      if (c.materialHint == 'contaminated_rubber') {
        return const [
          WasteStep(
            icon: Icons.warning_amber_rounded,
            iconBg: Color(0xFFFFE8E8),
            title: 'Không gom cùng cao su sạch',
            desc:
                'Cao su dính dầu nhớt, xăng, dung môi hoặc hóa chất phải tách riêng để tránh làm bẩn cả lô cao su tái chế.',
          ),
          WasteStep(
            icon: Icons.inventory_2_outlined,
            iconBg: Color(0xFFF2F6F4),
            title: 'Đựng trong túi/hộp chịu dầu',
            desc:
                'Gói kín hoặc đặt vào khay để dầu không chảy ra sàn, xe đẩy hoặc rác khác.',
          ),
          WasteStep(
            icon: Icons.label_outline,
            iconBg: Color(0xFFFFF2DE),
            title: 'Ghi rõ “cao su dính dầu”',
            desc:
                'Dán nhãn đơn giản để nhân viên thu gom không nhầm với lốp/săm sạch.',
          ),
          WasteStep(
            icon: Icons.location_on_outlined,
            iconBg: Color(0xFFEAF2FF),
            title: 'Chuyển theo quy trình rác nguy hại',
            desc:
                'Đưa về khu rác nhiễm dầu/nguy hại của gara, bến xe hoặc trạm bảo dưỡng để bàn giao đúng đơn vị xử lý.',
          ),
        ];
      }

      return const [
        WasteStep(
          icon: Icons.tire_repair_outlined,
          iconBg: Color(0xFFF2F6F4),
          title: 'Tách riêng, không bỏ chung rác sinh hoạt',
          desc: 'Cao su / lốp xe không phân huỷ sinh học — cần xử lý riêng.',
        ),
        WasteStep(
          icon: Icons.water_drop_outlined,
          iconBg: Color(0xFFEAF2FF),
          title: 'Đổ nước đọng, làm sạch sơ bộ',
          desc:
              'Đổ bỏ nước đọng trong lốp (tránh muỗi). Gỡ bụi bùn bám nếu có thể.',
        ),
        WasteStep(
          icon: Icons.location_on_outlined,
          iconBg: Color(0xFFF2EFFA),
          title: 'Mang đến điểm thu gom chuyên dụng',
          desc:
              'Gara/tiệm sửa xe, cơ sở tái chế cao su hoặc điểm tiếp nhận rác cồng kềnh địa phương.',
        ),
      ];

    default:
      return kWasteKB[key]?.steps ?? kWasteKB['rubber_tire']!.steps;
  }
}

const _green = Color(0xFF2D1676);

final Map<String, WasteInfo> kWasteKB = {
  'organic': WasteInfo(
    key: 'organic',
    title: 'Rác hữu cơ',
    subtitle: 'Thức ăn thừa, vỏ trái cây, rau củ hỏng…',
    recyclable: false,
    chips: const ['Dễ phân huỷ', 'Thường ẩm'],
    accent: const Color(0xFF2D1676),
    steps: const [
      WasteStep(
        icon: Icons.remove_circle_outline,
        iconBg: Color(0xFFE9F7EE),
        title: 'Tách rác khác',
        desc: 'Loại bỏ túi nilon, hộp nhựa/kim loại lẫn trong rác hữu cơ.',
      ),
      WasteStep(
        icon: Icons.delete_outline,
        iconBg: Color(0xFFF2F6F4),
        title: 'Đựng kín',
        desc: 'Cho vào túi/thiết bị đựng kín để tránh mùi và nước rỉ.',
      ),
      WasteStep(
        icon: Icons.compost,
        iconBg: Color(0xFFEAF2FF),
        title: 'Ủ compost (nếu có)',
        desc: 'Có thể ủ compost tại nhà; nếu không, bỏ đúng thùng rác hữu cơ.',
      ),
    ],
  ),
  'plastic': WasteInfo(
    key: 'plastic',
    title: 'Rác nhựa',
    subtitle: 'Chai nhựa, túi nilon, hộp nhựa, ống hút…',
    recyclable: true,
    chips: const ['Rác khô', 'Tái chế'],
    accent: _green,
    steps: const [
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Làm sạch',
        desc: 'Rửa sạch cặn bẩn và để khô trước khi bỏ vào thùng tái chế.',
      ),
      WasteStep(
        icon: Icons.compress,
        iconBg: Color(0xFFFFF2DE),
        title: 'Gom gọn',
        desc:
            'Gom gọn (ép được thì ép, không ép được thì xếp/lồng gọn) để tiết kiệm diện tích khi thu gom.',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Chuyển đúng điểm tiếp nhận',
        desc:
            'Gom riêng và chuyển đến điểm tái chế hoặc cơ sở thu mua phù hợp tại địa phương.',
      ),
    ],
  ),
  'paper_carton': WasteInfo(
    key: 'paper_carton',
    title: 'Giấy / Carton',
    subtitle: 'Giấy báo, bìa carton, hộp giấy…',
    recyclable: true,
    chips: const ['Giữ khô', 'Tái chế'],
    accent: const Color(0xFFEF6C00),
    steps: const [
      WasteStep(
        icon: Icons.dry,
        iconBg: Color(0xFFF2EFFA),
        title: 'Giữ khô',
        desc:
            'Không trộn giấy với đồ ướt/dính dầu để tránh không tái chế được.',
      ),
      WasteStep(
        icon: Icons.content_cut,
        iconBg: Color(0xFFFFF2DE),
        title: 'Loại bỏ tạp chất',
        desc: 'Bỏ băng keo, nilon bọc ngoài, ghim kẹp nếu có.',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFEAF2FF),
        title: 'Gom riêng để dễ thu gom',
        desc:
            'Xếp gọn giấy/carton và chuyển theo tuyến thu gom/tái chế địa phương (nếu có).',
      ),
    ],
  ),
  'metal': WasteInfo(
    key: 'metal',
    title: 'Kim loại',
    subtitle: 'Lon nước, hộp thiếc, dao kéo hỏng, linh kiện kim loại…',
    recyclable: true,
    chips: const ['Cứng', 'Tái chế'],
    accent: const Color(0xFF3F51B5),
    steps: const [
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Rửa sạch',
        desc: 'Rửa sạch và để khô trước khi thu gom/tái chế.',
      ),
      WasteStep(
        icon: Icons.shield_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Bọc an toàn (nếu vỡ)',
        desc: 'Nếu thuỷ tinh vỡ/sắc, bọc giấy dày và dán nhãn “cẩn thận”.',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Gom riêng và chuyển đi',
        desc:
            'Gom riêng kim loại/thủy tinh và chuyển đến điểm tái chế hoặc cơ sở thu mua phù hợp tại địa phương.',
      ),
    ],
  ),
  'rubber_tire': WasteInfo(
    key: 'rubber_tire',
    title: 'Cao su / Lốp xe',
    subtitle: 'Lốp xe máy/ô tô, giày dép cao su, đệm cao su…',
    recyclable: false,
    chips: const ['Khó phân huỷ', 'Xử lý riêng'],
    accent: const Color(0xFF37474F),
    steps: const [
      WasteStep(
        icon: Icons.tire_repair_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Tách riêng',
        desc: 'Không bỏ vào thùng rác sinh hoạt. Cao su cần xử lý riêng.',
      ),
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Đổ nước đọng, làm sạch sơ bộ',
        desc: 'Đổ bỏ nước đọng trong lốp và gỡ bụi bùn bám.',
      ),
      WasteStep(
        icon: Icons.location_on_outlined,
        iconBg: Color(0xFFF2EFFA),
        title: 'Mang đến điểm thu gom chuyên dụng',
        desc:
            'Gara/tiệm sửa xe, cơ sở tái chế cao su hoặc điểm tiếp nhận rác cồng kềnh.',
      ),
    ],
  ),
  'hazardous': WasteInfo(
    key: 'hazardous',
    title: 'Rác nguy hại',
    subtitle: 'Pin, bóng đèn, kim tiêm, hoá chất, bình xịt…',
    recyclable: false,
    chips: const ['Độc hại', 'Xử lý riêng'],
    accent: const Color(0xFFD32F2F),
    steps: const [
      WasteStep(
        icon: Icons.warning_amber_rounded,
        iconBg: Color(0xFFFFE8E8),
        title: 'An toàn trước',
        desc: 'Không cầm tay trần; tránh làm vỡ, rò rỉ hoặc chọc thủng.',
      ),
      WasteStep(
        icon: Icons.inventory_2_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Đựng riêng',
        desc: 'Cho vào hộp/túi riêng, dán nhãn “nguy hại”.',
      ),
      WasteStep(
        icon: Icons.location_on_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Mang đến điểm thu gom',
        desc: 'Đem tới điểm thu gom rác nguy hại (pin, bóng đèn…) gần nhất.',
      ),
    ],
  ),
};

WasteInfo wasteInfoForKey(String key) {
  return kWasteKB[key] ?? kWasteKB['rubber_tire']!;
}
