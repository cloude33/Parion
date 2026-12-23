import 'package:flutter/material.dart';

/// Renkli gradyan zeminli, yumuşak gölgeli ikon rozeti.
///
/// Menü/liste öğelerinde tek renkli pastel kareler yerine kullanılır;
/// tüm ekranlarda aynı premium görünümü verir.
class PremiumIcon extends StatelessWidget {
  final IconData icon;
  final Color color;

  /// Rozet kutusunun kenar uzunluğu.
  final double size;
  final double iconSize;

  const PremiumIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 42,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final top = Color.lerp(color, Colors.white, 0.22)!;
    final bottom = Color.lerp(color, Colors.black, 0.28)!;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: Colors.white,
        size: iconSize,
        shadows: const [
          Shadow(color: Colors.black26, blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
    );
  }
}
