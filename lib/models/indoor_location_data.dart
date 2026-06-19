// lib/models/indoor_location_data.dart
//
// Model dữ liệu định vị trong nhà (IPS – Indoor Positioning System)
// Hỗ trợ: BLE Beacons, Wi-Fi RTT, áp suất khí quyển (floor estimation)
// ─────────────────────────────────────────────────────────────────────────────

import 'package:cloud_firestore/cloud_firestore.dart';

// ── Phương thức định vị đang dùng ────────────────────────────────────────────
enum IpsMethod {
  gps,       // GPS ngoài trời – độ chính xác ~3-15 m
  bleRssi,   // BLE beacon RSSI – độ chính xác ~2-5 m
  wifiRtt,   // Wi-Fi Round-Trip Time – độ chính xác ~1-3 m
  wifiRssi,  // Wi-Fi RSSI fingerprint – độ chính xác ~5-10 m
  unknown,
}

// ── Trạng thái môi trường ─────────────────────────────────────────────────────
enum IndoorEnvironment {
  outdoor,       // Ngoài trời – GPS hoạt động tốt
  indoor,        // Trong nhà – cần IPS
  underground,   // Tầng hầm – GPS mất tín hiệu
  transitional,  // Đang xác định
}

// ── Thông tin một beacon BLE ──────────────────────────────────────────────────
class BeaconInfo {
  final String deviceId;     // MAC address hoặc UUID của beacon
  final String? uuid;        // iBeacon UUID
  final int? major;          // iBeacon Major
  final int? minor;          // iBeacon Minor
  final int rssi;            // Received Signal Strength (dBm), âm = yếu hơn
  final double? estimatedDistanceMeters; // Ước tính từ RSSI
  final int? floorHint;      // Tầng (nếu beacon được lập trình sẵn)
  final String? locationLabel; // Nhãn vị trí lập trình trong beacon

  const BeaconInfo({
    required this.deviceId,
    this.uuid,
    this.major,
    this.minor,
    required this.rssi,
    this.estimatedDistanceMeters,
    this.floorHint,
    this.locationLabel,
  });

  /// Ước tính khoảng cách từ RSSI (dBm) và txPower chuẩn (-59 dBm ở 1m)
  static double rssiToMeters(int rssi, {int txPower = -59}) {
    if (rssi == 0) return -1.0;
    final ratio = rssi / txPower;
    if (ratio < 1.0) return ratio.abs().clamp(0.1, 50.0);
    final accuracy = 0.89976 * (ratio * ratio * ratio).toDouble() + 0.111;
    return accuracy.clamp(0.1, 50.0);
  }

  Map<String, dynamic> toMap() => {
    'deviceId': deviceId,
    'uuid': uuid,
    'major': major,
    'minor': minor,
    'rssi': rssi,
    'estimatedDistanceMeters': estimatedDistanceMeters,
    'floorHint': floorHint,
    'locationLabel': locationLabel,
  };

  factory BeaconInfo.fromMap(Map<String, dynamic> map) => BeaconInfo(
    deviceId: map['deviceId'] ?? '',
    uuid: map['uuid'],
    major: map['major'],
    minor: map['minor'],
    rssi: map['rssi'] ?? -100,
    estimatedDistanceMeters: (map['estimatedDistanceMeters'] as num?)?.toDouble(),
    floorHint: map['floorHint'],
    locationLabel: map['locationLabel'],
  );
}

// ── Dữ liệu định vị trong nhà đầy đủ ─────────────────────────────────────────
class IndoorLocationData {
  /// Phương thức định vị đang dùng
  final IpsMethod method;

  /// Trạng thái môi trường
  final IndoorEnvironment environment;

  /// Tầng ước tính (0 = trệt, -1 = B1, -2 = B2, ...)
  final int? estimatedFloor;

  /// Tên phòng/khu vực nếu có thể xác định từ beacons
  final String? estimatedZone;

  /// Tọa độ indoor (nếu hệ thống beacon có map) – null nếu chỉ có GPS
  final double? indoorLatitude;
  final double? indoorLongitude;

  /// Độ chính xác ước tính (mét)
  final double? accuracyMeters;

  /// Độ tin cậy tổng thể [0.0 – 1.0]
  final double confidence;

  /// Áp suất khí quyển (hPa) dùng để ước tính tầng
  final double? atmosphericPressureHpa;

  /// Chênh lệch độ cao so với ngoài trời (mét)
  final double? altitudeDeltaMeters;

  /// Danh sách beacons BLE phát hiện được
  final List<BeaconInfo> nearbyBeacons;

  /// Thời điểm lấy dữ liệu
  final DateTime timestamp;

  const IndoorLocationData({
    required this.method,
    required this.environment,
    this.estimatedFloor,
    this.estimatedZone,
    this.indoorLatitude,
    this.indoorLongitude,
    this.accuracyMeters,
    this.confidence = 0.0,
    this.atmosphericPressureHpa,
    this.altitudeDeltaMeters,
    this.nearbyBeacons = const [],
    required this.timestamp,
  });

  /// Factory từ GPS thuần (khi ở ngoài trời)
  factory IndoorLocationData.fromGps({double? accuracy}) {
    return IndoorLocationData(
      method: IpsMethod.gps,
      environment: IndoorEnvironment.outdoor,
      accuracyMeters: accuracy,
      confidence: accuracy != null ? (1.0 - (accuracy / 50.0)).clamp(0.0, 1.0) : 0.5,
      timestamp: DateTime.now(),
    );
  }

  /// Mô tả ngắn gọn cho UI
  String get summaryText {
    final floorStr = estimatedFloor != null
        ? (estimatedFloor! == 0
        ? 'Tầng trệt'
        : estimatedFloor! < 0
        ? 'Tầng hầm ${estimatedFloor!.abs()}'
        : 'Tầng $estimatedFloor')
        : null;

    switch (environment) {
      case IndoorEnvironment.outdoor:
        return 'Ngoài trời (GPS)';
      case IndoorEnvironment.underground:
        return 'Tầng hầm – tín hiệu yếu';
      case IndoorEnvironment.indoor:
        final parts = <String>['Trong nhà'];
        if (floorStr != null) parts.add(floorStr);
        if (estimatedZone != null) parts.add(estimatedZone!);
        return parts.join(' · ');
      case IndoorEnvironment.transitional:
        return 'Đang xác định vị trí…';
    }
  }

  Map<String, dynamic> toMap() => {
    'method': method.name,
    'environment': environment.name,
    'estimatedFloor': estimatedFloor,
    'estimatedZone': estimatedZone,
    'indoorLatitude': indoorLatitude,
    'indoorLongitude': indoorLongitude,
    'accuracyMeters': accuracyMeters,
    'confidence': confidence,
    'atmosphericPressureHpa': atmosphericPressureHpa,
    'altitudeDeltaMeters': altitudeDeltaMeters,
    'nearbyBeacons': nearbyBeacons.map((b) => b.toMap()).toList(),
    'timestamp': Timestamp.fromDate(timestamp),
  };

  factory IndoorLocationData.fromMap(Map<String, dynamic> map) {
    return IndoorLocationData(
      method: IpsMethod.values.firstWhere(
            (m) => m.name == map['method'],
        orElse: () => IpsMethod.unknown,
      ),
      environment: IndoorEnvironment.values.firstWhere(
            (e) => e.name == map['environment'],
        orElse: () => IndoorEnvironment.transitional,
      ),
      estimatedFloor: map['estimatedFloor'],
      estimatedZone: map['estimatedZone'],
      indoorLatitude: (map['indoorLatitude'] as num?)?.toDouble(),
      indoorLongitude: (map['indoorLongitude'] as num?)?.toDouble(),
      accuracyMeters: (map['accuracyMeters'] as num?)?.toDouble(),
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0.0,
      atmosphericPressureHpa:
      (map['atmosphericPressureHpa'] as num?)?.toDouble(),
      altitudeDeltaMeters:
      (map['altitudeDeltaMeters'] as num?)?.toDouble(),
      nearbyBeacons: (map['nearbyBeacons'] as List<dynamic>? ?? [])
          .map((b) => BeaconInfo.fromMap(Map<String, dynamic>.from(b)))
          .toList(),
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}