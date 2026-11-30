import 'package:flutter/material.dart';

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

class WasteCondition {
  final String form;
  final String cleanliness;
  final String compressible;
  final String wetness;
  final String kind;
  final String dryness;
  final String stain;
  final String thickness;
  final String intactness;
  final String materialHint;
  final String hazardType;
  final String leaking;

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

  bool get isDefaultAuto =>
      form == 'auto' &&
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

String _canonicalKey(String key) {
  return switch (key) {
    'metal' => 'metal_glass',
    'paper_carton' => 'paper',
    'rubber_tire' => 'inorganic_other',
    _ => key,
  };
}

final Map<String, List<String>> kQuickGuide = {
  'organic': const [
    'Tách túi nilon, hộp và vật không phân hủy khỏi thức ăn, rau củ hoặc lá cây.',
    'Chắt bớt nước, để ráo và buộc kín để giảm mùi, nước rỉ.',
    'Bỏ vào thùng hữu cơ hoặc ủ compost nếu địa phương hỗ trợ.',
  ],
  'plastic': const [
    'Đổ hết chất lỏng và gạt bỏ thức ăn còn sót trong chai, ly hoặc hộp.',
    'Tráng sơ, để khô; ép hoặc xếp gọn nếu có thể.',
    'Nhựa dính hóa chất hoặc không thể làm sạch không bỏ vào dòng tái chế.',
  ],
  'paper': const [
    'Giữ giấy và carton khô, sạch, tách khỏi rác ướt.',
    'Loại bỏ nilon, xốp, băng keo lớn và vật kim loại.',
    'Làm phẳng, xếp hoặc buộc thành bó trước khi tái chế.',
  ],
  'metal_glass': const [
    'Làm rỗng, tráng sơ và để khô lon, hộp, chai hoặc lọ.',
    'Bọc kín thủy tinh vỡ và ghi cảnh báo để tránh đứt tay.',
    'Gom riêng kim loại và thủy tinh theo quy định của điểm tái chế.',
  ],
  'inorganic_other': const [
    'Tách xốp, cao su, sành sứ và gạch đá khỏi hữu cơ và rác tái chế.',
    'Đồ nhỏ cho vào túi rác còn lại; sành sứ vỡ phải bọc giấy/bìa dày.',
    'Gạch đá, xà bần nhiều phải chuyển riêng như rác xây dựng.',
  ],
  'hazardous': const [
    'Không cầm tay trần, đập vỡ, chọc thủng hoặc trộn với rác thường.',
    'Đóng gói riêng, giữ nguyên nhãn và ghi cảnh báo nguy hại.',
    'Mang tới điểm tiếp nhận pin, điện tử, hóa chất hoặc rác y tế phù hợp.',
  ],
};

List<String> quickGuideForKey(String key) =>
    kQuickGuide[_canonicalKey(key)] ?? kQuickGuide['inorganic_other']!;

List<WasteGuidePreset> presetsForKey(String key) {
  return switch (_canonicalKey(key)) {
    'plastic' => const [
      WasteGuidePreset(
        id: 'plastic_bottle',
        label: 'Chai / ly nhựa',
        subtitle: 'Bao bì đồ uống và hộp nhựa thông thường',
        condition: WasteCondition(materialHint: 'bottle_container'),
      ),
      WasteGuidePreset(
        id: 'plastic_bag',
        label: 'Túi / màng nhựa',
        subtitle: 'Túi nilon, màng bọc và bao bì mềm',
        condition: WasteCondition(form: 'soft', materialHint: 'bag_film'),
      ),
      WasteGuidePreset(
        id: 'plastic_dirty',
        label: 'Nhựa bẩn',
        subtitle: 'Dính thức ăn, dầu mỡ hoặc khó làm sạch',
        condition: WasteCondition(cleanliness: 'dirty'),
      ),
    ],
    'paper' => const [
      WasteGuidePreset(
        id: 'paper_sheet',
        label: 'Giấy mỏng',
        subtitle: 'Giấy báo, giấy văn phòng và giấy gói',
        condition: WasteCondition(thickness: 'thin'),
      ),
      WasteGuidePreset(
        id: 'paper_carton',
        label: 'Thùng carton',
        subtitle: 'Bìa và thùng carton sạch, khô',
        condition: WasteCondition(thickness: 'thick'),
      ),
      WasteGuidePreset(
        id: 'paper_dirty',
        label: 'Giấy bẩn / ướt',
        subtitle: 'Giấy dính thức ăn, dầu mỡ hoặc bị ẩm mốc',
        condition: WasteCondition(dryness: 'wet', stain: 'oily'),
      ),
    ],
    'metal_glass' => const [
      WasteGuidePreset(
        id: 'metal_container',
        label: 'Lon / hộp kim loại',
        subtitle: 'Lon đồ uống, hộp thiếc và đồ kim loại nhỏ',
        condition: WasteCondition(materialHint: 'metal_container'),
      ),
      WasteGuidePreset(
        id: 'glass_intact',
        label: 'Chai / lọ thủy tinh',
        subtitle: 'Thủy tinh còn nguyên vẹn',
        condition: WasteCondition(materialHint: 'glass', intactness: 'intact'),
      ),
      WasteGuidePreset(
        id: 'glass_broken',
        label: 'Thủy tinh vỡ',
        subtitle: 'Mảnh vỡ hoặc đồ có cạnh sắc',
        condition: WasteCondition(materialHint: 'glass', intactness: 'broken'),
      ),
    ],
    'organic' => const [
      WasteGuidePreset(
        id: 'organic_food',
        label: 'Thức ăn thừa',
        subtitle: 'Cơm, rau, thịt và thực phẩm bỏ đi',
        condition: WasteCondition(kind: 'food', materialHint: 'food_waste'),
      ),
      WasteGuidePreset(
        id: 'organic_peel',
        label: 'Vỏ rau củ / trái cây',
        subtitle: 'Phần thực vật dễ phân hủy',
        condition: WasteCondition(kind: 'food', materialHint: 'fruit_peel'),
      ),
      WasteGuidePreset(
        id: 'organic_yard',
        label: 'Lá cây / cỏ',
        subtitle: 'Rác vườn sạch có thể ủ compost',
        condition: WasteCondition(kind: 'yard', materialHint: 'yard_waste'),
      ),
    ],
    'inorganic_other' => const [
      WasteGuidePreset(
        id: 'inorganic_foam_rubber',
        label: 'Xốp / cao su nhỏ',
        subtitle: 'Xốp bẩn, mút và cao su hỏng',
        condition: WasteCondition(materialHint: 'foam_rubber'),
      ),
      WasteGuidePreset(
        id: 'inorganic_ceramic',
        label: 'Sành / sứ vỡ',
        subtitle: 'Bát đĩa, gốm sứ hoặc mảnh vỡ',
        condition: WasteCondition(materialHint: 'ceramic_shards'),
      ),
      WasteGuidePreset(
        id: 'inorganic_debris',
        label: 'Gạch đá / xà bần',
        subtitle: 'Phế thải xây dựng cần thu gom riêng',
        condition: WasteCondition(materialHint: 'construction_debris'),
      ),
    ],
    'hazardous' => const [
      WasteGuidePreset(
        id: 'hazard_battery',
        label: 'Pin gia dụng / pin sạc',
        subtitle: 'Pin gia dụng, pin sạc và pin thiết bị điện tử',
        condition: WasteCondition(
          hazardType: 'battery',
          materialHint: 'battery',
        ),
      ),
      WasteGuidePreset(
        id: 'hazard_bulb',
        label: 'Bóng đèn',
        subtitle: 'Bóng huỳnh quang, compact và bóng dễ vỡ',
        condition: WasteCondition(hazardType: 'bulb', materialHint: 'bulb'),
      ),
      WasteGuidePreset(
        id: 'hazard_chemical',
        label: 'Hóa chất / bình xịt',
        subtitle: 'Chất tẩy, sơn, thuốc và bình có áp suất',
        condition: WasteCondition(
          hazardType: 'chemical',
          materialHint: 'chemical',
        ),
      ),
      WasteGuidePreset(
        id: 'hazard_sharp',
        label: 'Vật sắc nhọn',
        subtitle: 'Kim tiêm, lưỡi dao và vật có nguy cơ gây thương tích',
        condition: WasteCondition(hazardType: 'sharp_medical'),
      ),
    ],
    _ => const [],
  };
}

PersonalizedWasteGuide personalizedGuideFor(
  String key,
  WasteCondition condition, {
  String? presetLabel,
}) {
  final canonical = _canonicalKey(key);
  final info = wasteInfoForKey(canonical);
  final isDebris = condition.materialHint == 'construction_debris';
  final isBroken =
      condition.intactness == 'broken' ||
      condition.materialHint == 'ceramic_shards';
  final isDirty =
      condition.cleanliness == 'dirty' ||
      condition.dryness == 'wet' ||
      condition.stain == 'oily';

  return PersonalizedWasteGuide(
    title: presetLabel ?? 'Hướng dẫn: ${info.title}',
    summary: isDebris
        ? 'Xà bần là rác xây dựng và cần được vận chuyển theo tuyến riêng.'
        : isDirty && (canonical == 'plastic' || canonical == 'paper')
        ? 'Vật liệu bẩn hoặc ướt có thể không còn phù hợp để tái chế.'
        : info.subtitle,
    recommendedBin: switch (canonical) {
      'organic' => 'Thùng rác hữu cơ / khu ủ compost',
      'plastic' => isDirty ? 'Rác còn lại' : 'Thùng tái chế nhựa',
      'paper' => isDirty ? 'Rác còn lại' : 'Thùng giấy tái chế',
      'metal_glass' => 'Điểm thu gom kim loại / thủy tinh',
      'inorganic_other' =>
        isDebris ? 'Điểm tiếp nhận rác xây dựng' : 'Thùng rác còn lại',
      'hazardous' => 'Điểm tiếp nhận rác nguy hại',
      _ => 'Thùng phù hợp theo hướng dẫn địa phương',
    },
    warnings: [
      if (isBroken) 'Bọc kín cạnh sắc và ghi cảnh báo trước khi bàn giao.',
      if (condition.leaking == 'leaking')
        'Đặt vật rò rỉ trong khay hoặc hộp chống tràn, không chạm tay trần.',
      if (isDebris)
        'Không bỏ gạch đá hoặc xà bần khối lượng lớn vào thùng rác sinh hoạt.',
    ],
    steps: buildDetailedSteps(canonical, condition),
  );
}

List<WasteStep> buildDetailedSteps(String key, WasteCondition condition) {
  final canonical = _canonicalKey(key);
  if (canonical == 'inorganic_other') {
    if (condition.materialHint == 'construction_debris') {
      return const [
        WasteStep(
          icon: Icons.construction_outlined,
          iconBg: Color(0xFFFFF2DE),
          title: 'Tách khỏi rác sinh hoạt',
          desc: 'Gom gạch, đá, vữa và bê tông vào khu vực riêng.',
          imageAsset: 'assets/images/other_step1.png',
        ),
        WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFF2F6F4),
          title: 'Đóng bao an toàn',
          desc:
              'Dùng bao chắc chắn, không chất quá nặng hoặc để cạnh sắc xuyên ra ngoài.',
          imageAsset: 'assets/images/other_step3.png',
        ),
        WasteStep(
          icon: Icons.local_shipping_outlined,
          iconBg: Color(0xFFEAF2FF),
          title: 'Chuyển đúng nơi',
          desc:
              'Bàn giao cho điểm tiếp nhận rác xây dựng hoặc dịch vụ vận chuyển xà bần.',
          imageAsset: 'assets/images/other_step4.png',
        ),
      ];
    }
    if (condition.materialHint == 'ceramic_shards') {
      return const [
        WasteStep(
          icon: Icons.pan_tool_alt_outlined,
          iconBg: Color(0xFFFFE8E8),
          title: 'Gom bằng dụng cụ bảo vệ',
          desc: 'Dùng găng tay hoặc dụng cụ, không cầm trực tiếp cạnh vỡ.',
          imageAsset: 'assets/images/other_step1.png',
        ),
        WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFFFF2DE),
          title: 'Bọc trong hộp cứng',
          desc: 'Bọc giấy/bìa dày, cho vào hộp cứng và dán kín.',
          imageAsset: 'assets/images/other_step3.png',
        ),
        WasteStep(
          icon: Icons.label_outline,
          iconBg: Color(0xFFEAF2FF),
          title: 'Ghi cảnh báo',
          desc: 'Ghi “đồ vỡ/cạnh sắc” rồi đưa vào nhóm rác còn lại.',
          imageAsset: 'assets/images/other_step4.png',
        ),
      ];
    }
  }
  if (canonical == 'metal_glass' && condition.intactness == 'broken') {
    return const [
      WasteStep(
        icon: Icons.pan_tool_alt_outlined,
        iconBg: Color(0xFFFFE8E8),
        title: 'Thu gom an toàn',
        desc: 'Dùng găng tay hoặc dụng cụ để gom mảnh vỡ.',
        imageAsset: 'assets/images/metal_glass_step3.png',
      ),
      WasteStep(
        icon: Icons.inventory_2_outlined,
        iconBg: Color(0xFFFFF2DE),
        title: 'Bọc và cố định',
        desc: 'Bọc nhiều lớp giấy/bìa, đặt trong hộp cứng và dán kín.',
        imageAsset: 'assets/images/metal_glass_step5.png',
      ),
      WasteStep(
        icon: Icons.label_outline,
        iconBg: Color(0xFFEAF2FF),
        title: 'Ghi cảnh báo',
        desc: 'Đánh dấu “thủy tinh vỡ” trước khi đưa tới điểm thu gom phù hợp.',
        imageAsset: 'assets/images/metal_glass_step6.png',
      ),
    ];
  }
  return wasteInfoForKey(canonical).steps;
}

const _purple = Color(0xFF2D1676);

final Map<String, WasteInfo> kWasteKB = {
  'organic': WasteInfo(
    key: 'organic',
    title: 'Rác hữu cơ',
    subtitle: 'Thức ăn thừa, vỏ rau củ, trái cây và lá cây…',
    recyclable: false,
    chips: const ['Dễ phân hủy', 'Có thể ủ'],
    accent: const Color(0xFF2E7D32),
    steps: const [
      WasteStep(
        icon: Icons.layers_outlined,
        iconBg: Color(0xFFE9F7EE),
        title: 'Tách bao bì',
        desc: 'Bỏ túi nilon, hộp, dây buộc và vật không phân hủy.',
        imageAsset: 'assets/images/organic_step1.png',
      ),
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Giảm nước và mùi',
        desc: 'Chắt bớt nước, để ráo và buộc kín.',
        imageAsset: 'assets/images/organic_step2.png',
      ),
      WasteStep(
        icon: Icons.compost_outlined,
        iconBg: Color(0xFFF2EFFA),
        title: 'Thu gom hoặc ủ',
        desc: 'Bỏ đúng thùng hữu cơ hoặc ủ compost nếu phù hợp.',
        imageAsset: 'assets/images/organic_step4.png',
      ),
    ],
  ),
  'plastic': WasteInfo(
    key: 'plastic',
    title: 'Rác nhựa',
    subtitle: 'Chai, ly, hộp, túi và bao bì nhựa…',
    recyclable: true,
    chips: const ['Làm sạch', 'Tái chế'],
    accent: _purple,
    steps: const [
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Làm rỗng',
        desc: 'Đổ hết chất lỏng và thức ăn còn lại.',
        imageAsset: 'assets/images/plastic_step1.png',
      ),
      WasteStep(
        icon: Icons.cleaning_services_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Tráng sơ và để khô',
        desc: 'Làm sạch vừa đủ để không gây mùi hoặc làm bẩn vật liệu khác.',
        imageAsset: 'assets/images/plastic_step2.png',
      ),
      WasteStep(
        icon: Icons.compress,
        iconBg: Color(0xFFFFF2DE),
        title: 'Gom gọn',
        desc: 'Ép chai hoặc gấp túi, màng nhựa để giảm thể tích.',
        imageAsset: 'assets/images/plastic_step3.png',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Bỏ đúng nơi',
        desc: 'Đưa nhựa sạch, khô tới thùng hoặc điểm tái chế.',
        imageAsset: 'assets/images/plastic_step4.png',
      ),
    ],
  ),
  'paper': WasteInfo(
    key: 'paper',
    title: 'Rác giấy',
    subtitle: 'Giấy báo, giấy văn phòng, hộp giấy và carton…',
    recyclable: true,
    chips: const ['Giữ khô', 'Tái chế'],
    accent: const Color(0xFFB7791F),
    steps: const [
      WasteStep(
        icon: Icons.dry_outlined,
        iconBg: Color(0xFFF2EFFA),
        title: 'Giữ khô',
        desc: 'Tách giấy khỏi rác ướt và chai lọ còn nước.',
        imageAsset: 'assets/images/paper_step1.png',
      ),
      WasteStep(
        icon: Icons.fact_check_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Lọc giấy tái chế',
        desc: 'Giữ giấy sạch; loại giấy mốc, ướt nát hoặc dính nhiều thức ăn.',
        imageAsset: 'assets/images/paper_step2.png',
      ),
      WasteStep(
        icon: Icons.unfold_more_rounded,
        iconBg: Color(0xFFFFF2DE),
        title: 'Làm phẳng',
        desc: 'Gấp carton và gom giấy vụn vào bao sạch.',
        imageAsset: 'assets/images/paper_step3.png',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFEAF2FF),
        title: 'Gom để tái chế',
        desc: 'Giữ khô đến khi bàn giao cho điểm thu gom giấy.',
        imageAsset: 'assets/images/paper_step4.png',
      ),
    ],
  ),
  'metal_glass': WasteInfo(
    key: 'metal_glass',
    title: 'Kim loại / Thủy tinh',
    subtitle: 'Lon, hộp kim loại, chai và lọ thủy tinh…',
    recyclable: true,
    chips: const ['Sạch khô', 'Cẩn thận đồ vỡ'],
    accent: const Color(0xFF64748B),
    steps: const [
      WasteStep(
        icon: Icons.water_drop_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Làm rỗng và tráng sơ',
        desc: 'Đổ hết chất lỏng, loại bỏ cặn bẩn.',
        imageAsset: 'assets/images/metal_glass_step1.png',
      ),
      WasteStep(
        icon: Icons.dry_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Để khô',
        desc: 'Để ráo trước khi gom để tránh mùi và rò rỉ.',
        imageAsset: 'assets/images/metal_glass_step2.png',
      ),
      WasteStep(
        icon: Icons.shield_outlined,
        iconBg: Color(0xFFFFF2DE),
        title: 'Bảo đảm an toàn',
        desc: 'Giữ chai lọ nguyên riêng; bọc kín vật vỡ hoặc sắc nhọn.',
        imageAsset: 'assets/images/metal_glass_step3.png',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Gom riêng để tái chế',
        desc: 'Đưa tới điểm thu gom kim loại hoặc thủy tinh phù hợp.',
        imageAsset: 'assets/images/metal_glass_step6.png',
      ),
    ],
  ),
  'inorganic_other': WasteInfo(
    key: 'inorganic_other',
    title: 'Rác vô cơ khác',
    subtitle: 'Xốp, cao su, sành sứ vỡ, gạch đá và xà bần…',
    recyclable: false,
    chips: const ['Rác còn lại', 'Xử lý an toàn'],
    accent: const Color(0xFF6B7280),
    steps: const [
      WasteStep(
        icon: Icons.layers_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Tách khỏi rác tái chế',
        desc: 'Không trộn với giấy, nhựa, kim loại hoặc thủy tinh sạch.',
        imageAsset: 'assets/images/other_step1.png',
      ),
      WasteStep(
        icon: Icons.inventory_2_outlined,
        iconBg: Color(0xFFFFF2DE),
        title: 'Đóng gói an toàn',
        desc: 'Đồ nhỏ buộc kín; vật vỡ phải bọc giấy/bìa dày.',
        imageAsset: 'assets/images/other_step3.png',
      ),
      WasteStep(
        icon: Icons.local_shipping_outlined,
        iconBg: Color(0xFFEAF2FF),
        title: 'Đưa đúng nơi',
        desc: 'Rác nhỏ theo tuyến rác còn lại; xà bần phải chuyển riêng.',
        imageAsset: 'assets/images/other_step4.png',
      ),
    ],
  ),
  'hazardous': WasteInfo(
    key: 'hazardous',
    title: 'Rác nguy hại',
    subtitle: 'Pin, bóng đèn, hóa chất, bình xịt và vật sắc nhọn…',
    recyclable: false,
    chips: const ['Nguy hiểm', 'Thu gom riêng'],
    accent: const Color(0xFFD32F2F),
    steps: const [
      WasteStep(
        icon: Icons.warning_amber_rounded,
        iconBg: Color(0xFFFFE8E8),
        title: 'Tách riêng',
        desc: 'Không bỏ chung với rác sinh hoạt hoặc rác tái chế.',
        imageAsset: 'assets/images/hazardous_step1.png',
      ),
      WasteStep(
        icon: Icons.block,
        iconBg: Color(0xFFFFF2DE),
        title: 'Giữ nguyên trạng',
        desc: 'Không đập vỡ, chọc thủng, đốt hoặc tự tháo mở.',
        imageAsset: 'assets/images/hazardous_step2.png',
      ),
      WasteStep(
        icon: Icons.inventory_2_outlined,
        iconBg: Color(0xFFF2F6F4),
        title: 'Đóng gói phù hợp',
        desc: 'Dùng hộp cứng hoặc bao bì kín, giữ nhãn gốc nếu có.',
        imageAsset: 'assets/images/hazardous_step3.png',
      ),
      WasteStep(
        icon: Icons.label_outline,
        iconBg: Color(0xFFEAF2FF),
        title: 'Ghi cảnh báo',
        desc: 'Đánh dấu rõ loại rác và nguy cơ rò rỉ hoặc sắc nhọn.',
        imageAsset: 'assets/images/hazardous_step4.png',
      ),
      WasteStep(
        icon: Icons.location_on_outlined,
        iconBg: Color(0xFFF2EFFA),
        title: 'Mang tới điểm tiếp nhận',
        desc:
            'Bàn giao cho điểm thu pin, điện tử, hóa chất hoặc rác y tế phù hợp.',
        imageAsset: 'assets/images/hazardous_step6.png',
      ),
    ],
  ),
};

WasteInfo wasteInfoForKey(String key) =>
    kWasteKB[_canonicalKey(key)] ?? kWasteKB['inorganic_other']!;
