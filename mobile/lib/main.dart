import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/app_logo.dart';
import 'core/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/monitoring/providers/monitoring_provider.dart';
import 'features/notes/providers/notes_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SpbuNotesApp());
}

/// Root widget aplikasi SPBU Notes.
class SpbuNotesApp extends StatelessWidget {
  const SpbuNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..checkAuth()),
        ChangeNotifierProvider(create: (_) => NotesProvider()),
        ChangeNotifierProvider(create: (_) => MonitoringProvider()),
      ],
      child: MaterialApp(
        title: 'Buku Catatan Online',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.themeData,
        themeMode: ThemeMode.light, // Paksa tema terang sesuai instruksi SPEC
        home: const AuthGate(),
      ),
    );
  }
}

/// Widget gerbang autentikasi yang secara reaktif menentukan tampilan:
/// Splash loader saat inisialisasi -> HomeScreen jika terautentikasi -> LoginScreen jika belum.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    // 1. Tampilkan splash loader saat memeriksa status token tersimpan
    if (!auth.isInitialized) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundCream,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppLogoWidget(size: 130),
              SizedBox(height: 32),
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
                strokeWidth: 3,
              ),
              SizedBox(height: 16),
              Text(
                'Memeriksa sesi pengguna...',
                style: TextStyle(
                  color: Color(0xFF616161),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 2. Jika token ada dan profil valid, langsung masuk ke halaman utama Catatan Saya
    if (auth.isAuthenticated) {
      return const HomeScreen();
    }

    // 3. Jika belum terautentikasi, tampilkan halaman Login
    return const LoginScreen();
  }
}
