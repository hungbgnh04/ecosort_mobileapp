class DropoffPoint {
  final String id;
  final String name;
  final String address;
  final String? phone;
  final String hours;
  final String acceptsNote;
  final double latitude;
  final double longitude;
  final List<String> supportedWasteTypes;

  const DropoffPoint({
    required this.id,
    required this.name,
    required this.address,
    required this.hours,
    required this.acceptsNote,
    required this.latitude,
    required this.longitude,
    this.supportedWasteTypes = const <String>[],
    this.phone,
  });
}

/// Danh sách điểm thu gom rác tại Hà Nội.
/// Phân loại theo 3 nhóm: recyclable | hazardous | organic
/// Nguồn: Vietnam Recycles (VNTC), Chi cục BVMT HN, TAGOM, GreenLife, URENCO (2024–2025).
const List<DropoffPoint> hanoiDropoffPoints = [
  // ─── TÁI CHẾ (recyclable) ───────────────────────────────────────────────
  DropoffPoint(
    id: 'dai_la_199',
    name: 'Điểm tái sử dụng túi (199 Đại La)',
    address: '199 Đại La, Hai Bà Trưng, Hà Nội',
    phone: '0326065097',
    hours: '8:30–12:00 & 14:30–19:00 (hàng ngày)',
    acceptsNote:
        'Thu túi nilon / túi giấy cũ sạch (còn dùng được) để tái sử dụng.',
    latitude: 21.0039,
    longitude: 105.8469,
    supportedWasteTypes: ['recyclable'],
  ),

  DropoffPoint(
    id: 'green_life_dai_la',
    name: 'Trụ sở Green Life',
    address: 'P306 cầu thang 2, nhà A3 ngõ 128C Đại La, Hai Bà Trưng, Hà Nội',
    phone: '0398229633',
    hours: '8:00–19:30 (hàng ngày)',
    acceptsNote:
        'Nhận vỏ hộp sữa, dầu ăn thừa, đồ đóng đơn (giấy, bìa, chai lọ, bọc chống sốc cũ).',
    latitude: 21.0008,
    longitude: 105.8446,
    supportedWasteTypes: ['recyclable', 'organic'],
  ),

  DropoffPoint(
    id: 'canh_sen_hong',
    name: 'Cánh Sen Hồng',
    address: '42 Trần Điền, Hoàng Mai, Hà Nội',
    hours: 'T2: 14:00–18:30; T3–T7: 8:30–17:30',
    acceptsNote: 'Chỉ nhận vỏ hộp sữa và pin cũ (tối đa 20 viên/lần).',
    latitude: 20.9884,
    longitude: 105.8460,
    supportedWasteTypes: ['recyclable', 'hazardous'],
  ),

  DropoffPoint(
    id: 'pho_sach_doi_rac',
    name: 'Đổi rác lấy cây (Phố Sách Hà Nội)',
    address: '19 Đinh Lễ, Hoàn Kiếm, Hà Nội',
    phone: '0398229633',
    hours: '8:00–17:00 (thứ 6 cuối cùng mỗi tháng)',
    acceptsNote:
        'Nhận bao bì nhựa, giấy, kim loại, vỏ hộp sữa, dầu ăn thừa để đổi cây/sản phẩm tái chế.',
    latitude: 21.0261,
    longitude: 105.8512,
    supportedWasteTypes: ['recyclable', 'organic'],
  ),

  DropoffPoint(
    id: 'tagom_cau_giay',
    name: 'TAGOM – Đổi rác lấy quà (Cầu Giấy)',
    address: 'Công viên Cầu Giấy, Cầu Giấy, Hà Nội',
    hours: 'Theo lịch sự kiện hàng tháng (theo dõi Fanpage TAGOM)',
    acceptsNote:
        'Thu nhựa, giấy, kim loại, rác điện tử, pin cũ. Đổi điểm lấy quà tái chế.',
    latitude: 21.0317,
    longitude: 105.7984,
    supportedWasteTypes: ['recyclable', 'hazardous'],
  ),

  DropoffPoint(
    id: 'balala_co_linh',
    name: 'Nước khoáng tre Balala (Long Biên)',
    address: '20/202/12 Cổ Linh, Long Biên, Hà Nội',
    phone: '0987570455',
    hours: 'Mở cửa cả ngày (liên hệ trước buổi tối)',
    acceptsNote:
        'Thu rác khó tái chế: bao bì, nilon, vỏ hộp sữa, khay xốp, nhựa 1 lần, thủy tinh, điện tử, quần áo. Pin ≤ 20 viên/lần.',
    latitude: 21.0435,
    longitude: 105.9034,
    supportedWasteTypes: ['recyclable', 'hazardous'],
  ),

  DropoffPoint(
    id: 'phe_lieu_dong_da',
    name: 'Vựa phế liệu Khâm Thiên (Đống Đa)',
    address: '68 Khâm Thiên, Đống Đa, Hà Nội',
    hours: '7:00–18:00 (T2–T7)',
    acceptsNote:
        'Thu mua giấy vụn, bìa carton, chai nhựa, lon nhôm, sắt thép, inox, đồng. Có thể đến tận nơi nếu số lượng lớn.',
    latitude: 21.0201,
    longitude: 105.8427,
    supportedWasteTypes: ['recyclable'],
  ),

  DropoffPoint(
    id: 'phe_lieu_cau_giay',
    name: 'Thu mua phế liệu Trần Thái Tông (Cầu Giấy)',
    address: '12 Trần Thái Tông, Cầu Giấy, Hà Nội',
    hours: '7:00–18:00 (T2–T7)',
    acceptsNote:
        'Thu mua nhựa, giấy, kim loại, thiết bị điện tử cũ. Có cân tại chỗ.',
    latitude: 21.0291,
    longitude: 105.7918,
    supportedWasteTypes: ['recyclable'],
  ),

  DropoffPoint(
    id: 'phe_lieu_hoang_mai',
    name: 'Thu mua phế liệu Hoàng Mai',
    address: '150 Trương Định, Hoàng Mai, Hà Nội',
    hours: '7:00–18:00 (T2–T7)',
    acceptsNote:
        'Thu mua giấy, nhựa, kim loại, thiết bị điện cũ. Phục vụ khu vực Hoàng Mai – Tương Mai.',
    latitude: 20.9936,
    longitude: 105.8526,
    supportedWasteTypes: ['recyclable'],
  ),

  // ─── NGUY HẠI (hazardous) ────────────────────────────────────────────────
  DropoffPoint(
    id: 'chi_cuc_bvmt',
    name: 'Chi cục Bảo vệ Môi trường Hà Nội',
    address: '17 Trung Yên 3, Trung Hòa, Cầu Giấy, Hà Nội',
    phone: '024 3556 2530',
    hours: '8:00–17:00 (T2–T6)',
    acceptsNote:
        'Tiếp nhận rác thải nguy hại: pin, ắc quy, bóng đèn, hóa chất. Có thể tư vấn thu gom tận nơi với khối lượng lớn.',
    latitude: 21.0155,
    longitude: 105.7985,
    supportedWasteTypes: ['hazardous'],
  ),

  DropoffPoint(
    id: 'ubnd_nghia_tan',
    name: 'Điểm thu gom UBND P. Nghĩa Tân',
    address: '45 Nghĩa Tân, Cầu Giấy, Hà Nội',
    hours: '8:00–17:00 (T2–T6)',
    acceptsNote:
        'Thu gom pin, bóng đèn, rác điện tử theo chương trình Vietnam Recycles. Nên gọi điện xác nhận lịch tiếp nhận.',
    latitude: 21.0484,
    longitude: 105.8073,
    supportedWasteTypes: ['hazardous'],
  ),

  DropoffPoint(
    id: 'ubnd_quan_thanh',
    name: 'Điểm thu gom UBND P. Quán Thánh',
    address: '12-14 Phan Đình Phùng, Ba Đình, Hà Nội',
    hours: '8:00–17:00 (T2–T6)',
    acceptsNote:
        'Thu gom pin, ắc quy, thiết bị điện tử, bóng đèn (chương trình VNTC). Liên hệ phường xác nhận trước khi mang đến.',
    latitude: 21.0383,
    longitude: 105.8432,
    supportedWasteTypes: ['hazardous'],
  ),

  DropoffPoint(
    id: 'ubnd_thanh_cong',
    name: 'Điểm thu gom UBND P. Thành Công',
    address: '9 Thành Công, Ba Đình, Hà Nội',
    hours: '8:00–17:00 (T2–T6)',
    acceptsNote:
        'Thu gom pin, ắc quy, bóng đèn, rác điện tử theo chương trình phân loại tại nguồn. Liên hệ phường để xác nhận.',
    latitude: 21.0258,
    longitude: 105.8256,
    supportedWasteTypes: ['hazardous'],
  ),

  DropoffPoint(
    id: 'bao_tang_b52',
    name: 'Điểm thu gom pin – Bảo tàng Chiến thắng B52',
    address: '157 Đội Cấn, Ba Đình, Hà Nội',
    hours: '8:00–17:00 (T3–CN)',
    acceptsNote:
        'Thùng thu gom pin cũ đặt tại sảnh vào. Không nhận ắc quy xe máy/ô tô.',
    latitude: 21.0368,
    longitude: 105.8291,
    supportedWasteTypes: ['hazardous'],
  ),

  DropoffPoint(
    id: 'vntc_hotline',
    name: 'Vietnam Recycles – Thu gom tận nơi',
    address: 'Toàn địa bàn Hà Nội (đặt lịch qua hotline)',
    phone: '0933882205',
    hours: '8:00–17:00 (T2–T6)',
    acceptsNote:
        'Thu gom điện thoại, máy tính, tivi, máy in, pin, tai nghe hỏng. Dịch vụ đến tận nhà miễn phí nếu đủ điều kiện số lượng. Website: vietnamrecycles.com',
    latitude: 21.0245,
    longitude: 105.8412,
    supportedWasteTypes: ['hazardous'],
  ),

  // ─── HỮU CƠ (organic) ───────────────────────────────────────────────────
  DropoffPoint(
    id: 'composting_me_tri',
    name: 'Điểm ủ compost thí điểm Mễ Trì',
    address: 'Tổ dân phố Mễ Trì Thượng, Nam Từ Liêm, Hà Nội',
    hours: 'Hàng ngày theo lịch xe thu gom của phường',
    acceptsNote:
        'Thu rác thực phẩm (thức ăn thừa, rau củ, vỏ trái cây). Phân loại vào túi xanh lá theo QĐ 87/2025/QĐ-UBND. Không bỏ lẫn nhựa/kim loại.',
    latitude: 21.0008,
    longitude: 105.7768,
    supportedWasteTypes: ['organic'],
  ),

  DropoffPoint(
    id: 'urenco_organic_hoan_kiem',
    name: 'URENCO – Thu gom hữu cơ Hoàn Kiếm',
    address: 'Điểm tập kết theo tuyến phường, quận Hoàn Kiếm, Hà Nội',
    phone: '024 3825 2928',
    hours: '6:00–8:00 & 17:00–19:00 (hàng ngày)',
    acceptsNote:
        'Thu rác thực phẩm phân loại (túi xanh lá). Quận Hoàn Kiếm thí điểm phân loại tại nguồn. Liên hệ URENCO hoặc tổ trưởng tổ dân phố.',
    latitude: 21.0285,
    longitude: 105.8542,
    supportedWasteTypes: ['organic'],
  ),

  DropoffPoint(
    id: 'urenco_organic_ba_dinh',
    name: 'URENCO – Thu gom hữu cơ Ba Đình',
    address: 'Điểm tập kết theo tuyến phường, quận Ba Đình, Hà Nội',
    phone: '024 3825 2928',
    hours: '6:00–8:00 & 17:00–19:00 (hàng ngày)',
    acceptsNote:
        'Thu rác thực phẩm phân loại vào túi xanh lá. Ba Đình là một trong các quận thí điểm phân loại rác tại nguồn đầu tiên của Hà Nội.',
    latitude: 21.0350,
    longitude: 105.8370,
    supportedWasteTypes: ['organic'],
  ),
];
