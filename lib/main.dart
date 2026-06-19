import 'package:appcaucuu/app_provider.dart';
import 'package:appcaucuu/service/location_service.dart';
import 'package:appcaucuu/service/silent_mode_service.dart';
import 'package:appcaucuu/service/voice_sos_service.dart';
import 'package:appcaucuu/silent_mode/decoy_screens.dart';
import 'package:appcaucuu/theme/constant.dart';
import 'package:appcaucuu/view/auth/login_screen.dart';
import 'package:appcaucuu/view/main_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Tải trạng thái Silent Mode từ SharedPreferences
  await SilentModeService.instance.loadState();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()),
        // SilentModeService đăng ký vào Provider tree để các widget đọc được
        ChangeNotifierProvider<SilentModeService>.value(
          value: SilentModeService.instance,
        ),
        // VoiceSosService: nhận dạng giọng nói kích hoạt SOS
        ChangeNotifierProvider<VoiceSosService>.value(
          value: VoiceSosService.instance,
        ),
      ],
      child: const AppCauCuu(),
    ),
  );
}

class AppCauCuu extends StatelessWidget {
  const AppCauCuu({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    LocationService.instance.checkPermission();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AppLoadingScreen();
        }

        if (snapshot.hasData && snapshot.data != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            final provider = context.read<AppProvider>();
            await provider.loadUserData(snapshot.data!.uid);
            await provider.refreshLocation();
          });

          // FIX: Silent Mode chưa thực sự ẩn app - thêm chặn tại đây.
          // Chỉ chặn SAU khi đã đăng nhập thành công, để người dùng
          // không bao giờ tự khóa mình khỏi luồng đăng nhập/đăng ký.
          return Consumer<SilentModeService>(
            builder: (context, silentMode, _) {
              if (silentMode.isSilentModeActive) {
                return _SilentModeGate(decoy: silentMode.selectedDecoy);
              }
              return const MainScreen();
            },
          );
        }

        return const LoginScreen();
      },
    );
  }
}

/// Bọc màn hình ngụy trang + cơ chế ẩn để thoát Silent Mode:
/// nhấn giữ 2 giây vào góc trên-trái (vị trí trung lập, không có nút nào ở đó
/// trên cả 3 màn hình ngụy trang) sẽ tắt Silent Mode và quay lại app thật.
class _SilentModeGate extends StatelessWidget {
  final DecoyScreenType decoy;
  const _SilentModeGate({required this.decoy});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        DecoyScreenWrapper(type: decoy),
        Positioned(
          top: 0,
          left: 0,
          child: SafeArea(
            child: GestureDetector(
              onLongPress: () {
                SilentModeService.instance.deactivate();
              },
              child: Container(
                width: 56,
                height: 56,
                color: Colors.transparent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AppLoadingScreen extends StatelessWidget {
  const _AppLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.emergency,
                size: 60,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Cầu Cứu',
              style: TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Luôn sẵn sàng bên bạn',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 48),
            const CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          ],
        ),
      ),
    );
  }
}