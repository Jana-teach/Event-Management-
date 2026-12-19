import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_config.dart';
import '../models/app_event.dart';
import '../models/event_guest.dart';
import '../models/user_session.dart';
import '../repositories/event_repository.dart';
import '../services/api_client.dart';

class AppController extends ChangeNotifier {
  AppController({
    ApiClient? apiClient,
    EventRepository? repository,
  }) : _apiClient = apiClient ?? ApiClient() {
    _repository = repository ?? HybridEventRepository(apiClient: _apiClient);
  }

  final ApiClient _apiClient;
  late final EventRepository _repository;

  static const String _keyBaseUrl = 'api_base_url';
  static const String _keyUserId = 'auth_user_id';
  static const String _keyToken = 'auth_token';
  static const String _keyRole = 'auth_role';
  static const String _keyEmail = 'auth_email';

  SharedPreferences? _prefs;
  String _baseUrl = ApiConfig.defaultBaseUrl;
  UserSession? _session;
  bool _initializing = true;
  bool _authBusy = false;
  bool _eventsLoading = false;
  bool _favoritesLoading = false;
  String? _eventsError;
  String? _favoritesError;

  List<AppEvent> _allEvents = const [];
  List<AppEvent> _searchResults = const [];
  List<AppEvent> _favoriteEvents = const [];
  String _activeQuery = '';
  String _activeCategory = 'All';
  bool _availableOnly = false;

  String get baseUrl => _baseUrl;
  UserSession? get session => _session;
  bool get isAuthenticated => _session != null && _session!.token.isNotEmpty;
  bool get isInitializing => _initializing;
  bool get isAuthBusy => _authBusy;
  bool get isEventsLoading => _eventsLoading;
  bool get isFavoritesLoading => _favoritesLoading;
  String? get eventsError => _eventsError;
  String? get favoritesError => _favoritesError;

  String get activeQuery => _activeQuery;
  String get activeCategory => _activeCategory;
  bool get availableOnly => _availableOnly;
  bool get hasActiveSearchOrFilter =>
      _activeQuery.isNotEmpty ||
      _activeCategory != 'All' ||
      _availableOnly;

  List<AppEvent> get allEvents => List.unmodifiable(_allEvents);
  List<AppEvent> get visibleHomeEvents => List.unmodifiable(
        hasActiveSearchOrFilter ? _searchResults : _allEvents,
      );
  List<AppEvent> get favoriteEvents => List.unmodifiable(_favoriteEvents);
  List<AppEvent> get bookedEvents =>
      _allEvents.where((e) => e.bookedByMe).toList();

  List<AppEvent> get myManagedEvents {
    final session = _session;
    if (session == null) return const [];
    if (session.role == UserRole.manager) {
      return List.unmodifiable(_allEvents);
    }
    if (session.role == UserRole.organizer) {
      if (session.userId != null) {
        return List.unmodifiable(
          _allEvents.where((e) => e.createdBy == session.userId),
        );
      }
      return List.unmodifiable(_allEvents);
    }
    return const [];
  }

  bool canManageEvent(AppEvent event) {
    final session = _session;
    if (session == null) return false;
    if (session.role == UserRole.manager) return true;
    if (session.role == UserRole.organizer) {
      if (session.userId == null) return true;
      return event.createdBy == session.userId;
    }
    return false;
  }

  bool isFavorite(AppEvent event) {
    if (event.backendId != null) {
      if (_favoriteEvents.any((f) => f.backendId == event.backendId)) {
        return true;
      }
      for (final e in _allEvents) {
        if (e.backendId == event.backendId) return e.isFavorited;
      }
    }
    return event.isFavorited;
  }

  bool isBooked(AppEvent event) => event.bookedByMe;

  Future<void> init() async {
    _initializing = true;
    notifyListeners();

    _prefs = await SharedPreferences.getInstance();
    final savedUrl = _prefs?.getString(_keyBaseUrl);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = ApiConfig.normalizeBaseUrl(savedUrl);
    }

    final userId = _prefs?.getInt(_keyUserId);
    final token = _prefs?.getString(_keyToken);
    final roleStr = _prefs?.getString(_keyRole);
    final email = _prefs?.getString(_keyEmail);

    if (token != null &&
        token.isNotEmpty &&
        email != null &&
        email.isNotEmpty &&
        UserRole.fromBackend(roleStr) != UserRole.unknown) {
      final role = UserRole.fromBackend(roleStr);
      _session = UserSession(
        userId: userId,
        token: token,
        role: role,
        email: email,
        displayName: _loadDisplayName(email),
      );
      _initializing = false;
      notifyListeners();
      if (userId == null) {
        await _syncCurrentUserId();
      }
      await Future.wait([refreshEvents(), refreshFavorites()]);
      return;
    }

    _initializing = false;
    notifyListeners();
  }

  Future<void> _syncCurrentUserId() async {
    final session = _session;
    if (session == null || session.userId != null) return;
    try {
      final me = await _apiClient.fetchCurrentUser(
        baseUrl: _baseUrl,
        token: session.token,
      );
      if (_session?.token == session.token) {
        _session = _session!.copyWith(
          userId: me.id,
          displayName:
              me.name.trim().isNotEmpty ? me.name.trim() : session.displayName,
        );
        await _prefs?.setInt(_keyUserId, me.id);
        notifyListeners();
      }
    } catch (_) {
      // Ignore if /api/me/ is unavailable (e.g., older mocks).
    }
  }

  String _namePrefKey(String email) => 'profile_name_${email.toLowerCase()}';

  String _loadDisplayName(String email) {
    final stored = _prefs?.getString(_namePrefKey(email));
    if (stored != null && stored.trim().isNotEmpty) {
      return stored.trim();
    }
    final localPart = email.split('@').first;
    if (localPart.isEmpty) return 'Member';
    return localPart[0].toUpperCase() + localPart.substring(1);
  }

  Future<void> updateBaseUrl(String rawUrl) async {
    _baseUrl = ApiConfig.normalizeBaseUrl(rawUrl);
    await _prefs?.setString(_keyBaseUrl, _baseUrl);
    notifyListeners();
    if (isAuthenticated) {
      await Future.wait([refreshEvents(), refreshFavorites()]);
    }
  }

  Future<void> updateLocalDisplayName(String name) async {
    final session = _session;
    final trimmed = name.trim();
    if (session == null || trimmed.isEmpty) return;
    await _prefs?.setString(_namePrefKey(session.email), trimmed);
    _session = session.copyWith(displayName: trimmed);
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    _authBusy = true;
    notifyListeners();
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final result = await _apiClient.login(
        baseUrl: _baseUrl,
        email: normalizedEmail,
        password: password,
      );
      if (result.name.trim().isNotEmpty) {
        await _prefs?.setString(
          _namePrefKey(normalizedEmail),
          result.name.trim(),
        );
      }
      _session = UserSession(
        userId: result.userId,
        token: result.token,
        role: result.role,
        email: normalizedEmail,
        displayName: result.name.trim().isNotEmpty
            ? result.name.trim()
            : _loadDisplayName(normalizedEmail),
      );
      if (result.userId != null) {
        await _prefs?.setInt(_keyUserId, result.userId!);
      } else {
        await _prefs?.remove(_keyUserId);
      }
      await _prefs?.setString(_keyToken, result.token);
      await _prefs?.setString(_keyRole, result.role.backendValue);
      await _prefs?.setString(_keyEmail, normalizedEmail);
      await Future.wait([refreshEvents(), refreshFavorites()]);
    } finally {
      _authBusy = false;
      notifyListeners();
    }
  }

  Future<void> signupAndLogin({
    required String name,
    required String email,
    required String password,
  }) async {
    _authBusy = true;
    notifyListeners();
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final createdUser = await _apiClient.signup(
        baseUrl: _baseUrl,
        name: name.trim(),
        email: normalizedEmail,
        password: password,
      );
      await _prefs?.setString(
        _namePrefKey(normalizedEmail),
        createdUser.name.isNotEmpty ? createdUser.name : name.trim(),
      );
      final result = await _apiClient.login(
        baseUrl: _baseUrl,
        email: normalizedEmail,
        password: password,
      );
      final effectiveUserId = result.userId ?? createdUser.id;
      _session = UserSession(
        userId: effectiveUserId,
        token: result.token,
        role: result.role,
        email: normalizedEmail,
        displayName: createdUser.name.isNotEmpty
            ? createdUser.name
            : _loadDisplayName(normalizedEmail),
      );
      await _prefs?.setInt(_keyUserId, effectiveUserId);
      await _prefs?.setString(_keyToken, result.token);
      await _prefs?.setString(_keyRole, result.role.backendValue);
      await _prefs?.setString(_keyEmail, normalizedEmail);
      await Future.wait([refreshEvents(), refreshFavorites()]);
    } finally {
      _authBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _prefs?.remove(_keyUserId);
    await _prefs?.remove(_keyToken);
    await _prefs?.remove(_keyRole);
    await _prefs?.remove(_keyEmail);
    _session = null;
    _allEvents = const [];
    _searchResults = const [];
    _favoriteEvents = const [];
    _activeQuery = '';
    _activeCategory = 'All';
    _availableOnly = false;
    _eventsError = null;
    _favoritesError = null;
    notifyListeners();
  }

  Future<void> refreshEvents() async {
    final session = _session;
    if (session == null) return;
    _eventsLoading = true;
    _eventsError = null;
    notifyListeners();

    try {
      _allEvents = await _repository.loadEvents(
        baseUrl: _baseUrl,
        token: session.token,
      );
      if (hasActiveSearchOrFilter) {
        _searchResults = await _repository.loadEvents(
          baseUrl: _baseUrl,
          token: session.token,
          query: _activeQuery,
          category: _activeCategory,
          availableOnly: _availableOnly,
        );
      } else {
        _searchResults = _allEvents;
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return;
      }
      _eventsError = e.message;
    } finally {
      _eventsLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchEvents({
    String? query,
    String? category,
    bool? availableOnly,
  }) async {
    final session = _session;
    if (session == null) return;
    _activeQuery = (query ?? _activeQuery).trim();
    _activeCategory = category ?? _activeCategory;
    _availableOnly = availableOnly ?? _availableOnly;

    _eventsLoading = true;
    _eventsError = null;
    notifyListeners();

    try {
      final results = await _repository.loadEvents(
        baseUrl: _baseUrl,
        token: session.token,
        query: _activeQuery,
        category: _activeCategory,
        availableOnly: _availableOnly,
      );
      _searchResults = results;
      if (!hasActiveSearchOrFilter) {
        _allEvents = results;
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return;
      }
      _eventsError = e.message;
    } finally {
      _eventsLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshFavorites() async {
    final session = _session;
    if (session == null) return;
    _favoritesLoading = true;
    _favoritesError = null;
    notifyListeners();

    try {
      _favoriteEvents = await _repository.loadFavorites(
        baseUrl: _baseUrl,
        token: session.token,
      );
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return;
      }
      _favoritesError = e.message;
    } finally {
      _favoritesLoading = false;
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(AppEvent event) async {
    final session = _session;
    final eventId = event.backendId;
    if (session == null || eventId == null) return;

    final nextState = !isFavorite(event);
    if (nextState) {
      await _repository.addFavorite(
        baseUrl: _baseUrl,
        token: session.token,
        eventId: eventId,
      );
    } else {
      await _repository.removeFavorite(
        baseUrl: _baseUrl,
        token: session.token,
        eventId: eventId,
      );
    }

    _allEvents = _allEvents
        .map((e) => e.backendId == eventId ? e.copyWith(isFavorited: nextState) : e)
        .toList();
    _searchResults = _searchResults
        .map((e) => e.backendId == eventId ? e.copyWith(isFavorited: nextState) : e)
        .toList();
    await refreshFavorites();
  }

  Future<void> bookEvent(AppEvent event) async {
    final session = _session;
    if (session == null) {
      throw const ApiException(message: 'Please sign in first.');
    }
    if (session.role != UserRole.user) {
      throw const ApiException(
        message: 'Only participant accounts can reserve spots.',
        statusCode: 403,
      );
    }
    final eventId = event.backendId;
    if (eventId == null) {
      throw const ApiException(message: 'Invalid event.');
    }

    await _repository.bookEvent(
      baseUrl: _baseUrl,
      token: session.token,
      eventId: eventId,
    );
    await Future.wait([refreshEvents(), refreshFavorites()]);
  }

  Future<void> cancelBooking(AppEvent event) async {
    final session = _session;
    if (session == null) {
      throw const ApiException(message: 'Please sign in first.');
    }
    if (session.role != UserRole.user) {
      throw const ApiException(
        message: 'Only participant accounts can cancel reservations.',
        statusCode: 403,
      );
    }
    final eventId = event.backendId;
    if (eventId == null) return;

    await _repository.cancelBooking(
      baseUrl: _baseUrl,
      token: session.token,
      eventId: eventId,
    );
    await Future.wait([refreshEvents(), refreshFavorites()]);
  }

  void _requireOrganizer() {
    if (_session == null) {
      throw const ApiException(message: 'Please sign in first.', statusCode: 401);
    }
    if (_session!.role != UserRole.organizer) {
      throw const ApiException(
        message: 'Organizer permissions required.',
        statusCode: 403,
      );
    }
  }

  void _requireEventManager() {
    if (_session == null) {
      throw const ApiException(message: 'Please sign in first.', statusCode: 401);
    }
    if (_session!.role != UserRole.organizer &&
        _session!.role != UserRole.manager) {
      throw const ApiException(
        message: 'Organizer or Manager permissions required.',
        statusCode: 403,
      );
    }
  }

  Future<AppEvent> createEvent(EventRequestPayload payload) async {
    _requireOrganizer();
    final created = await _repository.createEvent(
      baseUrl: _baseUrl,
      token: _session!.token,
      payload: payload,
    );
    await refreshEvents();
    return created;
  }

  Future<AppEvent> updateEvent({
    required int eventId,
    required EventRequestPayload payload,
  }) async {
    _requireEventManager();
    final updated = await _repository.updateEvent(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
      payload: payload,
    );
    await Future.wait([refreshEvents(), refreshFavorites()]);
    return updated;
  }

  Future<void> deleteEvent(int eventId) async {
    _requireEventManager();
    await _repository.deleteEvent(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
    );
    await Future.wait([refreshEvents(), refreshFavorites()]);
  }

  Future<List<EventGuest>> fetchEventGuests(int eventId) async {
    if (_session == null) {
      throw const ApiException(message: 'Please sign in first.', statusCode: 401);
    }
    return _repository.getEventGuests(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
    );
  }

  Future<EventGuest> addEventGuest({
    required int eventId,
    required GuestRequestPayload payload,
  }) async {
    _requireEventManager();
    final guest = await _repository.addEventGuest(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
      payload: payload,
    );
    await refreshEvents();
    return guest;
  }

  Future<EventGuest> updateEventGuest({
    required int eventId,
    required int guestId,
    required GuestRequestPayload payload,
  }) async {
    _requireEventManager();
    final guest = await _repository.updateEventGuest(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
      guestId: guestId,
      payload: payload,
    );
    await refreshEvents();
    return guest;
  }

  Future<void> deleteEventGuest({
    required int eventId,
    required int guestId,
  }) async {
    _requireEventManager();
    await _repository.deleteEventGuest(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
      guestId: guestId,
    );
    await refreshEvents();
  }

  Future<List<AppUser>> fetchEventAttendees(int eventId) async {
    _requireEventManager();
    return _repository.getEventBookings(
      baseUrl: _baseUrl,
      token: _session!.token,
      eventId: eventId,
    );
  }

  Future<List<AppUser>> fetchUsersForManager({
    String? query,
    UserRole? roleFilter,
  }) async {
    if (_session == null || _session!.role != UserRole.manager) {
      throw const ApiException(
        message: 'Manager permissions required.',
        statusCode: 403,
      );
    }
    return _apiClient.fetchUsers(
      baseUrl: _baseUrl,
      token: _session!.token,
      query: query,
      roleFilter: roleFilter,
    );
  }

  Future<AppUser> changeUserRoleForManager({
    required int userId,
    required UserRole role,
  }) async {
    if (_session == null || _session!.role != UserRole.manager) {
      throw const ApiException(
        message: 'Manager permissions required.',
        statusCode: 403,
      );
    }
    return _apiClient.changeUserRole(
      baseUrl: _baseUrl,
      token: _session!.token,
      userId: userId,
      role: role,
    );
  }
}
