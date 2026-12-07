import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:share_plus/share_plus.dart';
import 'firebase_options.dart';
import 'widgets/lucide_icons.dart';
import 'data/periodic_table.dart';
import 'data/search_index.dart';
import 'data/topics.dart';
import 'screens/account_screen.dart';
import 'screens/aprender_screen.dart';
import 'screens/avatar_editor_screen.dart';
import 'screens/branches_screen.dart';
import 'screens/compare_screen.dart';
import 'screens/constants_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/formula_screen.dart';
import 'screens/friends_screen.dart';
import 'screens/glossary_screen.dart';
import 'screens/how_to_play_screen.dart';
import 'screens/lab_screen.dart';
import 'screens/lab_sim_screen.dart';
import 'screens/language_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/online_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/practicar_screen.dart';
import 'screens/reference_tables_screen.dart';
import 'screens/referrals_screen.dart';
import 'screens/reminder_screen.dart';
import 'screens/resolver_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/shop_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/tabla_screen.dart';
import 'screens/table_quiz_screen.dart';
import 'screens/theme_screen.dart';
import 'screens/timed_exam_screen.dart';
import 'screens/tips_screen.dart';
import 'screens/topic_detail_screen.dart';
import 'screens/tournaments_screen.dart';
import 'screens/trial_ended_screen.dart';
import 'data/i18n/content_i18n.dart';
import 'services/favorites.dart';
import 'services/home_widget_service.dart';
import 'services/localization.dart';
import 'services/notification_inbox.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'services/nav_requests.dart';
import 'services/notes.dart';
import 'services/premium_service.dart';
import 'services/trial.dart';
import 'services/progress.dart';
import 'services/social_service.dart';
import 'services/sound_service.dart';
import 'services/update_check.dart';
import 'services/user_prefs.dart';
import 'services/accent.dart';
import 'services/analytics_sync.dart';
import 'services/pb_backend.dart';
import 'services/remote_tuning.dart';
import 'services/announcements_service.dart';
import 'services/auth_service.dart';
import 'services/email_index.dart';
import 'services/duels_service.dart';
import 'services/firestore_social_repository.dart';
import 'services/friends_groups_service.dart';
import 'services/presence_service.dart';
import 'services/remote_content_service.dart';
import 'services/remote_shop_catalog.dart';
import 'services/referral_service.dart';
import 'services/reports_service.dart';
import 'services/shop_service.dart';
import 'services/tournaments_service.dart';
import 'widgets/banned_screen.dart';
import 'widgets/maintenance_screen.dart';
import 'widgets/brand_logo.dart';
import 'widgets/element_sheet.dart';
import 'screens/premium_paywall_screen.dart';
import 'screens/premium_sign_in_choice_screen.dart';
import 'widgets/lives_chip.dart';
import 'widgets/main_bottom_nav.dart';
import 'widgets/social_avatar.dart';
import 'widgets/theme_toggle.dart';

/// URL de la página de descarga de Melli-Qui (landing en GitHub Pages).
const String kLandingUrl =
    'https://quemia.uniqagency.org';

/// Página pública de Quemia (Firebase Hosting, la misma de la bio
/// de Instagram): es lo que se comparte al tocar "Compartir" — la
/// invitación a la app con esta página, sin el APK.
const String kShareUrl = 'https://quemia.uniqagency.org';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase (ronda fix8, analítica): si falla, la app arranca igual
  // 100% offline; la analítica y el bloqueo remoto quedan apagados.
  try {
    // En web no hay google-services.json: se usan las opciones
    // de la app web "Quemia web" (lib/firebase_options.dart). En
    // el móvil se sigue sin opciones (google-services.json).
    await Firebase.initializeApp(
      options: kIsWeb ? DefaultFirebaseOptions.web : null,
    );
    AnalyticsSync.markFirebaseReady();
  } catch (_) {
    // Sin Firebase: todo sigue local, como antes.
  }
  // Migración del progreso al cambiar de uid (Quemia 7.3): si el
  // inicio con Google cambia el uid (fallback
  // credential-already-in-use), el progreso del anónimo se fusiona
  // en el uid de Google antes de dar el inicio por bueno.
  // Servidor propio (2026-12-04): la sesión de quemia.uniqagency.org
  // se lee del teléfono antes de todo (lectura local, sin red).
  await PbBackend.load();
  AuthService.migrateProgressOnUidChange =
      AnalyticsSync.migrateAnonymousProgress;
  // Sesión anónima automática (ronda fix8): el uid es la identidad
  // del documento de Firestore. Si falla (sin internet), la app
  // sigue 100% offline y la analítica usa el id temporal.
  // NO se espera (Quemia 7.6, Kristian: el logo tardaba un montón):
  // con la conexión lenta el inicio anónimo podía tardar hasta 5 s
  // y el splash nativo se quedaba todo ese tiempo. La app arranca
  // sin uid (id temporal) y el uid llega en segundo plano; nada de
  // la primera pantalla lo necesita.
  unawaited(
      AuthService.ensureAnonymous().then((_) => AnalyticsSync.init().timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          )));
  // Código de referido del onboarding (Quemia 7.6, Kristian): si
  // el usuario escribió un código en la pantalla de género, se
  // canjea solo cuando hay conexión; sin internet se deja guardado
  // y se reintenta en la próxima apertura. No retrasa el arranque.
  unawaited(AuthService.ensureAnonymous()
      .then((_) => ReferralService.redeemOnboardingCode()));
  // Índice de correos (Kristian 2026-11-15): las cuentas creadas
  // antes del índice no están en él; al abrir la app con sesión y
  // correo, la entrada se escribe sola si falta (merge, sin tocar
  // hasPassword). En segundo plano, nunca retrasa el arranque ni
  // lanza nada.
  unawaited(AuthService.ensureAnonymous().then((_) =>
      EmailIndex.ensureIndexed(
          email: AuthService.accountEmail, uid: AuthService.currentUid)));
  // Prueba GRATIS de 3 días (Kristian 2026-11-15): la
  // prueba empieza SOLA al primer arranque con este código (si no
  // hay inicio guardado en local, se guarda ahora). En segundo
  // plano, sin internet no pasa nada (el inicio local basta) y
  // nunca retrasa el arranque ni lanza nada.
  unawaited(TrialService.instance.start());
  // Límite de 3 s (Quemia 7.3): init() migra el documento heredado
  // por red (dos llamadas con timeout de 5 s cada una) y no puede
  // retrasar el primer frame más de 3 s; si se agota, la migración
  // se reintenta en la próxima apertura y la app arranca igual.
  // (Ahora corre en segundo plano, encadenado al inicio anónimo de
  // arriba: la migración necesita el uid.)
  await UserPrefs.load();
  // Vista previa web REAL (2026-11-15): si la entrada marcó el
  // salto, se fuerza aquí mismo, después de cargar las
  // preferencias, para que un almacenamiento local roto no pueda
  // devolver la app a las bienvenidas.
  if (UserPrefs.previewSkipOnboarding) UserPrefs.onboardingDone = true;
  // Precarga del clic (7.7): el pool de baja latencia del toque se
  // crea al arrancar para que el primer toque suene al instante.
  // Sin esperar: si el audio falla, el toque se precarga en su
  // primera llamada y el arranque no se retrasa.
  unawaited(SoundService.preloadTap());
  // Compras y cosméticos de la tienda (Quemia 7.0): se cargan
  // antes de arrancar para que el tema equipado tiña la app
  // desde el primer fotograma.
  await SocialService.init();
  // La pista guardada (Bachillerato o Universidad) se carga antes del
  // progreso, porque las claves de guardado dependen de la pista.
  ProgressService.track = UserPrefs.track;
  await ProgressService.load();
  // La bandeja de Notificaciones (fix4, punto 8): se carga antes
  // de init() del servicio de notificaciones, que reconcilia los
  // avisos que ya sonaron.
  await NotificationInbox.load();
  await NotesService.load();
  await FavoritesService.load();
  await AppLang.load();
  syncGeneratorLang();
  await NotificationService.init();
  // Push FCM (7.1, Task 5): token, listeners y drenaje del stash.
  // Sin esperar (unawaited): init() lleva timeouts y try/catch
  // internos, así que FCM nunca bloquea el arranque ni el inicio
  // de sesión; sin internet se salta en silencio.
  unawaited(PushService.init());
  // Primera carga de datos del widget de inicio (pregunta del día,
  // racha, vidas y puntos). Si no hay widget, no pasa nada. Sin
  // esperar (Quemia 7.6): no bloquea el primer frame.
  unawaited(HomeWidgetService.update());
  // Puerta de bloqueo (ronda fix8): si el creador baneó esta cuenta,
  // la app arranca en la pantalla de suspensión. La lectura es de
  // RED y ANTES esperaba hasta 5 s ANTES del primer frame (Quemia
  // 7.3: con la red lenta, la pantalla se quedaba en negro esos 5 s
  // detrás del splash). Ahora NO se espera: la app arranca con
  // banned: false y MelliQuiApp re-chequea en el primer frame
  // (initState → _recheckBanned) y enseña la suspensión si toca.
  // Los ajustes remotos y la primera subida corren en segundo plano
  // y fallan en silencio.
  unawaited(AnalyticsSync.applyRemoteSettings());
  unawaited(AnalyticsSync.uploadProgress());
  // Presencia online (7.7): latido cada 30 s con lastSeenMs para
  // que el duelo al azar y los retos sepan quién está en línea.
  // Sin Google vinculada el latido no escribe nada.
  PresenceService.start();
  // Respaldo con Google (backupToCloud es hoy un alias de
  // uploadProgress con force: con Google enlazado sube aunque no
  // haya permiso de compartir, en privado).
  unawaited(AnalyticsSync.backupToCloud());
  // Capa online 7.0: el repositorio Firestore detrás de las
  // pantallas sociales (amigos, duelos, torneos, tienda, grupos,
  // reportes). Sin Google o sin red, cada servicio devuelve vacío
  // y no hace nada (Regla 2). Los reintentos de lo que quedó
  // pendiente sin internet y el cobro de premios de torneos
  // terminados corren en segundo plano y fallan en silencio.
  SocialService.setRepositoryForTests(FirestoreSocialRepository());
  unawaited(RemoteContentService.refreshRemoteContent());
  // Catálogo de la tienda en segundo plano (7.9): las cabeceras
  // de perfil necesitan resolver el marco y la animación
  // equipados sin tener que abrir la Tienda. Nunca lanza y tiene
  // timeout de 5 s: sin internet, cae al respaldo sin avisar.
  unawaited(SocialService.refreshShopItems());
  unawaited(ReportsService.retryPendingReports());
  unawaited(DuelService.retryPendingDuels());
  unawaited(TournamentsService.retryPendingScores());
  unawaited(ShopService.retryPendingPurchases());
  unawaited(FriendsGroupsService.retryPendingFriendRequests());
  unawaited(TournamentsService.claimAllEndedPrizes());
  // Bandeja al abrir (Zona G2, capa sin push): lo que llegó online
  // mientras no había internet aparece en Notificaciones al abrir,
  // sin depender de que llegara el push FCM: solicitudes, duelos
  // (reto y resultado) y avisos del creador.
  // Todo con try/catch interno y vacío sin internet: nunca bloquea
  // el arranque.
  unawaited(SocialService.syncFriendRequestInbox());
  unawaited(SocialService.syncDuelInbox());
  unawaited(AnnouncementsService.syncToInbox());
  // Primer frame YA: nada de red se esperó antes de aquí salvo los
  // 3 s acotados de arriba. El baneo se re-chequea en el primer
  // frame dentro de MelliQuiApp (ver initState).
  runApp(const MelliQuiApp());
}

/// Transición suave para TODAS las pantallas (v6): fundido + pequeño
/// deslizamiento, en vez del deslizamiento brusco por defecto. Se
/// aplica en el tema, así no hay que tocar cada Navigator.push.
class _FadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const _FadeSlideTransitionsBuilder();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOut),
    );
    final slide =
        Tween<Offset>(begin: const Offset(0.04, 0.03), end: Offset.zero)
            .animate(
      CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

/// Borde de botón estilo Duolingo: píldora con un borde inferior de
/// 4 px en teal oscuro, que hace el efecto 3D (el botón parece
/// levantado). Material pinta el ShapeBorder del botón, así que el
/// borde inferior se dibuja de verdad, no es solo una sombra.
///
/// También sirve para los botones con contorno (OutlinedButton):
/// el `side` (contorno teal de 2 px) se pinta encima del borde
/// inferior, y `copyWith` conserva el tipo para que el marco no lo
/// pierda al fusionar el contorno (sin esto, el botón con contorno
/// volvía a ser una píldora plana).
class DuoPillBorder extends RoundedRectangleBorder {
  const DuoPillBorder({
    super.borderRadius = const BorderRadius.all(Radius.circular(999)),
    super.side = BorderSide.none,
    this.edgeColor = BrandColors.tealDark,
  });

  /// Color del borde inferior (efecto 3D): teal oscuro en el tema
  /// verde, violeta intenso en el tema violeta (fix2, item 12).
  final Color edgeColor;

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    // Primero el contorno (si lo hay), luego el borde inferior 3D.
    super.paint(canvas, rect, textDirection: textDirection);
    final rrect = borderRadius.resolve(textDirection).toRRect(rect);
    canvas.save();
    canvas.clipPath(Path()..addRRect(rrect));
    canvas.drawRect(
      Rect.fromLTRB(rect.left, rect.bottom - 4, rect.right, rect.bottom),
      Paint()..color = edgeColor,
    );
    canvas.restore();
  }

  @override
  RoundedRectangleBorder copyWith(
          {BorderSide? side, BorderRadiusGeometry? borderRadius}) =>
      DuoPillBorder(
        borderRadius: borderRadius ?? this.borderRadius,
        side: side ?? this.side,
        edgeColor: edgeColor,
      );

  @override
  ShapeBorder scale(double t) => DuoPillBorder(
        borderRadius: borderRadius * t,
        side: side,
        edgeColor: edgeColor,
      );
}

class MelliQuiApp extends StatefulWidget {
  const MelliQuiApp({super.key, this.banned = false});

  /// La cuenta está baneada: arrancar en la pantalla de suspensión
  /// en vez de en la app normal (ronda fix8).
  final bool banned;

  @override
  State<MelliQuiApp> createState() => _MelliQuiAppState();
}

class _MelliQuiAppState extends State<MelliQuiApp> with WidgetsBindingObserver {
  bool _isDark = UserPrefs.isDark;
  bool _onboardingDone = UserPrefs.onboardingDone;

  /// Logo al abrir (Zona E2, Quemia 7.1): true solo en el arranque en
  /// frío. Mientras tanto la home es el SplashScreen (~1 s) y al
  /// agotarse pasa a la principal o al onboarding. Al volver de
  /// segundo plano no se vuelve a poner: es estado de arranque, no
  /// de cada resume (Android enseña la última pantalla entonces).
  bool _showSplash = true;

  /// ¿La cuenta está baneada ahora? Se re-chequea al volver a primer
  /// plano (ronda fix8): un baneo aplicado mientras la app estaba
  /// abierta se ve al volver, sin reiniciar.
  late bool _banned;

  @override
  void initState() {
    super.initState();
    _banned = widget.banned;
    // Quemia 7.3: el baneo ya no se espera antes del primer frame
    // (main() arranca con banned: false para no dejar la pantalla en
    // negro con la red lenta): se re-chequea aquí, en el primer
    // frame, y si la cuenta está baneada aparece la suspensión.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_recheckBanned());
      if (mounted) unawaited(_recheckMaintenance());
    });
    // El modo de tema vive SOLO en Cuenta (fix3, punto 13): cuando
    // cambia, este aviso reconstruye el tema en el acto, igual que
    // hacía el icono de sol/luna de la AppBar. Sin este listener, el
    // cambio en Cuenta no se vería hasta reiniciar la app.
    WidgetsBinding.instance.addObserver(this);
    UserPrefs.themeModeNotifier.addListener(_onThemeModeChanged);
  }

  @override
  void dispose() {
    UserPrefs.themeModeNotifier.removeListener(_onThemeModeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Cambió el modo de tema en Cuenta: el tema efectivo cambia y la
  /// app entera se reconstruye con el modo nuevo.
  void _onThemeModeChanged() {
    setState(() => _isDark = UserPrefs.effectiveDark);
  }

  /// Con el modo 'sistema', el teléfono cambió de claro a oscuro (o
  /// al revés) sin tocar a Cuenta: el tema efectivo cambia igual.
  @override
  void didChangePlatformBrightness() {
    if (UserPrefs.themeMode == 'sistema') {
      setState(() => _isDark = UserPrefs.effectiveDark);
    }
  }

  /// Al volver a primer plano: re-chequear si la cuenta fue baneada
  /// (ronda fix8) y reintentar la subida que quedó pendiente sin
  /// internet (Regla 2). Con timeout, para no quedarse esperando sin
  /// internet; si falla, el estado queda como estaba.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_recheckBanned());
      unawaited(_recheckMaintenance());
      unawaited(AnalyticsSync.retryPending());
      // Reintentos online 7.0 (Regla 2): lo que quedó encolado sin
      // internet se sincroniza al volver, en segundo plano.
      unawaited(RemoteContentService.refreshRemoteContent());
      unawaited(ReportsService.retryPendingReports());
      unawaited(DuelService.retryPendingDuels());
      unawaited(TournamentsService.retryPendingScores());
      unawaited(ShopService.retryPendingPurchases());
      unawaited(FriendsGroupsService.retryPendingFriendRequests());
      unawaited(TournamentsService.claimAllEndedPrizes());
      // Bandeja al volver (Zona G2, capa sin push): igual que al
      // abrir — lo online que llegó sin internet se sincroniza a
      // Notificaciones sin esperar al push.
      unawaited(SocialService.syncFriendRequestInbox());
      unawaited(SocialService.syncDuelInbox());
      unawaited(AnnouncementsService.syncToInbox());
    }
  }

  Future<void> _recheckBanned() async {
    final banned = await AnalyticsSync.fetchBanned()
        .timeout(const Duration(seconds: 5), onTimeout: () => _banned);
    if (mounted && banned != _banned) {
      setState(() => _banned = banned);
    }
  }

  /// Modo mantenimiento (lo activa el panel de Admin en
  /// 'settings/app'): se re-chequea en el primer frame y al volver a
  /// primer plano, igual que el baneo. Si el servidor no responde,
  /// el modo queda como estaba (sin internet la app abre normal).
  Future<void> _recheckMaintenance() async {
    final wasOn = RemoteTuning.maintenanceMode;
    await AnalyticsSync.applyRemoteSettings();
    if (mounted && RemoteTuning.maintenanceMode != wasOn) {
      setState(() {});
    }
  }

  /// Botón REINTENTAR de la pantalla de mantenimiento: vuelve a leer
  /// los ajustes; si el modo ya está apagado, entra a la app normal.
  Future<void> _retryMaintenance() async {
    await AnalyticsSync.applyRemoteSettings();
    if (mounted) setState(() {});
  }

  /// ThemeMode real: 'sistema' sigue al teléfono; 'oscuro' y 'claro'
  /// son fijos.
  ThemeMode get _themeMode => switch (UserPrefs.themeMode) {
        'oscuro' => ThemeMode.dark,
        'sistema' => ThemeMode.system,
        _ => ThemeMode.light,
      };

  /// Cada vez que cambia la versión (Bachillerato/Universidad), este
  /// contador cambia y toda la pantalla principal se reconstruye desde
  /// cero con la versión nueva, como si cambiara la app entera.
  int _reloadToken = 0;

  // Nueva identidad visual (rediseño claro estilo Duolingo, con el
  // color propio de Melli-Qui: teal #00C2A8, nunca verde Duolingo).
  // Los colores de marca viven en BrandColors.
  // Modo oscuro (fix4, punto 2): sigue al acento elegido en Cuenta
  // — verde oscuro como al principio con Verde, violeta oscuro con
  // Violeta (fondo con tinte violeta y primario violeta claro).
  // Antes era verde fijo y el violeta no se veía nunca en oscuro.
  // Verde oscuro de siempre: fondo y superficie del modo oscuro
  // con el acento Verde.
  // Modo oscuro Duolingo (§2): lienzo #131F24, superficie #1F2C34.
  // La variante violeta (#17112A/#241B3D) se queda como está.
  static const _deepGreen = Color(0xFF131F24);
  static const _surfaceGreen = Color(0xFF1F2C34);
  ThemeData _darkTheme() {
    // Paleta oscura según el acento (fix4, punto 2): Verde usa el
    // verde oscuro de siempre; Violeta usa fondo con tinte violeta,
    // superficie violeta oscura y primario violeta claro (legible
    // sobre oscuro, como el menta lo es sobre el verde oscuro).
    // AUDITORÍA 7.7 (punto 2): con un tema de la tienda equipado,
    // TODO el oscuro deriva del color comprado — antes el
    // colorScheme.primary, el fondo y los botones se quedaban en
    // verde/violeta mientras el acento ya era Coral/Rosa/Azul.
    // Sin tema de tienda, todo igual que siempre.
    final shop = SocialService.equippedThemeColor;
    final violet = AppAccent.isViolet;
    final bg = shop != null
        ? AppAccent.darkBackground
        : (violet ? const Color(0xFF17112A) : _deepGreen);
    final surface = shop != null
        ? AppAccent.darkCard
        : (violet ? const Color(0xFF241B3D) : _surfaceGreen);
    final onSurface = shop != null
        ? Color.lerp(AppAccent.primary, Colors.white, 0.85)!
        : (violet ? const Color(0xFFEDE9F7) : const Color(0xFFE6F4EE));
    // primaryLight/primary/primaryDark ya respetan el tema de
    // tienda y son idénticos a los valores viejos sin tema.
    final primary = AppAccent.primaryLight;
    final secondary = AppAccent.primary;
    final containerHighest = shop != null
        ? AppAccent.darkBorder
        : (violet ? const Color(0xFF2E2350) : const Color(0xFF1B3A31));
    final buttonBg = AppAccent.primary;
    final buttonShadow = AppAccent.primaryDark;
    final inputFill = shop != null
        ? AppAccent.darkCard
        : (violet ? const Color(0xFF1C1533) : const Color(0xFF0F241E));
    final unselected = shop != null
        ? AppAccent.darkInkSoft
        : (violet ? const Color(0xFF9B8FC4) : const Color(0xFF8A9A93));
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Nunito',
      brightness: Brightness.dark,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlideTransitionsBuilder(),
          TargetPlatform.iOS: _FadeSlideTransitionsBuilder(),
        },
      ),
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.dark(
        primary: primary,
        onPrimary: bg,
        secondary: secondary,
        surface: surface,
        onSurface: onSurface,
        surfaceContainerHighest: containerHighest,
        // Rojo Cardinal de Duolingo (§2): #FF4B4B, no #EF4444.
        error: Color(0xFFFF4B4B),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bg,
        elevation: 0,
        // SIN resaltado detrás del tab activo (corrección de
        // Kristian 2026-11-12; antes el primario al 20 %).
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? primary : unselected,
            size: 28,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected) ? primary : unselected,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF37464F), width: 2),
        ),
      ),

      // Hojas inferiores bien redondeadas (pulido 7.7): radio
      // superior 24, mismo color de superficie que las tarjetas.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      // Las líneas divisorias NO son negras: divisor oscuro #37464F.
      dividerTheme: const DividerThemeData(
        color: Color(0xFF37464F),
        thickness: 1,
      ),
      // Barra de desplazamiento BONITA y siempre visible (Zona F):
      // thumb del color del acento en oscuro (menta con Verde,
      // violeta claro con Violeta), redondeado y fino.
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(primary),
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(8),
        thumbVisibility: WidgetStateProperty.all(true),
        trackVisibility: WidgetStateProperty.all(false),
        crossAxisMargin: 2,
        minThumbLength: 48,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: onSurface,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 16,
          height: 1.45,
          color: onSurface,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonBg,
          foregroundColor: Colors.white,
          elevation: 2,
          shadowColor: buttonShadow,
          surfaceTintColor: Colors.transparent,
          shape: const DuoPillBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: buttonBg,
          foregroundColor: Colors.white,
          elevation: 2,
          shadowColor: buttonShadow,
          surfaceTintColor: Colors.transparent,
          shape: const DuoPillBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          backgroundColor: surface,
          side: BorderSide(color: buttonBg, width: 2),
          shape: DuoPillBorder(edgeColor: primary.withValues(alpha: 0.35)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      // Interruptor teal (sistema Quemia): sin esto sale violeta,
      // el color por defecto de Material 3.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? primary : Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? primary.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        // Campo §1.6 también en oscuro: radio 16, borde 2 pt
        // #37464F (divisor oscuro); al enfocar, #84D8FF. Sin borde
        // negro por defecto y con altura mínima 56 pt.
        constraints: const BoxConstraints(minHeight: 56),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF37464F), width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF37464F), width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF84D8FF), width: 2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: onSurface,
        contentTextStyle:
            TextStyle(fontFamily: 'Nunito', color: bg, fontSize: 15),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: containerHighest,
      ),
      textTheme: TextTheme(
        bodyMedium: TextStyle(fontSize: 16, height: 1.45, color: onSurface),
        bodyLarge: TextStyle(fontSize: 17, height: 1.45, color: onSurface),
        titleMedium: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w600, color: onSurface),
        titleLarge: TextStyle(
            fontSize: 22, fontWeight: FontWeight.bold, color: onSurface),
      ).apply(fontFamily: 'Nunito'),
    );
  }

  /// Tema claro estilo Duolingo con el color propio de Melli-Qui
  /// (teal #00C2A8, NUNCA verde Duolingo): fondo blanco, texto
  /// oscuro, tarjetas blancas muy redondeadas con sombra suave,
  /// tipografía gruesa y amistosa, y botones píldora teal con borde
  /// inferior oscuro (efecto 3D, ver DuoPillBorder).
  ThemeData _lightTheme() {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Nunito',
      brightness: Brightness.light,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlideTransitionsBuilder(),
          TargetPlatform.iOS: _FadeSlideTransitionsBuilder(),
        },
      ),
      scaffoldBackgroundColor: Colors.white,
      // Acento elegido en Ajustes (fix2, item 12): Verde (teal) o
      // Violeta. El color principal del tema claro, los botones y el
      // indicador de la barra inferior siguen al acento.
      colorScheme: ColorScheme.light(
        primary: AppAccent.primary,
        onPrimary: Colors.white,
        secondary: AppAccent.isViolet ? BrandColors.teal : BrandColors.violet,
        surface: Colors.white,
        onSurface: BrandColors.ink,
        surfaceContainerHighest: BrandColors.cardGray,
        // Rojo Cardinal de Duolingo (§2): #FF4B4B, no #EF4444.
        error: Color(0xFFFF4B4B),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: BrandColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: BrandColors.ink,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 0,
        // SIN resaltado detrás del tab activo: el tab activo se
        // distingue SOLO por el color del icono y de la etiqueta
        // (corrección de Kristian 2026-11-12; antes #CCFBF1).
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppAccent.primary
                : const Color(0xFFAFAFAF),
            size: 28,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? AppAccent.primary
                : const Color(0xFFAFAFAF),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFE5E5E5), width: 2),
        ),
      ),

      // Hojas inferiores bien redondeadas (pulido 7.7): radio
      // superior 24, mismo color de superficie que las tarjetas.
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      // Las líneas divisorias NO son negras: gris muy claro.
      // (El Divider por defecto usa colorScheme.outline, que en los
      // previews salía negro puro: esa era una de las "líneas negras".)
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE5E5E5),
        thickness: 1,
      ),
      // Barra de desplazamiento BONITA y siempre visible (Zona F,
      // corrección 2026-11-12): thumb del color del acento,
      // redondeado y fino, en todas las pantallas con scroll.
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(AppAccent.primary),
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(8),
        thumbVisibility: WidgetStateProperty.all(true),
        trackVisibility: WidgetStateProperty.all(false),
        crossAxisMargin: 2,
        minThumbLength: 48,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Colors.white,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: BrandColors.ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 16,
          height: 1.45,
          color: BrandColors.ink,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppAccent.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppAccent.primary.withValues(alpha: 0.40),
          elevation: 2,
          shadowColor: AppAccent.primaryDark,
          surfaceTintColor: Colors.transparent,
          shape: DuoPillBorder(edgeColor: AppAccent.primaryDark),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppAccent.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppAccent.primary.withValues(alpha: 0.40),
          elevation: 2,
          shadowColor: AppAccent.primaryDark,
          surfaceTintColor: Colors.transparent,
          shape: DuoPillBorder(edgeColor: AppAccent.primaryDark),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppAccent.primary,
          backgroundColor: Colors.white,
          side: BorderSide(color: AppAccent.primary, width: 2),
          shape: DuoPillBorder(
              edgeColor: AppAccent.primary.withValues(alpha: 0.30)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppAccent.primary,
          textStyle: const TextStyle(
              fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      // Interruptor teal (sistema Quemia): sin esto sale violeta,
      // el color por defecto de Material 3.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppAccent.primary
                : Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppAccent.primary.withValues(alpha: 0.45)
                : Colors.black.withValues(alpha: 0.12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        // Campo §1.6 (rediseño Duolingo 7.0, Zona A): borde 2 pt
        // #E5E5E5 por defecto (no teal); al enfocar, #84D8FF;
        // altura mínima 56 pt. Sin sombra.
        constraints: const BoxConstraints(minHeight: 56),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Color(0xFFE5E5E5),
            width: 2,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Color(0xFFE5E5E5),
            width: 2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          borderSide: const BorderSide(color: Color(0xFF84D8FF), width: 2),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: BrandColors.ink,
        contentTextStyle:
            TextStyle(fontFamily: 'Nunito', color: Colors.white, fontSize: 15),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppAccent.primary,
        linearTrackColor: BrandColors.cardGray,
      ),
      textTheme: const TextTheme(
        bodyMedium:
            TextStyle(fontSize: 16, height: 1.45, color: BrandColors.ink),
        bodyLarge:
            TextStyle(fontSize: 17, height: 1.45, color: BrandColors.ink),
        titleMedium: TextStyle(
            fontSize: 18, fontWeight: FontWeight.w700, color: BrandColors.ink),
        titleLarge: TextStyle(
            fontSize: 22, fontWeight: FontWeight.w800, color: BrandColors.ink),
        headlineSmall: TextStyle(
            fontSize: 24, fontWeight: FontWeight.w800, color: BrandColors.ink),
      ).apply(fontFamily: 'Nunito'),
    );
  }

  Future<void> _toggleTheme() async {
    final next = !_isDark;
    setState(() => _isDark = next);
    await UserPrefs.saveDarkMode(next);
  }

  void _reloadApp() {
    setState(() => _reloadToken++);
  }

  @override
  Widget build(BuildContext context) {
    // Al cambiar el idioma, AppLang.notifier avisa y se reconstruye toda
    // la app con los textos nuevos, sin reiniciar. Igual con el acento
    // (Verde/Violeta, fix2 item 12): themeAccentNotifier avisa y el
    // tema claro cambia de color principal en el acto.
    return ValueListenableBuilder<String>(
      valueListenable: UserPrefs.themeAccentNotifier,
      builder: (context, accent, _) => ValueListenableBuilder<String>(
        valueListenable: AppLang.notifier,
        builder: (context, lang, _) => MaterialApp(
          title: 'Quemia',
          debugShowCheckedModeBanner: false,
          theme: _lightTheme(),
          darkTheme: _darkTheme(),
          themeMode: _themeMode,
          // Tamaño de letra fijo al de diseño (2026-12-02, Kristian:
          // «¿por qué la siento más grande? Todo más grande»): Quemia
          // seguía el tamaño de letra del sistema SIN límite, así que
          // con la letra del teléfono en grande TODO crecía (textos,
          // píldoras, leyenda) y las cosas se encimaban. Ahora la
          // letra se queda en el tamaño con el que se diseñó (1,0),
          // sin importar el ajuste del teléfono.
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.0,
            child: child ?? const SizedBox.shrink(),
          ),
          // Sin barra de desplazamiento global (corrección
          // 2026-11-12, Kristian): la barra bonita SOLO va en
          // las pantallas de estudio (detalle de tema, glosario,
          // cuaderno, vía QuemiaScrollBehavior). En las pantallas
          // principales no hay barra.
          home: _showSplash
              ? SplashScreen(
                  onDone: () => setState(() => _showSplash = false),
                )
              : _banned
                  ? const BannedScreen()
                  : RemoteTuning.maintenanceMode
                      ? MaintenanceScreen(
                          message: RemoteTuning.maintenanceMessage,
                          onRetry: _retryMaintenance,
                        )
                      : _onboardingDone
                          ? KeyedSubtree(
                              key: ValueKey('home-$_reloadToken'),
                              child: HomeScreen(
                                isDark: _isDark,
                                onToggleTheme: _toggleTheme,
                                onTrackChanged: _reloadApp,
                              ),
                            )
                          : OnboardingScreen(
                              onFinished: () =>
                                  setState(() => _onboardingDone = true),
                            ),
        ),
      ),
    );
  }
}

/// Barra de desplazamiento bonita: vive en
/// lib/widgets/quemia_scrollbar.dart y SOLO la usan las
/// pantallas de estudio (detalle de tema, glosario,
/// cuaderno). En las pantallas principales no hay barra
/// (corrección 2026-11-12, Kristian).

/// Botón de perfil en la AppBar (2026-11-17, Kristian): el más
/// llamativo de la barra. Círculo de 40 dp con la foto del
/// usuario (avatar equipado ya descargado, o la cara por defecto
/// según el género) y anillo de 2 pt del acento. Escucha el
/// notifier del avatar equipado, así repinta al instante al
/// equipar otro sin volver a entrar. Abre Cuenta.
class _TopBarProfileButton extends StatefulWidget {
  const _TopBarProfileButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<_TopBarProfileButton> createState() => _TopBarProfileButtonState();
}

class _TopBarProfileButtonState extends State<_TopBarProfileButton> {
  File? _remoteFile;

  @override
  void initState() {
    super.initState();
    SocialService.equippedAvatarIdNotifier.addListener(_resolve);
    _resolve();
  }

  Future<void> _resolve() async {
    final url = SocialService.equippedAvatarImageUrl;
    File? file;
    if (url != null && url.isNotEmpty) {
      file = await ShopImageCache.ensureCached(url);
    }
    if (!mounted) return;
    setState(() => _remoteFile = file);
  }

  @override
  void dispose() {
    SocialService.equippedAvatarIdNotifier.removeListener(_resolve);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: widget.onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppAccent.primary, width: 2),
          ),
          alignment: Alignment.center,
          child: SocialAvatar(
            username: UserPrefs.userName,
            avatarAsset: SocialService.displayAvatarAssetForGender(
              UserPrefs.userGender,
            ),
            avatarImageFile: _remoteFile,
            size: 36,
          ),
        ),
      ),
    );
  }
}

/// Separación IGUAL entre los controles de la AppBar (fix4,
/// punto 9): vidas y campana. Cada control lleva este padding a
/// ambos lados, así que el hueco entre dos controles es siempre
/// 2 × _kTopBarGap (12 px) y no depende del icono que lleve cada
/// uno: antes los dos chips llevaban Padding(right: 2) y la
/// campana era un IconButton con su propio inset de 12 px, así que
/// los huecos se veían distintos. El botón de perfil lleva su
/// propio padding (6 a la izquierda, 10 a la derecha).
const double _kTopBarGap = 6.0;

/// Campana de notificaciones en la AppBar (fix4, puntos 8 y 9):
/// PÍLDORA teal oscura (Zona F, corrección 2026-11-12, imagen de
/// Kristian): fondo #134E4A, campana en menta #2DD4BF, icono de
/// 20 px. Lleva el numerito rojo de no leídos de la bandeja (como
/// Facebook) solapado arriba a la derecha de la píldora; sin no
/// leídos, no hay numerito. Abre la bandeja de Notificaciones (ya
/// no Recordatorios).
class _NotificationBell extends StatelessWidget {
  const _NotificationBell({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<List<InboxEntry>>(
      valueListenable: NotificationInbox.entriesNotifier,
      builder: (context, entries, _) {
        final unread = entries.where((e) => !e.read).length;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Tooltip(
                  message: tr('inboxTitle'),
                  child: Container(
                    // Píldora teal oscura con la campana dentro
                    // (imagen de Kristian): fondo #134E4A, campana
                    // en menta. Altura fija kTopBarPillHeight (36):
                    // la campana, sin número, quedaba 6 dp más baja
                    // que vidas y repaso (30 dp) y se veía más
                    // pequeña; el padding horizontal 18 iguala el
                    // ancho, la altura fija iguala el alto
                    // (corrección 2026-11-12, el alto, no el ancho).
                    decoration: BoxDecoration(
                      color: AppAccent.pillDarkBackground,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    height: kTopBarPillHeight,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                    child: LucideIcon(LucideIcons.bell,
                        size: 20,
                        color: AppAccent.pillDarkForeground,
                        threeD: true),
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    top: -5,
                    right: -5,
                    child: Container(
                      key: const Key('inboxBadge'),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        // Rojo Cardinal de Duolingo (§2): #FF4B4B.
                        color: const Color(0xFFFF4B4B),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: scheme.surface,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        unread > 9 ? '9+' : '$unread',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.isDark,
    required this.onToggleTheme,
    required this.onTrackChanged,
  });
  final bool isDark;
  final VoidCallback onToggleTheme;
  final VoidCallback onTrackChanged;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Ronda #8 (Quemia 6.5): Niveles es el centro de la barra (índice
  // 2 en el orden nuevo: Aprender, Resolver, Niveles, Tabla,
  // Cuenta — 7.3: Aprender primero), así que la app arranca en
  // Niveles, como siempre.
  int _index = 2;

  /// ¿Hay una sesión de juego en curso (quiz de nivel, repaso o
  /// examen mixto en línea)? Mientras la hay, la barra de arriba,
  /// el menú y la barra inferior se OCULTAN: la única salida es el
  /// botón Salir del quiz (fix2, ronda 2). Lo avisa PracticarScreen.
  bool _inSession = false;

  /// ¿Está abierto el menú hamburguesa? Lo sigue `onDrawerChanged`
  /// del Scaffold (ronda 7.2, Zona C): con el menú abierto, el
  /// contenido se ve con blur real + velo oscuro estilo
  /// "liquid glass"; el drawer en sí queda nítido por encima.
  /// Seguimiento 7.2: el blur cubre TODA la pantalla (AppBar +
  /// body + barra inferior), no solo el body.
  bool _drawerOpen = false;

  /// Overlay de blur "liquid glass" del menú abierto (ronda 7.2,
  /// Zona C; corrección 2026-11-13: UNA sola capa a pantalla
  /// completa por encima de la barra, el cuerpo y la barra
  /// inferior): blur real (sigma 10) + velo negro 35 % con
  /// entrada/salida animada (~250 ms). NO es el cuadrado gris plano
  /// que Kristian rechazó: el fondo se sigue viendo, difuminado. El
  /// drawer se pinta POR ENCIMA de este overlay (es del Scaffold),
  /// así que el menú queda nítido y opaco. IgnorePointer: los toques
  /// pasan al Scaffold, que cierra el menú al tocar fuera como
  /// siempre.
  Widget _drawerBlurOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: _drawerOpen ? 1 : 0),
          duration: const Duration(milliseconds: 250),
          builder: (context, t, child) {
            if (t == 0) return const SizedBox.shrink();
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10 * t, sigmaY: 10 * t),
              child: Container(
                color: Colors.black.withValues(alpha: 0.35 * t),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    // Premium REAL: escucha en vivo el vencimiento, la
    // solicitud de pago y settings/app (precios/tarjeta).
    PremiumService.instance.start();
    PremiumService.paywallRequested.addListener(_onPaywallRequested);
    // Fin de la prueba (Kristian 2026-11-16): cuando la prueba se
    // acaba con la app abierta, el notifier cambia a false y sale
    // la pantalla "Se acabó tu prueba" (si no está en mitad de un
    // quiz: eso lo mira _maybeShowTrialEnded).
    TrialService.trialNotifier.addListener(_onTrialChanged);
    // Cerrar sesión (Kristian 2026-11-16): al cambiar la sesión
    // (salir o vincular) el shell se repinta como invitado o con
    // sesión, sin reabrir la app.
    AuthService.authVersion.addListener(_onAuthChanged);
    // Tocar una notificación (o su acción "Repasar ahora") pide el
    // repaso de errores aunque la app ya estuviera abierta (fix3,
    // punto 9): sin este aviso, Niveles ya montada no volvería a
    // mirar el flag.
    NavRequests.reviewRequested.addListener(_onNotificationReviewRequest);
    // Push FCM (7.1): tocar un aviso con la app ya abierta pide la
    // pantalla que toca (Amigos, Soporte o la bandeja).
    NavRequests.pushRequested.addListener(_onPushRequest);
    // Recordatorio de actualización e instalación del APK (fix3,
    // punto 20): tocar esas notificaciones con la app ya abierta
    // pide el diálogo o la instalación, igual que el repaso.
    NavRequests.updateRequested.addListener(_onNotificationUpdateRequest);
    NavRequests.installRequested.addListener(_onNotificationInstallRequest);
    // Recordatorio de contraseña (Kristian 2026-11-15): si la cuenta
    // es de Google y aún no tiene contraseña, programa UN aviso único
    // (~1 h después de abrir la app). También reprograma tras un
    // reinicio o tras apagar los recordatorios (que borran todo lo
    // programado).
    unawaited(NotificationService.schedulePasswordReminder());
    // Tras el primer frame: el diálogo de actualización si la app
    // se abrió desde su recordatorio, y si no, la comprobación
    // normal vía GitHub (fix3, punto 20). La pantalla pedida por
    // un push (app cerrada) va primero: el usuario tocó ese aviso.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final pushKey = NavRequests.takePendingPushScreen();
      if (pushKey != null) {
        // La app se abrió desde una notificación: el destino va
        // limpio, sin diálogos encima (auditoría 2026-11-17: antes
        // se abría Amigos y encima saltaban el diálogo de
        // actualización y «Se acabó tu prueba»). La actualización y
        // el fin de la prueba salen en el próximo arranque: no se
        // consumen aquí, así que no se pierden.
        _openScreenKey(pushKey);
      } else {
        if (NavRequests.showUpdateDialog) {
          NavRequests.showUpdateDialog = false;
          await UpdateCheckService.showPendingUpdateDialog(context);
          return;
        }
        await UpdateCheckService.checkForUpdate(context);
        if (!mounted) return;
      }
      // Logros nuevos y aviso de racha en la bandeja (fix4, punto 8).
      await NotificationInbox.syncDaily(_trackTopics);
      // Cuenta atrás en vivo de la racha (Kristian 2026-11-16):
      // si la racha está en juego y ya es la hora del recordatorio,
      // sale ahora con el tic-tac hasta medianoche; si aún no es la
      // hora, se programa sola.
      unawaited(NotificationService.syncLiveCountdown());
      // Fin de la prueba (Kristian 2026-11-16): al abrir la app
      // con la prueba ya vencida sale UNA vez la pantalla "Se
      // acabó tu prueba" (al final del arranque, para no pelearse
      // con el diálogo de actualización ni con la pantalla del
      // push).
      if (pushKey == null) _maybeShowTrialEnded();
    });
  }

  /// La prueba se acaba con la app abierta: el notifier cambia y
  /// sale la pantalla (si no hay un quiz en curso).
  void _onTrialChanged() {
    if (!TrialService.trialNotifier.value) _maybeShowTrialEnded();
  }

  /// La sesión cambió (cerrar sesión o vincular): repintar el
  /// shell con la sesión actual (menú, barra, candados).
  void _onAuthChanged() {
    if (!mounted) return;
    setState(() {});
  }

  /// ¿Toca enseñar la pantalla "Se acabó tu prueba"? Ver
  /// shouldShowTrialEnded(): prueba que existió y terminó, sin
  /// Premium pagado y sin haberla enseñado ya. En mitad de un
  /// quiz no se interrumpe: sale al abrir la app la próxima vez
  /// (el flag no se marca y el arranque la vuelve a pedir).
  void _maybeShowTrialEnded() {
    if (!mounted || _inSession) return;
    if (!shouldShowTrialEnded(
      hadTrial: TrialService.instance.hadTrial,
      trialActiveNow: TrialService.isTrialActiveNow,
      hasPaidPremium: PremiumService.hasPaidPremium,
      alreadyShown: UserPrefs.trialEndedShown,
    )) {
      return;
    }
    unawaited(UserPrefs.saveTrialEndedShown());
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const TrialEndedScreen(),
      ),
    );
  }

  @override
  void dispose() {
    PremiumService.paywallRequested.removeListener(_onPaywallRequested);
    TrialService.trialNotifier.removeListener(_onTrialChanged);
    AuthService.authVersion.removeListener(_onAuthChanged);
    PremiumService.instance.stop();
    NavRequests.reviewRequested.removeListener(_onNotificationReviewRequest);
    NavRequests.pushRequested.removeListener(_onPushRequest);
    NavRequests.updateRequested.removeListener(_onNotificationUpdateRequest);
    NavRequests.installRequested.removeListener(_onNotificationInstallRequest);
    super.dispose();
  }

  /// ¿Está abierto el paywall? (para no apilarlo dos veces si dos
  /// entradas piden abrirlo a la vez).
  bool _paywallOpen = false;

  /// Un candado o la fila Premium de Cuenta pidieron el paywall.
  void _onPaywallRequested() {
    if (!mounted) return;
    _openPaywall();
  }

  /// Abre el paywall Premium. TODAS las entradas (barra
  /// de candado, repaso de Mis errores, fila Premium de Cuenta)
  /// llegan aquí: no hay otro push de PremiumPaywallScreen en
  /// toda la app — esta es la ÚNICA puerta.
  ///
  /// Cambio 6 + v4 (2026-11-15): Premium exige iniciar sesión. Sin
  /// sesión (invitado) NO se abre el paywall: primero la PÁGINA DE
  /// ELECCIÓN (PremiumSignInChoiceScreen: por correo o con Google)
  /// y solo si ahí inicia sesión se abre el paywall. Si cancela,
  /// no se abre nada.
  ///
  /// POR QUÉ la elección y no el popup directo (defecto grave de
  /// v3, verificado en vivo 2026-11-15 20:18-20:22): la puerta
  /// anterior llamaba a linkWithGoogle() directamente, y su popup
  /// en web puede completarse SOLO con la sesión de Google ya
  /// guardada en ese navegador (perfil compartido de la nube: el
  /// popup se abre y se cierra sin que nadie elija nada, y
  /// linkWithGoogle devuelve true). El invitado llegaba al paywall
  /// sin haber elegido nada (el enlace sube authVersion y pone
  /// isGoogleLinked en true). Con la página de elección el inicio
  /// es EXPLÍCITO. Además, antes de abrir el paywall se
  /// RE-CHEQUEA la sesión EN VIVO (PremiumService.isSignedIn): el
  /// paywall NUNCA se abre para un invitado, aunque la página
  /// devolviera true por error. Con sesión (Google o correo) el
  /// flujo sigue normal. La sesión NO se pide al entrar a
  /// Aprender/Resolver/Temas/Mis errores: el invitado sigue viendo
  /// el contenido desvanecido.
  Future<void> _openPaywall() async {
    if (!mounted || _paywallOpen) return;
    _paywallOpen = true;
    try {
      if (!PremiumService.isSignedIn) {
        final signedIn = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => const PremiumSignInChoiceScreen(),
          ),
        );
        if (!mounted) return;
        // Re-chequeo en vivo: nunca abrir el paywall para un
        // invitado. Repintar el shell con la sesión actual (si
        // canceló, todo sigue como estaba).
        if (signedIn != true || !PremiumService.isSignedIn) {
          setState(() {});
          return;
        }
        // La sesión cambió: repintar el shell antes de abrir el
        // paywall.
        setState(() {});
      }
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PremiumPaywallScreen()),
      );
    } finally {
      _paywallOpen = false;
    }
  }

  /// Repaso pedido por una notificación: ir a Niveles y arrancar el
  /// repaso de errores. Si hay una sesión en curso, la petición queda
  /// guardada (NavRequests.startReview) y Niveles la consume al
  /// terminar la sesión.
  void _onNotificationReviewRequest() {
    if (_inSession) return;
    if (!mounted) return;
    _goToTab(2, startReview: true);
  }

  /// Push FCM tocado con la app ya abierta: ir a la pantalla que
  /// toca (Amigos, Soporte o la bandeja). Igual que el repaso: un
  /// toque explícito del usuario, así que navega aunque haya una
  /// sesión de juego en curso (queda debajo, en la pila).
  void _onPushRequest() {
    final key = NavRequests.takePendingPushScreen();
    if (key == null || !mounted) return;
    _openScreenKey(key);
  }

  /// Recordatorio de actualización tocado (fix3, punto 20): la app
  /// se abre y sale el diálogo de actualización (con los datos
  /// guardados al programar el recordatorio, incluso sin internet).
  void _onNotificationUpdateRequest() {
    if (!mounted) return;
    NavRequests.showUpdateDialog = false;
    UpdateCheckService.showPendingUpdateDialog(context);
  }

  /// "Descarga completa" o su acción "Instalar" (fix3, punto 20):
  /// instala el APK ya descargado (o avisa si falta el permiso de
  /// "Instalar apps desconocidas").
  void _onNotificationInstallRequest() {
    if (!mounted) return;
    UpdateCheckService.installDownloadedApk(context);
  }

  // La primera pantalla es el camino de niveles (Niveles), como en
  // Duolingo; Resolver queda como una opción más. Niveles lleva la
  // pista como clave: al cambiar de versión se crea de nuevo.
  // La quinta pestaña es Cuenta (v6): Tips se mudó a Aprender.
  // Ronda #8 (Quemia 6.5): orden nuevo de la barra inferior,
  // con Niveles en el centro (índice 2): Resolver, Aprender,
  // Niveles, Tabla, Cuenta.
  // Quemia 7.3 (Kristian): Aprender PRIMERO y Resolver después:
  // Aprender, Resolver, Niveles, Tabla, Online (2026-11-17,
  // reorganización: la pestaña 4 ya NO es Cuenta — es Online, el
  // mundito con todo lo online. Cuenta se abre con el botón de
  // perfil de la barra de arriba, como pantalla aparte
  // (AccountProfilePage, ruta propia, sin barra de abajo ni
  // barra de corazones).
  List<Widget> get _pages => [
        const AprenderScreen(),
        const ResolverScreen(),
        PracticarScreen(
            key: ValueKey(ProgressService.track),
            onOpenScreen: _openScreenKey,
            onSessionChanged: (inSession) {
              if (_inSession != inSession) {
                setState(() => _inSession = inSession);
                // Al terminar una sesión (lección hecha) la racha ya
                // está a salvo: la cuenta atrás en vivo se quita.
                if (!inSession) {
                  unawaited(NotificationService.syncLiveCountdown());
                }
              }
            }),
        const TablaScreen(),
        OnlineScreen(onOpenScreen: _openScreenKey),
      ];

  /// Abre Cuenta como PANTALLA APARTE (perfil estilo Duolingo,
  /// Kristian 2026-11-16): ruta propia encima del shell, sin la
  /// barra de abajo ni la barra de corazones. Se vuelve con la X
  /// de la pantalla o con el atrás del teléfono. La pestaña de
  /// debajo queda como estaba (al volver se ve la pestaña de
  /// antes).
  void _openAccount() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountProfilePage(
          onOpenScreen: _openScreenKey,
          onShowAbout: () => _showAbout(context),
          onShowShareApp: () => _showShareApp(context),
          trackTopics: _trackTopics,
        ),
      ),
    );
  }

  /// Temas de la pista actual, en orden (para Mis estadísticas).
  List<String> get _trackTopics =>
      ProgressService.track == ProgressService.trackBach
          ? bachTopics
          : uniTopics;

  /// Ir a una pestaña, con una petición opcional para la pantalla
  /// destino (abrir un solucionador, empezar el repaso, filtrar Tabla).
  void _goToTab(
    int i, {
    String? openSolver,
    bool startReview = false,
    String? tableQuery,
    int? tableTab,
    String? levelsTopic,
  }) {
    if (openSolver != null) NavRequests.openSolverTitle = openSolver;
    if (startReview) NavRequests.startReview = true;
    if (tableQuery != null) NavRequests.tableQuery = tableQuery;
    if (tableTab != null) NavRequests.tableTab = tableTab;
    if (levelsTopic != null) NavRequests.levelsTopic = levelsTopic;
    setState(() => _index = i);
  }

  /// Abre una pantalla del menú o de la búsqueda por su clave.
  /// LÓGICA (Kristian 2026-11-16: a un invitado no le sale lo de
  /// buscar otra gente, así que no puede seguir a nadie): las
  /// pantallas de gente — Amigos, Tabla de posiciones, Torneos —
  /// NO se abren sin sesión, por ningún camino (fila de Cuenta,
  /// menú, notificación o push). Las entradas visibles ya se
  /// esconden; esto es el cierre por si llega una ruta vieja.
  void _openScreenKey(String key) {
    if ((key == 'friends' ||
            key == 'leaderboard' ||
            key == 'tournaments') &&
        !AuthService.isGoogleLinked &&
        !AuthService.isEmailLinked) {
      // Revisión 2026-11-17: antes no pasaba NADA (el invitado
      // tocaba Amigos/Tabla/Torneos desde la búsqueda o una
      // notificación y la pantalla no se abría ni decía por qué).
      // Ahora se le ofrece iniciar sesión, igual que la tarjeta
      // de invitado de Online (OnboardingScreen desde Cuenta).
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OnboardingScreen(
            fromAccount: true,
            onFinished: () => Navigator.of(context).pop(),
            onCancel: () => Navigator.of(context).pop(),
          ),
        ),
      );
      return;
    }
    Widget? page;
    switch (key) {
      case 'branches':
        page = const BranchesScreen();
      case 'lab':
        page = const LabScreen();
      case 'stats':
        page = StatsScreen(trackTopics: _trackTopics);
      case 'timed':
        page = const TimedExamScreen();
      case 'leaderboard':
        page = const LeaderboardScreen();
      // Quemia 7.0: social (amigos, torneos, tienda, grupos).
      case 'friends':
        page = const FriendsScreen();
      case 'tournaments':
        page = const TournamentsScreen();
      case 'shop':
        page = const ShopScreen();
      // Referidos (7.3): invita con tu código y los dos ganan
      // puntos. Va justo después de la Tienda: los premios de
      // los hitos son artículos de la tienda.
      case 'referrals':
        page = const ReferralsScreen();
      // Canjear código (7.6, Kristian): apartado SEPARADO en
      // Cuenta, como en la app de Muse. Abre directo las 6
      // casillas (RedeemCodeScreen), sin pasar por Referidos.
      case 'redeem':
        page = const RedeemCodeScreen();
      // Ajustes (7.1, Zona H): última fila de Cuenta; abre su
      // propia pantalla con Tema, Recordatorios, Notificaciones,
      // Cómo se juega, Buscar actualización, Idioma, Cambiar
      // versión, Favoritos y Compartir progreso.
      case 'settings':
        page = SettingsScreen(onOpenScreen: _openScreenKey);
      // Avatar editable (7.1, alcance 9): el círculo grande de
      // la cabecera de Cuenta abre la galería.
      case 'avatar':
        page = AvatarEditorScreen(onOpenScreen: _openScreenKey);
      case 'glossary':
        page = const GlossaryScreen();
      case 'compare':
        page = const CompareScreen();
      case 'notes':
        page = const NotesScreen();
      case 'tables':
        page = const ReferenceTablesScreen();
      case 'formulas':
        page = const FormulaScreen();
      case 'constants':
        page = const ConstantsScreen();
      case 'favorites':
        page = const FavoritesScreen();
      case 'reminder':
        page = const ReminderScreen();
      case 'notifications':
        page = NotificationsScreen(onOpenScreen: _openScreenKey);
      case 'language':
        page = const LanguageScreen();
      case 'tableQuiz':
        page = const TableQuizScreen();
      case 'labSim':
        page = const LabSimScreen();
      case 'theme':
        page = const ThemeScreen();
      case 'howToPlay':
        // "¿Cómo se juega?" como pantalla completa (fix5, punto 1):
        // se abre desde la fila de Cuenta.
        page = const HowToPlayScreen();
      case 'tips':
        page = const TipsScreen();
      case 'review':
        _goToTab(2, startReview: true);
        return;
      case 'account':
        // Cuenta como pantalla aparte (perfil estilo Duolingo,
        // Kristian 2026-11-16): la abre el recordatorio de
        // contraseña de la cuenta de Google y la búsqueda.
        _openAccount();
        return;
      case 'about':
        // Acerca de Quemia: vive en Ajustes (sección Soporte).
        _showAbout(context);
        return;
      case 'shareApp':
        // Compartir la app: vive en Ajustes (sección Soporte).
        _showShareApp(context);
        return;
    }
    if (page != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => page!),
      );
    }
  }

  /// Lo que pasa al tocar un resultado de la búsqueda.
  void _onEntryTap(SearchEntry entry) {
    switch (entry.kind) {
      case 'topic':
        final topic = findTopic(entry.target);
        if (topic != null) {
          // Como los demás casos: cerrar la búsqueda antes de
          // abrir el detalle (auditoría 2026-11-17: sin el pop, el
          // atrás del detalle volvía a la búsqueda).
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => TopicDetailScreen(topic: topic)),
          );
        }
      case 'levels':
        Navigator.of(context).pop();
        _goToTab(2, levelsTopic: entry.target);
      case 'solver':
        Navigator.of(context).pop();
        _goToTab(1, openSolver: entry.target);
      case 'element':
        final z = int.tryParse(entry.target) ?? 0;
        final element =
            allElements.where((e) => e.atomicNumber == z).firstOrNull;
        if (element != null) {
          // Igual que 'topic': cerrar la búsqueda antes de abrir
          // la hoja (auditoría 2026-11-17).
          Navigator.of(context).pop();
          showElementSheet(context, element);
        }
      case 'formula':
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const FormulaScreen()),
        );
      case 'glossary':
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => GlossaryScreen(initialQuery: entry.target)),
        );
      case 'screen':
        Navigator.of(context).pop();
        _openScreenKey(entry.target);
    }
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SearchScreen(onEntryTap: _onEntryTap),
      ),
    );
  }

  /// Compartir la app (Quemia 7.1, Zona H): abre DIRECTO la hoja
  /// nativa del sistema (la de la captura: contactos y apps),
  /// sin diálogo ni pantalla intermedia con el enlace. El texto
  /// es la invitación a la app con la página
  /// https://quemia-8410a.web.app (la misma de la bio de
  /// Instagram; no tiene botón de descarga, así que compartirla
  /// no filtra el APK). share_plus ya era dependencia (la usa
  /// también el compartir del progreso como imagen).
  Future<void> _showShareApp(BuildContext context) async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'Descarga Quemia, la app de química pura: $kShareUrl',
      ),
    );
  }

  /// Teléfono para mostrar: +5356519431 (o '+53 5 9999999' con
  /// espacios) → +53 56519431, como antes; otros formatos, tal cual.
  String _formatSupportPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[\s-]'), '');
    final m = RegExp(r'^\+53(\d{8})$').firstMatch(digits);
    return m == null ? raw.trim() : '+53 ${m.group(1)}';
  }

  /// Hoja "Acerca de Melli-Qui" con el número de soporte. El teléfono
  /// es el número REMOTO (por defecto +5356519431), que el creador
  /// cambia desde la app de Administrador (ajustes remotos,
  /// 'supportNumber'); no es un número fijo en el código. El Soporte
  /// (mensajería) se eliminó en la 7.7: en Acerca de solo queda el
  /// número para contactar.
  Future<void> _showAbout(BuildContext context) async {
    var number = '+5356519431';
    try {
      final remote = await AnalyticsSync.fetchRemoteSettings();
      final remoteNumber = remote['supportNumber'];
      if (remoteNumber is String && remoteNumber.trim().isNotEmpty) {
        number = remoteNumber.trim();
      }
    } catch (_) {
      // Sin red: sigue el número por defecto.
    }
    if (!context.mounted) return;
    final display = _formatSupportPhone(number);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const BrandLogo(size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Quemia',
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      Text(tr('appSubtitle')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              tr('aboutBody'),
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 16),
            Text('${tr('creatorWord')}: CraigKamer',
                style: const TextStyle(fontSize: 16)),
            Text('${tr('phoneWord')}: $display',
                style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: number));
                  if (!context.mounted) return;
                  Navigator.of(sheetContext).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(tr('phoneCopied'))),
                  );
                },
                icon: const LucideIcon(LucideIcons.copy),
                label: Text(tr('copyPhone')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Una fila del menú de hamburguesa: solo abre su pantalla. Nada de
  /// listas sueltas dentro del menú: cada cosa tiene su pantalla propia.
  /// Rediseño Duolingo (§3.15, Zona A): fila PLANA, sin tarjeta —
  /// el icono va en un círculo tintado (sin 3D ni degradado), el
  /// título es 17 pt peso 700 #4B4B4B, el subtítulo 15 pt #777777
  /// (se envuelve en tantas líneas como necesite, sin ellipsis) y
  /// el chevron es gris #AFAFAF. En oscuro los textos siguen el
  /// tema (onSurface / onSurfaceVariant).
  /// Sigue siendo un ListTile, para que el cableado de navegación y los
  /// tests que invocan su onTap no cambien.
  Widget _drawerItem({
    required LucideIconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = widget.isDark;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      // Tres líneas de alto cuando hay subtítulo: así un subtítulo de
      // dos líneas (p. ej. el del simulador) cabe sin recortarse.
      isThreeLine: subtitle != null,
      // Icono en círculo tintado, PLANO (sin threeD, sin degradado).
      // La flecha de la derecha sigue plana (es solo una pista).
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.primary.withValues(alpha: 0.12),
        ),
        alignment: Alignment.center,
        child: LucideIcon(icon, size: 22, color: scheme.primary),
      ),
      title: Text(title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: isDark ? scheme.onSurface : const Color(0xFF4B4B4B),
          )),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              // Sin ellipsis ni límite de líneas: el texto completo
              // se ve, aunque ocupe dos líneas (el ListTile crece).
              softWrap: true,
              maxLines: null,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                color:
                    isDark ? scheme.onSurfaceVariant : const Color(0xFF777777),
              ),
            ),
      trailing: const LucideIcon(LucideIcons.chevronRight,
          size: 18, color: Color(0xFFAFAFAF)),
      onTap: () {
        SoundService.tap();
        Navigator.of(context).pop();
        onTap();
      },
    );
  }

  /// Título de una sección del menú (Practicar, Referencia...).
  /// Rediseño Duolingo (§3.15, Zona A): título 20 pt peso 800
  /// #4B4B4B (en oscuro, onSurface), sin barrita, con divisor
  /// #E5E5E5 (oscuro #37464F). El título SIGUE en mayúsculas
  /// (toUpperCase): los tests del menú lo exigen y es solo aspecto.
  Widget _drawerSection(String title) {
    final scheme = Theme.of(context).colorScheme;
    final dividerColor =
        widget.isDark ? const Color(0xFF37464F) : const Color(0xFFE5E5E5);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 8),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: widget.isDark ? scheme.onSurface : const Color(0xFF4B4B4B),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              height: 1,
              color: dividerColor,
            ),
          ),
        ],
      ),
    );
  }

  /// Filas del menú SIN tarjeta (rediseño Duolingo §3.15, Zona A):
  /// la tarjeta de sección (Material gris + radio 20 + borde) se
  /// borra — las filas van directamente sobre el fondo del drawer,
  /// separadas por un Divider de 1 pt #E5E5E5 (oscuro #37464F).
  /// El ListTile sigue pintando su splash sobre el Material del
  /// propio Drawer, así que no hace falta envolverlo.
  /// (La tarjeta se quitó también en los tests de aspecto del menú;
  /// la navegación y el orden no cambian.)
  Widget _drawerCard(List<Widget> items) {
    final dividerColor =
        widget.isDark ? const Color(0xFF37464F) : const Color(0xFFE5E5E5);
    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      if (i > 0) {
        children.add(Divider(
          height: 1,
          indent: 68,
          endIndent: 16,
          color: dividerColor,
        ));
      }
      children.add(items[i]);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// Barra superior (menú, vidas, repaso, campana). Vive en el
  /// cuerpo (no en el slot appBar del Scaffold) para que el
  /// difuminado del menú sea UNA sola capa de blur a pantalla
  /// completa por encima de la barra, el cuerpo y la barra
  /// inferior (corrección 2026-11-13, Kristian: un solo
  /// difuminado uniforme, sin costuras). El drawer sigue siendo
  /// del Scaffold y se pinta por encima, así que queda nítido.
  Widget _topBar() {
    return AppBar(
      leading: Builder(
        builder: (context) => IconButton(
          icon: const LucideIcon(LucideIcons.menu),
          tooltip: tr('menuWord'),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
      ),
      // Sin título de texto en la barra (fix3, punto 6,
      // ampliación): el nombre de la pantalla ("Niveles",
      // "Tabla"...) se recortaba ("Ni...") y ya está como
      // título grande dentro del contenido de cada pestaña.
      // La barra queda solo con sus controles: menú, vidas,
      // campana y perfil. El repaso de errores ya NO está aquí
      // (2026-11-17, Kristian): se entra desde las
      // notificaciones y desde la búsqueda.
      actions: [
        // Chip de vidas junto al saludo (corazón + número, fix 1):
        // siempre visible en las 5 pestañas. Se actualiza solo
        // cuando cambian las vidas, sin reconstruir la pantalla.
        // Separación igual entre los tres controles (fix4,
        // punto 9): cada uno lleva _kTopBarGap a ambos lados.
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _kTopBarGap),
            child: ValueListenableBuilder<bool>(
              valueListenable: PremiumService.paidPremiumNotifier,
              builder: (context, isPaidPremium, _) =>
                  ValueListenableBuilder<int>(
                valueListenable: ProgressService.livesNotifier,
                builder: (context, _, __) => LivesChip(
                  lives: ProgressService.instance.livesLeft,
                  // Corazones ilimitados (SOLO Premium PAGADO):
                  // '∞' en vez del conteo. La prueba
                  // de 3 días NO da ∞ (Kristian 2026-11-16).
                  unlimited: isPaidPremium,
                ),
              ),
            ),
          ),
        ),
        // Campana de notificaciones (fix4, punto 8): abre la
        // bandeja de Notificaciones (ya no Recordatorios).
        // Fondo transparente como el chip de vidas
        // (§3.9.5, Zona A), no píldora. Va a la derecha de las
        // vidas (2026-11-17, Kristian).
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _kTopBarGap),
            child: _NotificationBell(
              onTap: () => _openScreenKey('notifications'),
            ),
          ),
        ),
        // Botón de perfil (2026-11-17, Kristian): el más
        // llamativo de la barra — la foto del usuario (avatar
        // equipado o la cara por defecto) en un círculo de 40 dp
        // con anillo del acento, al final a la derecha. Abre
        // Cuenta, que ya no es pestaña de abajo. De invitado
        // sale la cara por defecto.
        Center(
          child: Padding(
            padding: const EdgeInsets.only(left: _kTopBarGap, right: 10),
            child: _TopBarProfileButton(
              key: const ValueKey('topBarProfileButton'),
              onTap: _openAccount,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Color de la pestaña seleccionada (fix2, items 8 y 12; fix4,
    // punto 2): en modo oscuro sigue al acento — menta con Verde,
    // violeta claro con Violeta. En claro, el color propio de cada
    // pestaña con el acento verde, o violeta para todas con el
    // acento violeta.
    // Ronda #8 (Quemia 6.5): la lista va en el orden NUEVO de la
    // barra (Aprender, Resolver, Niveles, Tabla, Online — 7.3:
    // Aprender primero; 2026-11-17 la 4 ya no es Cuenta sino
    // Online), así que cada pestaña conserva SU color de antes:
    // Aprender era la 2, Resolver la 1, Niveles la 0, Tabla la 3
    // y la 4 era Cuenta.
    const _navOldIndex = [2, 1, 0, 3, 4];
    final tabColors = List<Color>.generate(
      5,
      (i) => widget.isDark
          // En oscuro, el tinte claro del acento (auditoría 7.7:
          // AppAccent.primaryLight ya respeta el tema de tienda y
          // es idéntico a violeta claro/menta sin tema).
          ? AppAccent.primaryLight
          : AppAccent.tabColor(_navOldIndex[i]),
    );
    return PopScope(
      // Botón atrás: primero cierra lo abierto por dentro (quiz,
      // solucionador); si no hay nada, vuelve a Niveles; solo en
      // Niveles y sin nada abierto se sale de la app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (BackNav.handle()) return;
        if (_index != 2) {
          setState(() => _index = 2);
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        // Sin velo gris sobre la pantalla al abrir el menú
        // (corrección 2026-11-12, Kristian): el scrim oscuro
        // dejaba un cuadrado gris detrás del icono de Cuenta en
        // la franja que el menú no cubre. Sin scrim, la pantalla
        // de detrás se ve normal y el menú se distingue por su
        // propia sombra; tocar fuera sigue cerrándolo.
        // El difuminado al abrir el menú (ronda 7.2, Zona C) NO
        // es ese gris plano: es blur real + velo, pintado por el
        // overlay único a pantalla completa del body (ver
        // _drawerBlurOverlay). Por eso el scrim sigue en
        // transparente.
        drawerScrimColor: Colors.transparent,
        // Sigue si el menú está abierto o cerrado para el blur
        // del body: abrir/cerrar (gesto, tocar fuera, atrás)
        // lo maneja el Scaffold como siempre; esto solo avisa.
        onDrawerChanged: (open) {
          if (_drawerOpen != open) setState(() => _drawerOpen = open);
        },
        // Sin botón flotante de Soporte (fix2, ronda 2): el pill
        // verde tapaba contenido en Niveles y en Tabla. Soporte
        // vive ahora al pie del menú hamburguesa.
        // Menú hamburguesa: el organizador de la app. Cada fila abre su
        // propia pantalla; nada suelto ni repetido dentro del menú.
        // La barra de búsqueda va PRIMERA y FIJA (fix2, item 11): no
        // se desplaza con el resto del menú. Tocar abre la búsqueda.
        drawer: _inSession
            ? null
            : Drawer(
                // Fondo plano del drawer (rediseño Duolingo §3.15):
                // blanco en claro, superficie oscura en oscuro — las
                // filas van directamente sobre este fondo, sin tarjeta.
                backgroundColor: widget.isDark ? scheme.surface : Colors.white,
                child: SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: TextField(
                          readOnly: true,
                          showCursor: false,
                          onTap: () {
                            Navigator.of(context).pop();
                            _openSearch();
                          },
                          decoration: InputDecoration(
                            hintText: tr('searchWord'),
                            prefixIcon:
                                const LucideIcon(LucideIcons.search, size: 18),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                            // Campo §1.6: radio 16, borde 2 pt #E5E5E5
                            // en claro (#37464F en oscuro, auditoría
                            // 7.2); al enfocar, #84D8FF. Sin sombra. El
                            // padding vertical 16 (como el campo de
                            // Amigos) hace que la caja PINTADA mida
                            // ≥ 56 pt de alto (mínimo §1.6): el
                            // minHeight del tema solo agranda el
                            // hueco, no la caja visible.
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                  color: widget.isDark
                                      ? const Color(0xFF37464F)
                                      : const Color(0xFFE5E5E5),
                                  width: 2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                  color: widget.isDark
                                      ? const Color(0xFF37464F)
                                      : const Color(0xFFE5E5E5),
                                  width: 2),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                  color: Color(0xFF84D8FF), width: 2),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            // Cabecera del menú: altura LIBRE (fix2, auditoría).
                            // El DrawerHeader de Flutter tiene altura fija (160) y
                            // el subtítulo, si se parte en 2 líneas, lo desbordaba
                            // 11 px: con fuente grande o en otro idioma se cortaba
                            // el texto. Este Container crece con su contenido.
                            // Rediseño Duolingo (§3.15, Zona A): PLANO, sin
                            // degradado ni radios inferiores — fondo blanco
                            // (superficie oscura en oscuro). Se quedan el
                            // logo del anillo (56), "Quemia" 28 pt w800 y
                            // el subtítulo (alcance 10: sin gemelas aquí).
                            Container(
                              width: double.infinity,
                              color: scheme.surface,
                              padding:
                                  const EdgeInsets.fromLTRB(20, 20, 20, 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Alcance 10 (7.1): el logo del
                                  // ANILLO (el icono actual de la
                                  // app, teal sobre blanco), no la
                                  // pastilla marrón de las gemelas.
                                  // Cuadrado 56x56 con radio 14.
                                  // (Kristian, 2026-11-13, menú
                                  // oscuro: el icono con fondo
                                  // blanco se veía como un cuadro
                                  // blanco en oscuro; en oscuro va
                                  // el anillo transparente, como en
                                  // el splash.)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.asset(
                                      scheme.brightness == Brightness.dark
                                          ? 'assets/ring_logo.png'
                                          : 'assets/app_icon.png',
                                      width: 56,
                                      height: 56,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  const Text('Quemia',
                                      style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.5)),
                                  const SizedBox(height: 4),
                                  Text(
                                    tr('appSubtitle'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.3,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            _drawerCard([
                              _drawerItem(
                                icon: LucideIcons.network,
                                title: tr('menuBranches'),
                                subtitle:
                                    'Orgánica, Inorgánica, Analítica, Química física',
                                onTap: () => _openScreenKey('branches'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.dna,
                                title: tr('menuLab'),
                                subtitle: 'Seguridad, cuestionario y simulador',
                                onTap: () => _openScreenKey('lab'),
                              ),
                            ]),
                            // Fix4, punto 12: el simulador SÍ va como
                            // entrada aparte en el menú, en Referencia
                            // (Kristian lo pidió así: acceso directo al
                            // simulador, además de la tarjeta de
                            // Laboratorio). La decisión fix3 de no
                            // duplicarlo queda sustituida por esta.
                            _drawerSection(tr('drawerPractice')),
                            _drawerCard([
                              _drawerItem(
                                icon: LucideIcons.timer,
                                title: tr('timedTitle'),
                                subtitle: tr('timedSub'),
                                onTap: () => _openScreenKey('timed'),
                              ),
                              // Tabla, Amigos, Torneos y Referidos ya
                              // NO están en el menú (2026-11-17,
                              // reorganización Online): todo lo
                              // online vive en la pestaña Online,
                              // para que no esté repetido.
                              _drawerItem(
                                icon: LucideIcons.circleHelp,
                                title: tr('tableQuizTitle'),
                                subtitle: 'Adivina el elemento',
                                onTap: () => _openScreenKey('tableQuiz'),
                              ),
                            ]),
                            _drawerSection(tr('drawerReference')),
                            _drawerCard([
                              // Quemia 7.3 (Kristian): "Constantes y
                              // conversiones" es la PRIMERA de
                              // Referencia (el conversor es lo que más
                              // se usa).
                              _drawerItem(
                                icon: LucideIcons.arrowLeftRight,
                                title: tr('menuConstants'),
                                subtitle: 'Constantes y conversor de unidades',
                                onTap: () => _openScreenKey('constants'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.flaskConical,
                                title: tr('labSimTitle'),
                                subtitle: 'Mezcla, mira el pH y el color',
                                onTap: () => _openScreenKey('labSim'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.table,
                                title: tr('menuTables'),
                                subtitle: 'Actividad de metales y solubilidad',
                                onTap: () => _openScreenKey('tables'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.sigma,
                                title: tr('menuFormulas'),
                                subtitle: 'Todas las fórmulas juntas',
                                onTap: () => _openScreenKey('formulas'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.bookOpen,
                                title: tr('glossaryTitle'),
                                subtitle: 'Términos de química explicados',
                                onTap: () => _openScreenKey('glossary'),
                              ),
                              _drawerItem(
                                icon: LucideIcons.arrowLeftRight,
                                title: tr('compareTitle'),
                                subtitle: 'Dos elementos, cara a cara',
                                onTap: () => _openScreenKey('compare'),
                              ),
                            ]),
                            // Ronda #6, ítem 5: "Mi cuaderno" sale del menú
                            // (clave 'notes'); la pantalla de notas sigue
                            // existiendo en _openScreenKey y en la búsqueda.
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                      // Pie FIJO del menú (Kristian, 2026-11-14: el
                      // botón claro/oscuro se queda aquí abajo, pero
                      // para llegar a él no hay que bajar hasta el
                      // fondo: va fijo como un navbar, el menú se
                      // desliza y él se queda ahí). SOLO la fila del
                      // interruptor, sin sección "TEMA" arriba ni
                      // línea divisoria (Kristian 2026-11-14 ~11:51:
                      // "porque se repite dos veces tema, deja donde
                      // dice tema y el botón al lado, y el tema ese
                      // arriba en grande y esa línea abajo nono,
                      // quitalo"): el "Tema" que se queda es el de la
                      // propia fila, al lado del botón.
                      _drawerCard([
                        const Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: ThemeToggle(),
                        ),
                      ]),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
        body: SafeArea(
          top: true,
          bottom: false,
          // UN SOLO difuminado uniforme sobre TODA la pantalla
          // trasera al abrir el menú (corrección 2026-11-13,
          // Kristian): la barra de arriba, el cuerpo y la barra
          // inferior viven en esta misma columna, con UNA sola
          // capa de blur + velo a pantalla completa por encima
          // de los tres (un solo sigma, un solo velo, sin
          // costuras). El drawer se pinta POR ENCIMA (es del
          // Scaffold), así que el menú queda nítido.
          child: Stack(
            children: [
              Column(
                children: [
                  // Las tres posiciones son FIJAS (con SizedBox
                  // vacío en sesión): si la barra o la navegación
                  // desaparecieran de la lista, el Expanded
                  // cambiaría de índice y Flutter destruiría el
                  // AnimatedSwitcher con el quiz en curso (el
                  // _inSession se quedaba en true y se veía Niveles
                  // sin barras ni quiz). Con hueco fijo, el quiz
                  // sobrevive al cambio de _inSession.
                  _inSession
                      ? const SizedBox.shrink()
                      : MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          child: _topBar(),
                        ),
                  // Cambio de pestaña con fundido +
                  // deslizamiento suave.
                  // El Expanded lleva CLAVE: al entrar/salir de una
                  // sesión la barra y la navegación cambian de tipo
                  // (a SizedBox), y el diff de Flutter desactiva
                  // todo el medio de la lista si el Expanded no
                  // tiene clave — con ella, el AnimatedSwitcher y
                  // el quiz en curso sobreviven al cambio de
                  // _inSession (sin la clave, el quiz se destruía
                  // y quedaba Niveles sin barras ni quiz).
                  Expanded(
                    key: const ValueKey('homeBody'),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.05, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey('tab-$_index'),
                        child: _pages[_index],
                      ),
                    ),
                  ),
                  _inSession
                      ? const SizedBox.shrink()
                      : MainBottomNav(
                          selectedIndex: _index,
                          onSelected: (i) {
                            SoundService.tap();
                            // Todas las pestañas cambian el cuerpo,
                            // incluida Online (4). Cuenta ya NO es
                            // pestaña: se abre con el botón de
                            // perfil de la barra de arriba.
                            setState(() => _index = i);
                          },
                          isDark: widget.isDark,
                          tabColors: tabColors,
                        ),
                ],
              ),
              // Sin diamante flotante (Kristian 2026-11-15: tapaba
              // el texto del botón DESBLOQUEAR CON PREMIUM y las
              // pantallas con candado ya piden Premium solas). La
              // entrada a Premium queda en los botones DESBLOQUEAR
              // de las pantallas con candado y en la fila Premium
              // de Cuenta.
              _drawerBlurOverlay(),
            ],
          ),
        ),
      ),
    );
  }
}
