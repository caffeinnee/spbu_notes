import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_logo.dart';
import '../../../core/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import 'monitoring_placeholder_screen.dart';

/// Halaman Utama "Catatan Saya" sesuai rancangan antarmuka (docs/ui/).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryYellow,
        elevation: 0,
        leadingWidth: 105,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF263238),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.home, color: Colors.white, size: 18),
                SizedBox(width: 4),
                Text(
                  'Home',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        title: const Text(
          'Buku Catatan Online',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        actions: [
          Builder(
            builder: (ctx) => IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFF263238),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.menu, color: Colors.white, size: 20),
              ),
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      endDrawer: Drawer(
        backgroundColor: AppTheme.backgroundCream,
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Info Akun Pengguna (Custom layout yang proporsional dan rapi)
              Container(
                color: AppTheme.primaryYellow,
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 20,
                  right: 20,
                  bottom: 18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppTheme.darkCard,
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
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? '',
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

              // Menu Monitoring (Khusus role admin_manager)
              // =========================================================================
              // CATATAN KEAMANAN (Bab III Skripsi):
              // Menyembunyikan menu 'Monitoring' di antarmuka hanyalah untuk kenyamanan
              // tampilan pengguna (UX). Keputusan dan perlindungan otorisasi akses sebenarnya
              // sepenuhnya dievaluasi secara ketat di Backend melalui NotePolicy ABAC
              // (menghasilkan status 403 Forbidden bila diakses oleh pengguna non-admin).
              // =========================================================================
              if (user?.isAdmin == true)
                ListTile(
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
                        builder: (_) => const MonitoringPlaceholderScreen(),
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
            // Kolom Pencarian Catatan
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppTheme.primaryYellow, width: 2),
                ),
                child: const TextField(
                  decoration: InputDecoration(
                    hintText: 'Search...',
                    hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    prefixIcon: Icon(Icons.search, color: Colors.grey),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
            ),

            // Daftar Catatan (Placeholder Fase 6a)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  // Contoh Kartu Catatan sesuai Desain UI (Bebas dari overflow)
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          // Thumbnail Logo Bebas Overflow
                          const AppLogoWidget(size: 56),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hari ini tanggal 2 juni',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: Colors.black87,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  '02-06-2026 11:37',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade400,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_ios,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.primaryYellow),
                      ),
                      child: const Text(
                        'Fase 6a: Autentikasi dan Drawer Aktif.\nCRUD Catatan akan dihubungkan pada Fase 6b.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF795548), fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur tambah catatan akan dihubungkan pada Fase 6b.'),
            ),
          );
        },
        backgroundColor: AppTheme.primaryYellow,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.green, size: 32),
      ),
    );
  }
}
