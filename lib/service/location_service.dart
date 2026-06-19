// lib/service/location_service.dart
// THÊM MỚI:
//   - getH3EnrichedPosition(): trả Position kèm H3 index
//   - getIndoorAwarePosition(): tự động chuyển sang IPS khi trong nhà
//   - calculateDistance() dùng H3 để chính xác hơn
import 'package:geolocator/geolocator.dart';
import '../models/models.dart';
import '../models/sos_model.dart';
import '../models/indoor_location_data.dart';
import 'h3_service.dart';
import 'indoor_positioning_service.dart';

/// Kết quả vị trí đầy đủ (GPS + H3 + IPS)
class EnrichedPosition {
  final Position gpsPosition;

  /// H3 index ở resolution 8 (tracking chính xác)
  final String h3IndexRes8;

  /// H3 index ở resolution 7 (Firestore query)
  final String h3IndexRes7;

  /// Dữ liệu IPS (null nếu GPS tốt và ngoài trời)
  final IndoorLocationData? indoorData;

  const EnrichedPosition({
    required this.gpsPosition,
    required this.h3IndexRes8,
    required this.h3IndexRes7,
    this.indoorData,
  });

  double get latitude => gpsPosition.latitude;
  double get longitude => gpsPosition.longitude;

  bool get isIndoor =>
      indoorData != null &&
          indoorData!.environment != IndoorEnvironment.outdoor;
}

class LocationService {
  static LocationService? _instance;
  static LocationService get instance => _instance ??= LocationService._();
  LocationService._();

  Position? _lastPosition;
  Position? get lastPosition => _lastPosition;

  final H3Service _h3 = H3Service.instance;
  final IndoorPositioningService _ips = IndoorPositioningService.instance;

  // ─────────────────────────────────────────────────────────────────────────
  // QUYỀN & PERMISSION (giữ nguyên)
  // ─────────────────────────────────────────────────────────────────────────

  Future<bool> checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }
    if (permission == LocationPermission.deniedForever) return false;
    return true;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LẤY VỊ TRÍ GPS ĐƠN GIẢN (tương thích ngược)
  // ─────────────────────────────────────────────────────────────────────────

  Future<Position?> getCurrentPosition() async {
    bool hasPermission = await checkPermission();
    if (!hasPermission) return null;

    try {
      _lastPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return _lastPosition;
    } catch (e) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // MỚI: LẤY VỊ TRÍ ĐẦY ĐỦ (GPS + H3 + IPS)
  // ─────────────────────────────────────────────────────────────────────────

  /// Lấy vị trí đầy đủ với H3 index và dữ liệu IPS.
  /// Dùng cho sendEmergency, sendSOS, updateUserLocation.
  Future<EnrichedPosition?> getEnrichedPosition() async {
    final pos = await getCurrentPosition();
    if (pos == null) return null;

    _lastPosition = pos;

    // Tính H3 index ở cả hai resolution
    final h3Res8 = _h3.getH3Index(pos.latitude, pos.longitude,
        resolution: H3Service.resTracking);
    final h3Res7 = _h3.getH3Index(pos.latitude, pos.longitude,
        resolution: H3Service.resFirestoreQuery);

    // Đánh giá IPS
    IndoorLocationData? indoorData;
    try {
      indoorData = await _ips.assess(pos);
      // Nếu GPS tốt và ngoài trời → không cần đính kèm IPS data
      if (indoorData.environment == IndoorEnvironment.outdoor &&
          pos.accuracy <= 15) {
        indoorData = null;
      }
    } catch (_) {
      indoorData = null;
    }

    return EnrichedPosition(
      gpsPosition: pos,
      h3IndexRes8: h3Res8,
      h3IndexRes7: h3Res7,
      indoorData: indoorData,
    );
  }

  /// Bắt đầu giám sát IPS liên tục (gọi khi SOS được kích hoạt)
  Future<void> startIndoorMonitoring() => _ips.startMonitoring();

  /// Dừng giám sát IPS
  Future<void> stopIndoorMonitoring() => _ips.stopMonitoring();

  /// Stream cập nhật IPS liên tục
  Stream<IndoorLocationData> get indoorStream => _ips.indoorStream;

  // ─────────────────────────────────────────────────────────────────────────
  // STREAM VỊ TRÍ (giữ nguyên)
  // ─────────────────────────────────────────────────────────────────────────

  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TÍNH KHOẢNG CÁCH (nâng cấp dùng H3)
  // ─────────────────────────────────────────────────────────────────────────

  /// Instance method – khoảng cách qua H3 (chính xác hơn Haversine thuần)
  double calculateDistance(
      double lat1, double lon1, double lat2, double lon2) {
    return _h3.estimateTravelDistance(lat1, lon1, lat2, lon2);
  }

  /// Static fallback – vẫn dùng Geolocator cho các nơi gọi static
  static double calculateDistanceStatic(
      double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // FORMAT DISTANCE (giữ nguyên)
  // ─────────────────────────────────────────────────────────────────────────

  String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
  }

  static String formatDistanceStatic(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // DANH SÁCH CƠ QUAN (giữ nguyên – không thay đổi)
  // ─────────────────────────────────────────────────────────────────────────

  static List<Agency> getNearbyAgencies(
      double userLat, double userLng, String type) {
    List<Map<String, dynamic>> allData = [];

    if (type == 'police') {
      allData = [
        {'name': 'Công An Phường Bến Nghé', 'phone': '02838222384',
          'address': '100 Pasteur, Quận 1', 'latitude': 10.7763, 'longitude': 106.7016},
        {'name': 'Công An Quận 1', 'phone': '02838296628',
          'address': '268 Trần Hưng Đạo, Quận 1', 'latitude': 10.7656, 'longitude': 106.6893},
        {'name': 'Công An Phường Bến Thành', 'phone': '02838291001',
          'address': '61 Lê Lai, Quận 1', 'latitude': 10.7726, 'longitude': 106.6980},
        {'name': 'Công An Quận 3', 'phone': '02838293456',
          'address': '159 Hoàng Sa, Quận 3', 'latitude': 10.7893, 'longitude': 106.6836},
        {'name': 'Công An Phường Võ Thị Sáu', 'phone': '02838292001',
          'address': '97 Trần Quốc Toản, Quận 3', 'latitude': 10.7845, 'longitude': 106.6862},
        {'name': 'Công An Quận 5', 'phone': '02838554001',
          'address': '280 An Dương Vương, Quận 5', 'latitude': 10.7528, 'longitude': 106.6583},
        {'name': 'Công An Quận Bình Thạnh', 'phone': '02835120001',
          'address': '26 Phan Văn Trị, Bình Thạnh', 'latitude': 10.8024, 'longitude': 106.7126},
        {'name': 'Công An Quận Tân Bình', 'phone': '02838110001',
          'address': '274 Cách Mạng Tháng 8, Tân Bình', 'latitude': 10.7997, 'longitude': 106.6657},
        {'name': 'Công An Quận Gò Vấp', 'phone': '02838940001',
          'address': '12 Nguyễn Kiệm, Gò Vấp', 'latitude': 10.8349, 'longitude': 106.6829},
        {'name': 'Công An Quận 7', 'phone': '02837731001',
          'address': '188 Huỳnh Tấn Phát, Quận 7', 'latitude': 10.7396, 'longitude': 106.7210},
        {'name': 'Công An Quận 10', 'phone': '02839570001',
          'address': '391 Lý Thường Kiệt, Quận 10', 'latitude': 10.7716, 'longitude': 106.6635},
        {'name': 'Công An TP Thủ Đức', 'phone': '02837300001',
          'address': '11 Tô Ngọc Vân, Thủ Đức', 'latitude': 10.8416, 'longitude': 106.7484},
        {'name': 'Cảnh Sát 113', 'phone': '113',
          'address': 'Số khẩn cấp toàn quốc', 'latitude': 10.7769, 'longitude': 106.7009},
      ];
    } else if (type == 'fire') {
      allData = [
        {'name': 'PCCC Số 1 – Quận 1', 'phone': '02838100435',
          'address': '15 Điện Biên Phủ, Quận 1', 'latitude': 10.7812, 'longitude': 106.6998},
        {'name': 'PCCC Số 2 – Quận 3', 'phone': '02838427350',
          'address': '162 Nguyễn Đình Chiểu, Quận 3', 'latitude': 10.7871, 'longitude': 106.6833},
        {'name': 'PCCC Số 4 – Quận 5', 'phone': '02838550123',
          'address': '96 Trần Phú, Quận 5', 'latitude': 10.7516, 'longitude': 106.6629},
        {'name': 'PCCC Số 5 – Bình Thạnh', 'phone': '02835120456',
          'address': '10 Bạch Đằng, Bình Thạnh', 'latitude': 10.8035, 'longitude': 106.7142},
        {'name': 'PCCC Số 7 – Tân Bình', 'phone': '02838113001',
          'address': '180 Trường Chinh, Tân Bình', 'latitude': 10.8109, 'longitude': 106.6524},
        {'name': 'PCCC Số 8 – Gò Vấp', 'phone': '02838940456',
          'address': '5 Lê Đức Thọ, Gò Vấp', 'latitude': 10.8381, 'longitude': 106.6759},
        {'name': 'PCCC Số 10 – Quận 7', 'phone': '02837731456',
          'address': '99 Nguyễn Thị Thập, Quận 7', 'latitude': 10.7356, 'longitude': 106.7197},
        {'name': 'PCCC TP Thủ Đức', 'phone': '02837300456',
          'address': '88 Võ Văn Ngân, Thủ Đức', 'latitude': 10.8508, 'longitude': 106.7718},
        {'name': 'Cứu Hỏa 114', 'phone': '114',
          'address': 'Số khẩn cấp toàn quốc', 'latitude': 10.7769, 'longitude': 106.7009},
      ];
    } else {
      allData = [
        {'name': 'BV Nhi Đồng 1', 'phone': '02838554166',
          'address': '341 Sư Vạn Hạnh, Quận 10', 'latitude': 10.7696, 'longitude': 106.6661},
        {'name': 'BV Từ Dũ', 'phone': '02838395117',
          'address': '284 Cống Quỳnh, Quận 1', 'latitude': 10.7573, 'longitude': 106.6899},
        {'name': 'BV Chợ Rẫy', 'phone': '02838554137',
          'address': '201B Nguyễn Chí Thanh, Quận 5', 'latitude': 10.7537, 'longitude': 106.6603},
        {'name': 'BV Đại Học Y Dược', 'phone': '02838552307',
          'address': '215 Hồng Bàng, Quận 5', 'latitude': 10.7521, 'longitude': 106.6572},
        {'name': 'BV Thống Nhất', 'phone': '02838444451',
          'address': '1 Lý Thường Kiệt, Quận 10', 'latitude': 10.7767, 'longitude': 106.6706},
        {'name': 'BV 115', 'phone': '02839574400',
          'address': '527 Sư Vạn Hạnh, Quận 10', 'latitude': 10.7743, 'longitude': 106.6628},
        {'name': 'BV Bình Dân', 'phone': '02838410421',
          'address': '371 Điện Biên Phủ, Bình Thạnh', 'latitude': 10.7979, 'longitude': 106.7031},
        {'name': 'BV Nhân Dân Gia Định', 'phone': '02835222222',
          'address': '1 Nơ Trang Long, Bình Thạnh', 'latitude': 10.8103, 'longitude': 106.7037},
        {'name': 'BV Phạm Ngọc Thạch', 'phone': '02838642597',
          'address': '120 Hùng Vương, Quận 5', 'latitude': 10.7551, 'longitude': 106.6510},
        {'name': 'BV FV (Quận 7)', 'phone': '02854113333',
          'address': '6 Nguyễn Lương Bằng, Quận 7', 'latitude': 10.7270, 'longitude': 106.7218},
        {'name': 'BV Ung Bướu – CS 2', 'phone': '02835301055',
          'address': '3201A Phạm Hữu Lầu, Quận 9', 'latitude': 10.8590, 'longitude': 106.8034},
        {'name': 'Cấp Cứu 115', 'phone': '115',
          'address': 'Số khẩn cấp toàn quốc', 'latitude': 10.7769, 'longitude': 106.7009},
      ];
    }

    final h3Svc = H3Service.instance;
    final agencies = allData.map((data) {
      return Agency(
        name: data['name'] as String,
        address: data['address'] as String,
        phone: data['phone'] as String,
        latitude: (data['latitude'] as num).toDouble(),
        longitude: (data['longitude'] as num).toDouble(),
        type: type,
      );
    }).toList();

    // Sắp xếp theo khoảng cách H3 (chính xác hơn)
    agencies.sort((a, b) {
      final da = h3Svc.estimateTravelDistance(
          userLat, userLng, a.latitude, a.longitude);
      final db = h3Svc.estimateTravelDistance(
          userLat, userLng, b.latitude, b.longitude);
      return da.compareTo(db);
    });

    return agencies;
  }

  List<AgencyModel> getMockAgencies(
      String type, double userLat, double userLng) {
    final agencies = getNearbyAgencies(userLat, userLng, type);
    return agencies
        .map((a) => AgencyModel(
      name: a.name,
      phone: a.phone,
      address: a.address,
      latitude: a.latitude,
      longitude: a.longitude,
      type: a.type,
      distance: _h3.estimateTravelDistance(
          userLat, userLng, a.latitude, a.longitude),
    ))
        .toList()
      ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
  }
}