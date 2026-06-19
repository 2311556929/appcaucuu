// lib/service/ai_service.dart
// UPGRADED: CSV training data + Gemini API + rich fallback
import 'package:appcaucuu/theme/constant.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_generative_ai/google_generative_ai.dart';

class AiResponse {
  final String text;
  final String? action;
  AiResponse({required this.text, this.action});
  bool get hasAction => action != null && action!.isNotEmpty;
}

class _TrainingRow {
  final String input;
  final String response;
  final String? action;
  const _TrainingRow(this.input, this.response, [this.action]);
}

class AiService {
  // ==================== SYSTEM PROMPT ====================
  static const String _systemPrompt = '''
Bạn là trợ lý AI khẩn cấp trong ứng dụng "Cầu Cứu" - app hỗ trợ cấp cứu tại Việt Nam.

NHIỆM VỤ CHÍNH:
1. Tư vấn xử lý tình huống khẩn cấp: cháy nổ, tai nạn, y tế, thiên tai
2. Hướng dẫn sơ cứu chi tiết
3. Cung cấp số điện thoại khẩn cấp và hướng dẫn liên hệ
4. Phát hiện lệnh đặc biệt và trả về ACTION tag
5. Tư vấn an toàn phòng ngừa

SỐ ĐIỆN THOẠI KHẨN CẤP VIỆT NAM:
- Công an/Cảnh sát: 113
- PCCC/Cứu hỏa: 114
- Cấp cứu y tế: 115
- UBND TP.HCM: 1022
- Điện lực khẩn: 19001006
- Gas khẩn cấp: 19001881

PHÁT HIỆN LỆNH ĐẶC BIỆT (THÊM TAG VÀO CUỐI RESPONSE):
- "cầu cứu","sos","cứu tôi","nguy hiểm","cứu với","help","khẩn cấp" → [ACTION:SOS]
- "gọi công an","gọi 113","cảnh sát","police" → [ACTION:CALL_POLICE]
- "gọi cứu hỏa","gọi 114","pccc","cháy rồi","fire" → [ACTION:CALL_FIRE]
- "gọi cấp cứu","gọi 115","ambulance","bệnh viện" → [ACTION:CALL_AMBULANCE]

QUY TẮC TRẢ LỜI:
- Luôn dùng tiếng Việt
- Ưu tiên hành động trước, giải thích sau
- Dùng emoji để dễ đọc
- Ngắn gọn nhưng đầy đủ thông tin quan trọng
- Luôn cung cấp số điện thoại khẩn cấp liên quan
''';

  // ==================== CSV TRAINING DATA ====================
  static List<_TrainingRow> _csvData = [];
  static bool _csvLoaded = false;

  static Future<void> _loadCsv() async {
    if (_csvLoaded) return;
    try {
      final raw = await rootBundle
          .loadString('assets/ai_training/training_data.csv');
      final lines = raw.split('\n');
      for (int i = 1; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;

        // Parse CSV với dấu phẩy (tránh split trong dấu ngoặc kép)
        final cols = _parseCsvLine(line);
        if (cols.length >= 3) {
          _csvData.add(_TrainingRow(
            cols[1].trim(),
            cols[2].trim(),
            cols.length >= 4 && cols[3].trim().isNotEmpty ? cols[3].trim() : null,
          ));
        }
      }
      _csvLoaded = true;
    } catch (e) {
      // CSV không load được, dùng fallback
      _csvLoaded = true;
    }
  }

  static List<String> _parseCsvLine(String line) {
    final result = <String>[];
    bool inQuotes = false;
    final current = StringBuffer();
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        result.add(current.toString());
        current.clear();
      } else {
        current.write(ch);
      }
    }
    result.add(current.toString());
    return result;
  }

  // ==================== MAIN SEND MESSAGE ====================
  static Future<AiResponse> sendMessage(
      String message,
      List<Map<String, String>> history,
      ) async {
    await _loadCsv();
    final lower = message.trim().toLowerCase();

    // 1. Tìm trong CSV training data - exact match trước
    for (final row in _csvData) {
      if (row.input.toLowerCase() == lower) {
        return AiResponse(text: row.response, action: row.action);
      }
    }

    // 2. Tìm partial match (ưu tiên input dài hơn)
    final sorted = List<_TrainingRow>.from(_csvData)
      ..sort((a, b) => b.input.length.compareTo(a.input.length));
    for (final row in sorted) {
      if (lower.contains(row.input.toLowerCase())) {
        return AiResponse(text: row.response, action: row.action);
      }
    }

    // 3. Gọi Gemini API
    if (kGeminiApiKey != 'YOUR_GEMINI_API_KEY_HERE' &&
        kGeminiApiKey.isNotEmpty) {
      try {
        final model = GenerativeModel(
          model: 'gemini-1.5-flash',
          apiKey: kGeminiApiKey,
          systemInstruction: Content.system(_systemPrompt),
        );

        final chatHistory = history.map((m) {
          final role = m['role'] == 'user' ? 'user' : 'model';
          return Content(role, [TextPart(m['content'] ?? '')]);
        }).toList();

        final chat = model.startChat(history: chatHistory);
        final response = await chat
            .sendMessage(Content.text(message))
            .timeout(const Duration(seconds: 15));

        if (response.text != null && response.text!.isNotEmpty) {
          return _parse(response.text!);
        }
      } catch (e) {
        // fallthrough to local fallback
      }
    }

    // 4. Fallback thông minh
    return _smartFallback(lower);
  }

  // ==================== PARSE ACTION TAGS ====================
  static AiResponse _parse(String raw) {
    String? action;
    if (raw.contains('[ACTION:SOS]'))
      action = 'SOS';
    else if (raw.contains('[ACTION:CALL_POLICE]'))
      action = 'CALL_POLICE';
    else if (raw.contains('[ACTION:CALL_FIRE]'))
      action = 'CALL_FIRE';
    else if (raw.contains('[ACTION:CALL_AMBULANCE]'))
      action = 'CALL_AMBULANCE';

    return AiResponse(
      text: raw.replaceAll(RegExp(r'\[ACTION:[^\]]+\]'), '').trim(),
      action: action,
    );
  }

  // ==================== SMART FALLBACK ====================
  static AiResponse _smartFallback(String lower) {
    // SOS commands
    if (_has(lower, ['cầu cứu', 'cứu tôi', 'sos', 'cứu với', 'nguy hiểm', 'help me'])) {
      return AiResponse(
        text: '🚨 Đang kích hoạt cầu cứu cho bạn! Giữ bình tĩnh!',
        action: 'SOS',
      );
    }

    // Police
    if (_has(lower, ['gọi công an', 'gọi 113', 'cảnh sát', 'police'])) {
      return AiResponse(text: '🚔 Đang gọi Công an 113...', action: 'CALL_POLICE');
    }

    // Fire
    if (_has(lower, ['gọi cứu hỏa', 'gọi 114', 'cháy rồi', 'fire', 'pccc'])) {
      return AiResponse(text: '🚒 Đang gọi Cứu hỏa 114...', action: 'CALL_FIRE');
    }

    // Ambulance
    if (_has(lower, ['gọi cấp cứu', 'gọi 115', 'ambulance'])) {
      return AiResponse(
          text: '🚑 Đang gọi Cấp cứu 115...', action: 'CALL_AMBULANCE');
    }

    // Fire advice
    if (_has(lower, ['cháy', 'lửa', 'hỏa hoạn', 'khói'])) {
      return AiResponse(
        text: '🔥 XỬ LÝ HỎA HOẠN:\n'
            '1️⃣ Gọi ngay 114 (PCCC)\n'
            '2️⃣ La to "Cháy!" để mọi người biết\n'
            '3️⃣ Thoát theo lối thoát hiểm - KHÔNG dùng thang máy\n'
            '4️⃣ Bò thấp dưới sàn (khói độc tập trung trên cao)\n'
            '5️⃣ Dùng khăn ướt che miệng mũi\n'
            '6️⃣ KHÔNG quay lại lấy đồ\n\n'
            '☎️ PCCC: 114',
        action: 'CALL_FIRE',
      );
    }

    // First aid / accident
    if (_has(lower, ['tai nạn', 'sơ cứu', 'bị thương', 'chảy máu', 'ngã'])) {
      return AiResponse(
        text: '🚑 SƠ CỨU CƠ BẢN: \n'
            '1. Gọi 115 ngay lập tức \n'
            '2. Đảm bảo an toàn hiện trường \n'
            '3. Kiểm tra ý thức nạn nhân \n'
            '4. Nếu không thở → CPR ngay\n'
            '5. Cầm máu bằng vải sạch, ép chặt\n'
            '6. Không di chuyển nếu nghi gãy xương\n\n'
            '☎️ Cấp cứu: 115',
        action: 'CALL_AMBULANCE',
      );
    }

    // Security
    if (_has(lower, ['cướp', 'trộm', 'tấn công', 'đe dọa', 'bị đánh'])) {
      return AiResponse(
        text: '🚔 KHI BỊ TẤN CÔNG/CƯỚP:\n'
            '1. Gọi ngay 113 (Công an)\n'
            '2. Không kháng cự nếu có vũ khí\n'
            '3. Tính mạng quan trọng hơn tài sản\n'
            '4. Chạy đến nơi đông người, la lớn\n'
            '5. Ghi nhớ đặc điểm nhận dạng\n\n'
            '☎️ Công an: 113',
        action: 'CALL_POLICE',
      );
    }

    // Flood/disaster
    if (_has(lower, ['lũ', 'lụt', 'ngập', 'thiên tai', 'bão', 'động đất'])) {
      return AiResponse(
        text: '🌊 THIÊN TAI - HÀNH ĐỘNG NGAY:\n'
            '1. Di chuyển lên cao ngay lập tức\n'
            '2. Tắt điện, gas trước khi thoát\n'
            '3. Mang theo: giấy tờ, thuốc, điện thoại\n'
            '4. Không đi qua vùng ngập sâu\n'
            '5. Gọi 113 để được hỗ trợ sơ tán\n\n'
            '☎️ Khẩn cấp: 113',
        action: 'CALL_POLICE',
      );
    }

    // CPR
    if (_has(lower, ['cpr', 'hồi sức', 'tim phổi', 'không thở', 'ngừng tim'])) {
      return AiResponse(
        text: '❤️ CPR - HỒI SỨC TIM PHỔI:\n'
            '1. GỌI 115 NGAY!\n'
            '2. Đặt nạn nhân nằm ngửa trên mặt phẳng cứng\n'
            '3. Đan tay, đặt gốc bàn tay lên giữa ngực\n'
            '4. Ép sâu 5-6cm, tốc độ 100-120 lần/phút\n'
            '5. Thổi ngạt 2 cái sau 30 lần ép ngực\n'
            '6. Tiếp tục đến khi có nhân viên y tế\n\n'
            '💡 Nhịp điệu: "Stayin Alive" = 100 BPM\n'
            '☎️ Cấp cứu: 115',
        action: 'CALL_AMBULANCE',
      );
    }

    // Stroke
    if (_has(lower, ['đột quỵ', 'liệt', 'méo mặt', 'nói ngọng', 'fast', 'stroke'])) {
      return AiResponse(
        text: '🧠 NHẬN BIẾT ĐỘT QUỴ - QUY TẮC FAST:\n'
            'F - Face: Mặt méo, cười không đều?\n'
            'A - Arms: Giơ 2 tay, 1 tay bị rơi?\n'
            'S - Speech: Nói ngọng, không rõ?\n'
            'T - Time: GỌI 115 NGAY!\n\n'
            '⏰ Vàng 4.5 giờ đầu - mỗi phút quan trọng!\n'
            '☎️ Cấp cứu: 115',
        action: 'CALL_AMBULANCE',
      );
    }

    // Gas leak
    if (_has(lower, ['gas', 'khí ga', 'mùi gas', 'rò rỉ'])) {
      return AiResponse(
        text: '⚠️ RÒ RỈ GAS:\n'
            '1. KHÔNG bật/tắt điện, bật lửa\n'
            '2. Đóng van gas ngay lập tức\n'
            '3. Mở toàn bộ cửa ra vào, cửa sổ\n'
            '4. Thoát ra ngoài ngay\n'
            '5. Gọi công ty gas: 19001881\n'
            '6. Gọi 114 nếu có nguy cơ cháy\n\n'
            '⚠️ Một tia lửa nhỏ cũng có thể gây nổ!',
        action: null,
      );
    }

    // Default greeting/help
    return AiResponse(
      text: '👋 Tôi là AI Trợ Lý Khẩn Cấp của AppCauCuu!\n\n'
          'Tôi có thể giúp bạn:\n'
          '🚨 Cầu cứu khẩn cấp → Nói "SOS"\n'
          '🚔 Gọi Công an 113 → Nói "gọi công an"\n'
          '🚒 Gọi Cứu hỏa 114 → Nói "gọi cứu hỏa"\n'
          '🚑 Gọi Cấp cứu 115 → Nói "gọi cấp cứu"\n'
          '🔥 Xử lý hỏa hoạn → Nói "khi cháy nên làm gì"\n'
          '💊 Sơ cứu → Nói "hướng dẫn sơ cứu"\n'
          '🌊 Thiên tai → Nói "khi lũ lụt"\n\n'
          'Hãy mô tả tình huống để tôi hỗ trợ chi tiết!',
    );
  }

  static bool _has(String text, List<String> keywords) =>
      keywords.any((k) => text.contains(k));
}

// Backward compatibility
enum AiActionType { emergency, call, navigate }
class AiAction {
  final AiActionType type;
  final String? data;
  AiAction({required this.type, this.data});
}