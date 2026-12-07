// Servidor propio de Quemia (2026-12-04, Kristian: «pasa todo menos el
// inicio de Google y las notificaciones»). Los datos viven en
// PocketBase (https://quemia.uniqagency.org, hosting de Hostinger) y el
// puente PHP de /svc/ hace lo que PocketBase solo no puede:
//   - firebase.php: cambia el idToken de Firebase (Google o anónimo)
//     por una sesión de PocketBase con el MISMO uid de siempre.
//   - otp-send.php / otp-verify.php / register.php / login.php /
//     reset.php: registro por correo con código, entrar y recuperar
//     la contraseña, todo en el servidor propio (sin Firebase).
//   - friend-add.php: la única escritura en el documento de OTRO
//     usuario (al aceptar una amistad).
// Google y las notificaciones push siguen en Firebase.
//
// La sesión (token de PocketBase + uid) se guarda en el teléfono: tras
// el primer inicio ya no hace falta Google para hablar con el
// servidor, y el token se renueva con auth-refresh (servidor propio).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PbSession {
  const PbSession({
    required this.token,
    required this.uid,
    required this.email,
    required this.viaEmail,
    required this.savedAtMs,
  });

  /// Token de PocketBase (cabecera Authorization).
  final String token;

  /// Uid de Quemia (el de Firebase para Google/anónimo; 'pb_…' para
  /// las cuentas nuevas por correo).
  final String uid;
  final String email;

  /// true si la sesión es de una cuenta por correo (sin Firebase).
  final bool viaEmail;
  final int savedAtMs;

  Map<String, dynamic> toJson() => {
        'token': token,
        'uid': uid,
        'email': email,
        'viaEmail': viaEmail,
        'savedAtMs': savedAtMs,
      };

  static PbSession? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = j['token'], u = j['uid'];
    if (t is! String || t.isEmpty || u is! String || u.isEmpty) return null;
    return PbSession(
      token: t,
      uid: u,
      email: (j['email'] as String?) ?? '',
      viaEmail: j['viaEmail'] == true,
      savedAtMs: (j['savedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Resultado de una llamada al puente.
class PbResult {
  const PbResult(this.ok, [this.error, this.data = const {}]);
  final bool ok;
  final String? error;
  final Map<String, dynamic> data;
}

class PbBackend {
  PbBackend._();

  /// Raíz del servidor (PocketBase en /api, puente en /svc).
  static const String baseUrl = 'https://quemia.uniqagency.org';
  static const String _kPrefsKey = 'pb_session_v1';

  /// La instancia duerme cuando no se usa: la primera llamada puede
  /// tardar unos segundos (por eso 15 s y un reintento en 503).
  static const Duration timeout = Duration(seconds: 15);

  /// Último código comprobado por correo: (código, propósito). Lo
  /// pone ServerOtpTransport y lo usa el registro.
  static final Map<String, (String, String)> verifiedCodes = {};

  static PbSession? _session;
  static PbSession? get session => _session;
  static String get uid => _session?.uid ?? '';
  static bool get hasSession => _session != null;

  /// Cliente inyectable (tests).
  static http.Client? clientOverride;

  /// Lee la sesión guardada. main() la llama antes de todo (es una
  /// lectura local, sin red).
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        _session = PbSession.fromJson(jsonDecode(raw));
      }
    } catch (_) {
      _session = null;
    }
  }

  static Future<void> _save(PbSession? s) async {
    _session = s;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (s == null) {
        await prefs.remove(_kPrefsKey);
      } else {
        await prefs.setString(_kPrefsKey, jsonEncode(s.toJson()));
      }
    } catch (_) {}
  }

  static Future<void> clear() => _save(null);

  @visibleForTesting
  static void setSessionForTests(PbSession? s) => _session = s;

  // ---------------------------------------------------------------
  // HTTP
  // ---------------------------------------------------------------

  static Future<http.Response> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
        queryParameters: (query == null || query.isEmpty) ? null : query);
    final headers = <String, String>{'Content-Type': 'application/json'};
    final tok = _session?.token;
    if (auth && tok != null && tok.isNotEmpty) headers['Authorization'] = tok;
    http.Response? res;
    for (var i = 0; i < 2; i++) {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      final client = clientOverride ?? http.Client();
      try {
        final streamed = await client.send(req).timeout(timeout);
        res = await http.Response.fromStream(streamed).timeout(timeout);
      } finally {
        if (clientOverride == null) client.close();
      }
      if (res.statusCode != 503) break;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return res!;
  }

  static Map<String, dynamic> decode(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map<String, dynamic> ? j : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<PbResult> _bridge(String file, Map<String, dynamic> body,
      {bool viaEmail = false, String? emailHint, bool saveSession = true}) async {
    try {
      final r = await send('POST', '/svc/$file', body: body, auth: false);
      final j = decode(r);
      if (j['ok'] != true) {
        return PbResult(false, (j['error'] as String?) ?? 'http_${r.statusCode}', j);
      }
      if (saveSession && j['token'] is String && j['uid'] is String) {
        await _save(PbSession(
          token: j['token'] as String,
          uid: j['uid'] as String,
          email: (j['email'] as String?) ?? (emailHint ?? ''),
          viaEmail: viaEmail,
          savedAtMs: DateTime.now().millisecondsSinceEpoch,
        ));
      }
      return PbResult(true, null, j);
    } catch (e) {
      return PbResult(false, 'network', const {});
    }
  }

  // ---------------------------------------------------------------
  // Sesión
  // ---------------------------------------------------------------

  /// Cambia el idToken de Firebase por la sesión del servidor propio.
  static Future<PbResult> signInWithFirebaseToken(String idToken) =>
      _bridge('firebase.php', {'idToken': idToken});

  /// Entra con correo+contraseña (también pasa al servidor propio las
  /// cuentas por correo que se crearon en Firebase).
  static Future<PbResult> signInWithEmail(String email, String password) =>
      _bridge('login.php', {'email': email.trim(), 'password': password},
          viaEmail: true, emailHint: email.trim());

  /// Crea la cuenta por correo con el código ya comprobado.
  static Future<PbResult> register(
          String email, String password, String code) =>
      _bridge('register.php',
          {'email': email.trim(), 'password': password, 'code': code, 'purpose': 'register'},
          viaEmail: true, emailHint: email.trim());

  /// Le pone contraseña a la cuenta ACTUAL (Google): el servidor la
  /// guarda en la misma cuenta; la sesión sigue siendo la de Google.
  static Future<PbResult> setPassword(
          String email, String password, String code) =>
      _bridge('register.php',
          {'email': email.trim(), 'password': password, 'code': code, 'purpose': 'setPassword'},
          saveSession: false);

  static Future<PbResult> sendCode(String email, String purpose) =>
      _bridge('otp-send.php', {'email': email.trim(), 'purpose': purpose},
          saveSession: false);

  static Future<PbResult> verifyCode(
          String email, String code, String purpose) =>
      _bridge('otp-verify.php',
          {'email': email.trim(), 'code': code, 'purpose': purpose},
          saveSession: false);

  static Future<PbResult> resetPassword(
          String email, String code, String newPassword) =>
      _bridge('reset.php',
          {'email': email.trim(), 'code': code, 'newPassword': newPassword},
          saveSession: false);

  /// Añade mi uid a la lista de amigos de quien me mandó la solicitud.
  static Future<bool> mirrorFriend(String requestId) async {
    try {
      final r = await send('POST', '/svc/friend-add.php',
          body: {'requestId': requestId});
      return decode(r)['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Renueva el token si tiene más de 7 días (servidor propio, sin
  /// Google). Silencio si no hay red. Si el servidor dice que ya no
  /// vale (401), se borra: el próximo inicio con Google lo rehace.
  static Future<void> refreshIfOld() async {
    final s = _session;
    if (s == null) return;
    final age = DateTime.now().millisecondsSinceEpoch - s.savedAtMs;
    if (age < const Duration(days: 7).inMilliseconds) return;
    try {
      final r = await send('POST', '/api/collections/users/auth-refresh');
      if (r.statusCode == 200) {
        final j = decode(r);
        final t = j['token'];
        if (t is String && t.isNotEmpty) {
          await _save(PbSession(
            token: t,
            uid: s.uid,
            email: s.email,
            viaEmail: s.viaEmail,
            savedAtMs: DateTime.now().millisecondsSinceEpoch,
          ));
        }
      } else if (r.statusCode == 401) {
        await _save(null);
      }
    } catch (_) {}
  }
}
