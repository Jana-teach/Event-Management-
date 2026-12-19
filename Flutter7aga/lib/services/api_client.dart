import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_event.dart';
import '../models/event_guest.dart';
import '../models/user_session.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
  });

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() =>
      statusCode == null ? message : 'HTTP $statusCode: $message';
}

class LoginResult {
  const LoginResult({
    this.userId,
    required this.token,
    required this.role,
    this.name = '',
  });

  final int? userId;
  final String token;
  final UserRole role;
  final String name;
}

class ApiClient {
  ApiClient({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 15);

  Map<String, String> _headers({String? token}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Token $token';
    }
    return headers;
  }

  Uri _uri(String baseUrl, String path, [Map<String, String>? queryParameters]) {
    final parsed = Uri.parse('$baseUrl$path');
    if (queryParameters == null || queryParameters.isEmpty) return parsed;
    return parsed.replace(queryParameters: queryParameters);
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const ApiException(
        message: 'Connection timed out. Please check your connection and try again.',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        message: 'Unable to connect to the server ($e).',
      );
    }
  }

  Future<http.Response> _sendMultipart({
    required String method,
    required Uri uri,
    required String token,
    required Map<String, String> fields,
    required String fileField,
    required List<int> fileBytes,
    required String filename,
  }) async {
    return _send(() async {
      final req = http.MultipartRequest(method, uri);
      req.headers['Authorization'] = 'Token $token';
      req.headers['Accept'] = 'application/json';
      req.fields.addAll(fields);
      req.files.add(
        http.MultipartFile.fromBytes(
          fileField,
          fileBytes,
          filename: filename,
        ),
      );
      final streamed = await _client.send(req);
      return http.Response.fromStream(streamed);
    });
  }

  dynamic _decodeBody(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } catch (_) {
      return response.body;
    }
  }

  ApiException _buildError(http.Response response) {
    final decoded = _decodeBody(response);
    String message = 'Request failed (${response.statusCode})';

    if (decoded is Map<String, dynamic>) {
      if (decoded['error'] != null) {
        message = decoded['error'].toString();
      } else if (decoded['detail'] != null) {
        message = decoded['detail'].toString();
      } else if (decoded.isNotEmpty) {
        final parts = <String>[];
        decoded.forEach((key, value) {
          if (value is List && value.isNotEmpty) {
            parts.add('$key: ${value.first}');
          } else {
            parts.add('$key: $value');
          }
        });
        if (parts.isNotEmpty) {
          message = parts.join('\n');
        }
      }
    } else if (decoded is List && decoded.isNotEmpty) {
      message = decoded.first.toString();
    } else if (decoded is String && decoded.trim().isNotEmpty) {
      message = decoded;
    }

    return ApiException(message: message, statusCode: response.statusCode);
  }

  Future<AppUser> signup({
    required String baseUrl,
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _send(
      () => _client.post(
        _uri(baseUrl, '/api/signup/'),
        headers: _headers(),
        body: jsonEncode({
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
        }),
      ),
    );
    if (response.statusCode == 201) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return AppUser.fromJson(data);
    }
    throw _buildError(response);
  }

  Future<LoginResult> login({
    required String baseUrl,
    required String email,
    required String password,
  }) async {
    final response = await _send(
      () => _client.post(
        _uri(baseUrl, '/api/login/'),
        headers: _headers(),
        body: jsonEncode({
          'email': email.trim(),
          'password': password,
        }),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      final userId = (data['id'] as num?)?.toInt();
      final token = (data['token'] ?? '').toString();
      final role = UserRole.fromBackend(data['role']?.toString());
      final name = (data['name'] ?? '').toString();
      if (token.isEmpty || role == UserRole.unknown) {
        throw const ApiException(
          message: 'Received an unexpected sign-in response.',
        );
      }
      return LoginResult(userId: userId, token: token, role: role, name: name);
    }
    throw _buildError(response);
  }

  Future<AppUser> fetchCurrentUser({
    required String baseUrl,
    required String token,
  }) async {
    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/me/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return AppUser.fromJson(data);
    }
    throw _buildError(response);
  }

  Future<List<AppEvent>> fetchEvents({
    required String baseUrl,
    required String token,
    String? query,
    String? category,
    bool availableOnly = false,
    bool bookedOnly = false,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (category != null &&
        category.trim().isNotEmpty &&
        category.trim().toLowerCase() != 'all') {
      params['category'] = category.trim();
    }
    if (availableOnly) {
      params['available'] = 'true';
    }
    if (bookedOnly) {
      params['booked'] = 'true';
    }

    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/events/', params),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response);
      if (data is! List) {
        throw const ApiException(message: 'Unexpected events response format.');
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map((item) => AppEvent.fromBackendJson(item, baseUrl: baseUrl))
          .toList();
    }
    throw _buildError(response);
  }

  Future<AppEvent> createEvent({
    required String baseUrl,
    required String token,
    required EventRequestPayload payload,
  }) async {
    final uri = _uri(baseUrl, '/api/events/');
    final http.Response response;
    if (payload.hasImageUpload) {
      response = await _sendMultipart(
        method: 'POST',
        uri: uri,
        token: token,
        fields: payload.toMultipartFields(),
        fileField: 'image',
        fileBytes: payload.imageBytes!,
        filename: payload.imageFilename!,
      );
    } else {
      response = await _send(
        () => _client.post(
          uri,
          headers: _headers(token: token),
          body: jsonEncode(payload.toJson()),
        ),
      );
    }
    if (response.statusCode == 201) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return AppEvent.fromBackendJson(data, baseUrl: baseUrl);
    }
    throw _buildError(response);
  }

  Future<AppEvent> updateEvent({
    required String baseUrl,
    required String token,
    required int eventId,
    required EventRequestPayload payload,
  }) async {
    final uri = _uri(baseUrl, '/api/events/$eventId/');
    final http.Response response;
    if (payload.hasImageUpload) {
      response = await _sendMultipart(
        method: 'PATCH',
        uri: uri,
        token: token,
        fields: payload.toMultipartFields(),
        fileField: 'image',
        fileBytes: payload.imageBytes!,
        filename: payload.imageFilename!,
      );
    } else {
      response = await _send(
        () => _client.patch(
          uri,
          headers: _headers(token: token),
          body: jsonEncode(payload.toJson()),
        ),
      );
    }
    if (response.statusCode == 200) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return AppEvent.fromBackendJson(data, baseUrl: baseUrl);
    }
    throw _buildError(response);
  }

  Future<void> deleteEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.delete(
        _uri(baseUrl, '/api/events/$eventId/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      return;
    }
    throw _buildError(response);
  }

  // --- Event Guests / Speakers ---

  Future<List<EventGuest>> fetchEventGuests({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/events/$eventId/guests/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response);
      if (data is! List) return const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map((item) => EventGuest.fromJson(item, baseUrl: baseUrl))
          .toList();
    }
    throw _buildError(response);
  }

  Future<EventGuest> addEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required GuestRequestPayload payload,
  }) async {
    final uri = _uri(baseUrl, '/api/events/$eventId/guests/');
    final http.Response response;
    if (payload.hasPhotoUpload) {
      response = await _sendMultipart(
        method: 'POST',
        uri: uri,
        token: token,
        fields: payload.toMultipartFields(),
        fileField: 'photo',
        fileBytes: payload.photoBytes!,
        filename: payload.photoFilename!,
      );
    } else {
      response = await _send(
        () => _client.post(
          uri,
          headers: _headers(token: token),
          body: jsonEncode(payload.toJson()),
        ),
      );
    }
    if (response.statusCode == 201) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return EventGuest.fromJson(data, baseUrl: baseUrl);
    }
    throw _buildError(response);
  }

  Future<EventGuest> updateEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
    required GuestRequestPayload payload,
  }) async {
    final uri = _uri(baseUrl, '/api/events/$eventId/guests/$guestId/');
    final http.Response response;
    if (payload.hasPhotoUpload) {
      response = await _sendMultipart(
        method: 'PATCH',
        uri: uri,
        token: token,
        fields: payload.toMultipartFields(),
        fileField: 'photo',
        fileBytes: payload.photoBytes!,
        filename: payload.photoFilename!,
      );
    } else {
      response = await _send(
        () => _client.patch(
          uri,
          headers: _headers(token: token),
          body: jsonEncode(payload.toJson()),
        ),
      );
    }
    if (response.statusCode == 200) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return EventGuest.fromJson(data, baseUrl: baseUrl);
    }
    throw _buildError(response);
  }

  Future<void> deleteEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
  }) async {
    final response = await _send(
      () => _client.delete(
        _uri(baseUrl, '/api/events/$eventId/guests/$guestId/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      return;
    }
    throw _buildError(response);
  }

  // --- Favorites (Server-Persisted) ---

  Future<List<AppEvent>> fetchFavorites({
    required String baseUrl,
    required String token,
  }) async {
    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/favorites/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response);
      if (data is! List) return const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map((item) => AppEvent.fromBackendJson(item, baseUrl: baseUrl))
          .toList();
    }
    throw _buildError(response);
  }

  Future<void> addFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.post(
        _uri(baseUrl, '/api/events/$eventId/favorite/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 201 || response.statusCode == 200) {
      return;
    }
    throw _buildError(response);
  }

  Future<void> removeFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.delete(
        _uri(baseUrl, '/api/events/$eventId/favorite/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      return;
    }
    throw _buildError(response);
  }

  // --- Bookings & Organizer Attendees ---

  Future<List<AppUser>> fetchEventBookings({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/events/$eventId/bookings/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response);
      if (data is! List) return const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(AppUser.fromJson)
          .toList();
    }
    throw _buildError(response);
  }

  Future<void> bookEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.post(
        _uri(baseUrl, '/api/events/$eventId/book/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 201) {
      return;
    }
    throw _buildError(response);
  }

  Future<void> cancelBooking({
    required String baseUrl,
    required String token,
    required int eventId,
  }) async {
    final response = await _send(
      () => _client.delete(
        _uri(baseUrl, '/api/events/$eventId/book/'),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 204 || response.statusCode == 200) {
      return;
    }
    throw _buildError(response);
  }

  // --- Manager User Administration ---

  Future<List<AppUser>> fetchUsers({
    required String baseUrl,
    required String token,
    String? query,
    UserRole? roleFilter,
  }) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    if (roleFilter != null && roleFilter != UserRole.unknown) {
      params['role'] = roleFilter.backendValue;
    }
    final response = await _send(
      () => _client.get(
        _uri(baseUrl, '/api/users/', params),
        headers: _headers(token: token),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response);
      if (data is! List) return const [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(AppUser.fromJson)
          .toList();
    }
    throw _buildError(response);
  }

  Future<AppUser> changeUserRole({
    required String baseUrl,
    required String token,
    required int userId,
    required UserRole role,
  }) async {
    final response = await _send(
      () => _client.patch(
        _uri(baseUrl, '/api/users/$userId/role/'),
        headers: _headers(token: token),
        body: jsonEncode({'role': role.backendValue}),
      ),
    );
    if (response.statusCode == 200) {
      final data = _decodeBody(response) as Map<String, dynamic>;
      return AppUser.fromJson(data);
    }
    throw _buildError(response);
  }
}
