import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../monitoring/providers/monitoring_provider.dart';
import '../../monitoring/screens/monitoring_screen.dart';
import '../../notes/models/note_model.dart';
import '../../notes/providers/notes_provider.dart';
import '../../notes/screens/note_form_screen.dart';
import '../../notes/widgets/note_card_widget.dart';
import '../../notes/widgets/pin_dialog.dart';
import '../../profile/screens/profile_screen.dart';

/// Halaman Utama "Catatan Saya" sesuai spesifikasi terukur antarmuka (UI).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Inisialisasi pengambilan daftar catatan
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotesProvider>().fetchNotes(refresh: true);
    });

    // Deteksi scroll ke bawah untuk infinite pagination
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<NotesProvider>().loadMore();
    }
  }

  Future<void> _handleNoteTap(NoteModel note) async {
    if (note.isPinLocked) {
      // Buka dialog verifikasi PIN untuk catatan terkunci
      final verified = await showDialog<bool>(
        context: context,
        barrierDismissible: true,
        builder: (_) => PinDialog(
          noteId: note.id,
          mode: PinDialogMode.verify,
          noteTitle: note.judul,
        ),
      );

      if (verified != true || !mounted) {
        return; // Dibatalkan atau belum lolos verifikasi
      }
    }

    // Buka halaman detail & ubah catatan
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NoteFormScreen(note: note),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final notesProvider = context.watch<NotesProvider>();
    final user = auth.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      // App Bar tinggi 66 dp terukur
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(66),
        child: AppBar(
          toolbarHeight: 66,
          backgroundColor: AppTheme.primaryAmber,
          elevation: 0,
          leadingWidth: 110,
          // Tombol Home (pill gelap #333333) di kiri
          leading: Padding(
            padding: const EdgeInsets.only(left: 12, top: 12, bottom: 12),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: AppTheme.darkButton,
                borderRadius: BorderRadius.circular(21),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.home, color: Colors.white, size: 19),
                  SizedBox(width: 4),
                  Text(
                    'Home',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Judul "SPBU Notes" bold di tengah
          title: const Text(
            'SPBU Notes',
            style: TextStyle(
              color: AppTheme.textDark,
              fontWeight: FontWeight.bold,
              fontSize: 17.5,
            ),
          ),
          // Tombol menu bulat gelap (#333333) di kanan
          actions: [
            Builder(
              builder: (ctx) => Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: GestureDetector(
                    onTap: () => Scaffold.of(ctx).openEndDrawer(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: AppTheme.darkButton,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.menu, color: Colors.white, size: 22),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),

      // Panel Navigasi Samping (Drawer)
      endDrawer: Drawer(
        backgroundColor: AppTheme.backgroundCream,
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Drawer: Avatar TIDAK menimpa nama (vertical column yang proporsional)
              Container(
                color: AppTheme.primaryAmber,
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 20,
                  right: 20,
                  bottom: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppTheme.darkButton,
                      child: Text(
                        user?.namaLengkap.isNotEmpty == true
                            ? user!.namaLengkap[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      user?.namaLengkap ?? 'Pengguna',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textDark,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF424242),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: user?.isAdmin == true ? Colors.red.shade800 : Colors.blue.shade800,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        user?.role.toUpperCase() ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Menu Catatan Saya
              ListTile(
                leading: const Icon(Icons.edit_note, color: Color(0xFF37474F), size: 26),
                title: const Text(
                  'Catatan Saya',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                },
              ),

              // Menu Pengaturan Akun (Sesuai Gambar 3.10)
              ListTile(
                leading: const Icon(Icons.manage_accounts, color: Color(0xFF37474F), size: 25),
                title: const Text(
                  'Pengaturan Akun',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProfileScreen(),
                    ),
                  );
                },
              ),

              // Menu Monitoring SPBU (Khusus role admin_manager)
              // =========================================================================
              // CATATAN KEAMANAN (Bab III Skripsi):
              // Menyembunyikan menu 'Monitoring' di antarmuka hanyalah untuk kenyamanan
              // tampilan pengguna (UX). Keputusan dan perlindungan otorisasi akses sebenarnya
              // sepenuhnya dievaluasi secara ketat di Backend melalui NotePolicy ABAC
              // (menghasilkan status 403 Forbidden bila diakses oleh pengguna non-admin).
              // =========================================================================
              if (user?.isAdmin == true)
                ListTile(
                  key: const Key('drawer_monitoring_menu'),
                  leading: const Icon(Icons.query_stats, color: Colors.blueAccent, size: 26),
                  title: const Text(
                    'Monitoring SPBU',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  subtitle: const Text('Catatan seluruh karyawan', style: TextStyle(fontSize: 11)),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MonitoringScreen(),
                      ),
                    );
                  },
                ),

              const Divider(),
              const Spacer(),

              // Tombol Logout
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent, size: 24),
                  title: const Text(
                    'Keluar (Logout)',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Konfirmasi Logout'),
                        content: const Text('Apakah Anda yakin ingin keluar dari aplikasi?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Keluar', style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      context.read<NotesProvider>().reset();
                      context.read<MonitoringProvider>().reset();
                      await auth.logout();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),

      body: SafeArea(
        child: Column(
          children: [
            // Kolom Cari: Putih, sudut membulat, border amber 1.5 dp, TANPA ikon kaca pembesar,
            // hint "Search...", teks besar, margin kiri-kanan sekitar 5 dp, tinggi sekitar 40 dp.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.cardWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.searchBorderAmber, width: 1.5),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    notesProvider.search(val);
                  },
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppTheme.textDark,
                  ),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: const InputDecoration(
                    hintText: 'Search...',
                    hintStyle: TextStyle(
                      color: Color(0xFF9E9E9E),
                      fontSize: 16,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
            ),

            // Daftar Catatan Operasional
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.primaryAmber,
                onRefresh: () async {
                  await notesProvider.fetchNotes(refresh: true);
                },
                child: _buildNotesBody(notesProvider),
              ),
            ),
          ],
        ),
      ),

      // FAB: #FEC107 dengan ikon plus hijau #85CD01
      floatingActionButton: FloatingActionButton(
        key: const Key('add_note_fab_button'),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const NoteFormScreen(),
            ),
          );
        },
        backgroundColor: AppTheme.primaryAmber,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: AppTheme.fabPlusGreen, size: 34),
      ),
    );
  }

  Widget _buildNotesBody(NotesProvider notesProvider) {
    // 1. Loading State (sedang proses ambil data atau belum selesai pemuatan awal)
    if (notesProvider.isLoading || !notesProvider.hasFetched) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
        ),
      );
    }

    // 2. Error State
    if (notesProvider.errorMessage != null && notesProvider.notes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 54, color: Colors.redAccent),
              const SizedBox(height: 14),
              Text(
                notesProvider.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppTheme.textDark),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => notesProvider.fetchNotes(refresh: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryAmber,
                  foregroundColor: AppTheme.textDark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Empty State
    if (notesProvider.notes.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Icon(Icons.note_alt_outlined, size: 64, color: Color(0xFFBDBDBD)),
          ),
          SizedBox(height: 16),
          Center(
            child: Text(
              'Belum ada catatan operasional.\nTekan tombol + untuk membuat catatan baru.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF757575),
                fontSize: 15,
                height: 1.4,
              ),
            ),
          ),
        ],
      );
    }

    // 4. List Catatan
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: notesProvider.notes.length + (notesProvider.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == notesProvider.notes.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
                ),
              ),
            ),
          );
        }

        final note = notesProvider.notes[index];
        return NoteCardWidget(
          note: note,
          onTap: () => _handleNoteTap(note),
        );
      },
    );
  }
}
