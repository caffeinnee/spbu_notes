import 'package:flutter/material.dart';
import '../../../core/app_theme.dart';

/// Halaman Placeholder untuk menu Monitoring Admin (akan diimplementasikan pada Fase 6d).
class MonitoringPlaceholderScreen extends StatelessWidget {
  const MonitoringPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundCream,
      appBar: AppBar(
        title: const Text('Monitoring Catatan Karyawan'),
        backgroundColor: AppTheme.primaryYellow,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.query_stats, size: 80, color: Colors.blueGrey.shade400),
              const SizedBox(height: 16),
              const Text(
                'Menu Monitoring (Khusus Admin/Manager)',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Fitur monitoring catatan seluruh karyawan akan dihubungkan secara penuh pada Fase 6d.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
