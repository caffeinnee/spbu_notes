import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:spbu_notes/features/auth/models/user_model.dart';
import 'package:spbu_notes/features/auth/providers/auth_provider.dart';
import 'package:spbu_notes/features/auth/screens/login_screen.dart';
import 'package:spbu_notes/features/home/screens/home_screen.dart';
import 'package:spbu_notes/features/monitoring/providers/monitoring_provider.dart';
import 'package:spbu_notes/features/monitoring/screens/monitoring_detail_screen.dart';
import 'package:spbu_notes/features/notes/models/attachment_model.dart';
import 'package:spbu_notes/features/notes/models/note_model.dart';
import 'package:spbu_notes/features/notes/providers/notes_provider.dart';
import 'package:spbu_notes/features/notes/screens/note_form_screen.dart';
import 'package:spbu_notes/features/notes/widgets/note_card_widget.dart';
import 'package:spbu_notes/features/notes/widgets/pin_dialog.dart';

/// Mock AuthProvider untuk menguji perbedaan hak akses antarmuka (role karyawan vs admin)
class MockAuthProvider extends AuthProvider {
  final UserModel _user;
  MockAuthProvider(this._user);

  @override
  UserModel? get currentUser => _user;

  @override
  bool get isAuthenticated => true;

  @override
  bool get isInitialized => true;
}

/// Mock MonitoringProvider untuk pengujian detail tanpa panggilan jaringan
class MockMonitoringProvider extends MonitoringProvider {
  final NoteModel _sampleNote;
  final List<AttachmentModel> _attachments;

  MockMonitoringProvider(this._sampleNote, [this._attachments = const []]);

  @override
  Future<NoteModel> fetchNoteDetail(int id) async => _sampleNote;

  @override
  Future<List<AttachmentModel>> fetchAttachments(int noteId) async => _attachments;
}

/// Mock NotesProvider untuk pengujian HomeScreen agar tidak melakukan panggilan jaringan riil
class MockNotesProvider extends NotesProvider {
  @override
  Future<void> fetchNotes({bool refresh = false, String? query}) async {}

  @override
  Future<void> loadMore() async {}
}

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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Email atau username wajib diisi'), findsOneWidget);
    expect(find.text('Password wajib diisi'), findsOneWidget);
  });

  // WIDGET TEST 1 (Fase 6b): Validasi form tambah catatan (judul kosong ditolak)
  testWidgets('Validasi form tambah catatan: judul kosong ditolak', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>(
        create: (_) => MockNotesProvider(),
        child: const MaterialApp(
          home: NoteFormScreen(),
        ),
      ),
    );

    final titleField = find.byKey(const Key('note_title_input'));
    final saveButton = find.byKey(const Key('note_save_appbar_button'));
    expect(titleField, findsOneWidget);
    expect(saveButton, findsOneWidget);

    await tester.tap(saveButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Judul catatan wajib diisi'), findsOneWidget);
  });

  // WIDGET TEST 2 (Fase 6b): Tampilan ikon gembok untuk catatan terkunci
  testWidgets('Tampilan kartu catatan: menampilkan ikon gembok jika catatan terkunci PIN', (WidgetTester tester) async {
    final lockedNote = NoteModel(
      id: 1,
      userId: 10,
      judul: 'Laporan Penjualan Pertamax Shift 1 (Terkunci)',
      isi: null,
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

  // WIDGET TEST 3 (Fase 6c): Validasi PIN (kurang dari 4 digit ditolak)
  testWidgets('Validasi dialog PIN: PIN kurang dari 4 digit ditolak di klien', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>(
        create: (_) => NotesProvider(),
        child: const MaterialApp(
          home: Scaffold(
            body: PinDialog(
              noteId: 1,
              mode: PinDialogMode.verify,
            ),
          ),
        ),
      ),
    );

    final pinField = find.byKey(const Key('pin_input_field'));
    final submitButton = find.byKey(const Key('pin_submit_button'));
    expect(pinField, findsOneWidget);
    expect(submitButton, findsOneWidget);

    await tester.enterText(pinField, '123');
    await tester.tap(submitButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('PIN harus berupa 4 sampai 6 digit angka'), findsOneWidget);

    await tester.enterText(pinField, '');
    await tester.tap(submitButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('PIN wajib diisi'), findsOneWidget);
  });

  // WIDGET TEST 4 (Fase 6c): Dialog PIN menonaktifkan tombol saat hitung mundur lockout berjalan
  testWidgets('Dialog PIN: tombol submit dinonaktifkan saat hitung mundur lockout 429 berjalan', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>(
        create: (_) => NotesProvider(),
        child: const MaterialApp(
          home: Scaffold(
            body: PinDialog(
              noteId: 1,
              mode: PinDialogMode.verify,
              initialRemainingSeconds: 30,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('Verifikasi terkunci selama:'), findsOneWidget);
    expect(find.textContaining('30 detik'), findsOneWidget);

    final submitButtonFinder = find.byKey(const Key('pin_submit_button'));
    expect(submitButtonFinder, findsOneWidget);

    final elevatedButton = tester.widget<ElevatedButton>(submitButtonFinder);
    expect(elevatedButton.onPressed, isNull);
  });

  // =========================================================================
  // WIDGET TEST FASE 6d (Monitoring Admin & Otorisasi Drawer)
  // =========================================================================

  // WIDGET TEST 5 (Fase 6d): Layar detail Monitoring tidak memuat tombol ubah, hapus, kunci, atau unggah
  testWidgets('Layar detail Monitoring: Mode baca saja, tidak memuat tombol ubah, hapus, kunci, atau unggah', (WidgetTester tester) async {
    final noteKaryawan = NoteModel(
      id: 5,
      userId: 2,
      judul: 'Pemeriksaan Shift Pagi Karyawan',
      isi: 'Kondisi pompa 1 dan tangki pendam normal tanpa kendala.',
      isPinLocked: true,
      createdAt: DateTime(2026, 6, 2, 8, 30),
      updatedAt: DateTime(2026, 6, 2, 8, 30),
      creatorName: 'Budi Santoso',
      creatorUsername: 'budi',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<MonitoringProvider>(
        create: (_) => MockMonitoringProvider(noteKaryawan),
        child: MaterialApp(
          home: MonitoringDetailScreen(note: noteKaryawan),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // 1. Verifikasi konten dan informasi pembuat tampil
    expect(find.text('Detail Monitoring Catatan'), findsOneWidget);
    expect(find.text('Pemeriksaan Shift Pagi Karyawan'), findsOneWidget);
    expect(find.text('Kondisi pompa 1 dan tangki pendam normal tanpa kendala.'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('@budi (Karyawan)'), findsOneWidget);

    // 2. Verifikasi TIDAK ADA tombol mutasi data (Ubah, Hapus, Kunci PIN, Unggah Berkas)
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.delete), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.byIcon(Icons.lock_open), findsNothing);
    expect(find.text('Kunci dengan PIN'), findsNothing);
    expect(find.byKey(const Key('btn_upload_gambar')), findsNothing);
    expect(find.byKey(const Key('btn_upload_file')), findsNothing);
    expect(find.text('UPLOAD GAMBAR'), findsNothing);
    expect(find.text('UPLOAD FILE'), findsNothing);
  });

  // WIDGET TEST 6a (Fase 6d): Menu Monitoring TIDAK ada di drawer untuk role karyawan
  testWidgets('Drawer Navigasi: Menu Monitoring TIDAK TAMPIL untuk role karyawan', (WidgetTester tester) async {
    final userKaryawan = UserModel(
      id: 2,
      username: 'budi',
      namaLengkap: 'Budi Santoso',
      email: 'budi@spbu.com',
      role: 'karyawan',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => MockAuthProvider(userKaryawan),
          ),
          ChangeNotifierProvider<NotesProvider>(
            create: (_) => MockNotesProvider(),
          ),
          ChangeNotifierProvider<MonitoringProvider>(
            create: (_) => MonitoringProvider(),
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Buka end drawer lewat tombol menu bulat di kanan atas
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verifikasi drawer terbuka dan data profil karyawan tampil
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('Catatan Saya'), findsOneWidget);
    expect(find.text('Pengaturan Akun'), findsOneWidget);

    // Menu Monitoring HARUS TIDAK ADA untuk karyawan
    expect(find.text('Monitoring SPBU'), findsNothing);
    expect(find.byKey(const Key('drawer_monitoring_menu')), findsNothing);
  });

  // WIDGET TEST 6b (Fase 6d): Menu Monitoring TAMPIL di drawer untuk role admin_manager
  testWidgets('Drawer Navigasi: Menu Monitoring TAMPIL untuk role admin_manager', (WidgetTester tester) async {
    final userAdmin = UserModel(
      id: 1,
      username: 'admin',
      namaLengkap: 'Manager SPBU',
      email: 'admin@spbu.com',
      role: 'admin_manager',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => MockAuthProvider(userAdmin),
          ),
          ChangeNotifierProvider<NotesProvider>(
            create: (_) => MockNotesProvider(),
          ),
          ChangeNotifierProvider<MonitoringProvider>(
            create: (_) => MonitoringProvider(),
          ),
        ],
        child: const MaterialApp(
          home: HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Buka drawer admin (widget dibangun dari nol, tidak terhalang drawer sebelumnya)
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verifikasi drawer terbuka dan data profil admin tampil sesuai data mock
    expect(find.text('Manager SPBU'), findsOneWidget);
    expect(find.text('Catatan Saya'), findsOneWidget);
    expect(find.text('Pengaturan Akun'), findsOneWidget);

    // Menu Monitoring HARUS ADA untuk admin_manager
    expect(find.text('Monitoring SPBU'), findsOneWidget);
    expect(find.byKey(const Key('drawer_monitoring_menu')), findsOneWidget);
  });
}
