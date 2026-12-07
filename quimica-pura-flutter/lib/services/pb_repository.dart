// Repositorio de datos sobre el servidor propio (PocketBase en
// quemia.uniqagency.org). Implementa el mismo contrato que tenía
// Firestore ([AnalyticsRepository]): cada colección de antes es una
// colección 'q_<nombre>' con tres campos — 'doc' (el id de siempre),
// 'data' (el documento entero, JSON) y 'owner' (uid de quien lo creó)
// — y las reglas de acceso viven en el servidor (ver
// ~/workspace/quemia-pocketbase/scripts/setup_collections.py).
//
// Diferencias honestas con Firestore:
//   - merge: se lee el documento del servidor, se fusiona aquí
//     (deepMergeDocs, igual que SetOptions(merge: true)) y se manda
//     entero. Dos escrituras a la vez sobre el MISMO documento pueden
//     pisarse (en Quemia cada uno escribe casi siempre lo suyo).
//   - watchDoc / leaderboard: se consultan cada pocos segundos en vez
//     de escuchar en vivo (funciona igual con la conexión de Cuba).
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'analytics_sync.dart';
import 'pb_backend.dart';

class PbHttpException implements Exception {
  PbHttpException(this.status, this.body);
  final int status;
  final String body;
  @override
  String toString() => 'PbHttpException($status): $body';
}

class PocketBaseAnalyticsRepository implements AnalyticsRepository {
  PocketBaseAnalyticsRepository();

  /// Cada cuánto se vuelve a mirar un documento observado.
  static Duration watchInterval = const Duration(seconds: 4);

  /// Cada cuánto se refresca la tabla de clasificación.
  static Duration leaderboardInterval = const Duration(seconds: 30);

  static String _c(String collection) => 'q_$collection';

  static String _q(Object? v) {
    if (v == null) return 'null';
    if (v is bool || v is num) return '$v';
    final s = v.toString().replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    return '"$s"';
  }

  /// Valores que JSON no sabe guardar (DateTime) pasan a milisegundos,
  /// que es lo que la app ya lee en todas partes.
  static Object? _clean(Object? v) {
    if (v is DateTime) return v.millisecondsSinceEpoch;
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries) e.key.toString(): _clean(e.value)
      };
    }
    if (v is Iterable) return v.map(_clean).toList();
    return v;
  }

  static Map<String, dynamic> _check(http.Response r) {
    if (r.statusCode >= 200 && r.statusCode < 300) {
      return PbBackend.decode(r);
    }
    throw PbHttpException(r.statusCode, r.body);
  }

  Future<Map<String, dynamic>?> _record(String collection, String docId) async {
    final r = await PbBackend.send(
        'GET', '/api/collections/${_c(collection)}/records',
        query: {'filter': 'doc = ${_q(docId)}', 'perPage': '1', 'skipTotal': '1'});
    if (r.statusCode == 404) return null;
    final items = _check(r)['items'];
    if (items is List && items.isNotEmpty && items.first is Map) {
      return Map<String, dynamic>.from(items.first as Map);
    }
    return null;
  }

  static Map<String, dynamic> _dataOf(Map<String, dynamic> rec) {
    final d = rec['data'];
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Map<String, dynamic> _asDoc(Map<String, dynamic> rec) =>
      <String, dynamic>{'id': rec['doc'], ..._dataOf(rec)};

  static String _newId() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final rnd = Random.secure();
    return List.generate(20, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  Future<void> _write(String collection, String docId,
      Map<String, dynamic> Function(Map<String, dynamic>? old) build) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final rec = await _record(collection, docId);
      final data = _clean(build(rec == null ? null : _dataOf(rec)));
      final path = '/api/collections/${_c(collection)}/records';
      if (rec != null) {
        _check(await PbBackend.send('PATCH', '$path/${rec['id']}',
            body: {'data': data}));
        return;
      }
      final r = await PbBackend.send('POST', path, body: {
        'doc': docId,
        'data': data,
        'owner': PbBackend.uid,
      });
      // Otro teléfono lo creó a la vez (índice único en 'doc'):
      // se vuelve a leer y se fusiona.
      if (r.statusCode == 400 && attempt == 0 && r.body.contains('doc')) {
        continue;
      }
      _check(r);
      return;
    }
  }

  // ---------------------------------------------------------------
  // Contrato
  // ---------------------------------------------------------------

  @override
  Future<Map<String, dynamic>?> getUser(String deviceId) async {
    final rec = await _record('users', deviceId);
    return rec == null ? null : _dataOf(rec);
  }

  @override
  Future<void> setUser(String deviceId, Map<String, dynamic> data) =>
      setDoc('users', deviceId, data);

  @override
  Stream<List<Map<String, dynamic>>> leaderboard() {
    Future<List<Map<String, dynamic>>> fetch() async {
      final r = await PbBackend.send(
          'GET', '/api/collections/q_users/records',
          query: {'sort': '-data.points', 'perPage': '100', 'skipTotal': '1'});
      final items = _check(r)['items'];
      if (items is! List) return const [];
      return items
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .map((rec) => <String, dynamic>{'deviceId': rec['doc'], ..._dataOf(rec)})
          .toList();
    }

    return _poll(fetch, leaderboardInterval);
  }

  @override
  Future<Map<String, dynamic>?> getSettings() async {
    final rec = await _record('settings', 'app');
    return rec == null ? null : _dataOf(rec);
  }

  @override
  Future<Map<String, dynamic>?> getDoc(String collection, String docId) async {
    final rec = await _record(collection, docId);
    return rec == null ? null : _asDoc(rec);
  }

  @override
  Future<void> setDoc(
      String collection, String docId, Map<String, dynamic> data,
      {bool merge = true}) {
    return _write(collection, docId, (old) {
      if (!merge || old == null) return Map<String, dynamic>.from(data);
      return deepMergeDocs(old, data);
    });
  }

  @override
  Future<String> createDoc(String collection, Map<String, dynamic> data) async {
    final id = _newId();
    _check(await PbBackend.send(
        'POST', '/api/collections/${_c(collection)}/records',
        body: {'doc': id, 'data': _clean(data), 'owner': PbBackend.uid}));
    return id;
  }

  @override
  Future<void> deleteDoc(String collection, String docId) async {
    final rec = await _record(collection, docId);
    if (rec == null) return;
    _check(await PbBackend.send(
        'DELETE', '/api/collections/${_c(collection)}/records/${rec['id']}'));
  }

  @override
  Future<List<Map<String, dynamic>>> queryDocs(
    String collection, {
    String? whereField,
    Object? isEqualTo,
    String? orderByField,
    bool descending = false,
    int? limit,
  }) async {
    final query = <String, String>{
      'perPage': '${(limit ?? 200).clamp(1, 500)}',
      'skipTotal': '1',
    };
    if (whereField != null) {
      query['filter'] = 'data.$whereField = ${_q(isEqualTo)}';
    }
    if (orderByField != null) {
      query['sort'] = '${descending ? '-' : ''}data.$orderByField';
    }
    final r = await PbBackend.send(
        'GET', '/api/collections/${_c(collection)}/records',
        query: query);
    final items = _check(r)['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map((m) => _asDoc(Map<String, dynamic>.from(m)))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> queryDocsByIdPrefix(
    String collection,
    String prefix, {
    int? limit,
  }) async {
    final safe = prefix.replaceAll('%', '').replaceAll('_', r'\_');
    final r = await PbBackend.send(
        'GET', '/api/collections/${_c(collection)}/records',
        query: {
          'filter': 'doc ~ ${_q('$safe%')}',
          'sort': 'doc',
          'perPage': '${(limit ?? 50).clamp(1, 500)}',
          'skipTotal': '1',
        });
    final items = _check(r)['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map((m) => _asDoc(Map<String, dynamic>.from(m)))
        .where((d) => (d['id'] as String? ?? '').startsWith(prefix))
        .toList();
  }

  @override
  Stream<Map<String, dynamic>?> watchDoc(String collection, String docId) {
    return _poll(() => getDoc(collection, docId), watchInterval);
  }

  @override
  Future<void> addToArray(
      String collection, String docId, String field, Object value) {
    return _write(collection, docId, (old) {
      final out = Map<String, dynamic>.from(old ?? const {});
      final list = List<dynamic>.from((out[field] as List?) ?? const []);
      if (!list.contains(value)) list.add(value);
      out[field] = list;
      return out;
    });
  }

  @override
  Future<void> removeFromArray(
      String collection, String docId, String field, Object value) {
    return _write(collection, docId, (old) {
      final out = Map<String, dynamic>.from(old ?? const {});
      final list = List<dynamic>.from((out[field] as List?) ?? const []);
      list.removeWhere((e) => e == value);
      out[field] = list;
      return out;
    });
  }

  @override
  Future<bool> ping(String collection, String docId) async {
    try {
      final r = await PbBackend.send('GET', '/api/health', auth: false)
          .timeout(const Duration(seconds: 8));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Emite el primer valor y luego solo cuando cambia; los fallos de
  /// red se callan (se vuelve a intentar en la próxima vuelta).
  static Stream<T> _poll<T>(Future<T> Function() fetch, Duration every) {
    late StreamController<T> ctrl;
    Timer? timer;
    String? last;
    var busy = false;
    Future<void> tick() async {
      if (busy || ctrl.isClosed) return;
      busy = true;
      try {
        final v = await fetch();
        final sig = jsonEncode(v);
        if (sig != last && !ctrl.isClosed) {
          last = sig;
          ctrl.add(v);
        }
      } catch (e) {
        if (last == null && !ctrl.isClosed) ctrl.addError(e);
      } finally {
        busy = false;
      }
    }

    ctrl = StreamController<T>(
      onListen: () {
        unawaited(tick());
        timer = Timer.periodic(every, (_) => unawaited(tick()));
      },
      onCancel: () {
        timer?.cancel();
        return ctrl.close();
      },
    );
    return ctrl.stream;
  }
}
