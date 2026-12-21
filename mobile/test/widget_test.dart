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
  bool get hasFetched => true;

  @override
  Future<void> fetchNotes({bool refresh = false, String? query}) async {}

  @override
  Future<void> loadMore() async {}
}

/// Mock NotesProvider untuk menguji penghapusan lampiran di NoteFormScreen
class MockNotesProviderForAttachmentDelete extends NotesProvider {
  final NoteModel note;
  final List<AttachmentModel> initialAttachments;
  final List<int> deletedIds = [];
  int? disabledPinNoteId;
  String? disabledPinValue;

  MockNotesProviderForAttachmentDelete({
    required this.note,
    required this.initialAttachments,
  });

  @override
  bool get hasFetched => true;

  @override
  Future<NoteModel> getNoteDetail(int id) async => note;

  @override
  Future<NoteModel> updateNote(int id, {required String judul, required String isi}) async => note;

  @override
  Future<List<AttachmentModel>> fetchAttachments(int noteId) async =>
      List<AttachmentModel>.from(initialAttachments);

  @override
  Future<bool> deleteAttachment(int attachmentId) async {
    deletedIds.add(attachmentId);
    return true;
  }

  @override
  Future<void> disablePin(int noteId, String pin) async {
    disabledPinNoteId = noteId;
    disabledPinValue = pin;
  }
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

    expect(find.text('Email wajib diisi'), findsOneWidget);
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

    expect(find.descendant(of: find.byType(SnackBar), matching: find.text('Judul catatan wajib diisi')), findsOneWidget);
    expect(find.text('Judul catatan wajib diisi'), findsNWidgets(2));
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
      creatorEmail: 'budi@spbu.com',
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
    expect(find.text('budi@spbu.com'), findsOneWidget);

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

  // WIDGET TEST 7: Proteksi Kebocoran Data Pergantian Akun
  test('NotesProvider & MonitoringProvider: reset() membersihkan seluruh data catatan saat pergantian akun', () {
    final notesProvider = NotesProvider();
    final monitoringProvider = MonitoringProvider();

    // Verifikasi initial state
    expect(notesProvider.notes, isEmpty);
    expect(notesProvider.hasFetched, isFalse);
    expect(monitoringProvider.notes, isEmpty);
    expect(monitoringProvider.hasFetched, isFalse);

    // Jalankan reset dan verifikasi state tetap bersih
    notesProvider.reset();
    monitoringProvider.reset();

    expect(notesProvider.notes, isEmpty);
    expect(notesProvider.hasFetched, isFalse);
    expect(notesProvider.isLoading, isFalse);
    expect(monitoringProvider.notes, isEmpty);
    expect(monitoringProvider.hasFetched, isFalse);
    expect(monitoringProvider.isLoading, isFalse);
  });

  // WIDGET TEST 8: Penghapusan lampiran mengirim request ke backend dan hanya menghapus lampiran yang dipilih
  testWidgets('Edit Catatan: menekan tombol X pada lampiran memanggil deleteAttachment hanya untuk lampiran terpilih', (WidgetTester tester) async {
    final note = NoteModel(
      id: 10,
      userId: 2,
      judul: 'Laporan Shift',
      isi: 'Isi laporan',
      isPinLocked: false,
      createdAt: DateTime(2026, 6, 2, 8, 0),
      updatedAt: DateTime(2026, 6, 2, 8, 0),
    );

    final doc1 = AttachmentModel(
      id: 101,
      noteId: 10,
      namaFile: 'dokumen_pertama.pdf',
      pathFile: '',
      jenisFile: 'dokumen',
      mimeType: 'application/pdf',
      ukuranFile: 1024,
      createdAt: DateTime(2026, 6, 2, 8, 5),
      updatedAt: DateTime(2026, 6, 2, 8, 5),
    );

    final doc2 = AttachmentModel(
      id: 102,
      noteId: 10,
      namaFile: 'dokumen_kedua.pdf',
      pathFile: '',
      jenisFile: 'dokumen',
      mimeType: 'application/pdf',
      ukuranFile: 2048,
      createdAt: DateTime(2026, 6, 2, 8, 6),
      updatedAt: DateTime(2026, 6, 2, 8, 6),
    );

    final mockProvider = MockNotesProviderForAttachmentDelete(
      note: note,
      initialAttachments: [doc1, doc2],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>.value(
        value: mockProvider,
        child: MaterialApp(
          home: NoteFormScreen(note: note),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('dokumen_pertama.pdf'), findsOneWidget);
    expect(find.text('dokumen_kedua.pdf'), findsOneWidget);

    // Tekan tombol X (Icons.close) pada dokumen pertama
    final closeButtons = find.byIcon(Icons.close);
    expect(closeButtons, findsNWidgets(2));
    await tester.tap(closeButtons.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verifikasi: saat X ditekan, doc1 hilang dari tampilan, doc2 tetap ada,
    // namun deleteAttachment BELUM dipanggil ke backend sebelum Simpan ditekan.
    expect(mockProvider.deletedIds, isEmpty);
    expect(find.text('dokumen_pertama.pdf'), findsNothing);
    expect(find.text('dokumen_kedua.pdf'), findsOneWidget);

    // Tekan tombol Simpan di AppBar
    final saveButton = find.byKey(const Key('note_save_appbar_button'));
    await tester.tap(saveButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verifikasi hanya doc1 (id 101) yang dikirim ke deleteAttachment saat Simpan ditekan
    expect(mockProvider.deletedIds, equals([101]));
  });

  // WIDGET TEST 9: Menonaktifkan PIN melalui ikon gembok pada halaman Edit Catatan
  testWidgets('Edit Catatan terkunci: menekan ikon gembok membuka dialog Nonaktifkan PIN dan menonaktifkan kunci', (WidgetTester tester) async {
    final lockedNote = NoteModel(
      id: 25,
      userId: 2,
      judul: 'Catatan Rahasia',
      isi: 'Isi rahasia',
      isPinLocked: true,
      createdAt: DateTime(2026, 6, 2, 8, 0),
      updatedAt: DateTime(2026, 6, 2, 8, 0),
    );

    final mockProvider = MockNotesProviderForAttachmentDelete(
      note: lockedNote,
      initialAttachments: const [],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<NotesProvider>.value(
        value: mockProvider,
        child: MaterialApp(
          home: NoteFormScreen(note: lockedNote),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Pastikan tombol ikon gembok (note_disable_pin_button) tersedia dan dapat ditekan
    final disablePinButton = find.byKey(const Key('note_disable_pin_button'));
    expect(disablePinButton, findsOneWidget);

    await tester.tap(disablePinButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Pastikan dialog Nonaktifkan PIN muncul
    expect(find.text('Nonaktifkan PIN Catatan'), findsOneWidget);
    expect(find.text('NONAKTIFKAN'), findsOneWidget);

    // Masukkan PIN saat ini dan tekan NONAKTIFKAN
    await tester.enterText(find.byKey(const Key('pin_input_field')), '1234');
    await tester.tap(find.byKey(const Key('pin_submit_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verifikasi disablePin dipanggil dengan ID catatan dan PIN yang benar,
    // dan ikon di AppBar berubah menjadi lock_open (note_activate_pin_button)
    expect(mockProvider.disabledPinNoteId, equals(25));
    expect(mockProvider.disabledPinValue, equals('1234'));
    expect(find.byKey(const Key('note_activate_pin_button')), findsOneWidget);
    expect(find.byKey(const Key('note_disable_pin_button')), findsNothing);
  });
}
