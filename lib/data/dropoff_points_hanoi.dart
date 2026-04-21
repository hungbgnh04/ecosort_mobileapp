class DropoffPoint {
  final String id;
  final String name;
  final String address;
  final String? phone;
  final String hours;
  final String acceptsNote;

  const DropoffPoint({
    required this.id,
    required this.name,
    required this.address,
    required this.hours,
    required this.acceptsNote,
    this.phone,
  });
}

/// Hanoi drop-off points (from user-provided list).
/// Coordinates are obtained via Google Geocoding API at runtime and cached.
const List<DropoffPoint> hanoiDropoffPoints = [
  DropoffPoint(
    id: 'dai_la_199',
    name: 'Điểm tái sử dụng túi (199 Đại La)',
    address: '199 Đại La, Hai Bà Trưng, Hà Nội',
    phone: '0326065097',
    hours: '8:30–12:00 & 14:30–19:00 (hàng ngày)',
    acceptsNote: 'Thu túi nilon / túi giấy cũ sạch (còn dùng được) để tái sử dụng.',
  ),
  DropoffPoint(
    id: 'balala_co_linh',
    name: 'Nước khoáng tre Balala',
    address: 'Số 20/202/12 Cổ Linh, Long Biên, Hà Nội',
    phone: '0987570455',
    hours: 'Mở cửa cả ngày (liên hệ trước nếu gửi buổi tối)',
    acceptsNote:
        'Thu rác khó tái chế (bao bì, nilon, vỏ hộp sữa, khay xốp, đồ nhựa 1 lần, thủy tinh, thiết bị điện tử, quần áo…). Pin cũ tối đa 20 viên.',
  ),
  DropoffPoint(
    id: 'canh_sen_hong',
    name: 'Cánh Sen Hồng',
    address: '42 Trần Điền, Hoàng Mai, Hà Nội',
    hours: 'T2: 14:00–18:30; T3–T7: 8:30–17:30',
    acceptsNote: 'Chỉ nhận vỏ hộp sữa và pin cũ (tối đa 20 viên).',
  ),
  DropoffPoint(
    id: 'green_life_dai_la',
    name: 'Trụ sở Green Life',
    address: 'P306 cầu thang 2, nhà A3 ngõ 128C Đại La, Hai Bà Trưng, Hà Nội',
    phone: '0398229633',
    hours: '8:00–19:30 (hàng ngày)',
    acceptsNote: 'Nhận vỏ hộp sữa, dầu ăn thừa, đồ đóng đơn (giấy, bìa, chai lọ, bọc chống sốc cũ).',
  ),
  DropoffPoint(
    id: 'pho_sach_doi_rac',
    name: 'Đổi rác lấy cây (Phố Sách Hà Nội)',
    address: 'Phố Sách Hà Nội, Hoàn Kiếm, Hà Nội',
    phone: '0398229633',
    hours: '8:00–17:00 (thứ 6 cuối cùng mỗi tháng)',
    acceptsNote: 'Nhận bao bì nhựa, giấy, kim loại, vỏ hộp sữa, dầu ăn thừa để đổi cây/sản phẩm tái chế.',
  ),
];
