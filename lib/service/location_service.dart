import 'package:geolocator/geolocator.dart';
import '../models/models.dart';
import '../models/sos_model.dart';

class LocationService {
  static LocationService? _instance;
  static LocationService get instance => _instance ??= LocationService._();
  LocationService._();

  Position? _lastPosition;
  Position? get lastPosition => _lastPosition;

  // Check and request location permission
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

  // Get current position
  Future<Position?> getCurrentPosition() async {
    bool hasPermission = await checkPermission();
    if (!hasPermission) return null;

    try {
      _lastPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      return _lastPosition;
    } catch (e) {
      return null;
    }
  }

  // Stream position updates
  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  // Instance method - distance in meters
  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  // FIX: Static method - firestore_service.dart dùng LocationService.calculateDistance(...)
  static double calculateDistanceStatic(
      double lat1, double lon1, double lat2, double lon2) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  // Instance format distance
  String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
  }

  // FIX: Static formatDistance - nearby_agencies_screen dùng LocationService.formatDistance(dist)
  static String formatDistanceStatic(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} m';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
  }

  // FIX: Static getNearbyAgencies - nearby_agencies_screen dùng LocationService.getNearbyAgencies(...)
  static List<Agency> getNearbyAgencies(double userLat, double userLng, String type) {
    List<Map<String, dynamic>> mockData = [];

    if (type == 'police') {
      mockData = [
        {
          'name': 'Công An Phường Bến Nghé',
          'phone': '02838222384',
          'address': '100 Pasteur, Quận 1, TP.HCM',
          'latitude': userLat + 0.003,
          'longitude': userLng + 0.002,
          'type': 'police',
        },
        {
          'name': 'Công An Quận 1',
          'phone': '02838296628',
          'address': '268 Trần Hưng Đạo, Quận 1, TP.HCM',
          'latitude': userLat + 0.005,
          'longitude': userLng - 0.003,
          'type': 'police',
        },
        {
          'name': 'Cảnh Sát 113',
          'phone': '113',
          'address': 'Số khẩn cấp toàn quốc',
          'latitude': userLat,
          'longitude': userLng,
          'type': 'police',
        },
      ];
    } else if (type == 'fire') {
      mockData = [
        {
          'name': 'PCCC Quận 1',
          'phone': '02838100435',
          'address': '15 Điện Biên Phủ, Quận 1, TP.HCM',
          'latitude': userLat + 0.004,
          'longitude': userLng + 0.001,
          'type': 'fire',
        },
        {
          'name': 'Cứu Hỏa 114',
          'phone': '114',
          'address': 'Số khẩn cấp toàn quốc',
          'latitude': userLat,
          'longitude': userLng,
          'type': 'fire',
        },
        {
          'name': 'PCCC Quận 3',
          'phone': '02838427350',
          'address': '162 Nguyễn Đình Chiểu, Quận 3',
          'latitude': userLat + 0.007,
          'longitude': userLng + 0.005,
          'type': 'fire',
        },
      ];
    } else {
      // hospital / medical
      mockData = [
        {
          'name': 'Bệnh Viện Chợ Rẫy',
          'phone': '02838554137',
          'address': '201B Nguyễn Chí Thanh, Quận 5',
          'latitude': userLat + 0.002,
          'longitude': userLng + 0.006,
          'type': 'hospital',
        },
        {
          'name': 'Cấp Cứu 115',
          'phone': '115',
          'address': 'Số khẩn cấp toàn quốc',
          'latitude': userLat,
          'longitude': userLng,
          'type': 'hospital',
        },
        {
          'name': 'BV Đại Học Y Dược',
          'phone': '02838552307',
          'address': '215 Hồng Bàng, Quận 5, TP.HCM',
          'latitude': userLat + 0.006,
          'longitude': userLng - 0.002,
          'type': 'hospital',
        },
      ];
    }

    return mockData.map((data) {
      return Agency(
        name: data['name'],
        address: data['address'],
        phone: data['phone'],
        latitude: data['latitude'],
        longitude: data['longitude'],
        type: data['type'],
      );
    }).toList();
  }

  // Instance getMockAgencies (giữ để tương thích với co_quan_screen.dart)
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
      distance: Geolocator.distanceBetween(
          userLat, userLng, a.latitude, a.longitude),
    ))
        .toList()
      ..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
  }
}