import 'package:flutter/material.dart';

/// Widget logo aplikasi "Buku Catatan Online" sesuai desain antarmuka.
/// Menggunakan FittedBox dengan basis kanvas 120x120 agar responsif di segala ukuran
/// dan mencegah error bottom overflow di layar kecil atau kartu thumbnail.
class AppLogoWidget extends StatelessWidget {
  final double size;

  const AppLogoWidget({super.key, this.size = 140});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        fit: BoxFit.contain,
        child: Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(30),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFE8F5E9), // Light green tint
                Color(0xFFFFF9C4), // Light yellow tint
                Color(0xFFE1F5FE), // Light blue tint
              ],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Ilustrasi Buku & Pensil
              SizedBox(
                width: 68,
                height: 64,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Buku catatan
                    Container(
                      width: 54,
                      height: 56,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5C6BC0), // Sampul buku biru keunguan
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 4,
                            offset: Offset(2, 2),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6, top: 4, right: 4, bottom: 4),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(
                              4,
                              (index) => Container(
                                height: 2,
                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                color: Colors.blueGrey.shade100,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Pensil miring
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Transform.rotate(
                        angle: -0.65,
                        child: Container(
                          width: 14,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB300), // Warna pensil kuning
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.black45, width: 0.5),
                          ),
                          child: Column(
                            children: [
                              Container(
                                height: 7,
                                color: Colors.redAccent, // Penghapus
                              ),
                              const Spacer(),
                              Container(
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF424242), // Ujung grafit
                                  borderRadius: BorderRadius.only(
                                    bottomLeft: Radius.circular(3),
                                    bottomRight: Radius.circular(3),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Badge teks "Buku Catatan Online"
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(235),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Text(
                  'Buku Catatan\nOnline',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                    color: Color(0xFF1A237E),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
