import '../models/app_event.dart';
import '../models/event_guest.dart';
import '../models/user_session.dart';
import '../services/api_client.dart';

abstract class EventRepository {
  Future<List<AppEvent>> loadEvents({
    required String baseUrl,
    required String token,
    String? query,
    String? category,
    bool availableOnly = false,
    bool bookedOnly = false,
  });

  Future<List<AppEvent>> loadFavorites({
    required String baseUrl,
    required String token,
  });

  Future<void> addFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<void> removeFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<AppEvent> createEvent({
    required String baseUrl,
    required String token,
    required EventRequestPayload payload,
  });

  Future<AppEvent> updateEvent({
    required String baseUrl,
    required String token,
    required int eventId,
    required EventRequestPayload payload,
  });

  Future<void> deleteEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<List<EventGuest>> getEventGuests({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<EventGuest> addEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required GuestRequestPayload payload,
  });

  Future<EventGuest> updateEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
    required GuestRequestPayload payload,
  });

  Future<void> deleteEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
  });

  Future<List<AppUser>> getEventBookings({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<void> bookEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  });

  Future<void> cancelBooking({
    required String baseUrl,
    required String token,
    required int eventId,
  });
}

class HybridEventRepository implements EventRepository {
  HybridEventRepository({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<List<AppEvent>> loadEvents({
    required String baseUrl,
    required String token,
    String? query,
    String? category,
    bool availableOnly = false,
    bool bookedOnly = false,
  }) {
    return _apiClient.fetchEvents(
      baseUrl: baseUrl,
      token: token,
      query: query,
      category: category,
      availableOnly: availableOnly,
      bookedOnly: bookedOnly,
    );
  }

  @override
  Future<List<AppEvent>> loadFavorites({
    required String baseUrl,
    required String token,
  }) {
    return _apiClient.fetchFavorites(baseUrl: baseUrl, token: token);
  }

  @override
  Future<void> addFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.addFavorite(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<void> removeFavorite({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.removeFavorite(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<AppEvent> createEvent({
    required String baseUrl,
    required String token,
    required EventRequestPayload payload,
  }) {
    return _apiClient.createEvent(
      baseUrl: baseUrl,
      token: token,
      payload: payload,
    );
  }

  @override
  Future<AppEvent> updateEvent({
    required String baseUrl,
    required String token,
    required int eventId,
    required EventRequestPayload payload,
  }) {
    return _apiClient.updateEvent(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
      payload: payload,
    );
  }

  @override
  Future<void> deleteEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.deleteEvent(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<List<EventGuest>> getEventGuests({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.fetchEventGuests(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<EventGuest> addEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required GuestRequestPayload payload,
  }) {
    return _apiClient.addEventGuest(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
      payload: payload,
    );
  }

  @override
  Future<EventGuest> updateEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
    required GuestRequestPayload payload,
  }) {
    return _apiClient.updateEventGuest(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
      guestId: guestId,
      payload: payload,
    );
  }

  @override
  Future<void> deleteEventGuest({
    required String baseUrl,
    required String token,
    required int eventId,
    required int guestId,
  }) {
    return _apiClient.deleteEventGuest(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
      guestId: guestId,
    );
  }

  @override
  Future<List<AppUser>> getEventBookings({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.fetchEventBookings(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<void> bookEvent({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.bookEvent(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }

  @override
  Future<void> cancelBooking({
    required String baseUrl,
    required String token,
    required int eventId,
  }) {
    return _apiClient.cancelBooking(
      baseUrl: baseUrl,
      token: token,
      eventId: eventId,
    );
  }
}
