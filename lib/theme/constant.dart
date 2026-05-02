import 'package:flutter/material.dart';

class AppColors {
  static const Color primary = Color(0xFFE53935);
  static const Color primaryDark = Color(0xFFB71C1C);
  static const Color primaryLight = Color(0xFFFFCDD2);
  static const Color accent = Color(0xFF1565C0);
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Colors.white;
  // FIX: thêm white để splash_screen.dart dùng
  static const Color white = Colors.white;
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color success = Color(0xFF43A047);
  static const Color warning = Color(0xFFFB8C00);
  static const Color policeBlue = Color(0xFF1565C0);
  static const Color fireOrange = Color(0xFFE64A19);
  static const Color medicalGreen = Color(0xFF2E7D32);
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ),
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
        cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        color: Colors.white,
      ),
      fontFamily: 'Roboto',
    );
  }
}

class AppStrings {
  static const String appName = 'Cầu Cứu';
  static const String trangChu = 'Trang Chủ';
  static const String taoTin = 'Tạo Tin';
  static const String ai = 'AI';
  static const String thongBao = 'Thông Báo';
  static const String taiKhoan = 'Tài Khoản';
  static const String coQuanCongAn = 'Cơ Quan Công An';
  static const String phongChay = 'Phòng Cháy Chữa Cháy';
  static const String coSoYTe = 'Cơ Sở Y Tế';
  static const String caucuuKhanCap = 'CẦU CỨU KHẨN CẤP';
  static const String dangCauCuu = 'Đang Cầu Cứu...';
  static const String huyCauCuu = 'Hủy Cầu Cứu';
  static const String dangNhap = 'Đăng Nhập';
  static const String dangKy = 'Đăng Ký';
}

// 🔑 API KEY CỦA GOOGLE GEMINI (Miễn phí)
// Lấy key tại: https://aistudio.google.com/app/apikey
const String kGeminiApiKey = 'AIzaSyCUa3VOKVAkhv_HEXBzyvpBz5qlGiZYwRU';
// 🔑 Thay YOUR_GOOGLE_MAPS_API_KEY_HERE bằng key thật từ console.cloud.google.com
const String kGoogleMapsApiKey = 'AIzaSyCuJRMlvGYH4cIEjAQSR2KXi6ncczEqt0M';