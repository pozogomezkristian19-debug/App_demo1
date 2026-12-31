// Capa social de Quemia 7.0: amigos, duelos online, torneos, tienda,
// grupos de estudio y reportes de preguntas (UI).
//
// La UI llama SIEMPRE a la fachada estática `SocialService`, que
// nunca lanza: si el backend falla (sin internet), devuelve listas
// vacías / false y la pantalla muestra su estado tranquilo. El
// repositorio real (Firestore) lo conecta el otro agente instalando
// su implementación con `SocialService.setRepositoryForTests` en
// producción con otro nombre, o sustituyendo el repositorio por
// defecto aquí: hoy el repositorio por defecto es
// `InMemorySocialRepository` (sin semilla: vacío, funciona sin
// internet) y las previews/tests lo siembran con los 12 usuarios
// de demostración (`seedDemo: true`).
//
// Compras de la tienda: se guardan EN LOCAL (SharedPreferences)
// y se sincronizan cuando hay backend (`syncPurchase`, best-effort).
// Los puntos se descuentan de ProgressService al comprar.

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'auth_service.dart';
import 'duels_service.dart';
import 'localization.dart';
import 'notification_inbox.dart';
import 'progress.dart';
import 'public_profile.dart';
import 'referral_rewards.dart';
import 'remote_shop_catalog.dart';
import 'remote_tuning.dart';
import 'shop_item.dart';
import 'user_prefs.dart';

export 'public_profile.dart';
export 'shop_item.dart';

/// Los 12 usuarios de demostración (los mismos que usa el otro
/// agente en sus previews): kristian es el usuario actual.
const List<FriendEntry> kDemoSocialUsers = [
  FriendEntry(
      deviceId: 'dev-kristian',
      username: 'kristian',
      points: 1240,
      levelsPassedTotal: 24,
      streak: 12),
  FriendEntry(
      deviceId: 'dev-laura',
      username: 'laura',
      points: 1420,
      levelsPassedTotal: 28,
      streak: 15,
      badgeId: 'badge_star',
      avatarId: 'avatar_dorado'),
  FriendEntry(
      deviceId: 'dev-miguel',
      username: 'miguel',
      points: 980,
      levelsPassedTotal: 19,
      streak: 8),
  FriendEntry(
      deviceId: 'dev-sofia',
      username: 'sofia',
      points: 1580,
      levelsPassedTotal: 31,
      streak: 21,
      badgeId: 'badge_trophy',
      avatarId: 'avatar_violeta'),
  FriendEntry(
      deviceId: 'dev-daniel',
      username: 'daniel',
      points: 760,
      levelsPassedTotal: 15,
      streak: 5),
  FriendEntry(
      deviceId: 'dev-valeria',
      username: 'valeria',
      points: 1310,
      levelsPassedTotal: 26,
      streak: 11),
  FriendEntry(
      deviceId: 'dev-pedro',
      username: 'pedro',
      points: 540,
      levelsPassedTotal: 11,
      streak: 4),
  FriendEntry(
      deviceId: 'dev-camila',
      username: 'camila',
      points: 1150,
      levelsPassedTotal: 22,
      streak: 9,
      avatarId: 'avatar_teal'),
  FriendEntry(
      deviceId: 'dev-yordanis',
      username: 'yordanis',
      points: 890,
      levelsPassedTotal: 17,
      streak: 6),
  FriendEntry(
      deviceId: 'dev-lucia',
      username: 'lucia',
      points: 1470,
      levelsPassedTotal: 29,
      streak: 18,
      badgeId: 'badge_flame'),
  FriendEntry(
      deviceId: 'dev-andres',
      username: 'andres',
      points: 670,
      levelsPassedTotal: 13,
      streak: 3),
  FriendEntry(
      deviceId: 'dev-rosa',
      username: 'rosa',
      points: 1020,
      levelsPassedTotal: 20,
      streak: 7),
];

/// Un amigo (o un miembro de un grupo / un rival): solo lo que
/// compartió (los que no dieron permiso no aparecen nunca).
class FriendEntry {
  const FriendEntry({
    required this.deviceId,
    required this.username,
    required this.points,
    required this.levelsPassedTotal,
    required this.streak,
    this.badgeId,
    this.avatarId,
    this.frameId,
    this.animationId,
    this.lastSeenMs,
    this.isBot = false,
    this.trophiesWon = 0,
    this.trophiesTotal = 0,
  });

  final String deviceId;
  final String username;
  final int points;
  final int levelsPassedTotal;
  final int streak;

  /// Insignia equipada ('badge_star' | 'badge_trophy' | 'badge_flame').
  final String? badgeId;

  /// Foto de avatar premium equipada ('avatar_dorado' |
  /// 'avatar_violeta' | 'avatar_teal'), o null: la cara por
  /// defecto. El marco y la animación viven en sus propios
  /// campos ([frameId], [animationId]).
  final String? avatarId;

  /// Marco de la tienda equipado ('frame_dorado_3d' | ...), o
  /// null sin marco. Les sale a todos, igual que el avatar.
  final String? frameId;

  /// Animación de perfil equipada, o null sin animación. Les sale
  /// a todos (salvo kill-switch apagado, ver [animationItem]).
  final String? animationId;

  /// Último latido de presencia (ms desde epoch, null = nunca):
  /// para saber si está en línea antes de retarlo a un duelo.
  final int? lastSeenMs;

  /// true si es un BOT (usuario simulado): exento del control de
  /// en línea (siempre disponible para retar).
  final bool isBot;

  /// Trofeos de exámenes por tema (Kristian, 2026-11-14): ganados y
  /// temas de la pista del amigo. 0/0 = sin datos (no se muestran).
  final int trophiesWon;
  final int trophiesTotal;

  /// Ruta del asset de la foto equipada, o null sin foto.
  String? get avatarAsset => SocialService.avatarAssetForId(avatarId);

  /// El marco equipado (su artículo del catálogo), o null sin
  /// marco o si el artículo se desactivó.
  ShopItem? get frameItem => SocialService.shopItemForId(frameId);

  /// La animación equipada (su artículo del catálogo), o null sin
  /// animación, con el kill-switch apagado o si el artículo se
  /// desactivó.
  ShopItem? get animationItem =>
      SocialService.animationItemForId(animationId);
}

/// Una solicitud de amistad (colección 'friend_requests' en
/// Firestore, ronda 2d): yo te veo, te mando la solicitud y a ti
/// te llega para confirmarla o eliminarla. Los estados 'aceptada'
/// y 'rechazada' son terminales: la solicitud queda guardada pero
/// ya no se muestra. Rechazar o cancelar NO borra el documento
/// (las reglas lo prohíben): solo cambia el estado a 'rechazada'.
class FriendRequest {
  const FriendRequest({
    required this.id,
    required this.senderUid,
    required this.senderUsername,
    required this.receiverUid,
    required this.receiverUsername,
    required this.status,
    required this.createdAtMs,
  });

  final String id;
  final String senderUid;
  final String senderUsername;
  final String receiverUid;
  final String receiverUsername;

  /// 'pendiente' | 'aceptada' | 'rechazada'.
  final String status;
  final int createdAtMs;

  bool get isPending => status == 'pendiente';

  FriendRequest copyWith({String? status}) => FriendRequest(
        id: id,
        senderUid: senderUid,
        senderUsername: senderUsername,
        receiverUid: receiverUid,
        receiverUsername: receiverUsername,
        status: status ?? this.status,
        createdAtMs: createdAtMs,
      );

  static FriendRequest? fromMap(String id, Map<String, dynamic>? raw) {
    if (raw == null) return null;
    final senderUid = raw['senderUid']?.toString() ?? '';
    final receiverUid = raw['receiverUid']?.toString() ?? '';
    if (senderUid.isEmpty || receiverUid.isEmpty) return null;
    return FriendRequest(
      id: id,
      senderUid: senderUid,
      senderUsername: raw['senderUsername']?.toString() ?? '',
      receiverUid: receiverUid,
      receiverUsername: raw['receiverUsername']?.toString() ?? '',
      status: raw['status']?.toString() ?? 'pendiente',
      createdAtMs: (raw['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'senderUid': senderUid,
        'senderUsername': senderUsername,
        'receiverUid': receiverUid,
        'receiverUsername': receiverUsername,
        'status': status,
        'createdAtMs': createdAtMs,
      };
}

/// Resultado de enviar una solicitud de amistad.
enum FriendRequestResult {
  /// La solicitud llegó al otro usuario.
  sent,

  /// Sin internet: quedó guardada en local y se enviará sola
  /// cuando vuelva la conexión.
  queued,

  /// Ya son amigos (no hace falta solicitud).
  alreadyFriends,

  /// Ya hay una solicitud mía pendiente para ese usuario.
  alreadySent,

  /// Ese usuario ya me envió una solicitud pendiente: hay que
  /// confirmarla o eliminarla en vez de enviar otra.
  incomingPending,

  /// No existe ningún usuario con ese nombre (o no compartió).
  notFound,

  /// Intenté agregarme a mí mismo.
  self,

  /// No se pudo enviar (sin Google o error inesperado).
  unavailable,
}

/// Fases de un duelo online (cada jugador en su propio teléfono).
enum DuelPhase {
  /// Buscando rival al azar.
  searching,

  /// Rival encontrado: resumen y botón de empezar.
  intro,

  /// Jugando las 5 preguntas.
  playing,

  /// Yo terminé: esperando a que el rival juegue las suyas.
  waiting,

  /// Los dos terminaron (o victoria por abandono).
  finished,

  /// El rival no respondió a tiempo.
  abandoned,
}

/// Estado de un duelo, empujado por el stream del repositorio.
class DuelState {
  const DuelState({
    required this.matchId,
    required this.opponentName,
    required this.phase,
    required this.questions,
    this.myScore = 0,
    this.opponentScore = 0,
    this.opponentAnswered = false,
    this.opponentConnected = true,
    this.wonByForfeit = false,
    this.myTimeMs = 0,
    this.opponentTimeMs = 0,
    this.winnerIsMe,
    this.incoming = false,
    this.offlineOpponent,
  });

  final String matchId;
  final String opponentName;
  final DuelPhase phase;

  /// Las mismas 5 preguntas para los dos jugadores.
  final List<QuizQuestion> questions;

  final int myScore;
  final int opponentScore;
  final bool opponentAnswered;

  /// false si el rival perdió el internet a mitad de la partida.
  final bool opponentConnected;

  final bool wonByForfeit;

  /// Tiempo total de juego de cada uno, en ms (0 = no se conoce).
  /// El desempate de un duelo es el tiempo: a igualdad de aciertos
  /// gana el más rápido (el servicio cobra +10 al ganador).
  final int myTimeMs;
  final int opponentTimeMs;

  /// Ganador según el servicio (null = el servicio no lo ha dicho
  /// todavía, o empate exacto): true gané yo, false ganó el rival.
  /// La pantalla de resultado manda LO QUE DICE EL SERVICIO, no
  /// calcula el ganador solo por aciertos.
  final bool? winnerIsMe;

  /// true si el duelo llegó de otro jugador (yo soy el retado).
  final bool incoming;

  /// Nombre del rival que NO está en línea (retar exige rival en
  /// línea): cuando no es null, el duelo no se creó y la pantalla
  /// enseña "[nombre] no está en línea" en vez de quedarse en
  /// "buscando rival" para siempre. Null = no aplica.
  final String? offlineOpponent;

  bool get iWon {
    if (phase != DuelPhase.finished) return false;
    if (wonByForfeit) return true;
    if (winnerIsMe != null) return winnerIsMe!;
    if (myScore != opponentScore) return myScore > opponentScore;
    if (myTimeMs > 0 && opponentTimeMs > 0 && myTimeMs != opponentTimeMs) {
      return myTimeMs < opponentTimeMs;
    }
    return false;
  }

  bool get isDraw {
    if (phase != DuelPhase.finished || wonByForfeit) return false;
    if (winnerIsMe != null) return false;
    if (myScore != opponentScore) return false;
    if (myTimeMs > 0 && opponentTimeMs > 0 && myTimeMs != opponentTimeMs) {
      return false;
    }
    return true;
  }

  /// Sentinel para poder poner winnerIsMe a null (empate exacto):
  /// copyWith(winnerIsMe: null) borra el ganador; sin el parámetro
  /// se conserva el valor actual.
  static const _unsetWinner = Object();

  DuelState copyWith({
    DuelPhase? phase,
    int? myScore,
    int? opponentScore,
    bool? opponentAnswered,
    bool? opponentConnected,
    bool? wonByForfeit,
    int? myTimeMs,
    int? opponentTimeMs,
    Object? winnerIsMe = _unsetWinner,
    bool? incoming,
  }) =>
      DuelState(
        matchId: matchId,
        opponentName: opponentName,
        phase: phase ?? this.phase,
        questions: questions,
        myScore: myScore ?? this.myScore,
        opponentScore: opponentScore ?? this.opponentScore,
        opponentAnswered: opponentAnswered ?? this.opponentAnswered,
        opponentConnected: opponentConnected ?? this.opponentConnected,
        wonByForfeit: wonByForfeit ?? this.wonByForfeit,
        myTimeMs: myTimeMs ?? this.myTimeMs,
        opponentTimeMs: opponentTimeMs ?? this.opponentTimeMs,
        winnerIsMe:
            winnerIsMe == _unsetWinner ? this.winnerIsMe : winnerIsMe as bool?,
        incoming: incoming ?? this.incoming,
      );
}

/// Las 5 preguntas de un duelo: del banco, con sus datos
/// ("Datos: ..." en el texto) y exactamente 4 opciones cada una.
const List<QuizQuestion> kDuelQuestions = [
  QuizQuestion(
    topic: 'estequiometria',
    question: '¿Cuántos moles hay en 36 g de agua?\nDatos: M = 18.02 g/mol',
    options: ['0.50 mol', '1.00 mol', '2.00 mol', '3.60 mol'],
    answer: 2,
    explanation: 'n = m/M = 36 g ÷ 18.02 g/mol ≈ 2.00 mol.',
    difficulty: 2,
  ),
  QuizQuestion(
    topic: 'estequiometria',
    question: '¿Cuál es la masa molar del Ca(OH)₂?\n'
        'Datos: Ca 40.08, O 16.00, H 1.01',
    options: ['57.09 g/mol', '58.10 g/mol', '74.10 g/mol', '90.08 g/mol'],
    answer: 2,
    explanation: '40.08 + 2×16.00 + 2×1.01 = 74.10 g/mol.',
    difficulty: 2,
  ),
  QuizQuestion(
    topic: 'gases',
    question: 'Un gas a 300 K y 1 atm ocupa 10 L. Si se calienta a '
        '600 K a presión constante, ocupará:\n'
        'Datos: P constante, T₁ = 300 K, T₂ = 600 K',
    options: ['5 L', '10 L', '15 L', '20 L'],
    answer: 3,
    explanation:
        'Ley de Charles: V∝T (en kelvin). Al duplicar T, V se duplica: 20 L.',
    difficulty: 2,
  ),
  QuizQuestion(
    topic: 'estequiometria',
    question: '¿Cuántas moléculas hay en 0.25 mol de CO₂?\n'
        'Datos: Nₐ = 6.022×10²³ mol⁻¹',
    options: ['1.51×10²³', '3.01×10²³', '6.02×10²³', '1.20×10²⁴'],
    answer: 0,
    explanation: 'N = 0.25 × 6.022×10²³ = 1.51×10²³ moléculas.',
    difficulty: 2,
  ),
  QuizQuestion(
    topic: 'gases',
    question: 'Convierte 27 °C a kelvin:\nDatos: K = °C + 273.15',
    options: ['27 K', '273 K', '300 K', '310 K'],
    answer: 2,
    explanation: 'K = °C + 273.15 ≈ 300 K.',
    difficulty: 1,
  ),
];

/// Un torneo: título, tema, fechas, preguntas, premio en puntos.
/// Resultado de entrar a un torneo (7.7: varios cuestan puntos).
enum TournamentJoinResult {
  /// Entré (se descontó la entrada, si la había).
  joined,

  /// Ya estaba dentro: no se cobra dos veces.
  alreadyJoined,

  /// No alcanzan los puntos: no se descontó nada ni se entró.
  notEnoughPoints,

  /// La unión falló (sin internet): si se había descontado, se devolvió.
  failed,
}

class TournamentInfo {
  const TournamentInfo({
    required this.id,
    required this.title,
    required this.topic,
    required this.dateRange,
    required this.questionCount,
    required this.prizePoints,
    required this.status,
    this.myBestScore,
    this.joined = false,
    this.ranking = const [],
    this.entryFee = 0,
  });

  final String id;
  final String title;
  final String topic;

  /// Rango ya formateado para mostrar ("10–16 nov").
  final String dateRange;
  final int questionCount;
  final int prizePoints;

  /// Entrada en puntos para participar (0 = gratis). Se paga al
  /// unirse y no se devuelve si se sale del torneo.
  final int entryFee;

  /// 'active' | 'upcoming'.
  final String status;

  /// Mi mejor puntaje en este torneo, o null si aún no jugué.
  final int? myBestScore;
  final bool joined;

  /// Clasificación actual (mejor puntaje de cada uno), ordenada.
  final List<FriendEntry> ranking;

  TournamentInfo copyWith({
    int? myBestScore,
    bool? joined,
    List<FriendEntry>? ranking,
    int? entryFee,
  }) =>
      TournamentInfo(
        id: id,
        title: title,
        topic: topic,
        dateRange: dateRange,
        questionCount: questionCount,
        prizePoints: prizePoints,
        status: status,
        myBestScore: myBestScore ?? this.myBestScore,
        joined: joined ?? this.joined,
        ranking: ranking ?? this.ranking,
        entryFee: entryFee ?? this.entryFee,
      );
}

/// Un artículo de la tienda y el catálogo fijo de respaldo viven
/// en 'shop_item.dart' (el catálogo real es remoto, Firestore
/// 'shop_items', ver RemoteShopCatalog).

/// Un grupo de estudio (sin chat): nombre, código y miembros.
class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.members,
  });

  final String id;
  final String name;
  final String inviteCode;
  final List<FriendEntry> members;

  StudyGroup copyWith({List<FriendEntry>? members}) => StudyGroup(
        id: id,
        name: name,
        inviteCode: inviteCode,
        members: members ?? this.members,
      );
}

/// Un reporte de pregunta (lo que vio el usuario que reportó).
class QuestionReport {
  const QuestionReport({
    required this.questionId,
    required this.reason,
    required this.at,
  });

  final String questionId;
  final String reason;
  final DateTime at;
}

/// Contrato que debe cumplir el backend social (hoy solo lo
/// implementa el falso en memoria; el de Firestore va aparte).
abstract class SocialRepository {
  /// ¿El backend está alcanzable? false = sin internet.
  Future<bool> get online;

  // --- Amigos ---
  Future<List<FriendEntry>> friends();
  Stream<List<FriendEntry>> friendsStream();
  Future<FriendEntry?> findUserByUsername(String username);

  /// Búsqueda de usuarios para invitar (Kristian 2026-11-15):
  /// SOLO por nombre de usuario (el correo NO se busca: lo quitó
  /// él 2026-11-15). Nombre de usuario exacto → solo ese usuario;
  /// nombre normal/parcial ('bre') → todos los nombres
  /// relacionados (Nucle, nuc...). Cada resultado muestra el
  /// nombre de usuario real, para verificar que es la cuenta
  /// correcta antes de invitar. Sin distinción de mayúsculas.
  /// Sin mí mismo, con límite de 10. Vacío sin internet o sin
  /// consulta.
  Future<List<FriendEntry>> searchUsers(String query);

  Future<bool> addFriend(String username);
  Future<void> removeFriend(String deviceId);

  // --- Solicitudes de amistad (ronda 2d) ---
  Future<FriendRequestResult> sendFriendRequest(String username);
  Future<List<FriendRequest>> incomingFriendRequests();
  Future<List<FriendRequest>> sentFriendRequests();
  Future<bool> acceptFriendRequest(String requestId);
  Future<void> rejectFriendRequest(String requestId);
  Future<void> cancelFriendRequest(String requestId);

  /// Reenvía las solicitudes que quedaron encoladas sin internet.
  /// Devuelve cuántas se enviaron.
  Future<int> retryPendingFriendRequests();

  // --- Duelos ---
  Future<DuelState> createDuel({String? opponentUsername, bool random = false});
  Stream<DuelState> duelStream(String matchId);
  Future<void> submitDuelScore(String matchId, int score, {int timeMs = 0});
  Future<void> forfeitDuel(String matchId);
  Future<void> cancelDuel(String matchId);

  /// Mis duelos abiertos (soy jugador y siguen activos), del más
  /// reciente al más viejo: la lista para que el retado abra el
  /// suyo. Vacío sin Google o sin red.
  Future<List<DuelState>> myOpenDuels();

  // --- Torneos ---
  Future<List<TournamentInfo>> tournaments();
  Stream<List<TournamentInfo>> tournamentsStream();

  /// Me une al torneo. Devuelve true si quedó unido. [newPointsBalance]
  /// es el saldo de puntos DESPUÉS de descontar la entrada (si se
  /// pagó): la implementación lo escribe en el doc del usuario junto
  /// con la unión, para que el saldo nuevo quede también en la nube
  /// (el descuento local lo hace quien llama, con ProgressService).
  /// null = no se tocó el saldo (entrada gratis).
  Future<bool> joinTournament(String id, {int? newPointsBalance});

  /// Salgo del torneo (quita el id de 'tournamentsJoined'). La
  /// entrada pagada NO se devuelve: quien llama ya avisó al usuario.
  /// Devuelve true si se quitó.
  Future<bool> leaveTournament(String id);
  Future<TournamentInfo?> submitTournamentScore(String id, int score,
      {int timeMs = 0});

  // --- Tienda ---
  Future<List<ShopItem>> shopItems();
  Future<void> syncPurchase(String itemId);

  /// Sincroniza lo EQUIPADO (no solo la propiedad): [kind] es
  /// 'theme', 'avatar' o 'badge'; [itemId] null = se quitó.
  Future<void> syncEquipped(String kind, String? itemId);

  // --- Grupos ---
  Future<List<StudyGroup>> groups();
  Future<StudyGroup> createGroup(String name);
  Future<StudyGroup?> joinGroup(String code);
  Future<void> leaveGroup(String id);

  // --- Reportes ---
  Future<void> reportQuestion(String questionId, String reason);

  // --- Seguir / seguidores (lote seguir, 2026-11-16) ---
  // Colección 'follows', doc '<seguidor>_<seguido>'. Amigos =
  // seguimiento mutuo: al enviar una solicitud se sigue al
  // destinatario y al aceptarla se sigue de vuelta.
  Future<bool> followUser(String uid);
  Future<bool> unfollowUser(String uid);
  Future<bool> isFollowing(String uid);
  Future<bool> isFollowedBy(String uid);
  Future<bool> isMutualFollow(String uid);
  Future<int> followingCount(String uid);
  Future<int> followersCount(String uid);
  Future<List<FriendEntry>> followingList(String uid);
  Future<List<FriendEntry>> followersList(String uid);

  // --- Sugerencias (rotación diaria determinista) ---
  Future<List<FriendEntry>> friendSuggestions({DateTime? on});
  Future<void> dismissSuggestion(String uid, {DateTime? on});

  // --- Perfil público (datos 100 % reales) ---
  Future<PublicProfile?> publicProfile(String uid);

  // --- Reportar y bloquear usuarios ---
  Future<bool> reportUser(String uid, String reason);
  Future<bool> blockUser(String uid);
  Future<bool> unblockUser(String uid);
  Future<bool> isBlocked(String uid);
  Future<List<String>> blockedUids();
}

/// Semilla determinista de una fecha ('yyyy-MM-dd'): mismo día →
/// mismo número; días distintos → número distinto (casi siempre).
int _dateSeed(DateTime d) {
  final key = ProgressService.dateKey(d);
  var h = 0;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h;
}

/// Mezcla determinista por fecha (rotación diaria de sugerencias):
/// mismo día → mismo orden; días distintos → orden distinto. No
/// toca la lista original.
List<T> shuffleForDate<T>(List<T> items, DateTime on) {
  final out = List<T>.of(items);
  out.shuffle(Random(_dateSeed(on)));
  return out;
}

/// Clave local de las sugerencias descartadas un día
/// ('yyyy-MM-dd'): la X descarta a esa persona SOLO ese día.
String dismissedSuggestionsKey(DateTime on) =>
    'social_dismissed_${ProgressService.dateKey(on)}';

/// Uids descartados ese día (guardado local, SharedPreferences).
Future<Set<String>> loadDismissedSuggestions(DateTime on) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(dismissedSuggestionsKey(on))?.toSet() ??
        <String>{};
  } catch (_) {
    return <String>{};
  }
}

/// Descarta [uid] solo ese día (guardado local).
Future<void> dismissSuggestionLocal(String uid, DateTime on) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final key = dismissedSuggestionsKey(on);
    final current = prefs.getStringList(key)?.toSet() ?? <String>{};
    current.add(uid);
    await prefs.setStringList(key, current.toList());
  } catch (_) {}
}

/// Espejo local de bloqueados (SharedPreferences): el bloqueo vive
/// en mi documento de usuario, pero el espejo deja filtrar sin
/// internet (sugerencias, amigos, listas).
const String blockedMirrorKey = 'social_blocked_uids';

/// Uids bloqueados según el espejo local.
Future<Set<String>> loadBlockedMirror() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(blockedMirrorKey)?.toSet() ?? <String>{};
  } catch (_) {
    return <String>{};
  }
}

/// Guarda el espejo local de bloqueados.
Future<void> saveBlockedMirror(Set<String> uids) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(blockedMirrorKey, uids.toList());
  } catch (_) {}
}

/// Stream que emite el valor actual al suscribirse y cada cambio.
class _ValueStream<T> {
  _ValueStream(this._current);
  T _current;
  final _ctrl = StreamController<T>.broadcast();

  /// Multi-escucha con replay (arreglo del bug gris 2026-11-16):
  /// cada listener recibe el valor actual al suscribirse y luego
  /// las actualizaciones. Un StreamBuilder reutilizado por el
  /// SliverChildListDelegate al recrear el hijo tras un scroll
  /// rápido vuelve a escuchar LA MISMA instancia de stream: con
  /// un stream single-subscription eso lanzaba StateError y la
  /// pantalla quedaba gris. Con Stream.multi broadcast no.
  Stream<T> get stream => Stream<T>.multi((ctrl) {
        ctrl.add(_current);
        final sub = _ctrl.stream.listen(
          ctrl.add,
          onError: ctrl.addError,
          onDone: ctrl.close,
        );
        ctrl.onCancel = sub.cancel;
      }, isBroadcast: true);

  void update(T value) {
    _current = value;
    if (!_ctrl.isClosed) _ctrl.add(value);
  }

  T get current => _current;

  void dispose() => _ctrl.close();
}

class _DuelRecord {
  _DuelRecord(this.state);

  DuelState state;
  final _ctrl = StreamController<DuelState>.broadcast();

  /// Multi-escucha con replay (igual que [_ValueStream.stream]):
  /// cada listener recibe el estado actual al suscribirse y luego
  /// las actualizaciones.
  Stream<DuelState> get stream => Stream<DuelState>.multi((ctrl) {
        ctrl.add(state);
        final sub = _ctrl.stream.listen(
          ctrl.add,
          onError: ctrl.addError,
          onDone: ctrl.close,
        );
        ctrl.onCancel = sub.cancel;
      }, isBroadcast: true);

  void emit(DuelState next) {
    state = next;
    if (!_ctrl.isClosed) _ctrl.add(next);
  }

  void dispose() => _ctrl.close();
}

/// Falso en memoria: toda la lógica social sin servidor. Sirve
/// para tests y previews; el `seedDemo` siembra los 12 usuarios,
/// 3 amigos, 3 torneos y 1 grupo de demostración. Los métodos
/// `simulate*` son ganchos para tests y previews: simulan lo que
/// en producción empuja Firestore (el rival termina, se
/// desconecta, no responde...). Nunca lanza por red: si
/// [online] es false, los métodos de lectura devuelven vacío y
/// los de escritura hacen nada.
class InMemorySocialRepository implements SocialRepository {
  InMemorySocialRepository({bool seedDemo = false}) {
    if (seedDemo) {
      _friends = [
        kDemoSocialUsers[1], // laura
        kDemoSocialUsers[2], // miguel
        kDemoSocialUsers[3], // sofia
      ];
      _tournaments = [
        TournamentInfo(
          id: 't1',
          title: 'Torneo de Estequiometría',
          topic: 'Estequiometría',
          dateRange: '10–16 nov',
          questionCount: 20,
          prizePoints: 500,
          entryFee: 0,
          status: 'active',
          myBestScore: 12,
          joined: true,
          ranking: [
            kDemoSocialUsers[3].copyAs(points: 19),
            kDemoSocialUsers[1].copyAs(points: 18),
            kDemoSocialUsers[0].copyAs(points: 12),
            kDemoSocialUsers[2].copyAs(points: 11),
          ],
        ),
        TournamentInfo(
          id: 't2',
          title: 'Torneo de Gases',
          topic: 'Gases',
          dateRange: '11–17 nov',
          questionCount: 15,
          prizePoints: 400,
          entryFee: 25,
          status: 'active',
          ranking: [
            kDemoSocialUsers[9].copyAs(points: 14),
            kDemoSocialUsers[4].copyAs(points: 13),
            kDemoSocialUsers[8].copyAs(points: 10),
          ],
        ),
        TournamentInfo(
          id: 't3',
          title: 'Torneo de Enlace Químico',
          topic: 'Enlace químico',
          dateRange: '20–26 nov',
          questionCount: 25,
          prizePoints: 800,
          entryFee: 50,
          status: 'upcoming',
        ),
      ];
      _groups = [
        StudyGroup(
          id: 'g1',
          name: 'Químicos nocturnos',
          inviteCode: 'QUIM-4821',
          members: [
            kDemoSocialUsers[0],
            kDemoSocialUsers[1],
            kDemoSocialUsers[2],
            kDemoSocialUsers[3],
          ],
        ),
      ];
    }
    _friendsStream = _ValueStream<List<FriendEntry>>(_friends);
    _tournamentsStream = _ValueStream<List<TournamentInfo>>(_tournaments);
  }

  /// ¿Hay "internet"? Los tests lo apagan para probar los estados
  /// tranquilos sin conexión.
  bool onlineFlag = true;

  @override
  Future<bool> get online async => onlineFlag;

  var _friends = <FriendEntry>[];
  var _tournaments = <TournamentInfo>[];
  var _groups = <StudyGroup>[];
  late final _ValueStream<List<FriendEntry>> _friendsStream;
  late final _ValueStream<List<TournamentInfo>> _tournamentsStream;
  final _duels = <String, _DuelRecord>{};
  final reports = <QuestionReport>[];
  final syncedPurchases = <String>{};

  /// Seguimiento (lote seguir): seguidorUid -> uids que sigue.
  final Map<String, Set<String>> _following = {};

  /// Bloqueados por mí (además del espejo local en prefs).
  final _blockedUids = <String>{};

  /// Reportes de usuario enviados (en memoria): cada mapa lleva
  /// 'createdAt' como Timestamp, 'type': 'user', 'reportedUid'.
  final userReports = <Map<String, dynamic>>[];

  /// Lo equipado que se sincronizó (para tests): kind → itemId
  /// (null = se quitó).
  final syncedEquipped = <String, String?>{};

  /// Mejor tiempo (ms) de cada torneo por usuario, para el
  /// desempate: a igualdad de puntos gana el más rápido.
  final _tournTimes = <String, Map<String, int>>{};
  var _matchCounter = 0;
  var _groupCounter = 1;

  List<FriendEntry> get currentFriends =>
      List<FriendEntry>.unmodifiable(_friends);
  List<TournamentInfo> get currentTournaments =>
      List<TournamentInfo>.unmodifiable(_tournaments);
  List<StudyGroup> get currentGroups => List<StudyGroup>.unmodifiable(_groups);

  bool _checkOnline() => onlineFlag;

  @override
  Future<List<FriendEntry>> friends() async {
    if (!_checkOnline()) return <FriendEntry>[];
    final blocked = await _myBlockedUids();
    final out = currentFriends
        .where((f) => !blocked.contains(f.deviceId))
        .toList();
    // Reparación perezosa: aseguro MIS edges hacia cada amigo
    // actual (cada usuario solo escribe SUS propios edges).
    for (final f in out) {
      _followEdge(_meId, f.deviceId);
    }
    return out;
  }

  /// Mis bloqueados: el conjunto en memoria + el espejo local.
  Future<Set<String>> _myBlockedUids() async {
    final out = Set<String>.of(_blockedUids);
    out.addAll(await loadBlockedMirror());
    return out;
  }

  @override
  Stream<List<FriendEntry>> friendsStream() => _friendsStream.stream;

  @override
  Future<FriendEntry?> findUserByUsername(String username) async {
    if (!_checkOnline()) return null;
    final name = username.trim().toLowerCase();
    if (name.isEmpty || name == 'kristian') return null;
    for (final u in kDemoSocialUsers) {
      if (u.username == name) return u;
    }
    return null;
  }

  @override
  Future<List<FriendEntry>> searchUsers(String query) async {
    final q = query.trim();
    if (!_checkOnline() || q.isEmpty) return <FriendEntry>[];
    // Sin correo: la búsqueda es SOLO por nombre de usuario
    // (Kristian 2026-11-15: quitó la búsqueda por correo). Un
    // texto con '@' no es un nombre válido: no devuelve nada.
    final prefix = q.toLowerCase();
    // Nombre de usuario exacto → solo ese perfil (Kristian
    // 2026-11-15), aunque otros nombres compartan el prefijo.
    final exact = kDemoSocialUsers.where(
        (u) => u.deviceId != _meId && u.username.toLowerCase() == prefix);
    if (exact.isNotEmpty) return exact.toList();
    // Nombre normal/parcial → todos los nombres relacionados.
    return kDemoSocialUsers
        .where((u) =>
            u.deviceId != _meId && u.username.toLowerCase().startsWith(prefix))
        .take(10)
        .toList();
  }

  @override
  Future<bool> addFriend(String username) async {
    final found = await findUserByUsername(username);
    if (found == null) return false;
    if (_friends.any((f) => f.deviceId == found.deviceId)) return true;
    _friends = [..._friends, found];
    _friendsStream.update(currentFriends);
    return true;
  }

  @override
  Future<void> removeFriend(String deviceId) async {
    _friends = _friends.where((f) => f.deviceId != deviceId).toList();
    _friendsStream.update(currentFriends);
    // Si la amistad vino de una solicitud aceptada, se rompe en
    // los dos sentidos (igual que en el servicio real).
    _friendRequests = _friendRequests
        .map((r) => r.status == 'aceptada' &&
                (r.senderUid == deviceId || r.receiverUid == deviceId)
            ? r.copyWith(status: 'rechazada')
            : r)
        .toList();
  }

  // --- Solicitudes de amistad (ronda 2d) ---

  /// Yo en el falso: 'dev-kristian' / 'kristian'.
  static const String _meId = 'dev-kristian';

  var _friendRequests = <FriendRequest>[];
  var _requestCounter = 0;

  /// Nombres encolados sin internet (se reenvían solos al volver
  /// la conexión con [retryPendingFriendRequests]).
  final _queuedRequestUsernames = <String>[];

  /// Escrituras en la lista de amigos DEL OTRO usuario (para
  /// tests): uid del otro → uids que se le añadieron. Al confirmar
  /// una solicitud, yo quedo en la lista de amigos del remitente.
  final _otherSideFriends = <String, Set<String>>{};

  List<FriendRequest> get currentFriendRequests =>
      List<FriendRequest>.unmodifiable(_friendRequests);

  Map<String, Set<String>> get otherSideFriends =>
      Map<String, Set<String>>.unmodifiable(_otherSideFriends);

  List<String> get queuedRequestUsernames =>
      List<String>.unmodifiable(_queuedRequestUsernames);

  FriendEntry? _demoUserByName(String username) {
    final name = username.trim().toLowerCase();
    if (name.isEmpty) return null;
    for (final u in kDemoSocialUsers) {
      if (u.username == name) return u;
    }
    return null;
  }

  @override
  Future<FriendRequestResult> sendFriendRequest(String username) async {
    final name = username.trim();
    if (name.isEmpty) return FriendRequestResult.notFound;
    // Sin internet no se puede validar nada: se encola y se envía
    // sola cuando vuelva la conexión (la validación corre entonces).
    if (!_checkOnline()) {
      if (!_queuedRequestUsernames.contains(name)) {
        _queuedRequestUsernames.add(name);
      }
      return FriendRequestResult.queued;
    }
    if (name.toLowerCase() == 'kristian') {
      return FriendRequestResult.self;
    }
    final found = await findUserByUsername(name);
    if (found == null) return FriendRequestResult.notFound;
    if (_friends.any((f) => f.deviceId == found.deviceId)) {
      return FriendRequestResult.alreadyFriends;
    }
    if (_friendRequests.any((r) =>
        r.isPending &&
        r.senderUid == _meId &&
        r.receiverUid == found.deviceId)) {
      return FriendRequestResult.alreadySent;
    }
    if (_friendRequests.any((r) =>
        r.isPending &&
        r.senderUid == found.deviceId &&
        r.receiverUid == _meId)) {
      return FriendRequestResult.incomingPending;
    }
    _requestCounter++;
    _friendRequests = [
      ..._friendRequests,
      FriendRequest(
        id: 'fr-$_requestCounter',
        senderUid: _meId,
        senderUsername: 'kristian',
        receiverUid: found.deviceId,
        receiverUsername: found.username,
        status: 'pendiente',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    ];
    // Al enviar la solicitud, el remitente SIGUE al destinatario
    // (amigos = seguimiento mutuo, lote seguir).
    _followEdge(_meId, found.deviceId);
    return FriendRequestResult.sent;
  }

  @override
  Future<List<FriendRequest>> incomingFriendRequests() async {
    if (!_checkOnline()) return <FriendRequest>[];
    final out = _friendRequests
        .where((r) => r.isPending && r.receiverUid == _meId)
        .toList()
      ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return out;
  }

  @override
  Future<List<FriendRequest>> sentFriendRequests() async {
    if (!_checkOnline()) return <FriendRequest>[];
    final out = _friendRequests
        .where((r) => r.isPending && r.senderUid == _meId)
        .toList()
      ..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    return out;
  }

  @override
  Future<bool> acceptFriendRequest(String requestId) async {
    final index = _friendRequests.indexWhere(
        (r) => r.id == requestId && r.isPending && r.receiverUid == _meId);
    if (index < 0) return false;
    final req = _friendRequests[index];
    _friendRequests = [
      ..._friendRequests.sublist(0, index),
      req.copyWith(status: 'aceptada'),
      ..._friendRequests.sublist(index + 1),
    ];
    // Los dos quedan amigos: el remitente entra en mi lista y yo
    // quedo en la suya (en producción, escritura en su documento
    // de usuario con la regla estrecha de 'friends').
    final sender = _demoUserByName(req.senderUsername);
    if (sender != null && !_friends.any((f) => f.deviceId == sender.deviceId)) {
      _friends = [..._friends, sender];
      _friendsStream.update(currentFriends);
    }
    _otherSideFriends.putIfAbsent(req.senderUid, () => <String>{}).add(_meId);
    // Al aceptar, el que acepta SIGUE de vuelta al remitente.
    _followEdge(_meId, req.senderUid);
    return true;
  }

  @override
  Future<void> rejectFriendRequest(String requestId) async {
    final index = _friendRequests.indexWhere(
        (r) => r.id == requestId && r.isPending && r.receiverUid == _meId);
    if (index < 0) return;
    _friendRequests = [
      ..._friendRequests.sublist(0, index),
      _friendRequests[index].copyWith(status: 'rechazada'),
      ..._friendRequests.sublist(index + 1),
    ];
  }

  @override
  Future<void> cancelFriendRequest(String requestId) async {
    final index = _friendRequests.indexWhere(
        (r) => r.id == requestId && r.isPending && r.senderUid == _meId);
    if (index < 0) return;
    _friendRequests = [
      ..._friendRequests.sublist(0, index),
      _friendRequests[index].copyWith(status: 'rechazada'),
      ..._friendRequests.sublist(index + 1),
    ];
  }

  @override
  Future<int> retryPendingFriendRequests() async {
    if (!_checkOnline()) return 0;
    var done = 0;
    for (final name in List<String>.of(_queuedRequestUsernames)) {
      final result = await sendFriendRequest(name);
      if (result != FriendRequestResult.queued) {
        _queuedRequestUsernames.remove(name);
        if (result == FriendRequestResult.sent) done++;
      }
    }
    return done;
  }

  /// Gancho de test/preview: llega una solicitud de amistad de
  /// otro usuario (yo soy el destinatario). Null si no existe.
  FriendRequest? simulateIncomingFriendRequest(String username) {
    final sender = _demoUserByName(username);
    if (sender == null || sender.deviceId == _meId) return null;
    _requestCounter++;
    final req = FriendRequest(
      id: 'fr-$_requestCounter',
      senderUid: sender.deviceId,
      senderUsername: sender.username,
      receiverUid: _meId,
      receiverUsername: 'kristian',
      status: 'pendiente',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _friendRequests = [..._friendRequests, req];
    return req;
  }

  /// Gancho de test/preview: yo ya envié una solicitud pendiente
  /// a ese usuario (para la sección de enviadas).
  FriendRequest? simulateSentFriendRequest(String username) {
    final target = _demoUserByName(username);
    if (target == null || target.deviceId == _meId) return null;
    _requestCounter++;
    final req = FriendRequest(
      id: 'fr-$_requestCounter',
      senderUid: _meId,
      senderUsername: 'kristian',
      receiverUid: target.deviceId,
      receiverUsername: target.username,
      status: 'pendiente',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _friendRequests = [..._friendRequests, req];
    return req;
  }

  // --- Duelos ---

  @override
  Future<DuelState> createDuel(
      {String? opponentUsername, bool random = false}) async {
    _matchCounter++;
    final id = 'duel-$_matchCounter';
    if (random) {
      // Al azar: primero buscando; el rival aparece enseguida.
      final state = DuelState(
        matchId: id,
        opponentName: '',
        phase: DuelPhase.searching,
        questions: kDuelQuestions,
      );
      final record = _DuelRecord(state);
      _duels[id] = record;
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (!_duels.containsKey(id)) return;
        record.emit(DuelState(
          matchId: id,
          opponentName: 'valeria',
          phase: DuelPhase.intro,
          questions: kDuelQuestions,
        ));
      });
      return state;
    }
    final name = (opponentUsername ?? 'laura').trim().toLowerCase();
    final state = DuelState(
      matchId: id,
      opponentName: name.isEmpty ? 'laura' : name,
      phase: DuelPhase.intro,
      questions: kDuelQuestions,
    );
    _duels[id] = _DuelRecord(state);
    return state;
  }

  @override
  Stream<DuelState> duelStream(String matchId) {
    final record = _duels[matchId];
    if (record == null) {
      return Stream<DuelState>.value(DuelState(
        matchId: matchId,
        opponentName: '',
        phase: DuelPhase.abandoned,
        questions: kDuelQuestions,
      ));
    }
    return record.stream;
  }

  @override
  Future<void> submitDuelScore(String matchId, int score,
      {int timeMs = 0}) async {
    final record = _duels[matchId];
    if (record == null) return;
    var next = record.state.copyWith(
      myScore: score,
      myTimeMs: timeMs,
    );
    if (record.state.opponentAnswered) {
      // El rival ya terminó: el duelo se cierra y el ganador lo
      // decide el desempate (aciertos, luego tiempo).
      next = next.copyWith(
        phase: DuelPhase.finished,
        winnerIsMe: _decideWinner(next),
      );
    } else {
      next = next.copyWith(phase: DuelPhase.waiting);
    }
    record.emit(next);
  }

  /// Mis duelos abiertos (del más reciente al más viejo). Sin
  /// internet devuelve la lista local igual: es un estado
  /// tranquilo, no un error.
  @override
  Future<List<DuelState>> myOpenDuels() async {
    const open = {
      DuelPhase.searching,
      DuelPhase.intro,
      DuelPhase.playing,
      DuelPhase.waiting,
    };
    final out = _duels.values
        .map((r) => r.state)
        .where((s) => open.contains(s.phase))
        .toList();
    return out.reversed.toList();
  }

  /// Gancho de test/preview: llega un duelo de otro jugador (yo
  /// soy el retado). Devuelve el estado inicial (intro).
  DuelState simulateIncomingDuel(String opponentName) {
    _matchCounter++;
    final id = 'duel-$_matchCounter';
    final state = DuelState(
      matchId: id,
      opponentName: opponentName.trim().toLowerCase(),
      phase: DuelPhase.intro,
      questions: kDuelQuestions,
      incoming: true,
    );
    _duels[id] = _DuelRecord(state);
    return state;
  }

  @override
  Future<void> forfeitDuel(String matchId) async {
    final record = _duels[matchId];
    if (record == null) return;
    record.emit(record.state.copyWith(
      phase: DuelPhase.finished,
      wonByForfeit: true,
    ));
  }

  @override
  Future<void> cancelDuel(String matchId) async {
    final record = _duels.remove(matchId);
    record?.dispose();
  }

  /// Gancho de test/preview: el rival termina con [score] en
  /// [timeMs] ms. Si yo ya terminé, el duelo se cierra y el
  /// ganador sale del desempate (aciertos, luego tiempo); si yo
  /// aún no jugué, solo queda registrado su resultado.
  void simulateOpponentFinishes(String matchId, int score, {int timeMs = 0}) {
    final record = _duels[matchId];
    if (record == null) return;
    var next = record.state.copyWith(
      opponentScore: score,
      opponentAnswered: true,
      opponentTimeMs: timeMs,
    );
    if (record.state.phase == DuelPhase.waiting) {
      next = next.copyWith(
        phase: DuelPhase.finished,
        winnerIsMe: _decideWinner(next),
      );
    }
    record.emit(next);
  }

  /// Ganador por aciertos y, en empate, por tiempo (como el
  /// servicio real): null = empate exacto o tiempos desconocidos.
  static bool? _decideWinner(DuelState s) {
    if (s.myScore != s.opponentScore) return s.myScore > s.opponentScore;
    if (s.myTimeMs > 0 &&
        s.opponentTimeMs > 0 &&
        s.myTimeMs != s.opponentTimeMs) {
      return s.myTimeMs < s.opponentTimeMs;
    }
    return null;
  }

  /// Gancho de test/preview: el rival perdió el internet.
  void simulateOpponentDisconnects(String matchId) {
    final record = _duels[matchId];
    if (record == null) return;
    record.emit(record.state.copyWith(opponentConnected: false));
  }

  /// Gancho de test/preview: el rival volvió.
  void simulateOpponentReconnects(String matchId) {
    final record = _duels[matchId];
    if (record == null) return;
    record.emit(record.state.copyWith(opponentConnected: true));
  }

  /// Gancho de test/preview: el rival no respondió a tiempo.
  void simulateOpponentAbandons(String matchId) {
    final record = _duels[matchId];
    if (record == null) return;
    record.emit(record.state.copyWith(phase: DuelPhase.abandoned));
  }

  // --- Torneos ---

  @override
  Future<List<TournamentInfo>> tournaments() async =>
      _checkOnline() ? currentTournaments : <TournamentInfo>[];

  @override
  Stream<List<TournamentInfo>> tournamentsStream() => _tournamentsStream.stream;

  @override
  Future<bool> joinTournament(String id, {int? newPointsBalance}) async {
    // newPointsBalance se ignora aquí: los puntos viven en
    // ProgressService (local) en los tests, no en este repo.
    if (!_tournaments.any((t) => t.id == id)) return false;
    _tournaments = _tournaments
        .map((t) => t.id == id ? t.copyWith(joined: true) : t)
        .toList();
    _tournamentsStream.update(currentTournaments);
    return true;
  }

  @override
  Future<bool> leaveTournament(String id) async {
    if (!_tournaments.any((t) => t.id == id)) return false;
    _tournaments = _tournaments
        .map((t) => t.id == id ? t.copyWith(joined: false) : t)
        .toList();
    _tournamentsStream.update(currentTournaments);
    return true;
  }

  @override
  Future<TournamentInfo?> submitTournamentScore(String id, int score,
      {int timeMs = 0}) async {
    final index = _tournaments.indexWhere((t) => t.id == id);
    if (index < 0) return null;
    final old = _tournaments[index];
    final best = old.myBestScore == null
        ? score
        : (score > old.myBestScore! ? score : old.myBestScore!);
    // El tiempo real del intento: en empate de puntos gana el más
    // rápido (como el servicio real, que guarda bestTimeMs).
    final times = _tournTimes.putIfAbsent(id, () => <String, int>{});
    if (score > (old.myBestScore ?? -1)) {
      if (timeMs > 0) {
        times['kristian'] = timeMs;
      } else {
        times.remove('kristian');
      }
    } else if (score == old.myBestScore && timeMs > 0) {
      final prev = times['kristian'];
      if (prev == null || timeMs < prev) times['kristian'] = timeMs;
    }
    final me = kDemoSocialUsers[0].copyAs(points: best);
    final ranking = [
      ...old.ranking.where((r) => r.deviceId != me.deviceId),
      me,
    ]..sort((a, b) {
        final byPoints = b.points.compareTo(a.points);
        if (byPoints != 0) return byPoints;
        // Empate de puntos: el más rápido primero (sin tiempo
        // conocido se queda detrás de quien sí lo tiene).
        const huge = 1 << 62;
        final ta = times[a.username] ?? huge;
        final tb = times[b.username] ?? huge;
        return ta.compareTo(tb);
      });
    final next = old.copyWith(myBestScore: best, ranking: ranking);
    _tournaments = [
      ..._tournaments.sublist(0, index),
      next,
      ..._tournaments.sublist(index + 1),
    ];
    _tournamentsStream.update(currentTournaments);
    return next;
  }

  /// Mejor tiempo registrado de un usuario en un torneo (para
  /// tests): null si no hay tiempo conocido.
  int? tournamentBestTimeMs(String tournamentId, String username) =>
      _tournTimes[tournamentId]?[username];

  /// Sustituye la lista de torneos (solo tests: para probar, por
  /// ejemplo, un torneo gratis al que aún no me uní).
  void setTournamentsForTests(List<TournamentInfo> tournaments) {
    _tournaments = List.of(tournaments);
    _tournamentsStream.update(currentTournaments);
  }

  // --- Tienda ---

  @override
  Future<List<ShopItem>> shopItems() async =>
      _checkOnline() ? kShopCatalog : <ShopItem>[];

  @override
  Future<void> syncPurchase(String itemId) async {
    syncedPurchases.add(itemId);
  }

  @override
  Future<void> syncEquipped(String kind, String? itemId) async {
    syncedEquipped[kind] = itemId;
  }

  // --- Grupos ---

  @override
  Future<List<StudyGroup>> groups() async =>
      _checkOnline() ? currentGroups : <StudyGroup>[];

  @override
  Future<StudyGroup> createGroup(String name) async {
    _groupCounter++;
    final code = 'QUIM-${1000 + Random().nextInt(9000)}';
    final group = StudyGroup(
      id: 'g$_groupCounter',
      name: name.trim().isEmpty ? 'Mi grupo' : name.trim(),
      inviteCode: code,
      members: [kDemoSocialUsers[0]],
    );
    _groups = [..._groups, group];
    return group;
  }

  @override
  Future<StudyGroup?> joinGroup(String code) async {
    if (!_checkOnline()) return null;
    final wanted = code.trim().toUpperCase();
    for (final g in _groups) {
      if (g.inviteCode.toUpperCase() == wanted) {
        if (!g.members.any((m) => m.deviceId == 'dev-kristian')) {
          _groups = _groups
              .map((x) => x.id == g.id
                  ? x.copyWith(members: [...x.members, kDemoSocialUsers[0]])
                  : x)
              .toList();
        }
        return _groups.firstWhere((x) => x.id == g.id);
      }
    }
    return null;
  }

  @override
  Future<void> leaveGroup(String id) async {
    _groups = _groups
        .map((g) => g.id == id
            ? g.copyWith(
                members: g.members
                    .where((m) => m.deviceId != 'dev-kristian')
                    .toList())
            : g)
        .toList();
  }

  // --- Reportes ---

  @override
  Future<void> reportQuestion(String questionId, String reason) async {
    reports.add(QuestionReport(
      questionId: questionId,
      reason: reason,
      at: DateTime.now(),
    ));
  }

  // --- Seguir / seguidores (lote seguir, 2026-11-16) ---

  void _followEdge(String from, String to) {
    if (from.isEmpty || to.isEmpty || from == to) return;
    _following.putIfAbsent(from, () => <String>{}).add(to);
  }

  void _unfollowEdge(String from, String to) {
    _following[from]?.remove(to);
  }

  bool _isFollowingEdge(String from, String to) =>
      _following[from]?.contains(to) ?? false;

  /// Entrada de un usuario por uid (yo o uno de demostración).
  FriendEntry? _entryForUid(String uid) {
    if (uid == _meId) return kDemoSocialUsers[0];
    for (final u in kDemoSocialUsers) {
      if (u.deviceId == uid) return u;
    }
    return null;
  }

  @override
  Future<bool> followUser(String uid) async {
    if (!_checkOnline() || uid.isEmpty || uid == _meId) return false;
    if (_entryForUid(uid) == null) return false;
    if (_isFollowingEdge(_meId, uid)) return false;
    _followEdge(_meId, uid);
    return true;
  }

  @override
  Future<bool> unfollowUser(String uid) async {
    if (!_checkOnline() || uid.isEmpty || uid == _meId) return false;
    _unfollowEdge(_meId, uid);
    return true;
  }

  @override
  Future<bool> isFollowing(String uid) async {
    if (!_checkOnline() || uid.isEmpty || uid == _meId) return false;
    return _isFollowingEdge(_meId, uid);
  }

  @override
  Future<bool> isFollowedBy(String uid) async {
    if (!_checkOnline() || uid.isEmpty || uid == _meId) return false;
    return _isFollowingEdge(uid, _meId);
  }

  @override
  Future<bool> isMutualFollow(String uid) async {
    if (!_checkOnline() || uid.isEmpty || uid == _meId) return false;
    return _isFollowingEdge(_meId, uid) && _isFollowingEdge(uid, _meId);
  }

  @override
  Future<int> followingCount(String uid) async {
    if (!_checkOnline() || uid.isEmpty) return 0;
    return _following[uid]?.length ?? 0;
  }

  @override
  Future<int> followersCount(String uid) async {
    if (!_checkOnline() || uid.isEmpty) return 0;
    var count = 0;
    _following.forEach((_, followed) {
      if (followed.contains(uid)) count++;
    });
    return count;
  }

  @override
  Future<List<FriendEntry>> followingList(String uid) async {
    if (!_checkOnline() || uid.isEmpty) return <FriendEntry>[];
    final blocked = await _myBlockedUids();
    final out = <FriendEntry>[];
    for (final id in _following[uid] ?? <String>{}) {
      if (blocked.contains(id)) continue;
      final entry = _entryForUid(id);
      if (entry != null) out.add(entry);
    }
    out.sort((a, b) => b.points.compareTo(a.points));
    return out;
  }

  @override
  Future<List<FriendEntry>> followersList(String uid) async {
    if (!_checkOnline() || uid.isEmpty) return <FriendEntry>[];
    final blocked = await _myBlockedUids();
    final out = <FriendEntry>[];
    _following.forEach((follower, followed) {
      if (followed.contains(uid) && !blocked.contains(follower)) {
        final entry = _entryForUid(follower);
        if (entry != null) out.add(entry);
      }
    });
    out.sort((a, b) => b.points.compareTo(a.points));
    return out;
  }

  /// Gancho de test: otro usuario me empieza a seguir.
  void simulateFollowFrom(String uid) {
    _followEdge(uid, _meId);
  }

  // --- Sugerencias (rotación diaria determinista) ---

  @override
  Future<List<FriendEntry>> friendSuggestions({DateTime? on}) async {
    if (!_checkOnline()) return <FriendEntry>[];
    final day = on ?? DateTime.now();
    final blocked = await _myBlockedUids();
    final dismissed = await loadDismissedSuggestions(day);
    final friendIds = _friends.map((f) => f.deviceId).toSet();
    final pool = kDemoSocialUsers
        .where((u) =>
            u.deviceId != _meId &&
            !friendIds.contains(u.deviceId) &&
            !blocked.contains(u.deviceId) &&
            !dismissed.contains(u.deviceId) &&
            // Al seguir a alguien, su tarjeta se desliza y la
            // sustituye la siguiente: los ya seguidos no se
            // vuelven a sugerir (pulido 2026-11-16).
            !_isFollowingEdge(_meId, u.deviceId))
        .toList();
    // Hasta 5 (2026-11-16, Kristian: cuadritos estilo Facebook
    // que se deslizan a la derecha; no infinito, tres-cinco).
    return shuffleForDate(pool, day).take(5).toList();
  }

  @override
  Future<void> dismissSuggestion(String uid, {DateTime? on}) async {
    await dismissSuggestionLocal(uid, on ?? DateTime.now());
  }

  // --- Perfil público (datos 100 % reales) ---

  @override
  Future<PublicProfile?> publicProfile(String uid) async {
    if (!_checkOnline() || uid.isEmpty) return null;
    if (uid == _meId) {
      // Mi propio perfil: datos reales del progreso local.
      final p = ProgressService.instance;
      final myName = UserPrefs.publicUsername.isNotEmpty
          ? UserPrefs.publicUsername
          : UserPrefs.userName;
      return PublicProfile.fromUserDoc(
        <String, dynamic>{
          'id': _meId,
          'username': myName,
          'displayName': UserPrefs.userName,
          'joinedAt': 0,
          'levelsPassed':
              p.unlockedLevels.values.fold(0, (a, b) => a + b),
          'levels': <String, Map<String, int>>{
            ProgressService.track: Map<String, int>.from(p.unlockedLevels),
          },
          'points': p.points,
          'streak': p.streakNow,
          'practiceDays': p.practiceDays.toList(),
          'trophies': <String, List<String>>{},
          'dailyPoints': Map<String, int>.from(p.dailyPoints),
          'correctTotal': p.totalCorrect,
          'mixedBest': p.mixedBest,
          'track': ProgressService.track,
        },
        viewerUid: _meId,
        followingCount: await followingCount(_meId),
        followersCount: await followersCount(_meId),
      );
    }
    final entry = _entryForUid(uid);
    if (entry == null) return null;
    return PublicProfile.fromUserDoc(
      _demoDocFor(entry),
      viewerUid: _meId,
      followingCount: await followingCount(uid),
      followersCount: await followersCount(uid),
      isFollowing: await isFollowing(uid),
      isFollowedBy: await isFollowedBy(uid),
    );
  }

  /// Documento sintetizado de un usuario de demostración (para el
  /// perfil público): los días de práctica salen de su racha (los
  /// últimos [streak] días seguidos hasta hoy). Es dato de
  /// demostración, no de un usuario real.
  Map<String, dynamic> _demoDocFor(FriendEntry entry) {
    final days = <String>[];
    final today = DateTime.now();
    for (var i = 0; i < entry.streak; i++) {
      days.add(ProgressService.dateKey(today.subtract(Duration(days: i))));
    }
    return <String, dynamic>{
      'id': entry.deviceId,
      'username': entry.username,
      'joinedAt': 0,
      'levelsPassed': entry.levelsPassedTotal,
      'points': entry.points,
      'streak': entry.streak,
      'practiceDays': days,
      'trophies': <String, List<String>>{
        ProgressService.trackUni:
            List<String>.filled(entry.trophiesWon, 'estequiometria'),
      },
      'track': ProgressService.trackUni,
      'equippedAvatar': entry.avatarId,
      'isBot': entry.isBot,
    };
  }

  // --- Reportar y bloquear usuarios ---

  @override
  Future<bool> reportUser(String uid, String reason) async {
    final clean = reason.trim();
    if (uid.isEmpty || clean.isEmpty || uid == _meId) return false;
    final target = _entryForUid(uid);
    if (target == null) return false;
    final now = DateTime.now().millisecondsSinceEpoch;
    userReports.add(<String, dynamic>{
      'type': 'user',
      'reportedUid': uid,
      'reportedUsername': target.username,
      'questionId': '',
      'note': clean,
      'uid': _meId,
      'username':
          UserPrefs.userName.isNotEmpty ? UserPrefs.userName : 'kristian',
      'status': 'open',
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'createdAtMs': now,
    });
    return _checkOnline();
  }

  @override
  Future<bool> blockUser(String uid) async {
    if (uid.isEmpty || uid == _meId) return false;
    _blockedUids.add(uid);
    final mirror = await loadBlockedMirror()..add(uid);
    await saveBlockedMirror(mirror);
    return true;
  }

  @override
  Future<bool> unblockUser(String uid) async {
    if (uid.isEmpty) return false;
    _blockedUids.remove(uid);
    final mirror = await loadBlockedMirror()..remove(uid);
    await saveBlockedMirror(mirror);
    return true;
  }

  @override
  Future<bool> isBlocked(String uid) async {
    if (uid.isEmpty) return false;
    return _blockedUids.contains(uid) ||
        (await loadBlockedMirror()).contains(uid);
  }

  @override
  Future<List<String>> blockedUids() async {
    final out = Set<String>.of(_blockedUids);
    out.addAll(await loadBlockedMirror());
    return out.toList()..sort();
  }
}

extension on FriendEntry {
  /// Copia cambiando solo los puntos (el puntaje en un torneo).
  FriendEntry copyAs({int? points}) => FriendEntry(
        deviceId: deviceId,
        username: username,
        points: points ?? this.points,
        levelsPassedTotal: levelsPassedTotal,
        streak: streak,
        badgeId: badgeId,
        avatarId: avatarId,
      );
}

/// Fachada estática para la UI. Nunca lanza: si algo falla, devuelve
/// el valor tranquilo (lista vacía / false / null).
class SocialService {
  SocialService._();

  static SocialRepository _repo = InMemorySocialRepository();

  static SocialRepository get repository => _repo;

  /// Instala otro repositorio (Firestore, en producción; el falso,
  /// en tests). Para tests, preferir [setRepositoryForTests].
  static void setRepositoryForTests(SocialRepository repo) {
    _repo = repo;
  }

  static void resetForTests() {
    _repo = InMemorySocialRepository();
    _owned = null;
    _equippedThemeId = null;
    _equippedAvatarId = null;
    _equippedBadgeId = null;
    _equippedFrameId = null;
    _equippedAnimationId = null;
    equippedAvatarIdNotifier.value = null;
    equippedFrameIdNotifier.value = null;
    equippedAnimationIdNotifier.value = null;
    RemoteShopCatalog.instance.resetForTests();
  }

  static Future<T> _safe<T>(Future<T> Function() run, T fallback) async {
    try {
      return await run();
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> _safeVoid(Future<void> Function() run) async {
    try {
      await run();
    } catch (_) {}
  }

  static Stream<T> _safeStream<T>(Stream<T> source) =>
      source.handleError((Object _) {});

  static Future<bool> get online => _safe(() => _repo.online, false);

  // --- Amigos ---

  static Future<List<FriendEntry>> friends() =>
      _safe(() => _repo.friends(), <FriendEntry>[]);

  static Stream<List<FriendEntry>> friendsStream() =>
      _safeStream(_repo.friendsStream());

  static Future<bool> addFriend(String username) =>
      _safe(() => _repo.addFriend(username), false);

  static Future<void> removeFriend(String deviceId) =>
      _safeVoid(() => _repo.removeFriend(deviceId));

  static Future<FriendEntry?> findUserByUsername(String username) =>
      _safe(() => _repo.findUserByUsername(username), null);

  static Future<List<FriendEntry>> searchUsers(String query) =>
      _safe(() => _repo.searchUsers(query), <FriendEntry>[]);

  // --- Solicitudes de amistad (ronda 2d) ---

  static Future<FriendRequestResult> sendFriendRequest(String username) =>
      _safe(() => _repo.sendFriendRequest(username),
          FriendRequestResult.unavailable);

  static Future<List<FriendRequest>> incomingFriendRequests() =>
      _safe(() => _repo.incomingFriendRequests(), <FriendRequest>[]);

  static Future<List<FriendRequest>> sentFriendRequests() =>
      _safe(() => _repo.sentFriendRequests(), <FriendRequest>[]);

  static Future<bool> acceptFriendRequest(String requestId) =>
      _safe(() => _repo.acceptFriendRequest(requestId), false);

  static Future<void> rejectFriendRequest(String requestId) =>
      _safeVoid(() => _repo.rejectFriendRequest(requestId));

  static Future<void> cancelFriendRequest(String requestId) =>
      _safeVoid(() => _repo.cancelFriendRequest(requestId));

  static Future<int> retryPendingFriendRequests() =>
      _safe(() => _repo.retryPendingFriendRequests(), 0);

  /// Sincroniza la bandeja con las solicitudes entrantes
  /// pendientes: una entrada por solicitud (id
  /// 'friend-request-<id>'), sin duplicados y sin volver a marcar
  /// como no leída una que ya se leyó. La campana sube sola con el
  /// numerito de no leídos. Se llama al abrir Amigos.
  static Future<void> syncFriendRequestInbox() async {
    final incoming =
        await _safe(() => _repo.incomingFriendRequests(), <FriendRequest>[]);
    for (final r in incoming) {
      await NotificationInbox.addIfAbsent(
        id: 'friend-request-${r.id}',
        kind: InboxKind.friendRequest,
        title:
            tr('inboxFriendRequestTitle').replaceFirst('%s', r.senderUsername),
        body: tr('inboxFriendRequestBody'),
        data: {'requestId': r.id, 'senderUsername': r.senderUsername},
      );
    }
  }

  /// Sincroniza la bandeja con mis duelos (Zona G2, capa sin push):
  /// un reto o un resultado que llegó mientras no había internet
  /// (o sin que el push llegara) aparece en Notificaciones al abrir
  /// la app, igual que las solicitudes. Los ids son los MISMOS que
  /// usa el push ('duel-challenge-<id>' / 'duel-result-<id>', ver
  /// push_service.dart), así que un duelo que llegó por push y luego
  /// se sincroniza no deja dos entradas. Solo se sincronizan los
  /// resultados de duelos creados en los últimos 7 días (un duelo
  /// viejo ya se vio en su pantalla de resultado). Sin Google o sin
  /// internet no hace nada (myOpenDuels y myFinishedDuels devuelven
  /// vacío) y nunca lanza.
  static Future<void> syncDuelInbox() async {
    final open = await myOpenDuels();
    for (final d in open) {
      if (!d.incoming) continue;
      if (d.phase == DuelPhase.finished || d.phase == DuelPhase.abandoned) {
        continue;
      }
      await NotificationInbox.addIfAbsent(
        id: 'duel-challenge-${d.matchId}',
        kind: InboxKind.duel,
        title: tr('duelAgainst').replaceFirst('%s', d.opponentName),
        body: tr('duelStart'),
        data: {'duelId': d.matchId, 'pushType': 'duel_challenge'},
      );
    }
    final finished = await _safe(() => DuelService.myFinishedDuels(), <Duel>[]);
    if (finished.isEmpty) return;
    final me = AuthService.currentUid ?? '';
    final weekAgo = DateTime.now().millisecondsSinceEpoch -
        const Duration(days: 7).inMilliseconds;
    for (final duel in finished) {
      if (duel.createdAtMs < weekAgo) continue;
      final rival = duel.rivalName(me);
      final title = duel.winnerUid == null
          ? tr('duelDraw')
          : (duel.winnerUid == me ? tr('duelYouWin') : tr('duelYouLose'));
      await NotificationInbox.addIfAbsent(
        id: 'duel-result-${duel.id}',
        kind: InboxKind.duel,
        title: title,
        body: tr('duelAgainst').replaceFirst('%s', rival),
        data: {'duelId': duel.id, 'pushType': 'duel_result'},
      );
    }
  }

  // --- Duelos ---

  static Future<DuelState?> createDuel(
          {String? opponentUsername, bool random = false}) =>
      _safe(
          () => _repo.createDuel(
              opponentUsername: opponentUsername, random: random),
          null);

  static Stream<DuelState> duelStream(String matchId) =>
      _safeStream(_repo.duelStream(matchId));

  static Future<void> submitDuelScore(String matchId, int score,
          {int timeMs = 0}) =>
      _safeVoid(() => _repo.submitDuelScore(matchId, score, timeMs: timeMs));

  static Future<void> forfeitDuel(String matchId) =>
      _safeVoid(() => _repo.forfeitDuel(matchId));

  static Future<void> cancelDuel(String matchId) =>
      _safeVoid(() => _repo.cancelDuel(matchId));

  /// Mis duelos abiertos (para que el retado abra el suyo).
  static Future<List<DuelState>> myOpenDuels() =>
      _safe(() => _repo.myOpenDuels(), <DuelState>[]);

  /// Salgo de la cola de duelo al azar (al cancelar la búsqueda o
  /// al cerrarla). Delega en DuelService: la cola vive en el
  /// repositorio de Analytics, no en el social.
  static Future<void> leaveDuelQueue() async {
    try {
      await DuelService.leaveDuelQueue();
    } catch (_) {
      // Silencio: salir de la cola es best-effort.
    }
  }

  // --- Torneos ---

  static Future<List<TournamentInfo>> tournaments() =>
      _safe(() => _repo.tournaments(), <TournamentInfo>[]);

  static Stream<List<TournamentInfo>> tournamentsStream() =>
      _safeStream(_repo.tournamentsStream());

  /// Entrar a un torneo (7.7: varios cuestan puntos).
  /// - Si ya estoy dentro, no se cobra dos veces.
  /// - Con entrada > 0: si no alcanzan los puntos, no se descuenta
  ///   nada ni se entra (notEnoughPoints). Si alcanzan, se descuenta
  ///   la entrada del saldo local (mismo patrón que la tienda) y se
  ///   escribe el saldo nuevo en la nube junto con la unión; si la
  ///   unión falla, se devuelve lo descontado (failed).
  static Future<TournamentJoinResult> joinTournament(String id,
      {int entryFee = 0}) async {
    final current = await _safe(() => _repo.tournaments(), <TournamentInfo>[]);
    if (current.any((t) => t.id == id && t.joined)) {
      return TournamentJoinResult.alreadyJoined;
    }
    if (entryFee > 0) {
      if (ProgressService.instance.points < entryFee) {
        return TournamentJoinResult.notEnoughPoints;
      }
      ProgressService.instance.addPoints(-entryFee);
    }
    final ok = await _safe(
        () => _repo.joinTournament(id,
            newPointsBalance:
                entryFee > 0 ? ProgressService.instance.points : null),
        false);
    if (!ok) {
      if (entryFee > 0) {
        // La unión falló (sin internet): se devuelve la entrada.
        ProgressService.instance.addPoints(entryFee);
      }
      return TournamentJoinResult.failed;
    }
    return TournamentJoinResult.joined;
  }

  /// Salgo de un torneo: se quita de 'tournamentsJoined' y la
  /// entrada pagada NO se devuelve (quien llama ya avisó). La
  /// pantalla vuelve a mostrar el botón de entrar (pagando otra vez
  /// si hace falta); el puntaje ya jugado, si lo hay, se queda en
  /// la clasificación.
  static Future<bool> leaveTournament(String id) =>
      _safe(() => _repo.leaveTournament(id), false);

  static Future<TournamentInfo?> submitTournamentScore(String id, int score,
          {int timeMs = 0}) =>
      _safe(() => _repo.submitTournamentScore(id, score, timeMs: timeMs), null);

  // --- Tienda: compras guardadas EN LOCAL y sincronizadas ---

  static const _kOwned = 'social_shop_owned';
  static const _kEquippedTheme = 'social_shop_equipped_theme';
  static const _kEquippedAvatar = 'social_shop_equipped_avatar';
  static const _kEquippedBadge = 'social_shop_equipped_badge';
  static const _kEquippedFrame = 'social_shop_equipped_frame';
  static const _kEquippedAnimation = 'social_shop_equipped_animation';

  static Set<String>? _owned;
  static String? _equippedThemeId;
  static String? _equippedAvatarId;
  static String? _equippedBadgeId;
  static String? _equippedFrameId;
  static String? _equippedAnimationId;
  static var _prefsLoaded = false;

  /// Carga las compras y lo equipado (llamar en main() antes de
  /// arrancar; también se carga perezoso en el primer uso).
  static Future<void> init() async {
    if (_prefsLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _owned = prefs.getStringList(_kOwned)?.toSet() ?? <String>{};
      _equippedThemeId = prefs.getString(_kEquippedTheme);
      _equippedAvatarId = prefs.getString(_kEquippedAvatar);
      // Avatares retirados en 1.0.6: quien los tuviera vuelve al
      // neutro (o al de su género).
      if (_retiredAvatarIds.contains(_equippedAvatarId)) {
        _equippedAvatarId = null;
        await prefs.remove(_kEquippedAvatar);
      }
      _equippedBadgeId = prefs.getString(_kEquippedBadge);
      _equippedFrameId = prefs.getString(_kEquippedFrame);
      _equippedAnimationId = prefs.getString(_kEquippedAnimation);
    } catch (_) {
      _owned ??= <String>{};
    }
    _prefsLoaded = true;
    equippedAvatarIdNotifier.value = _equippedAvatarId;
    equippedFrameIdNotifier.value = _equippedFrameId;
    equippedAnimationIdNotifier.value = _equippedAnimationId;
  }

  static Future<Set<String>> ownedItemIds() async {
    await init();
    return Set<String>.of(_owned ?? <String>{});
  }

  static Future<bool> isOwned(String itemId) async {
    final owned = await ownedItemIds();
    return owned.contains(itemId);
  }

  static Future<String?> equippedItemId(String kind) async {
    await init();
    return switch (kind) {
      'theme' => _equippedThemeId,
      'avatar' => _equippedAvatarId,
      'badge' => _equippedBadgeId,
      'frame' => _equippedFrameId,
      'animation' => _equippedAnimationId,
      _ => null,
    };
  }

  /// Catálogo para las búsquedas síncronas (tema/avatar/marco
  /// equipados): primero el último catálogo remoto cargado (así
  /// un tema o avatar NUEVO, que no está en el respaldo fijo,
  /// también se resuelve), después las recompensas de referidos
  /// (que aún no están en el catálogo remoto) y después
  /// `kShopCatalog`.
  static List<ShopItem> _lookupCatalog() {
    final seen = <String>{};
    final out = <ShopItem>[];
    for (final item in [
      ...RemoteShopCatalog.lastLoaded,
      ...kReferralRewardItems,
      ...kShopCatalog,
    ]) {
      if (seen.add(item.id)) out.add(item);
    }
    return out;
  }

  /// Un artículo del catálogo por su id, o null si no existe (o si
  /// ya no está activo: el catálogo remoto solo trae los activos,
  /// así que un artículo desactivado con `active: false` deja de
  /// resolverse y desaparece también de donde estaba equipado).
  static ShopItem? shopItemForId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final item in _lookupCatalog()) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Color del tema equipado de la tienda (síncrono, para
  /// AppAccent): null si no hay tema de tienda equipado.
  static Color? get equippedThemeColor {
    final id = _equippedThemeId;
    if (id == null) return null;
    for (final item in _lookupCatalog()) {
      if (item.id == id && item.color != null) {
        return Color(item.color!);
      }
    }
    return null;
  }

  /// Foto de avatar equipada (su asset), o null sin foto.
  /// Es la foto del usuario: se ve en la cabecera de Cuenta, en
  /// Amigos y en las filas de la tabla en lugar del disco con la
  /// inicial. Cubre los premium del catálogo Y los gratuitos de
  /// la galería (alcance 9).
  static String? get equippedAvatarAsset => avatarAssetForId(_equippedAvatarId);

  /// Id del avatar equipado (síncrono), o null.
  static String? get equippedAvatarId => _equippedAvatarId;

  /// Avatares GRATUITOS de la galería del editor (alcance 9,
  /// Quemia 7.1): no son artículos de la tienda, así que no están
  /// en kShopCatalog (la Tienda no cambia). La foto por defecto es
  /// neutra; Nucle es la mascota de Quemia. Se equipan con [equipItem] igual que los premium:
  /// mismo campo [equippedAvatar] local y misma sincronización.
  /// Ids de avatares gratuitos que ya no existen (1.0.6).
  static const Set<String> _retiredAvatarIds = {
    'avatar_brenda',
    'avatar_britany',
    'avatar_kristian',
  };

  static const Map<String, String> freeAvatarAssets = {
    'avatar_default': 'assets/avatar_default.png',
    'avatar_nucle': 'assets/avatar_nucle.png',
    // Gratis desde 1.0.6 (Kristian 2026-12-18).
    'avatar_robot': 'assets/avatar_robot.png',
    'avatar_mago': 'assets/avatar_mago.png',
    'avatar_astronauta': 'assets/avatar_astronauta.png',
  };

  /// Avatar por defecto según el género del onboarding (alcance 9):
  /// siempre el neutro, sea cual sea el género (desde 1.0.6 no hay
  /// cara masculina). (Los ids antiguos avatar_brenda/avatar_britany/
  /// avatar_kristian ya no existen: quien los tuviera equipados cae al neutro, porque
  /// [avatarAssetForId] devuelve null para un id desconocido.)
  static String defaultAvatarIdForGender(String gender) => 'avatar_default';

  /// Foto del avatar que se muestra (alcance 9): la equipada si
  /// hay una, si no la de por defecto según el género. Nunca null:
  /// sin nada equipado cae al neutro.
  static String displayAvatarAssetForGender(String gender) =>
      equippedAvatarAsset ??
      avatarAssetForId(defaultAvatarIdForGender(gender)) ??
      'assets/avatar_default.png';

  /// Id del avatar que se muestra: el equipado si hay uno, si no
  /// el de por defecto según el género.
  static String displayAvatarIdForGender(String gender) =>
      _equippedAvatarId ?? defaultAvatarIdForGender(gender);

  /// Avisa a quien escucha (la cabecera de Cuenta) cuando cambia
  /// el avatar equipado: el editor lo toca al elegir, y Cuenta
  /// repinta el círculo sin falta de volver a entrar. El valor es
  /// el id equipado (null = ninguno, se usa el de por defecto).
  static final ValueNotifier<String?> equippedAvatarIdNotifier =
      ValueNotifier<String?>(null);

  /// Asset de la foto de un avatar por su id, o null si el id no
  /// es un avatar. Busca en el catálogo de la tienda (premium, el
  /// remoto primero) y en los gratuitos de la galería. Los
  /// avatares remotos con `imageUrl` no tienen asset: su foto se
  /// resuelve con [equippedAvatarImageUrl] + ShopImageCache.
  static String? avatarAssetForId(String? id) {
    if (id == null) return null;
    final free = freeAvatarAssets[id];
    if (free != null) return free;
    for (final item in _lookupCatalog()) {
      if (item.id == id) return item.asset;
    }
    return null;
  }

  /// URL remota de la foto del avatar equipado, o null si el
  /// avatar equipado es de asset (o no hay ninguno). La foto se
  /// muestra desde la caché en disco (ShopImageCache).
  static String? get equippedAvatarImageUrl {
    final id = _equippedAvatarId;
    if (id == null) return null;
    for (final item in _lookupCatalog()) {
      if (item.id == id) return item.imageUrl;
    }
    return null;
  }

  /// Id del marco equipado (síncrono), o null.
  static String? get equippedFrameId => _equippedFrameId;

  /// El marco equipado (su artículo del catálogo), o null sin
  /// marco. Se dibuja como anillo alrededor de la foto del avatar
  /// del usuario (Cuenta y vista previa de la tienda).
  static ShopItem? get equippedFrameItem {
    final id = _equippedFrameId;
    if (id == null) return null;
    for (final item in _lookupCatalog()) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Avisa a quien escucha (la cabecera de Cuenta) cuando cambia
  /// el marco equipado: el círculo repinta el anillo al instante.
  static final ValueNotifier<String?> equippedFrameIdNotifier =
      ValueNotifier<String?>(null);

  /// Insignia equipada ('badge_star' | 'badge_trophy' | 'badge_flame').
  static String? get equippedBadgeId => _equippedBadgeId;

  /// Animaciones de perfil (kill-switch online, Kristian
  /// 2026-11-17): el Admin las apaga en 'settings/app' y
  /// desaparecen de todos los perfiles sin compilar. El valor
  /// local es solo el respaldo: manda el servidor.
  static bool get profileAnimationsEnabled =>
      RemoteTuning.profileAnimationsEnabled;

  /// Id de la animación de perfil equipada (síncrono), o null.
  static String? get equippedAnimationId => _equippedAnimationId;

  /// La animación de perfil equipada (su artículo del catálogo),
  /// o null: sin animación, con el kill-switch apagado, o si el
  /// artículo se desactivó (`active: false`). Así una animación
  /// deshabilitada desaparece del perfil sin compilar nada.
  static ShopItem? get equippedAnimationItem =>
      animationItemForId(_equippedAnimationId);

  /// La animación de perfil de CUALQUIER usuario por su id, o
  /// null: sin animación, con el kill-switch apagado, o si el
  /// artículo se desactivó. Igual que [equippedAnimationItem]
  /// pero para los demás, no solo para uno mismo.
  static ShopItem? animationItemForId(String? id) {
    if (!profileAnimationsEnabled) return null;
    return shopItemForId(id);
  }

  /// Avisa a quien escucha (la cabecera de Cuenta) cuando cambia
  /// la animación equipada: el perfil repinta al instante.
  static final ValueNotifier<String?> equippedAnimationIdNotifier =
      ValueNotifier<String?>(null);

  /// Compra [item]: descuenta los puntos, guarda en local y
  /// sincroniza cuando hay backend. false si no alcanzan los puntos.
  static Future<bool> buyItem(ShopItem item) async {
    await init();
    if ((_owned ?? <String>{}).contains(item.id)) return true;
    if (ProgressService.instance.points < item.price) return false;
    ProgressService.instance.addPoints(-item.price);
    _owned = {...?_owned, item.id};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kOwned, _owned!.toList());
    } catch (_) {}
    try {
      await _repo.syncPurchase(item.id);
    } catch (_) {}
    return true;
  }

  /// Regala un artículo (recompensa de referidos, 7.3): lo añade
  /// a la lista local de compras y lo sincroniza, SIN descontar
  /// puntos. No es una compra: el precio no se mira (las
  /// recompensas llevan price 0 y referralOnly). Si ya lo tiene,
  /// no hace nada.
  static Future<void> grantItem(ShopItem item) async {
    await init();
    if ((_owned ?? <String>{}).contains(item.id)) return;
    _owned = {...?_owned, item.id};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kOwned, _owned!.toList());
    } catch (_) {}
    try {
      await _repo.syncPurchase(item.id);
    } catch (_) {}
  }

  /// Equipa un artículo ya comprado. Los temas cambian el acento
  /// de la app (AppAccent lo lee de aquí, no de UserPrefs, porque
  /// UserPrefs solo guarda 'verde'/'violeta'). El campo en memoria
  /// se pone ANTES de cualquier await, para que el acento cambie
  /// en el mismo fotograma que el aviso de reconstrucción
  /// (themeAccentNotifier).
  static Future<void> equipItem(ShopItem item) async {
    switch (item.kind) {
      case 'theme':
        _equippedThemeId = item.id;
      case 'avatar':
        _equippedAvatarId = item.id;
      case 'badge':
        _equippedBadgeId = item.id;
      case 'frame':
        _equippedFrameId = item.id;
      case 'animation':
        _equippedAnimationId = item.id;
    }
    await init();
    // Si init() acababa de cargar las preferencias (primera
    // llamada), habría pisado lo equipado con el valor guardado:
    // se vuelve a poner el avatar elegido y se avisa a la
    // cabecera de Cuenta para que repinte el círculo al instante.
    if (item.kind == 'avatar') {
      _equippedAvatarId = item.id;
      equippedAvatarIdNotifier.value = item.id;
    }
    if (item.kind == 'frame') {
      _equippedFrameId = item.id;
      equippedFrameIdNotifier.value = item.id;
    }
    if (item.kind == 'animation') {
      _equippedAnimationId = item.id;
      equippedAnimationIdNotifier.value = item.id;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      switch (item.kind) {
        case 'theme':
          await prefs.setString(_kEquippedTheme, item.id);
        case 'avatar':
          await prefs.setString(_kEquippedAvatar, item.id);
        case 'badge':
          await prefs.setString(_kEquippedBadge, item.id);
        case 'frame':
          await prefs.setString(_kEquippedFrame, item.id);
        case 'animation':
          await prefs.setString(_kEquippedAnimation, item.id);
      }
    } catch (_) {}
    // Lo equipado también se sincroniza (no solo la propiedad):
    // así el avatar/insignia/tema/marco/animación sobrevive a un
    // cambio de teléfono y los amigos ven lo que llevas puesto.
    await _safeVoid(() => _repo.syncEquipped(item.kind, item.id));
  }

  /// Quita lo equipado de un tipo ('theme' | 'avatar' | 'badge' |
  /// 'frame' | 'animation'): vuelve al perfil normal (sin tema de
  /// tienda, con la cara por defecto, sin insignia, sin marco, sin
  /// animación). La cabecera repinta al instante y el avatar
  /// vuelve a centrarse. La compra NO se pierde: solo se quita lo
  /// equipado, y se puede volver a equipar en la Tienda.
  static Future<void> unequipItem(String kind) async {
    await init();
    switch (kind) {
      case 'theme':
        _equippedThemeId = null;
      case 'avatar':
        _equippedAvatarId = null;
        equippedAvatarIdNotifier.value = null;
      case 'badge':
        _equippedBadgeId = null;
      case 'frame':
        _equippedFrameId = null;
        equippedFrameIdNotifier.value = null;
      case 'animation':
        _equippedAnimationId = null;
        equippedAnimationIdNotifier.value = null;
      default:
        return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      switch (kind) {
        case 'theme':
          await prefs.remove(_kEquippedTheme);
        case 'avatar':
          await prefs.remove(_kEquippedAvatar);
        case 'badge':
          await prefs.remove(_kEquippedBadge);
        case 'frame':
          await prefs.remove(_kEquippedFrame);
        case 'animation':
          await prefs.remove(_kEquippedAnimation);
      }
    } catch (_) {}
    await _safeVoid(() => _repo.syncEquipped(kind, null));
  }

  /// Id del tema de tienda equipado (síncrono), o null.
  static String? get equippedThemeId => _equippedThemeId;

  /// Quita el tema de tienda equipado (al elegir Verde/Violeta en
  /// la pantalla de Tema).
  static Future<void> clearEquippedTheme() async {
    _equippedThemeId = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kEquippedTheme);
    } catch (_) {}
    await _safeVoid(() => _repo.syncEquipped('theme', null));
  }

  /// Nombre del tema de tienda equipado, o null.
  static String? get equippedThemeName {
    final id = _equippedThemeId;
    if (id == null) return null;
    for (final item in _lookupCatalog()) {
      if (item.id == id) return item.name;
    }
    return null;
  }

  /// El catálogo de la tienda: REMOTO (Firestore 'shop_items',
  /// con caché local y respaldo offline). Mantiene la firma de
  /// siempre; la UI no cambia.
  static Future<List<ShopItem>> shopItems() =>
      _safe(() => RemoteShopCatalog.instance.loadCatalog(), <ShopItem>[]);

  /// Fuerza la relectura remota del catálogo (tras publicar un
  /// artículo nuevo en Firestore).
  static Future<List<ShopItem>> refreshShopItems() =>
      _safe(() => RemoteShopCatalog.instance.refreshCatalog(), <ShopItem>[]);

  // --- Grupos ---

  static Future<List<StudyGroup>> groups() =>
      _safe(() => _repo.groups(), <StudyGroup>[]);

  static Future<StudyGroup?> createGroup(String name) =>
      _safe(() => _repo.createGroup(name), null);

  static Future<StudyGroup?> joinGroup(String code) =>
      _safe(() => _repo.joinGroup(code), null);

  static Future<void> leaveGroup(String id) =>
      _safeVoid(() => _repo.leaveGroup(id));

  // --- Reportes ---

  /// Reporta una pregunta. Nunca falla hacia la UI: sin internet
  /// se guarda el intento en local (el falso lo registra igual) y
  /// la pantalla muestra solo "Gracias por avisar".
  static Future<void> reportQuestion(String questionId, String reason) =>
      _safeVoid(() => _repo.reportQuestion(questionId, reason));

  // --- Seguir / seguidores (lote seguir, 2026-11-16) ---

  /// Sigo a [uid]. false si ya lo sigo, si es yo mismo o sin red.
  static Future<bool> followUser(String uid) =>
      _safe(() => _repo.followUser(uid), false);

  /// Dejo de seguir a [uid]. true si ya no lo sigo.
  static Future<bool> unfollowUser(String uid) =>
      _safe(() => _repo.unfollowUser(uid), false);

  /// ¿Sigo a [uid]?
  static Future<bool> isFollowing(String uid) =>
      _safe(() => _repo.isFollowing(uid), false);

  /// ¿[uid] me sigue?
  static Future<bool> isFollowedBy(String uid) =>
      _safe(() => _repo.isFollowedBy(uid), false);

  /// ¿Nos seguimos mutuamente? (Amigos = seguimiento mutuo.)
  static Future<bool> isMutualFollow(String uid) =>
      _safe(() => _repo.isMutualFollow(uid), false);

  /// Nº de personas que sigue [uid].
  static Future<int> followingCount(String uid) =>
      _safe(() => _repo.followingCount(uid), 0);

  /// Nº de seguidores de [uid].
  static Future<int> followersCount(String uid) =>
      _safe(() => _repo.followersCount(uid), 0);

  /// Personas que sigue [uid] (con datos de perfil).
  static Future<List<FriendEntry>> followingList(String uid) =>
      _safe(() => _repo.followingList(uid), <FriendEntry>[]);

  /// Personas que siguen a [uid] (con datos de perfil).
  static Future<List<FriendEntry>> followersList(String uid) =>
      _safe(() => _repo.followersList(uid), <FriendEntry>[]);

  // --- Sugerencias (rotación diaria determinista) ---

  /// 2 personas para sugerir hoy (o las que haya): usuarios con
  /// shared que no son amigos míos, no están bloqueados y no soy
  /// yo. Mismo día → mismo orden; días distintos → orden distinto.
  static Future<List<FriendEntry>> friendSuggestions({DateTime? on}) =>
      _safe(() => _repo.friendSuggestions(on: on), <FriendEntry>[]);

  /// La X descarta a esa persona SOLO ese día.
  static Future<void> dismissSuggestion(String uid, {DateTime? on}) =>
      _safeVoid(() => _repo.dismissSuggestion(uid, on: on));

  // --- Perfil público (datos 100 % reales) ---

  /// Perfil público de [uid], o null si no existe o sin red.
  static Future<PublicProfile?> publicProfile(String uid) =>
      _safe(() => _repo.publicProfile(uid), null);

  // --- Reportar y bloquear usuarios ---

  /// Reporta a un usuario: llega a la cola del Admin. Nunca lanza.
  static Future<bool> reportUser(String uid, String reason) =>
      _safe(() => _repo.reportUser(uid, reason), false);

  /// Bloquea a [uid]: no sale en mis sugerencias ni en mis amigos.
  /// Persiste en mi documento y en el espejo local (sin internet).
  static Future<bool> blockUser(String uid) =>
      _safe(() => _repo.blockUser(uid), false);

  static Future<bool> unblockUser(String uid) =>
      _safe(() => _repo.unblockUser(uid), false);

  static Future<bool> isBlocked(String uid) =>
      _safe(() => _repo.isBlocked(uid), false);

  static Future<List<String>> blockedUids() =>
      _safe(() => _repo.blockedUids(), <String>[]);
}
