// lib/service/indoor_positioning_service.dart
//
// Dịch vụ Định vị Trong nhà (Indoor Positioning System – IPS)
// ─────────────────────────────────────────────────────────────────────────────
// Chiến lược ưu tiên:
//   1. GPS tốt (accuracy ≤ 15 m + không có BLE mạnh) → môi trường ngoài trời
//   2. Wi-Fi RTT (nếu Android API ≥ 28 và hardware hỗ trợ) → 1-3 m
//   3. BLE Beacon RSSI (iBeacon/Eddystone) → 2-5 m, xác định tầng
//   4. Wi-Fi RSSI fingerprint → 5-10 m (fallback nếu không có BLE)
//   5. GPS kém (accuracy > 30 m) + không có IPS → báo "trong nhà, tín hiệu yếu"
//
// pubspec.yaml – thêm:
//   flutter_blue_plus: ^1.34.5
//   sensors_plus: ^5.0.1
//   permission_handler: ^11.3.1
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../models/indoor_location_data.dart';

/// Ngưỡng phân loại môi trường
const double _gpsIndoorThresholdMeters = 25.0; // > 25 m → nghi ngờ trong nhà
const double _bleIndoorRssiThreshold = -75;    // dBm: < -75 → beacon xa/yếu
const double _pressureDeltaThreshold = 0.15;   // hPa / tầng ≈ 8.5 hPa / 100m

class IndoorPositioningService {
  static IndoorPositioningService? _instance;
  static IndoorPositioningService get instance =>
      _instance ??= IndoorPositioningService._();
  IndoorPositioningService._();

  // ── State ────────────────────────────────────────────────────────────────
  final StreamController<IndoorLocationData> _indoorStreamCtrl =
  StreamController<IndoorLocationData>.broadcast();

  StreamSubscription<BluetoothAdapterState>? _bleStateSub;
  StreamSubscription<List<ScanResult>>? _bleScanSub;
  StreamSubscription<BarometerEvent>? _barometerSub;
  Timer? _scanTimer;

  final List<BeaconInfo> _currentBeacons = [];
  double? _baselinePressureHpa; // áp suất khi mới bật IPS (chuẩn tầng trệt)
  double? _currentPressureHpa;
  bool _isScanning = false;
  IndoorEnvironment _lastEnvironment = IndoorEnvironment.transitional;

  // ── Public stream ─────────────────────────────────────────────────────────
  /// Stream liên tục cập nhật dữ liệu định vị trong nhà
  Stream<IndoorLocationData> get indoorStream => _indoorStreamCtrl.stream;

  /// Trạng thái môi trường gần nhất đã phát hiện
  IndoorEnvironment get lastEnvironment => _lastEnvironment;

  // ─────────────────────────────────────────────────────────────────────────
  // KHỞI ĐỘNG / DỪNG IPS
  // ─────────────────────────────────────────────────────────────────────────

  /// Bắt đầu giám sát IPS liên tục (gọi khi bật SOS hoặc enter building).
  Future<void> startMonitoring() async {
    if (_isScanning) return;
    _isScanning = true;
    debugPrint('[IPS] Bắt đầu giám sát định vị trong nhà');

    // 1. Khởi động barometer để đo tầng
    await _initBarometer();

    // 2. Khởi động BLE scan (nếu permission đã cấp)
    await _initBleScan();

    // 3. Cập nhật định kỳ mỗi 5 giây
    _scanTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final pos = await _getGpsPosition();
      if (pos != null) {
        final data = await assess(pos);
        if (!_indoorStreamCtrl.isClosed) {
          _indoorStreamCtrl.add(data);
        }
      }
    });
  }

  /// Dừng IPS (gọi khi hủy SOS hoặc ra ngoài)
  Future<void> stopMonitoring() async {
    _isScanning = false;
    _scanTimer?.cancel();
    await _bleScanSub?.cancel();
    await _bleStateSub?.cancel();
    await _barometerSub?.cancel();
    await FlutterBluePlus.stopScan();
    _currentBeacons.clear();
    debugPrint('[IPS] Đã dừng giám sát IPS');
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ĐÁNH GIÁ MÔI TRƯỜNG & TRẢ VỀ INDOOR DATA
  // ─────────────────────────────────────────────────────────────────────────

  /// Đánh giá vị trí hiện tại và trả IndoorLocationData.
  /// Truyền [gpsPosition] từ LocationService.
  Future<IndoorLocationData> assess(Position gpsPosition) async {
    final gpsAccuracy = gpsPosition.accuracy;
    final beacons = List<BeaconInfo>.from(_currentBeacons);

    // ── Bước 1: Phân loại môi trường ────────────────────────────────────
    final env = _classifyEnvironment(gpsAccuracy, beacons);
    _lastEnvironment = env;

    // ── Bước 2: Ước tính tầng từ barometer ──────────────────────────────
    final floor = _estimateFloor();

    // ── Bước 3: Ước tính tầng từ beacon (ưu tiên hơn barometer) ─────────
    final beaconFloor = _estimateFloorFromBeacons(beacons);
    final finalFloor = beaconFloor ?? floor;

    // ── Bước 4: Xác định zone từ beacon ─────────────────────────────────
    final zone = _estimateZoneFromBeacons(beacons);

    // ── Bước 5: Chọn phương thức định vị ────────────────────────────────
    final method = _selectMethod(env, beacons, gpsAccuracy);

    // ── Bước 6: Tính độ tin cậy ─────────────────────────────────────────
    final confidence = _calcConfidence(env, beacons, gpsAccuracy);

    // ── Bước 7: Tính chênh lệch độ cao ──────────────────────────────────
    final altDelta = _calcAltitudeDelta();

    return IndoorLocationData(
      method: method,
      environment: env,
      estimatedFloor: finalFloor,
      estimatedZone: zone,
      accuracyMeters: gpsAccuracy,
      confidence: confidence,
      atmosphericPressureHpa: _currentPressureHpa,
      altitudeDeltaMeters: altDelta,
      nearbyBeacons: beacons,
      timestamp: DateTime.now(),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PHÂN LOẠI MÔI TRƯỜNG
  // ─────────────────────────────────────────────────────────────────────────

  IndoorEnvironment _classifyEnvironment(
      double gpsAccuracy, List<BeaconInfo> beacons) {
    // Nếu có beacon BLE mạnh → chắc chắn trong nhà
    final strongBeacons = beacons.where((b) => b.rssi > _bleIndoorRssiThreshold).length;
    if (strongBeacons >= 1) return IndoorEnvironment.indoor;

    // GPS tốt → ngoài trời
    if (gpsAccuracy <= _gpsIndoorThresholdMeters && beacons.isEmpty) {
      return IndoorEnvironment.outdoor;
    }

    // GPS rất kém (>50m) → có thể tầng hầm
    if (gpsAccuracy > 50) {
      final delta = _calcAltitudeDelta();
      if (delta != null && delta < -2.5) return IndoorEnvironment.underground;
      return IndoorEnvironment.indoor;
    }

    // GPS trung bình → đang xác định
    if (gpsAccuracy > _gpsIndoorThresholdMeters) {
      return IndoorEnvironment.indoor;
    }

    return IndoorEnvironment.outdoor;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ƯỚC TÍNH TẦNG (FLOOR ESTIMATION)
  // ─────────────────────────────────────────────────────────────────────────

  /// Ước tính tầng từ barometric pressure.
  /// Chênh lệch ~8.5 hPa = 100 m → ~0.085 hPa/tầng (mỗi tầng ~3 m)
  int? _estimateFloor() {
    if (_baselinePressureHpa == null || _currentPressureHpa == null) return null;
    final delta = _baselinePressureHpa! - _currentPressureHpa!; // +delta = lên cao
    // Bỏ qua biến động nhỏ (noise cảm biến < ngưỡng 1 tầng)
    if (delta.abs() < _pressureDeltaThreshold) return 0;
    // ~1 hPa ≈ 8.3 m độ cao → mỗi tầng 3m ≈ 0.36 hPa
    final metersAboveBaseline = delta * 8.3;
    final floor = (metersAboveBaseline / 3.0).round();
    return floor; // 0 = trệt, 1 = tầng 1, -1 = B1
  }

  /// Ước tính tầng từ metadata của BLE beacon (nếu beacon có lập trình tầng)
  int? _estimateFloorFromBeacons(List<BeaconInfo> beacons) {
    final withFloor = beacons.where((b) => b.floorHint != null && b.rssi > -80);
    if (withFloor.isEmpty) return null;
    // Lấy tầng của beacon có RSSI mạnh nhất
    final strongest = withFloor.reduce(
            (a, b) => a.rssi > b.rssi ? a : b);
    return strongest.floorHint;
  }

  /// Xác định khu vực từ beacon (sảnh, hành lang, phòng cụ thể...)
  String? _estimateZoneFromBeacons(List<BeaconInfo> beacons) {
    final withLabel =
    beacons.where((b) => b.locationLabel != null && b.rssi > -70);
    if (withLabel.isEmpty) return null;
    final strongest =
    withLabel.reduce((a, b) => a.rssi > b.rssi ? a : b);
    return strongest.locationLabel;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LOGIC PHỤ
  // ─────────────────────────────────────────────────────────────────────────

  IpsMethod _selectMethod(IndoorEnvironment env, List<BeaconInfo> beacons,
      double gpsAccuracy) {
    if (env == IndoorEnvironment.outdoor && gpsAccuracy <= 15) {
      return IpsMethod.gps;
    }
    if (beacons.isNotEmpty) return IpsMethod.bleRssi;
    if (gpsAccuracy <= 15) return IpsMethod.gps;
    return IpsMethod.wifiRssi;
  }

  double _calcConfidence(IndoorEnvironment env, List<BeaconInfo> beacons,
      double gpsAccuracy) {
    if (env == IndoorEnvironment.outdoor && gpsAccuracy <= 10) return 0.95;
    if (env == IndoorEnvironment.outdoor) {
      return (1.0 - gpsAccuracy / 50.0).clamp(0.3, 0.9);
    }
    // Trong nhà: phụ thuộc số lượng beacon mạnh
    final strongCount = beacons.where((b) => b.rssi > -70).length;
    if (strongCount >= 3) return 0.85;
    if (strongCount >= 1) return 0.65;
    return 0.35;
  }

  double? _calcAltitudeDelta() {
    if (_baselinePressureHpa == null || _currentPressureHpa == null) return null;
    final delta = _baselinePressureHpa! - _currentPressureHpa!;
    return delta * 8.3; // hPa → mét gần đúng
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BAROMETER (sensors_plus)
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _initBarometer() async {
    try {
      _barometerSub = barometerEventStream().listen(
            (event) {
          _currentPressureHpa = event.pressure;
          // Lưu áp suất baseline lần đầu tiên (coi như tầng trệt)
          _baselinePressureHpa ??= event.pressure;
        },
        onError: (e) => debugPrint('[IPS] Barometer lỗi: $e'),
      );
    } catch (e) {
      debugPrint('[IPS] Không có barometer: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BLE SCAN (flutter_blue_plus)
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _initBleScan() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;

    try {
      // Kiểm tra BLE adapter
      final adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        debugPrint('[IPS] Bluetooth tắt – bỏ qua BLE scan');
        return;
      }

      // Bắt đầu quét liên tục (mỗi 10 giây reset)
      await _startBleScan();

      // Lắng nghe kết quả scan
      _bleScanSub = FlutterBluePlus.onScanResults.listen(_onScanResults);
    } catch (e) {
      debugPrint('[IPS] BLE init lỗi: $e');
    }
  }

  Future<void> _startBleScan() async {
    try {
      await FlutterBluePlus.startScan(
        // Lọc theo service UUID của iBeacon và Eddystone
        withServices: [], // scan all – filter thủ công để không bỏ sót
        timeout: const Duration(seconds: 8),
        androidScanMode: AndroidScanMode.lowLatency,
      );
    } catch (e) {
      debugPrint('[IPS] Không thể bắt đầu BLE scan: $e');
    }
  }

  void _onScanResults(List<ScanResult> results) {
    _currentBeacons.clear();
    for (final result in results) {
      if (result.rssi == 0) continue;
      final beacon = _parseBeacon(result);
      if (beacon != null) _currentBeacons.add(beacon);
    }

    // Sắp xếp theo RSSI mạnh nhất lên đầu
    _currentBeacons.sort((a, b) => b.rssi.compareTo(a.rssi));

    debugPrint('[IPS] BLE: ${_currentBeacons.length} beacons tìm thấy');
  }

  /// Parse ScanResult thành BeaconInfo (hỗ trợ iBeacon và Eddystone-UID)
  BeaconInfo? _parseBeacon(ScanResult result) {
    final rawData = result.advertisementData.manufacturerData;
    final serviceData = result.advertisementData.serviceData;
    final deviceId = result.device.remoteId.str;
    final rssi = result.rssi;
    final estimatedDist = BeaconInfo.rssiToMeters(rssi);

    // ── iBeacon (Apple) ── manufacturer data key = 0x004C ──────────────
    if (rawData.containsKey(0x004C)) {
      final data = rawData[0x004C]!;
      if (data.length >= 22 && data[0] == 0x02 && data[1] == 0x15) {
        final uuidBytes = data.sublist(2, 18);
        final uuid = _bytesToUuid(uuidBytes);
        final major = (data[18] << 8) | data[19];
        final minor = (data[20] << 8) | data[21];
        return BeaconInfo(
          deviceId: deviceId,
          uuid: uuid,
          major: major,
          minor: minor,
          rssi: rssi,
          estimatedDistanceMeters: estimatedDist,
          // Convention: major = floor + 100 nếu hệ thống dùng chuẩn này
          floorHint: major >= 100 && major <= 200 ? major - 100 : null,
        );
      }
    }

    // ── Eddystone-UID ── service UUID = 0xFEAA ──────────────────────────
    Guid? eddystoneKey;
    for (final k in serviceData.keys) {
      final ks = k.toString().toLowerCase();
      if (ks.contains('feaa') || ks.contains('0000feaa')) {
        eddystoneKey = k;
        break;
      }
    }
    if (eddystoneKey != null && serviceData[eddystoneKey] != null) {
      return BeaconInfo(
        deviceId: deviceId,
        rssi: rssi,
        estimatedDistanceMeters: estimatedDist,
      );
    }

    // ── Generic BLE device (không phải beacon chuẩn) ─────────────────
    // Chỉ thêm nếu RSSI đủ mạnh (đang ở gần)
    if (rssi > -80) {
      return BeaconInfo(
        deviceId: deviceId,
        rssi: rssi,
        estimatedDistanceMeters: estimatedDist,
        locationLabel: result.advertisementData.advName.isNotEmpty
            ? result.advertisementData.advName
            : null,
      );
    }

    return null;
  }

  String _bytesToUuid(List<int> bytes) {
    if (bytes.length < 16) return '';
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // GPS HELPER
  // ─────────────────────────────────────────────────────────────────────────

  Future<Position?> _getGpsPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 5));
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // RESET BASELINE (gọi khi người dùng ở tầng trệt hoặc ra ngoài)
  // ─────────────────────────────────────────────────────────────────────────

  /// Reset áp suất baseline về giá trị hiện tại (coi như tầng trệt mới)
  void resetPressureBaseline() {
    _baselinePressureHpa = _currentPressureHpa;
    debugPrint('[IPS] Baseline áp suất reset: $_baselinePressureHpa hPa');
  }

  void dispose() {
    stopMonitoring();
    _indoorStreamCtrl.close();
  }
}