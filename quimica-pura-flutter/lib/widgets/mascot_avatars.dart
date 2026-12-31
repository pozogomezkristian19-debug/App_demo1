// La mascota de Quemia: Nucle, un átomo teal con órbitas blancas y
// manos/pies azul marino (elegida por Kristian el 2026-12-17; sustituye
// por completo a las mascotas anteriores).
//
// Nucle tiene 7 poses, cada una con su ángulo (assets/nucle/):
//   saludo, senala, salta, piensa, triste, presenta, asoma
// Cada pose es un PNG fijo (<pose>.png) y una animación en bucle
// (anim_<pose>.webp, WebP animado con transparencia). Salen del dibujo
// que eligió Kristian (no de Blender).
//
// Nucle es el ÚNICO compañero (orden de Kristian, 2026-12-18: «deja
// solo Nucle»). Se conserva el tipo Companion para no tocar las
// pantallas que lo usan, pero solo tiene un valor.
//
// - CompanionAvatar: Nucle sin círculo (su PNG es transparente).
// - MascotBubble: avatar + bocadillo con un mensaje corto.
// - MascotLine + mascotLineKey: repertorio de frases por compañero y
//   momento (ask / praise / console), 5 variantes en los 6 idiomas.

import 'package:flutter/material.dart';

import 'brand_logo.dart';

/// Pose de Nucle. Cada pantalla usa la suya para que no salga siempre
/// en el mismo ángulo (orden de Kristian, 2026-12-17):
///   wave     → saluda de frente (bienvenida)
///   point    → señala hacia arriba en 3/4 (cartel de Niveles, preguntas)
///   celebrate→ salta de alegría (acierto, resultados, logros)
///   think    → piensa, mano en la barbilla (pistas, ranking vacío)
///   sad      → triste, suave (respuesta incorrecta)
///   present  → presenta con las palmas (Invitar amigos)
///   peek     → se asoma desde la esquina (junto al nivel del camino)
/// `happy` y `soft` se conservan como alias (point / sad).
enum MascotMood { happy, soft, celebrate, wave, point, think, sad, present, peek }

/// Frases de ánimo (antes de responder), por turnos (3 variantes).
String mascotCheerKey(int i) => 'mascotCheer${i % 3}';

/// Frases de celebración (al acertar), por turnos (3 variantes).
String mascotPraiseKey(int i) => 'mascotPraise${i % 3}';

/// Frases de consuelo (al fallar), por turnos (3 variantes).
String mascotConsoleKey(int i) => 'mascotConsole${i % 3}';

/// Momento en el que habla la mascota.
enum MascotLine { greet, ask, praise, console }

/// Variantes por compañero y categoría.
const int mascotLineVariants = 5;

/// Clave de una variante concreta ('mascotAskNucle2'…).
String mascotLineKeyAt(Companion c, MascotLine kind, int i) {
  final n = i % mascotLineVariants;
  final kindWord = switch (kind) {
    MascotLine.greet => 'Greet',
    MascotLine.ask => 'Ask',
    MascotLine.praise => 'Praise',
    MascotLine.console => 'Console',
  };
  return 'mascot${kindWord}Nucle$n';
}

final _mascotLastTurn = <String, int>{};
final _mascotLastIndex = <String, int>{};

/// Pone a cero la rotación de frases de la mascota (SOLO tests).
@visibleForTesting
void resetMascotLineRotationForTesting() {
  _mascotLastTurn.clear();
  _mascotLastIndex.clear();
}

/// Clave de la variante que toca para este compañero, momento y
/// turno. El índice solo avanza cuando cambia el turno: la misma
/// pregunta reconstruye la pantalla con la MISMA frase.
String mascotLineKey(Companion c, MascotLine kind, int turn) {
  final mapKey = '${c.name}-${kind.name}';
  if (_mascotLastTurn[mapKey] != turn) {
    _mascotLastTurn[mapKey] = turn;
    _mascotLastIndex[mapKey] =
        ((_mascotLastIndex[mapKey] ?? -1) + 1) % mascotLineVariants;
  }
  return mascotLineKeyAt(c, kind, _mascotLastIndex[mapKey] ?? 0);
}

/// El compañero: solo Nucle.
enum Companion { nucle }

/// Fecha fija para el compañero del día (SOLO tests y capturas).
@visibleForTesting
DateTime? debugCompanionDate;

/// Compañero del día: siempre Nucle.
Companion companionOfTheDay([DateTime? date]) => Companion.nucle;

/// Compañero de cada pregunta: siempre Nucle.
Companion companionForTurn(int i) => Companion.nucle;

/// Nombre del compañero.
String companionName(Companion c) => 'Nucle';

/// Color de acento del compañero (teal de la marca).
Color companionAccent(Companion c) => BrandColors.teal;

/// Imagen de Nucle según la expresión.
String nucleAsset([MascotMood mood = MascotMood.happy]) =>
    'assets/nucle/${nuclePoseName(mood)}.png';

/// Nombre de archivo de cada pose.
String nuclePoseName(MascotMood mood) => switch (mood) {
      MascotMood.happy || MascotMood.point => 'senala',
      MascotMood.soft || MascotMood.sad => 'triste',
      MascotMood.celebrate => 'salta',
      MascotMood.wave => 'saludo',
      MascotMood.think => 'piensa',
      MascotMood.present => 'presenta',
      MascotMood.peek => 'asoma',
    };

/// Animación (WebP animado con transparencia, en bucle) de cada pose.
String nucleAnimAsset(MascotMood mood) =>
    'assets/nucle/anim_${nuclePoseName(mood)}.webp';

/// Imagen grande de presentación de Nucle (saludando).
const String nucleHeroAsset = 'assets/nucle/saludo.png';

/// Desactiva las animaciones (SOLO tests: las capturas usan el
/// primer cuadro fijo).
@visibleForTesting
bool debugNucleStatic = false;

/// Pinta una caja magenta en lugar de Nucle (SOLO para componer los
/// vídeos de muestra con la animación real encima).
@visibleForTesting
bool debugNucleMarker = false;

/// Archivo de imagen de cada compañero.
String companionAsset(Companion c, [MascotMood mood = MascotMood.happy]) =>
    nucleAsset(mood);

/// Clave del texto "Hoy te acompaña …".
String companionOfDayKey(Companion c) => 'companionOfDayNucle';

/// Nucle: imagen transparente, sin círculo ni recorte.
class NucleImage extends StatelessWidget {
  const NucleImage({
    super.key,
    this.size = 52,
    this.mood = MascotMood.happy,
    this.hero = false,
    this.animated = true,
  });

  final double size;
  final MascotMood mood;

  /// true = la pose grande de bienvenida (saludando).
  final bool hero;

  /// false = imagen fija (miniaturas, listas largas).
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final pose = hero ? MascotMood.wave : mood;
    // Las órbitas hacen a Nucle más ancho que alto: en tamaños
    // pequeños (burbujas, camino de Niveles) se agranda un poco por
    // encima de su caja para que la cara se lea, sin mover el layout.
    final scale = hero || size >= 80 || pose == MascotMood.peek ? 1.0 : 1.22;
    final still = Image.asset(
      nucleAsset(pose),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (debugNucleMarker) {
      return SizedBox(
        width: size,
        height: size,
        child: Transform.scale(
            scale: scale,
            child: const ColoredBox(color: Color(0xFFFF00FF))),
      );
    }
    final child = (!animated || debugNucleStatic || reduceMotion)
        ? still
        : Image.asset(
            nucleAnimAsset(pose),
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            // Si el WebP animado no se puede decodificar en algún
            // teléfono, se queda la pose fija: nunca un hueco.
            errorBuilder: (_, __, ___) => still,
          );
    return SizedBox(
      width: size,
      height: size,
      child: Transform.scale(scale: scale, child: child),
    );
  }
}

/// Avatar del compañero: Nucle tal cual (transparente, sin aro).
/// `ring` y `background` se conservan por compatibilidad.
class CompanionAvatar extends StatelessWidget {
  const CompanionAvatar({
    super.key,
    required this.companion,
    this.size = 52,
    this.mood = MascotMood.happy,
    this.ring = true,
    this.background,
  });

  final Companion companion;
  final double size;
  final MascotMood mood;
  final bool ring;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return NucleImage(size: size, mood: mood);
  }
}

/// Avatar de un compañero + bocadillo con un mensaje corto. Sin
/// nombre: solo la cara y el mensaje que pasa el llamador.
class MascotBubble extends StatelessWidget {
  const MascotBubble({
    super.key,
    this.companion = Companion.nucle,
    required this.text,
    this.mood = MascotMood.happy,
    this.size = 52,
  });

  final Companion companion;
  final String text;
  final MascotMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CompanionAvatar(
            companion: companion, size: size, mood: mood, ring: false),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? scheme.surfaceContainerHighest : Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(16),
              ),
              border:
                  isDark ? null : Border.all(color: const Color(0xFFE5E5E5)),
            ),
            child: Text(text, style: const TextStyle(fontSize: 14)),
          ),
        ),
      ],
    );
  }
}
