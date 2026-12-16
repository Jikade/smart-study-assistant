import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef Json = Map<String, dynamic>;
List<Json> rows(dynamic data) {
  final list = data is List ? data : (data is Map ? data['items'] : null);
  return list is List
      ? list.map((e) => Map<String, dynamic>.from(e as Map)).toList()
      : [];
}

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Transport only. Generation, scoring, RAG and scheduling remain on FastAPI.
class Api extends ChangeNotifier {
  Api({http.Client? client})
      : _client = client ?? http.Client(),
        baseUrl = const String.fromEnvironment('API_BASE_URL') {
    if (baseUrl.isEmpty) {
      baseUrl = kIsWeb
          ? 'http://127.0.0.1:8000/api/v1'
          : 'http://10.0.2.2:8000/api/v1';
    }
  }
  final http.Client _client;
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  String baseUrl;
  String? _access;
  String? _refresh;
  Json? user;
  bool get authenticated => _access != null;
  Future<void>? _refreshing;

  String _connectionError(Object error) {
    final host = Uri.tryParse(baseUrl)?.host;
    final hint = kIsWeb
        ? 'Trình duyệt cần backend cho phép CORS từ localhost hoặc 127.0.0.1; cổng Flutter Chrome có thể thay đổi mỗi lần chạy.'
        : host == '10.0.2.2'
            ? 'Android Emulator dùng 10.0.2.2. Nếu đang chạy trên điện thoại thật, hãy nhập IP LAN của máy tính (cùng Wi-Fi), ví dụ http://192.168.1.10:8000/api/v1.'
            : 'Kiểm tra backend đang chạy, cổng 8000 được mở và địa chỉ này truy cập được từ thiết bị.';
    return 'Không kết nối được API: $baseUrl\nChi tiết: $error\n$hint';
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('api_base_url');
    if (savedUrl != null) {
      try {
        baseUrl = _normalizeApiBaseUrl(savedUrl);
        if (baseUrl != savedUrl) {
          await prefs.setString('api_base_url', baseUrl);
        }
      } on ApiException {
        await prefs.remove('api_base_url');
      }
    }
    baseUrl = _normalizeApiBaseUrl(baseUrl);
    _access = await _secure.read(key: 'access_token');
    _refresh = await _secure.read(key: 'refresh_token');
    if (_access != null) {
      user = Map<String, dynamic>.from(await get('/auth/me') as Map);
    }
  }

  Future<void> configure(String value) async {
    final next = _normalizeApiBaseUrl(value);
    if (next != baseUrl && authenticated) await _clear();
    baseUrl = next;
    await (await SharedPreferences.getInstance())
        .setString('api_base_url', baseUrl);
  }

  String _normalizeApiBaseUrl(String value) {
    final candidate = value.trim().replaceFirst(
        RegExp(r'^(https?://)(?:https?://)+', caseSensitive: false), r'$1');
    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty) {
      throw ApiException(
          'Nhập địa chỉ máy chủ như http://127.0.0.1:8000 hoặc http://127.0.0.1:8000/api/v1');
    }
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    return uri.replace(path: path.isEmpty ? '/api/v1' : path).toString();
  }

  Future<void> _save(Json pair) async {
    _access = pair['access_token'] as String;
    _refresh = pair['refresh_token'] as String;
    user = Map<String, dynamic>.from(pair['user'] as Map);
    await _secure.write(key: 'access_token', value: _access);
    await _secure.write(key: 'refresh_token', value: _refresh);
    notifyListeners();
  }

  Future<void> signIn(String email, String password, {String? name}) async {
    final pair =
        await request('POST', name == null ? '/auth/login' : '/auth/register',
            body: {
              'email': email.trim(),
              'password': password,
              if (name != null) 'full_name': name.trim(),
            },
            retry: false);
    await _save(Map<String, dynamic>.from(pair as Map));
  }

  Future<void> _clear() async {
    _access = null;
    _refresh = null;
    user = null;
    await _secure.delete(key: 'access_token');
    await _secure.delete(key: 'refresh_token');
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      if (_refresh != null) {
        await request('POST', '/auth/logout',
            body: {'refresh_token': _refresh}, retry: false);
      }
    } finally {
      await _clear();
    }
  }

  Future<void> deleteAccount(String password) async {
    await delete('/users/me', {'password': password});
    await _clear();
  }

  Future<void> _renew() async {
    try {
      final pair = await request('POST', '/auth/refresh',
          body: {'refresh_token': _refresh}, retry: false);
      await _save(Map<String, dynamic>.from(pair as Map));
    } on ApiException catch (e) {
      if (e.status == 401 || e.status == 403) await _clear();
      rethrow;
    }
  }

  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, [Json? body]) =>
      request('POST', path, body: body);
  Future<dynamic> patch(String path, Json body) =>
      request('PATCH', path, body: body);
  Future<dynamic> delete(String path, [Json? body]) =>
      request('DELETE', path, body: body);

  Future<dynamic> request(String method, String path,
      {Json? body, bool retry = true}) async {
    try {
      final response = await _client
          .send(http.Request(method, Uri.parse('$baseUrl$path'))
            ..headers.addAll({
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              if (_access != null) 'Authorization': 'Bearer $_access'
            })
            ..body = body == null ? '' : jsonEncode(body))
          .timeout(const Duration(minutes: 6));
      final result = await http.Response.fromStream(response)
          .timeout(const Duration(minutes: 6));
      if (result.statusCode == 401 && retry && _refresh != null) {
        _refreshing ??= _renew();
        try {
          await _refreshing;
        } finally {
          _refreshing = null;
        }
        return await request(method, path, body: body, retry: false);
      }
      return decode(result);
    } on SocketException catch (e) {
      throw ApiException(_connectionError(e));
    } on http.ClientException catch (e) {
      throw ApiException(_connectionError(e));
    } on TimeoutException {
      throw ApiException(
          'Máy chủ phản hồi quá lâu. Kiểm tra lại danh sách trước khi gửi lại thao tác.');
    }
  }

  dynamic decode(http.Response response) {
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      data = response.body;
    }
    if (response.statusCode >= 400) {
      final detail = data is Map ? data['detail'] : data;
      final message = detail is List
          ? detail.map((e) => e is Map ? e['msg'] : e).join('\n')
          : '$detail';
      throw ApiException(
          message.isEmpty || message == 'null'
              ? 'HTTP ${response.statusCode}'
              : message,
          response.statusCode);
    }
    return data;
  }

  /// Tải nội dung nhị phân (xuất PDF/DOCX). Lỗi được giải mã như request thường.
  Future<Uint8List> bytes(String path, {bool retry = true}) async {
    try {
      final response = await http.Response.fromStream(await _client
              .send(http.Request('GET', Uri.parse('$baseUrl$path'))
                ..headers.addAll(
                    {if (_access != null) 'Authorization': 'Bearer $_access'}))
              .timeout(const Duration(minutes: 6)))
          .timeout(const Duration(minutes: 6));
      if (response.statusCode == 401 && retry && _refresh != null) {
        _refreshing ??= _renew();
        try {
          await _refreshing;
        } finally {
          _refreshing = null;
        }
        return await bytes(path, retry: false);
      }
      if (response.statusCode >= 400) decode(response);
      return response.bodyBytes;
    } on SocketException catch (e) {
      throw ApiException(_connectionError(e));
    } on http.ClientException catch (e) {
      throw ApiException(_connectionError(e));
    } on TimeoutException {
      throw ApiException('Máy chủ phản hồi quá lâu.');
    }
  }

  /// Cập nhật hồ sơ rồi đồng bộ lại thông tin người dùng đang đăng nhập.
  Future<void> updateProfile(Json changes) async {
    await patch('/users/me', changes);
    user = Map<String, dynamic>.from(await get('/auth/me') as Map);
    notifyListeners();
  }

  Future<dynamic> upload(String? path, String name,
      {Uint8List? bytes, int? subjectId, bool retry = true}) async {
    try {
      final req =
          http.MultipartRequest('POST', Uri.parse('$baseUrl/documents/upload'));
      if (_access != null) req.headers['Authorization'] = 'Bearer $_access';
      req.fields['process_now'] = 'false';
      if (subjectId != null) req.fields['subject_id'] = '$subjectId';
      if (bytes != null) {
        req.files
            .add(http.MultipartFile.fromBytes('file', bytes, filename: name));
      } else if (path != null) {
        req.files.add(
            await http.MultipartFile.fromPath('file', path, filename: name));
      } else {
        throw ApiException('Không đọc được nội dung tệp đã chọn.');
      }
      final response = await http.Response.fromStream(
              await _client.send(req).timeout(const Duration(minutes: 6)))
          .timeout(const Duration(minutes: 6));
      if (response.statusCode == 401 && retry && _refresh != null) {
        _refreshing ??= _renew();
        try {
          await _refreshing;
        } finally {
          _refreshing = null;
        }
        return await upload(path, name,
            bytes: bytes, subjectId: subjectId, retry: false);
      }
      return decode(response);
    } on SocketException catch (e) {
      throw ApiException(_connectionError(e));
    } on http.ClientException catch (e) {
      throw ApiException(_connectionError(e));
    } on TimeoutException {
      throw ApiException(
          'Tải lên quá lâu. Kiểm tra danh sách trước khi thử lại.');
    }
  }
}
