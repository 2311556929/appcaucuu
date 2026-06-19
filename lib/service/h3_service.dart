// lib/service/h3_service.dart
//
// Spatial Grid Index Service (thay thế cho Uber H3)
// ─────────────────────────────────────────────────────────────────────────────
// LÝ DO KHÔNG DÙNG h3_dart NỮA:
//   - Package h3_dart yêu cầu nạp thư viện C native (.so/.dll) qua
//     H3Factory().byPath(...)/byDynamicLibrary(...) → KHÔNG khả dụng cho
//     ứng dụng Flutter mobile build thông thường (gây lỗi build/runtime).
//   - API của h3_dart đã breaking-change nhiều lần (bỏ singleton `h3`,
//     đổi tên gridDisk/gridDistance → kRing/h3Distance, GeoCoord dùng
//     positional constructor không phải named lat:/lon:), gây lỗi compile.
//
// GIẢI PHÁP: Tự cài đặt một "lưới ô vuông đều" (Equal-Area Grid Index)
// thuần Dart, hoạt động tương tự H3 cho mục đích của app:
//   1. Mỗi điểm GPS → 1 mã "cell" dạng hex string ổn định theo resolution.
//   2. 2 điểm gần nhau (cùng resolution) → cùng cell hoặc cell lân cận.
//   3. getNearbyCells(k=1) → trả về 9 cells (3x3 ô lân cận, kể cả tâm)
//      vẫn nằm trong giới hạn whereIn của Firestore (≤ 10).
//   4. Khoảng cách thực tế vẫn dùng Haversine (chính xác, không cần H3).
//
// 100% PUBLIC API giữ nguyên như bản dùng h3_dart trước đây, nên
// emergency_service.dart, location_service.dart, models/*.dart KHÔNG
// cần sửa gì thêm.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:math' show sin, cos, atan2, sqrt, pi;
import 'package:flutter/foundation.dart';

/// Bảng kích thước cạnh trung bình (mét) theo resolution.
/// Dùng số liệu tương đương lưới H3 gốc để hiển thị/ước lượng nhất quán.
const Map<int, double> _edgeLengthMeters = {
  0: 1107712.591, 1: 418676.005, 2: 158244.655,
  3: 59810.857,   4: 22606.379,  5: 8544.408,
  6: 3229.482,    7: 1220.629,   8: 461.354,
  9: 174.375,    10: 65.907,    11: 24.910,
  12: 9.415,     13: 3.559,     14: 1.348, 15: 0.510,
};

class H3Service {
  static H3Service? _instance;
  static H3Service get instance => _instance ??= H3Service._();
  H3Service._();

  // ── Resolution mặc định ──────────────────────────────────────────────────
  /// Res 7 ≈ 5 km²/cell  → dùng cho truy vấn Firestore (tìm user lân cận)
  static const int resFirestoreQuery = 7;

  /// Res 8 ≈ 0.74 km²/cell → tracking chính xác, cập nhật khi đổi cell
  static const int resTracking = 8;

  /// Res 9 ≈ 0.1 km²/cell  → định vị cấp tòa nhà (kết hợp IPS)
  static const int resBuilding = 9;

  // ─────────────────────────────────────────────────────────────────────────
  // CHUYỂN ĐỔI TỌA ĐỘ → CHỈ SỐ CELL (hex string ổn định)
  // ─────────────────────────────────────────────────────────────────────────

  /// Lấy chỉ số ô lưới (hex string) từ tọa độ GPS.
  /// Cùng resolution + cùng ô lưới → cùng giá trị trả về.
  String getH3Index(double latitude, double longitude,
      {int resolution = resTracking}) {
    try {
      return _gridIndex(latitude, longitude, resolution);
    } catch (e) {
      debugPrint('[GridIndex] lỗi ($e) – fallback geohash');
      return _fallbackGeohash(latitude, longitude, resolution);
    }
  }

  /// Lấy chỉ số ô lưới dạng BigInt (dùng nội bộ nếu cần so sánh nhanh).
  /// Trả về null nếu không tính được.
  BigInt? getH3BigInt(double latitude, double longitude,
      {int resolution = resTracking}) {
    try {
      final coord = _cellCoord(latitude, longitude, resolution);
      // Đóng gói (ix, iy, resolution) thành 1 BigInt duy nhất.
      // offset 1<<32 để tránh số âm khi encode.
      final bigIx = BigInt.from(coord[0] + (1 << 32));
      final bigIy = BigInt.from(coord[1] + (1 << 32));
      final bigRes = BigInt.from(resolution);
      return (bigRes << 96) | (bigIx << 48) | bigIy;
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LẤY CÁC TẾ BÀO LÂN CẬN (cho Firestore whereIn)
  // ─────────────────────────────────────────────────────────────────────────

  /// Trả về danh sách hex string các tế bào lân cận trong vòng k bước
  /// (lưới vuông kiểu Chebyshev/Moore neighborhood).
  ///   k=0 → 1 cell (chỉ bản thân)
  ///   k=1 → 9 cells (3x3, gồm tâm + 8 lân cận) ← Firestore-safe (≤ 10)
  ///   k=2 → 25 cells (cần batch query)
  List<String> getNearbyCells(String h3HexIndex, {int k = 1}) {
    try {
      final decoded = _decodeHex(h3HexIndex);
      if (decoded == null) return [h3HexIndex];
      final res = decoded[0];
      final ix = decoded[1];
      final iy = decoded[2];

      final cells = <String>[];
      for (int dx = -k; dx <= k; dx++) {
        for (int dy = -k; dy <= k; dy++) {
          cells.add(_encodeCell(res, ix + dx, iy + dy));
        }
      }
      return cells;
    } catch (e) {
      debugPrint('[GridIndex] getNearbyCells lỗi ($e)');
      return [h3HexIndex];
    }
  }

  /// Batch getNearbyCells khi k ≥ 2 → chia thành nhiều mảng ≤ 10 phần tử,
  /// phù hợp với nhiều lần gọi whereIn của Firestore.
  List<List<String>> getNearbyCellsBatched(String h3HexIndex,
      {int k = 2, int batchSize = 10}) {
    final allCells = getNearbyCells(h3HexIndex, k: k);
    final batches = <List<String>>[];
    for (var i = 0; i < allCells.length; i += batchSize) {
      batches.add(allCells.sublist(
          i, i + batchSize > allCells.length ? allCells.length : i + batchSize));
    }
    return batches;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // KHOẢNG CÁCH VÀ ĐỊNH VỊ
  // ─────────────────────────────────────────────────────────────────────────

  /// Khoảng cách lưới (số ô Chebyshev giữa 2 tế bào).
  /// Trả về -1 nếu không tính được (khác resolution hoặc lỗi parse).
  int gridDistance(String h3Hex1, String h3Hex2) {
    try {
      final d1 = _decodeHex(h3Hex1);
      final d2 = _decodeHex(h3Hex2);
      if (d1 == null || d2 == null) return -1;
      if (d1[0] != d2[0]) return -1; // khác resolution

      final dx = (d1[1] - d2[1]).abs();
      final dy = (d1[2] - d2[2]).abs();
      return dx > dy ? dx : dy; // Chebyshev distance
    } catch (_) {
      return -1;
    }
  }

  /// Ước tính khoảng cách thực tế (mét) giữa 2 điểm bằng Haversine.
  /// (Haversine đủ chính xác cho phạm vi đô thị, không cần thuật toán H3.)
  double estimateTravelDistance(
      double lat1, double lon1, double lat2, double lon2,
      {int resolution = resTracking}) {
    return _haversineMeters(lat1, lon1, lat2, lon2);
  }

  /// Kiểm tra hai điểm có thuộc cùng tế bào lưới không.
  /// Dùng để tránh spam thông báo khi người dùng không thực sự di chuyển.
  bool isSameCell(double lat1, double lon1, double lat2, double lon2,
      {int resolution = resTracking}) {
    return getH3Index(lat1, lon1, resolution: resolution) ==
        getH3Index(lat2, lon2, resolution: resolution);
  }

  /// Bán kính bao phủ (mét) của một k-ring tại resolution cho trước.
  double coverageRadiusMeters(int resolution, {int k = 1}) {
    final edgeLen = _edgeLengthMeters[resolution] ?? 461.354;
    return edgeLen * (2 * k + 1) * 0.75;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HELPERS NỘI BỘ — LƯỚI Ô VUÔNG ĐỀU (EQUAL-AREA GRID)
  // ─────────────────────────────────────────────────────────────────────────

  /// Tính toạ độ ô lưới [ix, iy] cho 1 điểm GPS tại resolution cho trước.
  /// Lưới được căn theo độ dài cạnh ô (mét) tương đương H3 ở resolution đó,
  /// hiệu chỉnh kinh độ theo cos(latitude) để ô gần-vuông ở mọi vĩ độ.
  List<int> _cellCoord(double lat, double lon, int resolution) {
    final stepMeters = _edgeLengthMeters[resolution] ?? 461.354;
    const metersPerDegreeLat = 111320.0;

    final latStepDeg = stepMeters / metersPerDegreeLat;
    // Tránh chia 0 ở cực; clamp cos(lat) tối thiểu một giá trị nhỏ.
    final cosLat = cos(lat * pi / 180).abs().clamp(0.01, 1.0);
    final lonStepDeg = stepMeters / (metersPerDegreeLat * cosLat);

    final ix = (lon / lonStepDeg).floor();
    final iy = (lat / latStepDeg).floor();
    return [ix, iy];
  }

  /// Sinh chuỗi hex ổn định cho 1 ô lưới (resolution, ix, iy).
  String _gridIndex(double lat, double lon, int resolution) {
    final coord = _cellCoord(lat, lon, resolution);
    return _encodeCell(resolution, coord[0], coord[1]);
  }

  /// Mã hoá (resolution, ix, iy) → hex string dạng '8' + 13 hex digits,
  /// trông giống định dạng H3 ('8828...fffff') để tương thích lưu trữ.
  String _encodeCell(int resolution, int ix, int iy) {
    // Offset để đảm bảo luôn dương trước khi encode hex.
    const offset = 1 << 20; // đủ lớn cho toạ độ ô ở mọi vĩ độ/kinh độ thực tế
    final uIx = (ix + offset) & 0xFFFFFF; // 24 bit
    final uIy = (iy + offset) & 0xFFFFFF; // 24 bit
    final uRes = resolution & 0xF; // 4 bit

    // Gói thành 1 số nguyên 52-bit: [res:4][ix:24][iy:24]
    final packed = (uRes << 48) | (uIx << 24) | uIy;
    return '8${packed.toRadixString(16).padLeft(13, '0')}';
  }

  /// Giải mã hex string (định dạng từ _encodeCell) → [resolution, ix, iy]
  /// đã loại bỏ offset. Trả về null nếu chuỗi không đúng định dạng.
  List<int>? _decodeHex(String hex) {
    try {
      String h = hex;
      if (h.startsWith('8') && h.length == 14) {
        h = h.substring(1);
      } else if (h.startsWith('fback_')) {
        // Định dạng từ _fallbackGeohash – không thể giải mã ngược chính xác,
        // coi như không có ô lân cận tính được.
        return null;
      } else {
        return null;
      }
      final packed = int.parse(h, radix: 16);
      const offset = 1 << 20;

      final res = (packed >> 48) & 0xF;
      final uIx = (packed >> 24) & 0xFFFFFF;
      final uIy = packed & 0xFFFFFF;

      return [res, uIx - offset, uIy - offset];
    } catch (_) {
      return null;
    }
  }

  /// Haversine: khoảng cách thực tế (mét) giữa 2 điểm GPS.
  double _haversineMeters(
      double lat1, double lon1, double lat2, double lon2) {
    const R = 6371000.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLon / 2) *
            sin(dLon / 2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  /// Geohash đơn giản – fallback cuối cùng khi _gridIndex gặp lỗi bất thường
  /// (ví dụ giá trị lat/lon không hợp lệ / NaN).
  String _fallbackGeohash(double lat, double lon, int resolution) {
    final step = _edgeLengthMeters[resolution] ?? 461.0;
    const metersPerDegree = 111320.0;
    final latStep = step / metersPerDegree;
    final lonStep = step / (metersPerDegree * cos(lat * pi / 180));
    final iLat = (lat / latStep).floor();
    final iLon = (lon / lonStep).floor();
    return 'fback_r${resolution}_${iLat}_$iLon';
  }
}
