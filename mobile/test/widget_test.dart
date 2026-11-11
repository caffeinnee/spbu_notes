import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spbu_notes/features/auth/providers/auth_provider.dart';
import 'package:spbu_notes/features/auth/screens/login_screen.dart';
import 'package:spbu_notes/features/notes/models/note_model.dart';
import 'package:spbu_notes/features/notes/providers/notes_provider.dart';
import 'package:spbu_notes/features/notes/screens/note_form_screen.dart';
import 'package:spbu_notes/features/notes/widgets/note_card_widget.dart';

void main() {
  testWidgets('Validasi form login: field kosong ditolak dan menampilkan pesan error', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: const MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    final loginButton = find.byKey(const Key('login_submit_button'));
    expect(loginButton, findsOneWidget);
    expect(find.byKey(const Key('login_identifier_field')), findsOneWidget);
    expect(find.byKey(const Key('login_password_field')), findsOneWidget);

    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.text('Email atau username wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
  });

  // WIDGET TEST 1 (Fase 6b): Validasi form tambah catatan (judul kosong ditolak)
  testWidgets('Validasi form tambah catatan: judul kosong ditolak', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>(
        create: (_) => NotesProvider(),
        child: const MaterialApp(
          home: NoteFormScreen(),
        ),
      ),
    );

    // Pastikan input judul dan tombol simpan tersedia
    final titleField = find.byKey(const Key('note_title_input'));
    final saveButton = find.byKey(const Key('note_save_appbar_button'));
    expect(titleField, findsOneWidget);
    expect(saveButton, findsOneWidget);

    // Tekan tombol simpan saat judul masih kosong
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Verifikasi muncul pesan validasi "Judul catatan wajib diisi"
    expect(find.text('Judul catatan wajib diisi'), findsOneWidget);
  });

  // WIDGET TEST 2 (Fase 6b): Tampilan ikon gembok untuk catatan terkunci
  testWidgets('Tampilan kartu catatan: menampilkan ikon gembok jika catatan terkunci PIN', (WidgetTester tester) async {
    final lockedNote = NoteModel(
      id: 1,
      userId: 10,
      judul: 'Laporan Penjualan Pertamax Shift 1 (Terkunci)',
      isi: null, // Isi null di sisi backend saat terkunci
      isPinLocked: true,
      createdAt: DateTime(2026, 6, 2, 11, 37),
      updatedAt: DateTime(2026, 6, 2, 11, 37),
    );

    final unlockedNote = NoteModel(
      id: 2,
      userId: 10,
      judul: 'Pemeriksaan Pompa 3 (Terbuka)',
      isi: 'Kondisi normal',
      isPinLocked: false,
      createdAt: DateTime(2026, 6, 2, 12, 0),
      updatedAt: DateTime(2026, 6, 2, 12, 0),
    );

    // 1. Uji kartu terkunci: ikon gembok harus tampil
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoteCardWidget(
            note: lockedNote,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Laporan Penjualan Pertamax Shift 1 (Terkunci)'), findsOneWidget);
    expect(find.byKey(const Key('note_card_lock_icon')), findsOneWidget);
    expect(find.byIcon(Icons.lock), findsOneWidget);

    // 2. Uji kartu tidak terkunci: ikon gembok tidak boleh muncul
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoteCardWidget(
            note: unlockedNote,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Pemeriksaan Pompa 3 (Terbuka)'), findsOneWidget);
    expect(find.byKey(const Key('note_card_lock_icon')), findsNothing);
    expect(find.byIcon(Icons.lock), findsNothing);
  });
}
