// lib/service/rag_service.dart
// TÍNH NĂNG: Retrieval-Augmented Generation (RAG)
// - Kết hợp Gemini API với kiến trúc RAG
// - Đối chiếu câu hỏi với dữ liệu y tế chuẩn hóa (Bộ Y tế VN / WHO)
// - Giảm thiểu hallucination trong tình huống khẩn cấp
// - Ưu tiên chunk có độ liên quan cao nhất → đưa vào context Gemini

import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:appcaucuu/theme/constant.dart';

// =====================================================================
// MODEL: Một đơn vị kiến thức y tế (Knowledge Chunk)
// =====================================================================
class KnowledgeChunk {
  final String id;
  final String category;   // 'first_aid' | 'emergency' | 'medicine' | 'prevention'
  final String title;
  final String content;
  final List<String> keywords;
  final String source;     // 'Bộ Y tế VN' | 'WHO' | 'VNRD'
  double _relevanceScore = 0.0;

  KnowledgeChunk({
    required this.id,
    required this.category,
    required this.title,
    required this.content,
    required this.keywords,
    required this.source,
  });

  double get relevanceScore => _relevanceScore;
  set relevanceScore(double v) => _relevanceScore = v;
}

// =====================================================================
// MODEL: Kết quả RAG
// =====================================================================
class RagResponse {
  final String answer;
  final List<KnowledgeChunk> usedChunks;
  final bool isFromKnowledgeBase;
  final double confidence;

  const RagResponse({
    required this.answer,
    required this.usedChunks,
    required this.isFromKnowledgeBase,
    required this.confidence,
  });
}

// =====================================================================
// SERVICE: RAG Service
// =====================================================================
class RagService {
  static RagService? _instance;
  static RagService get instance => _instance ??= RagService._();
  RagService._();

  final List<KnowledgeChunk> _knowledgeBase = [];
  bool _initialized = false;

  // ==================== KHỞI TẠO KNOWLEDGE BASE ====================
  Future<void> initialize() async {
    if (_initialized) return;
    await _loadMedicalKnowledgeBase();
    _initialized = true;
  }

  Future<void> _loadMedicalKnowledgeBase() async {
    // Load dữ liệu y tế chuẩn hóa từ Bộ Y tế VN và WHO
    // Trong production: load từ Firestore hoặc local JSON được cập nhật định kỳ
    _knowledgeBase.addAll(_getBuiltInMedicalData());

    // Thử load thêm từ CSV training data hiện có
    try {
      final csv = await rootBundle.loadString('assets/ai_training/training_data.csv');
      _parseCsvIntoChunks(csv);
    } catch (_) {
      // Fallback về built-in data
    }

    if (kDebugMode) {
      debugPrint('[RAG] Knowledge base loaded: ${_knowledgeBase.length} chunks');
    }
  }

  void _parseCsvIntoChunks(String csvContent) {
    final lines = csvContent.split('\n');
    for (int i = 1; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final cols = _parseCsvLine(line);
      if (cols.length >= 3) {
        final input = cols[1].trim().replaceAll('"', '');
        final response = cols[2].trim().replaceAll('"', '');
        if (input.isNotEmpty && response.isNotEmpty) {
          _knowledgeBase.add(KnowledgeChunk(
            id: 'csv_$i',
            category: 'first_aid',
            title: input,
            content: response,
            keywords: input.toLowerCase().split(' '),
            source: 'AppCauCuu Training Data',
          ));
        }
      }
    }
  }

  List<String> _parseCsvLine(String line) {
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

  // ==================== TRUY VẤN RAG ====================
  Future<RagResponse> query(
      String question, {
        List<Map<String, String>>? conversationHistory,
        int topK = 3,
      }) async {
    await initialize();

    // 1. Retrieve: tìm các chunk liên quan nhất
    final relevantChunks = _retrieve(question, topK: topK);

    if (relevantChunks.isEmpty) {
      // Không có chunk liên quan → gọi Gemini thuần
      return _queryGeminiDirect(question, conversationHistory ?? []);
    }

    // 2. Augment: xây dựng context từ các chunk
    final context = _buildContext(relevantChunks);

    // 3. Generate: gọi Gemini với context RAG
    return _queryGeminiWithContext(
      question: question,
      context: context,
      relevantChunks: relevantChunks,
      history: conversationHistory ?? [],
    );
  }

  // ==================== RETRIEVE: TIM CHUNK LIÊN QUAN ====================
  List<KnowledgeChunk> _retrieve(String query, {required int topK}) {
    final lowerQuery = query.toLowerCase().trim();
    final queryTokens = _tokenize(lowerQuery);

    for (final chunk in _knowledgeBase) {
      chunk.relevanceScore = _computeRelevance(queryTokens, lowerQuery, chunk);
    }

    // Sắp xếp theo độ liên quan giảm dần
    final sorted = List<KnowledgeChunk>.from(_knowledgeBase)
      ..sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));

    // Chỉ lấy các chunk có score > ngưỡng tối thiểu
    return sorted
        .where((c) => c.relevanceScore > 0.15)
        .take(topK)
        .toList();
  }

  // Tính độ liên quan (TF-IDF simplified + BM25-like)
  double _computeRelevance(List<String> queryTokens, String lowerQuery, KnowledgeChunk chunk) {
    double score = 0.0;
    final chunkText = '${chunk.title} ${chunk.content}'.toLowerCase();
    final chunkTokens = _tokenize(chunkText);

    // 1. Keyword overlap (Jaccard-like)
    final querySet = queryTokens.toSet();
    final keywordSet = chunk.keywords.toSet();
    final overlap = querySet.intersection(keywordSet).length;
    if (querySet.isNotEmpty) {
      score += (overlap / querySet.length) * 0.5;
    }

    // 2. Content match: đếm tần suất token truy vấn trong nội dung
    int termFreq = 0;
    for (final token in queryTokens) {
      if (token.length < 2) continue;
      termFreq += _countOccurrences(chunkText, token);
    }
    score += math.min(0.35, termFreq * 0.05);

    // 3. Exact phrase bonus
    if (chunkText.contains(lowerQuery)) {
      score += 0.30;
    }

    // 4. Category bonus (y tế ưu tiên)
    if (chunk.category == 'first_aid' || chunk.category == 'emergency') {
      score *= 1.15;
    }

    return score.clamp(0.0, 1.0);
  }

  List<String> _tokenize(String text) {
    return text
        .split(RegExp(r'[\s,.:;!?()]+'))
        .where((t) => t.length >= 2)
        .toList();
  }

  int _countOccurrences(String text, String pattern) {
    int count = 0;
    int start = 0;
    while ((start = text.indexOf(pattern, start)) != -1) {
      count++;
      start += pattern.length;
    }
    return count;
  }

  // ==================== XÂY DỰNG CONTEXT ====================
  String _buildContext(List<KnowledgeChunk> chunks) {
    final buffer = StringBuffer();
    buffer.writeln('=== THÔNG TIN Y TẾ CHUẨN HÓA (Nguồn: Bộ Y tế VN / WHO) ===\n');

    for (int i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      buffer.writeln('[${i + 1}] ${chunk.title}');
      buffer.writeln('Nguồn: ${chunk.source} | Danh mục: ${chunk.category}');
      buffer.writeln(chunk.content);
      buffer.writeln('---');
    }

    buffer.writeln('\nHướng dẫn: Dựa vào thông tin trên để trả lời chính xác. '
        'Nếu thông tin không đủ, hãy nói rõ và khuyên gọi 115/113/114.');
    return buffer.toString();
  }

  // ==================== GENERATE với CONTEXT ====================
  Future<RagResponse> _queryGeminiWithContext({
    required String question,
    required String context,
    required List<KnowledgeChunk> relevantChunks,
    required List<Map<String, String>> history,
  }) async {
    if (kGeminiApiKey == 'YOUR_GEMINI_API_KEY_HERE' || kGeminiApiKey.isEmpty) {
      // Fallback: trả về từ knowledge base trực tiếp
      final answer = relevantChunks.first.content;
      return RagResponse(
        answer: answer,
        usedChunks: relevantChunks,
        isFromKnowledgeBase: true,
        confidence: relevantChunks.first.relevanceScore,
      );
    }

    try {
      final systemPrompt = '''
Bạn là trợ lý y tế khẩn cấp AI của ứng dụng "Cầu Cứu" tại Việt Nam.

NGUYÊN TẮC RAG – PHẢI TUÂN THỦ:
1. CHỈ sử dụng thông tin từ context được cung cấp
2. KHÔNG bịa đặt thông tin y tế (hallucination)
3. Nếu context không đủ, nói rõ "Tôi không có đủ thông tin" và khuyên gọi 115
4. Trích dẫn nguồn (Bộ Y tế VN / WHO) khi có thể
5. Ưu tiên an toàn: nghi ngờ → gọi ngay 115

CONTEXT TỪ CƠ SỞ DỮ LIỆU Y TẾ:
$context

QUY TẮC TRẢ LỜI:
- Luôn tiếng Việt
- Hành động cụ thể TRƯỚC, giải thích SAU
- Emoji để dễ đọc trong tình huống khẩn cấp
- Số hotline liên quan ở cuối câu trả lời
''';

      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: kGeminiApiKey,
        systemInstruction: Content.system(systemPrompt),
        generationConfig: GenerationConfig(
          temperature: 0.1, // Thấp để giảm hallucination
          maxOutputTokens: 600,
        ),
      );

      final chatHistory = history.map((m) {
        final role = m['role'] == 'user' ? 'user' : 'model';
        return Content(role, [TextPart(m['content'] ?? '')]);
      }).toList();

      final chat = model.startChat(history: chatHistory);
      final response = await chat
          .sendMessage(Content.text(question))
          .timeout(const Duration(seconds: 15));

      final text = response.text ?? '';
      final avgScore = relevantChunks.isEmpty
          ? 0.5
          : relevantChunks.map((c) => c.relevanceScore).reduce((a, b) => a + b) /
          relevantChunks.length;

      return RagResponse(
        answer: text.trim(),
        usedChunks: relevantChunks,
        isFromKnowledgeBase: true,
        confidence: avgScore,
      );
    } catch (e) {
      // Fallback về knowledge base nếu Gemini lỗi
      return RagResponse(
        answer: relevantChunks.first.content,
        usedChunks: relevantChunks,
        isFromKnowledgeBase: true,
        confidence: relevantChunks.first.relevanceScore,
      );
    }
  }

  Future<RagResponse> _queryGeminiDirect(
      String question,
      List<Map<String, String>> history,
      ) async {
    return RagResponse(
      answer: '⚠️ Không tìm thấy thông tin y tế phù hợp trong cơ sở dữ liệu. '
          'Vui lòng gọi ngay:\n🚑 Cấp cứu: 115\n🚔 Công an: 113\n🚒 Cứu hỏa: 114',
      usedChunks: [],
      isFromKnowledgeBase: false,
      confidence: 0.0,
    );
  }

  // ==================== BUILT-IN MEDICAL DATA (Bộ Y tế VN / WHO) ====================
  List<KnowledgeChunk> _getBuiltInMedicalData() {
    return [
      KnowledgeChunk(
        id: 'byt_cpr_01',
        category: 'first_aid',
        title: 'Hồi sức tim phổi (CPR) cho người lớn',
        content: '1. Gọi 115 NGAY. 2. Đặt nạn nhân nằm ngửa trên mặt phẳng cứng. '
            '3. Đan tay, gốc bàn tay đặt giữa ngực. 4. Ép sâu 5–6cm, '
            'tốc độ 100–120 lần/phút. 5. Thổi ngạt 2 cái sau 30 lần ép. '
            '6. Tiếp tục đến khi có nhân viên y tế. Nhịp điệu: Stayin Alive = 100 BPM.',
        keywords: ['cpr', 'hồi sức', 'tim phổi', 'không thở', 'ngừng tim', 'ngất', 'hô hấp'],
        source: 'Bộ Y tế Việt Nam - Phác đồ CPR 2024',
      ),
      KnowledgeChunk(
        id: 'who_stroke_02',
        category: 'emergency',
        title: 'Nhận biết và xử trí đột quỵ – Quy tắc FAST',
        content: 'F – Face: Mặt méo, cười không đều. A – Arms: Giơ 2 tay, 1 tay bị rơi. '
            'S – Speech: Nói ngọng, không rõ. T – Time: GỌI 115 NGAY. '
            'Cửa sổ vàng: 4.5 giờ đầu. Không cho ăn uống. Không di chuyển mạnh. '
            'Đặt nằm nghiêng nếu nôn.',
        keywords: ['đột quỵ', 'liệt', 'méo mặt', 'nói ngọng', 'fast', 'stroke', 'tai biến'],
        source: 'WHO Stroke Guidelines 2023',
      ),
      KnowledgeChunk(
        id: 'byt_burn_03',
        category: 'first_aid',
        title: 'Sơ cứu bỏng',
        content: 'Bỏng độ 1–2: 1. Làm mát ngay dưới nước lạnh SẠCH 15–20 phút. '
            '2. KHÔNG dùng nước đá, kem đánh răng, nước mắm. '
            '3. Băng bằng gạc vô trùng. 4. Bỏng >15% diện tích → gọi 115 ngay. '
            'Bỏng hóa chất: rửa nhiều nước, cởi bỏ quần áo bị dính.',
        keywords: ['bỏng', 'bỏng nhiệt', 'bỏng hóa chất', 'lửa bỏng', 'da bị bỏng'],
        source: 'Bộ Y tế Việt Nam - Hướng dẫn sơ cứu bỏng',
      ),
      KnowledgeChunk(
        id: 'byt_bleed_04',
        category: 'first_aid',
        title: 'Cầm máu vết thương',
        content: '1. Đeo găng (nếu có). 2. Ép trực tiếp bằng vải/gạc sạch, ép MẠNH liên tục. '
            '3. Nếu máu thấm qua, thêm gạc lên TRÊN, đừng bỏ gạc cũ. '
            '4. Nâng cao chi bị thương (nếu không gãy xương). '
            '5. Garo: chỉ dùng khi chảy máu không kiểm soát được, buộc phía trên vết thương, '
            'ghi giờ. Gọi 115 nếu vết thương sâu hoặc động mạch.',
        keywords: ['chảy máu', 'cầm máu', 'vết thương', 'xuất huyết', 'garo', 'băng bó'],
        source: 'Bộ Y tế Việt Nam - Sơ cứu vết thương 2023',
      ),
      KnowledgeChunk(
        id: 'byt_choke_05',
        category: 'first_aid',
        title: 'Xử trí dị vật đường thở (hóc)',
        content: 'Người lớn tỉnh táo: Nghiệm pháp Heimlich – đứng sau, '
            'tay đan nhau đặt dưới mũi xương ức, kéo mạnh vào trong và lên trên 5 lần. '
            'Trẻ < 1 tuổi: 5 cái đập lưng + 5 lần ép ngực. '
            'Nạn nhân bất tỉnh: bắt đầu CPR, mỗi lần mở đường thở kiểm tra dị vật. '
            'GỌI 115 NGAY nếu không tự xử lý được.',
        keywords: ['hóc', 'dị vật', 'nghẹn', 'không thở', 'đường thở', 'heimlich', 'trẻ hóc'],
        source: 'WHO First Aid Guidelines',
      ),
      KnowledgeChunk(
        id: 'byt_fracture_06',
        category: 'first_aid',
        title: 'Xử trí gãy xương',
        content: '1. KHÔNG nắn xương, không di chuyển nạn nhân khi chưa cố định. '
            '2. Cố định nẹp: đặt 2 nẹp cứng dọc chi, buộc băng phía trên và dưới vết gãy. '
            '3. Gãy cột sống: tuyệt đối không cúi, xoay; đặt nằm thẳng trên ván cứng. '
            '4. Kiểm soát chảy máu. 5. Gọi 115 ngay.',
        keywords: ['gãy xương', 'nẹp', 'cột sống', 'chấn thương', 'tai nạn giao thông'],
        source: 'Bộ Y tế Việt Nam',
      ),
      KnowledgeChunk(
        id: 'byt_drown_07',
        category: 'emergency',
        title: 'Cứu đuối nước',
        content: '1. Gọi 115 NGAY. 2. Không nhảy xuống nếu không biết bơi cứu. '
            '3. Ném phao/dây cho nạn nhân. 4. Kéo nạn nhân lên bờ. '
            '5. Nếu bất tỉnh, không thở: bắt đầu CPR ngay. '
            '6. Không dốc ngược người. 7. Giữ ấm cơ thể.',
        keywords: ['đuối nước', 'chết đuối', 'cứu đuối', 'nhảy sông', 'ngã xuống nước'],
        source: 'Bộ Y tế Việt Nam - Phòng chống đuối nước',
      ),
      KnowledgeChunk(
        id: 'byt_anaphylaxis_08',
        category: 'emergency',
        title: 'Phản vệ nặng (Sốc phản vệ)',
        content: 'Triệu chứng: nổi mề đay, khó thở, tụt huyết áp sau tiêm/ăn dị ứng. '
            'XỬ TRÍ KHẨN: 1. Gọi 115 NGAY. 2. Đặt nạn nhân nằm, nâng chân lên. '
            '3. Nếu có EpiPen: tiêm vào đùi ngoài ngay. '
            '4. CPR nếu ngừng tim. KHÔNG để nạn nhân đứng hay ngồi.',
        keywords: ['dị ứng', 'sốc phản vệ', 'khó thở dị ứng', 'phản vệ', 'mề đay nặng', 'epipen'],
        source: 'Bộ Y tế - Phác đồ chống sốc phản vệ 2023',
      ),
    ];
  }
}