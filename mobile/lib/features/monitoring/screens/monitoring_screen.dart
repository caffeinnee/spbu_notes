import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../notes/models/note_model.dart';
import '../../notes/widgets/note_card_widget.dart';
import '../providers/monitoring_provider.dart';
import 'monitoring_detail_screen.dart';

/// Halaman Monitoring Catatan Seluruh Karyawan (Khusus Admin/Manager).
/// Menampilkan catatan karyawan dengan paginasi, pencarian, dan mode baca saja.
class MonitoringScreen extends StatefulWidget {
  const MonitoringScreen({super.key});

  @override
  State<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends State<MonitoringScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MonitoringProvider>().fetchMonitoringNotes(refresh: true);
    });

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
      context.read<MonitoringProvider>().loadMore();
    }
  }

  void _handleNoteTap(NoteModel note) {
    // CATATAN KEAMANAN (Bab III SPEC.md Skenario 16 & 17):
    // Admin/Manager TIDAK melalui verifikasi PIN untuk catatan karyawan.
    // Menekan catatan (termasuk yang is_pin_locked = true) langsung membuka detail.
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MonitoringDetailScreen(note: note),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monitoringProvider = context.watch<MonitoringProvider>();

    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryAmber,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Monitoring Catatan Karyawan',
          style: TextStyle(
            color: AppTheme.textDark,
            fontWeight: FontWeight.bold,
            fontSize: 17.5,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Kolom Pencarian Kata Kunci / Identitas Pembuat (Debounce 500 ms)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.cardWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.searchBorderAmber, width: 1.5),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    monitoringProvider.search(val);
                  },
                  style: const TextStyle(fontSize: 15, color: AppTheme.textDark),
                  textAlignVertical: TextAlignVertical.center,
                  decoration: const InputDecoration(
                    hintText: 'Cari judul, isi, nama, atau email karyawan...',
                    hintStyle: TextStyle(color: Color(0xFF9E9E9E), fontSize: 14),
                    prefixIcon: Icon(Icons.search, color: Colors.grey, size: 20),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ),
            ),

            // Daftar Catatan Monitoring Karyawan
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.primaryAmber,
                onRefresh: () async {
                  await monitoringProvider.fetchMonitoringNotes(refresh: true);
                },
                child: _buildBody(monitoringProvider),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(MonitoringProvider provider) {
    // 1. Loading State Awal
    if (provider.isLoading || !provider.hasFetched) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryAmber),
        ),
      );
    }

    // 2. Error State (Termasuk jika karyawan mengakses: HTTP 403 Forbidden dari backend)
    if (provider.errorMessage != null && provider.notes.isEmpty) {
      final is403 = provider.errorMessage!.contains('403') ||
          provider.errorMessage!.toLowerCase().contains('ditolak') ||
          provider.errorMessage!.toLowerCase().contains('unauthorized');

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                is403 ? Icons.gpp_bad : Icons.error_outline,
                size: 60,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 16),
              Text(
                is403
                    ? 'Akses Ditolak (403 Forbidden)\nMenu Monitoring hanya diperuntukkan bagi Admin/Manager.'
                    : provider.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 18),
              if (!is403)
                ElevatedButton.icon(
                  onPressed: () => provider.fetchMonitoringNotes(refresh: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryAmber,
                    foregroundColor: AppTheme.textDark,
                  ),
                )
              else
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryAmber,
                    foregroundColor: AppTheme.textDark,
                  ),
                  child: const Text('Kembali ke Beranda'),
                ),
            ],
          ),
        ),
      );
    }

    // 3. Empty State
    if (provider.notes.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Icon(Icons.query_stats, size: 64, color: Color(0xFFBDBDBD)),
          ),
          SizedBox(height: 16),
          Center(
            child: Text(
              'Belum ada catatan operasional dari karyawan.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF757575),
                fontSize: 15,
              ),
            ),
          ),
        ],
      );
    }

    // 4. List Catatan Karyawan
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: provider.notes.length + (provider.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == provider.notes.length) {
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

        final note = provider.notes[index];
        return NoteCardWidget(
          note: note,
          onTap: () => _handleNoteTap(note),
        );
      },
    );
  }
}
