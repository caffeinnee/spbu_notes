import 'package:flutter/material.dart';

/// Widget logo aplikasi "SPBU Notes" sesuai desain antarmuka.
class AppLogoWidget extends StatelessWidget {
  final double size;

  const AppLogoWidget({super.key, this.size = 140});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/launcher_icon.png',
        fit: BoxFit.contain,
      ),
    );
  }
}
