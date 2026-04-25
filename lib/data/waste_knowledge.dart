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

  const WasteStep({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.desc,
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
    'Mang tới điểm thu gom rác nguy hại.',
  ],
  'metal': const [
    'Tráng sạch và để khô trước khi gom.',
    'Nếu sắc nhọn: bọc kín và dán cảnh báo.',
    'Gom riêng và chuyển theo kênh thu gom/tái chế địa phương.',
  ],
  'organic': const [
    'Tách riêng rác hữu cơ khỏi nhựa/kim loại/giấy.',
    'Gạt bớt nước và bỏ vào túi/thùng kín.',
    'Đổ theo tuyến thu gom tại địa phương (hoặc ủ compost nếu có điều kiện).',
  ],
  'paper_carton': const [
    'Giữ giấy khô và sạch để tái chế được.',
    'Gấp gọn/ép phẳng (đặc biệt carton).',
    'Gom riêng giấy/carton theo kênh thu gom/tái chế địa phương.',
  ],
  'plastic': const [
    'Đổ hết / giũ sạch phần thừa trước khi gom.',
    'Tráng nhanh nếu bẩn và để ráo/khô.',
    'Gom riêng, gọn để dễ thu gom/tái chế (tuỳ địa phương).',
  ],
  'rubber_tire': const [
    'Không bỏ vào thùng rác sinh hoạt thông thưỚng.',
    'Đổ nước đọng trong lốp và xếp gọn chờ thu gom.',
    'Mang đến garage/tiệm sửa xe hoặc cơ sở tái chế cao su.',
  ],
};

List<String> quickGuideForKey(String key) => kQuickGuide[key] ?? kQuickGuide['rubber_tire']!;

/// Sinh hướng dẫn chi tiết theo nhóm + tình trạng.
///
/// - V1 tập trung tránh “ép dẹt” cho túi nilon/cốc nhựa dày.
/// - Với các nhóm khác, condition chủ yếu để thay đổi câu chữ và cảnh báo.
List<WasteStep> buildDetailedSteps(String key, WasteCondition c) {
  switch (key) {
    case 'plastic':
      // Mặc định an toàn: không ép dẹt trừ khi chắc là chai ép được.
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
          desc: 'Nhựa mềm (túi/màng) nên gấp hoặc cuộn gọn, không cần ép dẹt như chai.',
        );
      } else if (isHard && compressNo) {
        step2 = const WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFFFF2DE),
          title: 'Xếp chồng / lồng gọn',
          desc: 'Đồ nhựa cứng dày (cốc/hộp) thường không ép được: xếp chồng hoặc lồng gọn để tiết kiệm chỗ.',
        );
      } else if (isHard && compressYes) {
        step2 = const WasteStep(
          icon: Icons.compress,
          iconBg: Color(0xFFFFF2DE),
          title: 'Ép gọn nếu có thể',
          desc: 'Nếu là chai mỏng ép được, ép dẹt giúp tiết kiệm diện tích lưu trữ và vận chuyển.',
        );
      } else {
        // auto/fallback
        step2 = const WasteStep(
          icon: Icons.tune,
          iconBg: Color(0xFFFFF2DE),
          title: 'Gom gọn phù hợp',
          desc: 'Nếu là túi/màng: gấp/cuộn. Nếu là chai mỏng: có thể ép dẹt. Nếu là cốc/hộp dày: xếp chồng.',
        );
      }

      final step3 = const WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Bỏ đúng kênh tái chế',
        desc: 'Gom vào thùng tái chế hoặc điểm thu gom nhựa (tuỳ địa phương).',
      );

      return [step1, step2, step3];

    case 'paper_carton':
      final oily = c.stain == 'oily';
      final wet = c.dryness == 'wet';
      final thick = c.thickness == 'thick';

      if (oily) {
        return const [
          WasteStep(
            icon: Icons.no_food_outlined,
            iconBg: Color(0xFFFFE8E8),
            title: 'Giấy dính dầu thường không tái chế',
            desc: 'Nếu dính dầu/đồ ăn nhiều, giấy thường bị loại khỏi tái chế. Hãy xử lý theo rác còn lại hoặc theo hướng dẫn địa phương.',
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
            desc: 'Nếu địa phương không có kênh tiếp nhận riêng, hãy bỏ theo rác sinh hoạt còn lại và đóng gói gọn để tránh bẩn.',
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
          desc: 'Xếp gọn giấy/carton và chuyển theo tuyến thu gom/tái chế tại địa phương (nếu có).',
        ),
      ];

    case 'metal':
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
          desc: 'Gom riêng kim loại và chuyển theo kênh thu gom/tái chế địa phương (nếu có).',
        ),
      ];

    case 'hazardous':
      final ht = c.hazardType;
      final leaking = c.leaking == 'leaking';
      String title;
      String desc;
      switch (ht) {
        case 'battery':
          title = 'Nguy cơ chập điện: cách ly hai cực';
          desc = 'Dán băng keo hai đầu cực để giảm nguy cơ chập và tránh chạm vào kim loại khác.';
          break;
        case 'bulb':
          title = 'Nguy cơ dễ vỡ: bọc chống vỡ';
          desc = 'Bọc giấy/bìa chống vỡ để hạn chế vỡ vụn, tránh va đập.';
          break;
        case 'sharp_medical':
          title = 'Nguy cơ sắc nhọn: bỏ vào chai cứng';
          desc = 'Bỏ vào chai nhựa cứng có nắp (không xuyên thủng) để tránh đâm kim.';
          break;
        case 'chemical':
          title = 'Nguy cơ hoá chất: giữ nguyên bao bì';
          desc = 'Giữ nguyên bao bì, không đổ ra môi trường. Đóng kín và xử lý theo kênh nguy hại.';
          break;
        case 'aerosol':
          title = 'Nguy cơ áp suất: không đâm thủng/đốt';
          desc = 'Không đâm thủng hoặc đốt. Để nơi thoáng, tránh nhiệt và xử lý theo kênh nguy hại.';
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
          desc: leaking ? '$desc Nếu đang rò rỉ, bọc kín thêm và ưu tiên xử lý sớm.' : desc,
        ),
        const WasteStep(
          icon: Icons.inventory_2_outlined,
          iconBg: Color(0xFFF2F6F4),
          title: 'Cách ly & dán nhãn cảnh báo',
          desc: 'Dán nhãn “nguy hại” (hoặc “sắc nhọn”, “dễ vỡ”… tuỳ trường hợp) để người thu gom dễ nhận biết.',
        ),
        const WasteStep(
          icon: Icons.location_on_outlined,
          iconBg: Color(0xFFEAF2FF),
          title: 'Mang tới điểm thu gom',
          desc: 'Đem tới điểm thu gom rác nguy hại gần nhất.',
        ),
      ];

    case 'organic':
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
          title: yard ? 'Giũ đất và buộc gọn' : (wet ? 'Gạt nước và đựng kín' : 'Đựng kín'),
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
          desc: 'Có thể ủ compost tại nhà; nếu không, bỏ đúng thùng rác hữu cơ.',
        ),
      ];

    case 'rubber_tire':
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
          desc: 'Đổ bỏ nước đọng trong lốp (tránh muỗi). Gỡ bụi bùn bám nếu có thể.',
        ),
        WasteStep(
          icon: Icons.location_on_outlined,
          iconBg: Color(0xFFF2EFFA),
          title: 'Mang đến điểm thu gom chuyên dụng',
          desc: 'Garage/tiệm sửa xe, cơ sở tái chế cao su, hoặc điểm thu gom rác cồng kềnh địa phương.',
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
        desc: 'Gom gọn (ép được thì ép, không ép được thì xếp/lồng gọn) để tiết kiệm diện tích khi thu gom.',
      ),
      WasteStep(
        icon: Icons.recycling,
        iconBg: Color(0xFFF2EFFA),
        title: 'Chuyển theo kênh thu gom',
        desc: 'Gom riêng và chuyển theo kênh thu gom/tái chế tại địa phương (nếu có).',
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
        desc: 'Không trộn giấy với đồ ướt/dính dầu để tránh không tái chế được.',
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
        desc: 'Xếp gọn giấy/carton và chuyển theo tuyến thu gom/tái chế địa phương (nếu có).',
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
        desc: 'Gom riêng kim loại/thủy tinh và chuyển theo kênh thu gom/tái chế địa phương (nếu có).',
      ),
    ],
  ),
  'rubber_tire': WasteInfo(
    key: 'rubber_tire',
    title: 'Cao su / Lốp xe',
    subtitle: 'Lốp xe máy/ô tô, giày dép cao su, đệm cao su…',
    recyclable: true,
    chips: const ['Tái chế đặc biệt', 'Kênh chuyên dụng'],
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
        desc: 'Garage/tiệm sửa xe, cơ sở tái chế cao su, hoặc điểm thu gom rác cồng kềnh.',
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
