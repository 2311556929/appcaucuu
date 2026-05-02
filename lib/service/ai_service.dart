import 'package:appcaucuu/theme/constant.dart';
// Thay thế http bằng thư viện của Google Gemini
import 'package:google_generative_ai/google_generative_ai.dart';

class AiResponse {
  final String text;
  final String? action; // 'SOS', 'CALL_POLICE', 'CALL_FIRE', 'CALL_AMBULANCE'

  AiResponse({required this.text, this.action});

  bool get hasAction => action != null;
}

class AiService {
  static const String _systemPrompt = '''
Bạn là trợ lý AI khẩn cấp trong ứng dụng "Cầu Cứu" - app hỗ trợ cấp cứu tại Việt Nam.

Nhiệm vụ:
1. Tư vấn xử lý tình huống khẩn cấp: cháy nổ, tai nạn, y tế, thiên tai
2. Hướng dẫn sơ cứu cơ bản
3. Cung cấp số điện thoại khẩn cấp
4. Phát hiện lệnh đặc biệt và trả ACTION

SỐ ĐIỆN THOẠI KHẨN CẤP:
- Công an: 113 | PCCC: 114 | Cấp cứu: 115 | UBND HCM: 1022

PHÁT HIỆN LỆNH:
- "cầu cứu","sos","cứu tôi","nguy hiểm","cứu với" → thêm [ACTION:SOS]
- "gọi công an","gọi 113","cảnh sát" → thêm [ACTION:CALL_POLICE]
- "gọi cứu hỏa","gọi 114","cháy" → thêm [ACTION:CALL_FIRE]
- "gọi cấp cứu","gọi 115","bệnh viện" → thêm [ACTION:CALL_AMBULANCE]

Luôn trả lời tiếng Việt, ngắn gọn, ưu tiên hành động.
''';

  static Future<AiResponse> sendMessage(
      String message,
      List<Map<String, String>> history,
      ) async {
    try {
      // 1. Khởi tạo mô hình Gemini với System Prompt
      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: kGeminiApiKey, // Sử dụng biến kGeminiApiKey từ constant.dart
        systemInstruction: Content.system(_systemPrompt),
      );

      // 2. Chuyển đổi lịch sử chat (từ Map sang Content của Gemini)
      final List<Content> chatHistory = history.map((m) {
        // Trong Gemini, role là 'user' hoặc 'model' (thay vì 'assistant')
        final role = m['role'] == 'user' ? 'user' : 'model';
        return Content(role, [TextPart(m['content'] ?? '')]);
      }).toList();

      // 3. Khởi tạo phiên chat với lịch sử cũ
      final chat = model.startChat(history: chatHistory);

      // 4. Gửi tin nhắn mới lên Gemini
      final response = await chat.sendMessage(Content.text(message))
          .timeout(const Duration(seconds: 15));

      if (response.text != null && response.text!.isNotEmpty) {
        return _parseResponse(response.text!);
      } else {
        return _fallbackResponse(message);
      }
    } catch (e) {
      print('Lỗi gọi Gemini API: $e'); // In ra log để dễ debug
      return _fallbackResponse(message);
    }
  }

  // Phân tích action từ response (GIỮ NGUYÊN)
  static AiResponse _parseResponse(String raw) {
    String? action;
    if (raw.contains('[ACTION:SOS]')) action = 'SOS';
    else if (raw.contains('[ACTION:CALL_POLICE]')) action = 'CALL_POLICE';
    else if (raw.contains('[ACTION:CALL_FIRE]')) action = 'CALL_FIRE';
    else if (raw.contains('[ACTION:CALL_AMBULANCE]')) action = 'CALL_AMBULANCE';

    final cleanText = raw
        .replaceAll(RegExp(r'\[ACTION:[^\]]+\]'), '')
        .trim();

    return AiResponse(text: cleanText, action: action);
  }

  // Fallback khi mất mạng hoặc lỗi API (GIỮ NGUYÊN)
  static AiResponse _fallbackResponse(String message) {
    final lower = message.toLowerCase();

    if (lower.contains('cháy') || lower.contains('lửa')) {
      return AiResponse(
        text: '🔥 KHI XẢY RA HỎA HOẠN:\n'
            '1. Gọi ngay 114 (PCCC)\n'
            '2. Thoát theo lối thoát hiểm, bò thấp tránh khói\n'
            '3. Không dùng thang máy\n'
            '4. Không quay lại lấy đồ\n'
            '→ Gọi 114 ngay bây giờ!',
        action: 'CALL_FIRE',
      );
    }
    if (lower.contains('tai nạn') || lower.contains('sơ cứu')) {
      return AiResponse(
        text: '🚑 SƠ CỨU CƠ BẢN:\n'
            '1. Gọi 115 ngay lập tức\n'
            '2. Kiểm tra ý thức nạn nhân\n'
            '3. Không thở → thực hiện CPR\n'
            '4. Cầm máu bằng vải sạch\n'
            '5. Không di chuyển nếu nghi chấn thương cột sống',
        action: 'CALL_AMBULANCE',
      );
    }
    if (lower.contains('cướp') || lower.contains('trộm') || lower.contains('an ninh')) {
      return AiResponse(
        text: '🚔 NGUY HIỂM AN NINH:\n'
            '1. Gọi ngay 113 (Công an)\n'
            '2. Không chống cự khi bị cướp\n'
            '3. Ghi nhớ đặc điểm nhận dạng\n'
            '4. Chạy đến nơi đông người, la lớn',
        action: 'CALL_POLICE',
      );
    }
    if (lower.contains('cầu cứu') || lower.contains('cứu tôi') ||
        lower.contains('nguy hiểm') || lower.contains('sos')) {
      return AiResponse(
        text: '🚨 Đang kích hoạt cầu cứu cho bạn! Giữ bình tĩnh!',
        action: 'SOS',
      );
    }
    if (lower.contains('gọi công an') || lower.contains('gọi 113')) {
      return AiResponse(
        text: '🚔 Đang gọi Công an 113 cho bạn...',
        action: 'CALL_POLICE',
      );
    }
    if (lower.contains('gọi cứu hỏa') || lower.contains('gọi 114')) {
      return AiResponse(
        text: '🚒 Đang gọi Cứu hỏa 114 cho bạn...',
        action: 'CALL_FIRE',
      );
    }
    if (lower.contains('gọi cấp cứu') || lower.contains('gọi 115')) {
      return AiResponse(
        text: '🚑 Đang gọi Cấp cứu 115 cho bạn...',
        action: 'CALL_AMBULANCE',
      );
    }

    return AiResponse(
      text: '👋 Xin chào! Tôi có thể giúp:\n\n'
          '🔴 Xử lý khẩn cấp\n'
          '🚑 Hướng dẫn sơ cứu\n'
          '🚔 Gọi cơ quan chức năng\n'
          '🔥 Xử lý hỏa hoạn\n\n'
          'Mô tả tình huống để tôi hỗ trợ!',
    );
  }
}

// Các class giữ lại để tương thích (GIỮ NGUYÊN)
enum AiActionType { emergency, call, navigate }

class AiAction {
  final AiActionType type;
  final String? data;
  AiAction({required this.type, this.data});
}