// Logo de Quemia dentro de la app: Nucle, la mascota (átomo teal con
// órbitas blancas), elegido por Kristian el 2026-12-17. El icono del
// lanzador y el splash siguen siendo el anillo (assets/ring_logo.png).

import 'package:flutter/material.dart';

/// Colores de la marca. Se usan también en el tema de main.dart
/// (claro y oscuro). El color propio de Quemia es el teal.
class BrandColors {
  BrandColors._();

  /// Teal propio de Quemia: color principal de la app.
  static const Color teal = Color(0xFF00C2A8);

  /// Teal oscuro: borde inferior de los botones píldora (efecto 3D).
  static const Color tealDark = Color(0xFF00A18D);

  /// Tinta: texto principal sobre fondo blanco (Eel de Duolingo).
  static const Color ink = Color(0xFF4B4B4B);

  /// Gris claro de tarjetas sobre fondo blanco.
  static const Color cardGray = Color(0xFFF7F7F7);

  /// Azul de compra / acción secundaria (Macaw de Duolingo).
  static const Color buyBlue = Color(0xFF1CB0F6);

  /// Rojo: errores, corazones, destructivo (Cardinal de Duolingo).
  static const Color red = Color(0xFFFF4B4B);

  /// Naranja de la llama de racha (Fox de Duolingo).
  static const Color flameOrange = Color(0xFFFF9600);

  /// Amarillo de XP, puntos y corona (Bee de Duolingo).
  static const Color xpYellow = Color(0xFFFFC800);

  /// Texto secundario (Hare de Duolingo): gris, iconos inactivos.
  static const Color secondary = Color(0xFFAFAFAF);

  /// Texto terciario (Wolf de Duolingo): subtítulos.
  static const Color tertiary = Color(0xFF777777);

  /// Líneas y bordes (Swan de Duolingo).
  static const Color line = Color(0xFFE5E5E5);

  /// Ámbar: acento cálido para logros y estrellas.
  static const Color amber = Color(0xFFF59E0B);

  /// Violeta (solo para el acento de tema opcional «violeta»).
  static const Color violet = Color(0xFF8B5CF6);
  static const Color violetDeep = Color(0xFF6D28D9);
  static const Color violetLight = Color(0xFFA78BFA);

  /// Menta: acento de química y color secundario de la app.
  static const Color mint = Color(0xFF14B8A6);
  static const Color mintLight = Color(0xFF2DD4BF);

  /// Coral: acento cálido para avisos y logros.
  static const Color coral = Color(0xFFF97316);

  /// Azul (#3B82F6).
  static const Color blue = Color(0xFF3B82F6);
}

/// El logo de la app dentro de las pantallas: Nucle.
///
/// [size] es el lado del cuadrado. [withBackground] y [color] se
/// mantienen por compatibilidad con las llamadas existentes.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 48,
    this.withBackground = true,
    this.color = BrandColors.teal,
  });

  final double size;
  final bool withBackground;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/nucle_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
