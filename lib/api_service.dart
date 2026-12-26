import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);

  @override
  String toString() => message;
}

/// Cliente das APIs do módulo de Entregas do ERP (/api/delivery-trips).
class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  static const defaultServer = 'https://erp.consart.com.br';
  static const _kServer = 'server_url';
  static const _kToken = 'token';
  static const _kUserName = 'user_name';

  String serverUrl = '';
  String? token;
  String? userName;

  bool get isLoggedIn => token != null && token!.isNotEmpty;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    serverUrl = p.getString(_kServer) ?? defaultServer;
    token = p.getString(_kToken);
    userName = p.getString(_kUserName);
  }

  Future<void> logout() async {
    token = null;
    userName = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
    await p.remove(_kUserName);
  }

  /// Endereço do ERP vindo da chave da Consart. Se mudou, sai da sessão.
  Future<void> setServer(String url) async {
    final u = normalizeServer(url);
    if (u.isEmpty) return;
    final changed = u != serverUrl;
    serverUrl = u;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kServer, u);
    if (changed) await logout();
  }

  static String normalizeServer(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'https://$u';
    }
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    if (serverUrl.isEmpty) {
      throw ApiException('Configure a chave do aplicativo.');
    }
    return Uri.parse('$serverUrl$path').replace(queryParameters: query);
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (isLoggedIn) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Duration timeout = const Duration(seconds: 30),
  }) {
    final req = http.Request(method, _uri(path, query))
      ..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    return _execute(req, timeout: timeout);
  }

  Future<http.Response> _raw(http.BaseRequest req, Duration timeout) async {
    try {
      return await http.Response.fromStream(await req.send().timeout(timeout));
    } on TimeoutException {
      throw ApiException('Servidor não respondeu. Verifique a conexão.');
    } catch (_) {
      throw ApiException('Sem conexão com o ERP. Verifique a internet.');
    }
  }

  static ApiException _error(http.Response res, Map<String, dynamic> json) {
    if (res.statusCode == 401) {
      return ApiException('Sessão expirada. Saia e entre novamente.', 401);
    }
    var msg = json['message'] ?? json['error'] ?? json['erro'];
    // Algumas rotas mandam o código em "error" e o texto em "message".
    if (msg is String && RegExp(r'^[A-Z0-9_]+$').hasMatch(msg)) {
      final detail = json['detail'];
      if (detail is String && detail.isNotEmpty) msg = '$msg: $detail';
    }
    return ApiException(
      msg is String && msg.isNotEmpty
          ? msg
          : 'Erro na requisição (${res.statusCode}).',
      res.statusCode,
    );
  }

  Future<dynamic> _execute(
    http.BaseRequest req, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final res = await _raw(req, timeout);
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {}
    final json =
        decoded is Map ? decoded.cast<String, dynamic>() : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw _error(res, json);
    }
    if (json['ok'] == false || json['success'] == false) {
      throw _error(res, json);
    }
    return decoded;
  }

  // ── Login ────────────────────────────────────────────────────────────
  Future<void> login(String server, String login, String password) async {
    final url = normalizeServer(server);
    serverUrl = url;
    final json = _map(await _send('POST', '/api/login',
        body: {'login': login.trim(), 'password': password}));
    final t = json['token'];
    if (t is! String || t.isEmpty) {
      throw ApiException('Login sem token na resposta.');
    }
    token = t;
    final user = json['user'];
    userName = user is Map ? (user['name']?.toString() ?? login) : login;

    final p = await SharedPreferences.getInstance();
    await p.setString(_kServer, url);
    await p.setString(_kToken, t);
    await p.setString(_kUserName, userName!);
  }

  static Map<String, dynamic> _map(dynamic v) =>
      v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};

  /// Aceita lista pura ou {rows|data|items|...: [...]}.
  static List<Map<String, dynamic>> _rows(dynamic json) {
    dynamic raw = json;
    if (json is Map) {
      for (final k in ['rows', 'data', 'items']) {
        final v = json[k];
        if (v is List) {
          raw = v;
          break;
        }
        if (v is Map && v['rows'] is List) {
          raw = v['rows'];
          break;
        }
      }
    }
    return (raw is List ? raw : const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
  }

  // ── Entregas ─────────────────────────────────────────────────────────
  static const _base = '/api/delivery-trips';

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static dynamic _data(dynamic json) => json is Map ? json['data'] : json;

  Future<List<Trip>> listTrips({
    DateTime? from,
    DateTime? to,
    int? driverId,
    String? status,
  }) async {
    final json = await _send('GET', _base, query: {
      if (from != null) 'date_from': _date(from),
      if (to != null) 'date_to': _date(to),
      if (driverId != null) 'driver_id': '$driverId',
      if (status != null) 'status': status,
      'limit': '200',
    });
    return _rows(_data(json)).map(Trip.fromJson).toList();
  }

  Future<Trip> getTrip(int id) async =>
      Trip.fromJson(_map(_data(await _send('GET', '$_base/$id'))));

  Future<Trip> createTrip({
    required DateTime date,
    String? name,
    int? driverId,
    int? vehicleId,
    required List<Source> sources,
  }) async {
    final json = await _send('POST', _base, body: {
      'trip_date': _date(date),
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      'driver_id': driverId,
      'vehicle_id': vehicleId,
      'stops': [
        for (final s in sources)
          {
            'source_type': s.sourceType,
            'source_id': s.sourceId,
            'movement_type': 'ENTREGA'
          }
      ],
    });
    return Trip.fromJson(_map(_data(json)));
  }

  Future<Trip> addStops(int tripId, List<Source> sources) async {
    final json = await _send('POST', '$_base/$tripId/stops', body: {
      'stops': [
        for (final s in sources)
          {
            'source_type': s.sourceType,
            'source_id': s.sourceId,
            'movement_type': 'ENTREGA'
          }
      ],
    });
    return Trip.fromJson(_map(_data(json)));
  }

  Future<Trip> setTripStatus(int tripId, String status, {int? km}) async {
    final json = await _send('PATCH', '$_base/$tripId/status', body: {
      'status': status,
      if (km != null && status == 'EM_ROTA') 'start_km': km,
      if (km != null && status == 'CONCLUIDA') 'end_km': km,
    });
    return Trip.fromJson(_map(_data(json)));
  }

  Future<Trip> reorderStops(int tripId, List<int> stopIds) async {
    final json = await _send('PATCH', '$_base/$tripId/stops/reorder',
        body: {'stop_ids': stopIds});
    return Trip.fromJson(_map(_data(json)));
  }

  /// Conclui (CONCLUIDA) ou registra falha (FALHOU) com o canhoto digital.
  Future<Trip> setStopStatus(
    int stopId,
    String status, {
    String? receivedBy,
    String? receiverDocument,
    String? failureReason,
    List<int>? signaturePng,
    List<int>? photoJpeg,
    GpsFix? gps,
  }) async {
    final json = await _send(
      'PATCH',
      '$_base/stops/$stopId/status',
      timeout: const Duration(seconds: 90),
      body: {
        'status': status,
        if (receivedBy != null) 'received_by': receivedBy,
        if (receiverDocument != null) 'receiver_document': receiverDocument,
        if (failureReason != null) 'failure_reason': failureReason,
        if (signaturePng != null)
          'signature_png': 'data:image/png;base64,${base64Encode(signaturePng)}',
        if (photoJpeg != null)
          'photo_jpeg': 'data:image/jpeg;base64,${base64Encode(photoJpeg)}',
        if (gps != null) ...{
          'latitude': gps.latitude,
          'longitude': gps.longitude,
          'gps_accuracy_m': gps.accuracy,
        },
      },
    );
    return Trip.fromJson(_map(_data(json)));
  }

  Future<List<StopItem>> stopItems(int stopId) async {
    final json = await _send('GET', '$_base/stops/$stopId/items');
    final data = _data(json);
    return (data is List ? data : const [])
        .whereType<Map>()
        .map((e) => StopItem.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  /// URL + cabeçalhos para Image.network da assinatura / foto.
  String stopImageUrl(int stopId, String kind) =>
      '$serverUrl$_base/stops/$stopId/${kind == 'photo' ? 'photo.jpg' : 'signature.png'}';

  Map<String, String> get authHeaders =>
      {if (isLoggedIn) 'Authorization': 'Bearer $token'};

  /// Documentos (Pedido / Orçamento / NF-e) ainda sem rota de entrega.
  Future<List<Source>> listSources(String type, {String q = ''}) async {
    final json = await _send('GET', '$_base/sources', query: {
      'source_type': type,
      'movement_type': 'ENTREGA',
      'only_unscheduled': 'true',
      if (q.trim().isNotEmpty) 'q': q.trim(),
      'limit': '200',
    });
    return _rows(_data(json)).map(Source.fromJson).toList();
  }

  Future<List<Driver>> listDrivers() async {
    final json = await _send('GET', '$_base/drivers', query: {'is_active': 'true'});
    return _rows(_data(json)).map(Driver.fromJson).toList();
  }

  Future<List<Vehicle>> listVehicles() async {
    final json = await _send('GET', '$_base/vehicles', query: {'is_active': 'true'});
    return _rows(_data(json)).map(Vehicle.fromJson).toList();
  }

  /// Motorista ligado ao usuário logado (null = usuário do escritório).
  Future<int?> myDriverId() async {
    try {
      final data = _data(await _send('GET', '$_base/drivers/me'));
      return data is Map ? toInt(data['driver_id']) : null;
    } on ApiException catch (e) {
      if (e.status == 404) return null; // ERP ainda sem o endpoint
      rethrow;
    }
  }
}
