import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spbu_notes/features/auth/providers/auth_provider.dart';
import 'package:spbu_notes/features/auth/screens/login_screen.dart';

void main() {
  testWidgets('Validasi form login: field kosong ditolak dan menampilkan pesan error', (WidgetTester tester) async {
    // Bangun widget LoginScreen yang dibungkus ChangeNotifierProvider dan MaterialApp
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: const MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    // Verifikasi tombol LOGIN dan field formulir tersedia pada antarmuka
    final loginButton = find.byKey(const Key('login_submit_button'));
    expect(loginButton, findsOneWidget);
    expect(find.byKey(const Key('login_identifier_field')), findsOneWidget);
    expect(find.byKey(const Key('login_password_field')), findsOneWidget);

    // Tekan tombol LOGIN ketika field identifier dan password masih kosong
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    // Pastikan validasi form menolak submit dan memunculkan pesan error validasi
    expect(find.text('Email atau username wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
  });
}
