// lib/view/silent_mode/decoy_screens.dart
// Màn hình ngụy trang khi Silent Mode kích hoạt
// Kẻ kiểm tra điện thoại sẽ thấy màn hình bình thường, không thấy SOS

import 'package:flutter/material.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';

// =====================================================
// Widget điều phối: chọn đúng màn hình ngụy trang
// =====================================================
class DecoyScreenWrapper extends StatelessWidget {
  final DecoyScreenType type;
  const DecoyScreenWrapper({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    switch (type) {
      case DecoyScreenType.weather:
        return const WeatherDecoyScreen();
      case DecoyScreenType.news:
        return const NewsDecoyScreen();
      case DecoyScreenType.calculator:
        return const CalculatorDecoyScreen();
    }
  }
}

// =====================================================
// MÀN HÌNH NGỤ TRANG 1: Thời tiết (ĐÃ FIX TRÀN MÀN HÌNH)
// =====================================================
class WeatherDecoyScreen extends StatelessWidget {
  const WeatherDecoyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1565C0),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(), // Cuộn mượt mà nếu màn hình quá ngắn
              child: ConstrainedBox(
                // Đảm bảo nội dung chiếm tối thiểu toàn bộ chiều cao màn hình để căn đều bố cục
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      // App bar giả
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Thời tiết',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.more_vert, color: Colors.white),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Tên thành phố
                      const Text(
                        'Hồ Chí Minh',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Việt Nam',
                        style: TextStyle(color: Colors.white70, fontSize: 15),
                      ),

                      // Khoảng cách co giãn thông minh tùy thiết bị
                      const Spacer(flex: 1),

                      // Icon thời tiết lớn
                      const Icon(Icons.wb_cloudy, color: Colors.white, size: 90),

                      const SizedBox(height: 10),

                      // Nhiệt độ
                      const Text(
                        '32°C',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 76,
                          fontWeight: FontWeight.w100,
                        ),
                      ),

                      const Text(
                        'Nhiều mây, đôi lúc có mưa rào',
                        style: TextStyle(color: Colors.white70, fontSize: 15),
                      ),

                      const Spacer(flex: 1),

                      // Hàng chỉ số
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _WeatherStat(icon: Icons.water_drop, label: 'Độ ẩm', value: '78%'),
                            _WeatherStat(icon: Icons.air, label: 'Gió', value: '12 km/h'),
                            _WeatherStat(icon: Icons.visibility, label: 'Tầm nhìn', value: '8 km'),
                          ],
                        ),
                      ),

                      const Spacer(flex: 1),

                      // Dự báo 3 ngày
                      Padding(
                        padding: const EdgeInsets.only(left: 24, right: 24, bottom: 20),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              _ForecastRow('Hôm nay', Icons.wb_cloudy, '29°', '33°'),
                              const Divider(color: Colors.white24, height: 16),
                              _ForecastRow('Ngày mai', Icons.wb_sunny, '28°', '35°'),
                              const Divider(color: Colors.white24, height: 16),
                              _ForecastRow('Thứ Tư', Icons.thunderstorm, '26°', '31°'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WeatherStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _WeatherStat({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 24),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _ForecastRow extends StatelessWidget {
  final String day;
  final IconData icon;
  final String low;
  final String high;
  const _ForecastRow(this.day, this.icon, this.low, this.high);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(day, style: const TextStyle(color: Colors.white, fontSize: 14)),
        ),
        Icon(icon, color: Colors.white70, size: 20),
        const Spacer(),
        Text(low, style: const TextStyle(color: Colors.white54)),
        const SizedBox(width: 12),
        Text(high, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

// =====================================================
// MÀN HÌNH NGỤ TRANG 2: Đọc báo
// =====================================================
class NewsDecoyScreen extends StatelessWidget {
  const NewsDecoyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: const Text(
          'Tin tức',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black87),
            onPressed: () {},
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _NewsCard(
            category: 'KINH TẾ',
            title: 'Thị trường chứng khoán tăng điểm mạnh trong phiên giao dịch sáng nay',
            time: '2 giờ trước',
            color: Colors.green,
          ),
          const SizedBox(height: 12),
          _NewsCard(
            category: 'CÔNG NGHỆ',
            title: 'Trí tuệ nhân tạo tiếp tục phát triển vượt bậc, nhiều ứng dụng mới ra đời',
            time: '4 giờ trước',
            color: Colors.blue,
          ),
          const SizedBox(height: 12),
          _NewsCard(
            category: 'THỂ THAO',
            title: 'Đội tuyển Việt Nam chuẩn bị cho vòng loại World Cup 2026',
            time: '5 giờ trước',
            color: Colors.orange,
          ),
          const SizedBox(height: 12),
          _NewsCard(
            category: 'XÃ HỘI',
            title: 'Hà Nội triển khai nhiều giải pháp giảm ùn tắc giao thông nội đô',
            time: '6 giờ trước',
            color: Colors.purple,
          ),
          const SizedBox(height: 12),
          _NewsCard(
            category: 'Y TẾ',
            title: 'Bộ Y tế khuyến cáo người dân tiêm vắc-xin phòng bệnh theo lịch',
            time: '8 giờ trước',
            color: Colors.red,
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  final String category;
  final String title;
  final String time;
  final Color color;
  const _NewsCard({required this.category, required this.title, required this.time, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              category,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black87, height: 1.4),
          ),
          const SizedBox(height: 6),
          Text(time, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
      ),
    );
  }
}

// =====================================================
// MÀN HÌNH NGỤ TRANG 3: Máy tính
// =====================================================
class CalculatorDecoyScreen extends StatefulWidget {
  const CalculatorDecoyScreen({super.key});

  @override
  State<CalculatorDecoyScreen> createState() => _CalculatorDecoyScreenState();
}

class _CalculatorDecoyScreenState extends State<CalculatorDecoyScreen> {
  String _display = '0';
  String _expression = '';
  double? _firstOperand;
  String? _operator;
  bool _shouldReplace = false;

  void _onButton(String val) {
    setState(() {
      if (val == 'C') {
        _display = '0';
        _expression = '';
        _firstOperand = null;
        _operator = null;
        _shouldReplace = false;
        return;
      }
      if (val == '⌫') {
        if (_display.length > 1) {
          _display = _display.substring(0, _display.length - 1);
        } else {
          _display = '0';
        }
        return;
      }
      if (val == '=') {
        if (_firstOperand != null && _operator != null) {
          final second = double.tryParse(_display) ?? 0;
          double result;
          switch (_operator) {
            case '+': result = _firstOperand! + second; break;
            case '-': result = _firstOperand! - second; break;
            case '×': result = _firstOperand! * second; break;
            case '÷': result = second != 0 ? _firstOperand! / second : 0; break;
            default: result = second;
          }
          _expression = '';
          _display = result % 1 == 0 ? result.toInt().toString() : result.toStringAsFixed(4);
          _firstOperand = null;
          _operator = null;
          _shouldReplace = true;
        }
        return;
      }
      if (['+', '-', '×', '÷'].contains(val)) {
        _firstOperand = double.tryParse(_display) ?? 0;
        _operator = val;
        _expression = '$_display $val';
        _shouldReplace = true;
        return;
      }
      if (val == '.' && _display.contains('.')) return;
      if (_shouldReplace || _display == '0') {
        _display = val == '.' ? '0.' : val;
        _shouldReplace = false;
      } else {
        _display = _display + val;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Display
            Expanded(
              child: Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (_expression.isNotEmpty)
                        Text(
                          _expression,
                          style: const TextStyle(color: Colors.grey, fontSize: 22),
                        ),
                      Text(
                        _display,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 64,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Buttons
            Container(
              color: Colors.black,
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                children: [
                  _CalcRow(['C', '⌫', '%', '÷']),
                  _CalcRow(['7', '8', '9', '×']),
                  _CalcRow(['4', '5', '6', '-']),
                  _CalcRow(['1', '2', '3', '+']),
                  _CalcRow(['0', '.', '=', '']),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _CalcRow(List<String> buttons) {
    return Row(
      children: buttons.map((b) {
        if (b.isEmpty) return const Expanded(child: SizedBox());
        Color bg;
        Color fg;
        if (b == 'C' || b == '⌫' || b == '%') {
          bg = const Color(0xFFA5A5A5);
          fg = Colors.black;
        } else if (['+', '-', '×', '÷', '='].contains(b)) {
          bg = const Color(0xFFFF9F0A);
          fg = Colors.white;
        } else {
          bg = const Color(0xFF333333);
          fg = Colors.white;
        }
        return Expanded(
          child: GestureDetector(
            onTap: () => _onButton(b),
            child: Container(
              margin: const EdgeInsets.all(4),
              height: 80,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  b,
                  style: TextStyle(color: fg, fontSize: 28, fontWeight: FontWeight.w400),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}