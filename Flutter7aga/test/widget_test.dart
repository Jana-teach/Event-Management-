import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter7aga/main.dart';
import 'package:flutter7aga/models/app_event.dart';
import 'package:flutter7aga/models/event_guest.dart';
import 'package:flutter7aga/models/user_session.dart';
import 'package:flutter7aga/services/api_client.dart';
import 'package:flutter7aga/services/map_launcher.dart';
import 'package:flutter7aga/state/app_controller.dart';

class _FakeBackendState {
  int nextEventId = 10;
  int nextGuestId = 100;
  final Set<int> userFavorites = {};
  final List<Map<String, dynamic>> users = [
    {'id': 1, 'name': 'Boss Manager', 'email': 'boss@x.com', 'role': 'manager'},
    {'id': 2, 'name': 'Org Account', 'email': 'org@x.com', 'role': 'organizer'},
    {'id': 3, 'name': 'Ali Attendee', 'email': 'ali@x.com', 'role': 'user'},
  ];

  final List<Map<String, dynamic>> events = [
    {
      'id': 1,
      'title': 'CARERHA Women Health & Wellness Summit',
      'details': 'Flagship CARERHA summit with panels and workshops.',
      'place': 'Cairo International Convention Center',
      'address': 'El-Nasr Rd, Nasr City, Cairo, Egypt',
      'latitude': 30.0686,
      'longitude': 31.3095,
      'category': 'Health & Wellness',
      'date': '2026-12-22',
      'time': '10:00:00',
      'capacity': 240,
      'created_by': 2,
      'organizer_name': 'Org Account',
      'booked_count': 2,
      'available_seats': 238,
      'booked_by_me': false,
      'is_favorited': false,
      'image_url': null,
      'is_demo': true,
      'guests': [
        {
          'id': 50,
          'event': 1,
          'name': 'Dr. Salma Nabil',
          'title': 'Preventive Care Specialist (Sample Guest)',
          'bio': 'Leads wellness workshops.',
          'photo_url': null,
          'is_sample': true,
        },
      ],
    },
  ];

  MockClient createClient() {
    return MockClient((request) async {
      final path = request.url.path;
      final auth = request.headers['Authorization'];

      if (path == '/api/login/' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final email = body['email']?.toString() ?? '';
        final matched = users.firstWhere(
          (u) => u['email'].toString().toLowerCase() == email.toLowerCase(),
          orElse: () => {'id': 3, 'role': 'user', 'name': 'PARTICIPANT'},
        );
        final role = matched['role'].toString();
        return http.Response(
          jsonEncode({
            'id': matched['id'],
            'token': 'tok_$email',
            'role': role,
            'name': matched['name'],
          }),
          200,
        );
      }

      if (path == '/api/users/' && request.method == 'GET') {
        if (auth != 'Token tok_boss@x.com') {
          return http.Response(jsonEncode({'error': 'Not allowed'}), 403);
        }
        final q = (request.url.queryParameters['q'] ?? '').toLowerCase();
        final role = (request.url.queryParameters['role'] ?? '').toLowerCase();
        final filtered = users.where((u) {
          if (q.isNotEmpty &&
              !u['name'].toString().toLowerCase().contains(q) &&
              !u['email'].toString().toLowerCase().contains(q)) {
            return false;
          }
          if (role.isNotEmpty && u['role'].toString().toLowerCase() != role) {
            return false;
          }
          return true;
        }).toList();
        return http.Response(jsonEncode(filtered), 200);
      }

      final matchUserRole = RegExp(r'^/api/users/(\d+)/role/$').firstMatch(path);
      if (matchUserRole != null && request.method == 'PATCH') {
        if (auth != 'Token tok_boss@x.com') {
          return http.Response(jsonEncode({'error': 'Not allowed'}), 403);
        }
        final uid = int.parse(matchUserRole.group(1)!);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final idx = users.indexWhere((u) => u['id'] == uid);
        if (idx == -1) return http.Response('', 404);
        users[idx]['role'] = body['role'];
        return http.Response(jsonEncode(users[idx]), 200);
      }

      if (path == '/api/events/' && request.method == 'GET') {
        final q = (request.url.queryParameters['q'] ?? '').toLowerCase();
        final cat = (request.url.queryParameters['category'] ?? '').toLowerCase();
        final authEmail = auth?.replaceFirst('Token tok_', '') ?? '';
        final authUser = users.where((u) => u['email'] == authEmail).firstOrNull;
        final list = events.where((e) {
          if (authUser != null &&
              authUser['role'] == 'organizer' &&
              e['created_by'] != authUser['id']) {
            return false;
          }
          if (q.isNotEmpty) {
            final hay =
                '${e['title']} ${e['details']} ${e['category']} ${e['place']} ${e['address']}'
                    .toLowerCase();
            if (!hay.contains(q)) return false;
          }
          if (cat.isNotEmpty &&
              e['category'].toString().toLowerCase() != cat) {
            return false;
          }
          return true;
        }).map((e) {
          final id = e['id'] as int;
          return {...e, 'is_favorited': userFavorites.contains(id)};
        }).toList();
        return http.Response(jsonEncode(list), 200);
      }

      if (path == '/api/events/' && request.method == 'POST') {
        final authEmail = auth?.replaceFirst('Token tok_', '') ?? '';
        final authUser = users.where((u) => u['email'] == authEmail).firstOrNull;
        if (authUser == null || authUser['role'] != 'organizer') {
          return http.Response(jsonEncode({'error': 'Not allowed'}), 403);
        }
        final isMultipart =
            request.headers['content-type']?.contains('multipart/form-data') ??
                false;
        String title = 'Multipart Event';
        if (!isMultipart) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          title = body['title'].toString();
        } else {
          final rawText = utf8.decode(request.bodyBytes, allowMalformed: true);
          if (rawText.contains('Organizer Summit')) {
            title = 'Organizer Summit';
          }
        }
        final id = nextEventId++;
        final created = {
          'id': id,
          'title': title,
          'details': 'Published by organizer.',
          'place': 'Cairo Tech Hub',
          'address': 'Downtown Cairo',
          'latitude': 30.0444,
          'longitude': 31.2357,
          'category': 'Tech & Design',
          'date': '2027-02-01',
          'time': '17:30',
          'capacity': 100,
          'created_by': authUser['id'],
          'organizer_name': authUser['name'],
          'booked_count': 0,
          'available_seats': 100,
          'booked_by_me': false,
          'is_favorited': false,
          'image_url': null,
          'is_demo': false,
          'guests': [],
        };
        events.add(created);
        return http.Response(jsonEncode(created), 201);
      }

      final matchGuests =
          RegExp(r'^/api/events/(\d+)/guests/$').firstMatch(path);
      if (matchGuests != null) {
        final eid = int.parse(matchGuests.group(1)!);
        final idx = events.indexWhere((e) => e['id'] == eid);
        if (idx == -1) return http.Response('', 404);
        final guests = (events[idx]['guests'] as List).cast<Map<String, dynamic>>();
        if (request.method == 'GET') {
          return http.Response(jsonEncode(guests), 200);
        }
        if (request.method == 'POST') {
          final authEmail = auth?.replaceFirst('Token tok_', '') ?? '';
          final authUser =
              users.where((u) => u['email'] == authEmail).firstOrNull;
          if (authUser == null ||
              (authUser['role'] != 'manager' &&
                  !(authUser['role'] == 'organizer' &&
                      events[idx]['created_by'] == authUser['id']))) {
            return http.Response(jsonEncode({'error': 'Not allowed'}), 403);
          }
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final g = {
            'id': nextGuestId++,
            'event': eid,
            'name': body['name'],
            'title': body['title'] ?? '',
            'bio': body['bio'] ?? '',
            'photo_url': null,
            'is_sample': false,
          };
          guests.add(g);
          return http.Response(jsonEncode(g), 201);
        }
      }

      if (path == '/api/favorites/' && request.method == 'GET') {
        final favs = events
            .where((e) => userFavorites.contains(e['id'] as int))
            .map((e) => {...e, 'is_favorited': true})
            .toList();
        return http.Response(jsonEncode(favs), 200);
      }

      final matchFav =
          RegExp(r'^/api/events/(\d+)/favorite/$').firstMatch(path);
      if (matchFav != null) {
        final eid = int.parse(matchFav.group(1)!);
        if (request.method == 'POST') {
          userFavorites.add(eid);
          return http.Response(
              jsonEncode({'is_favorited': true, 'event_id': eid}), 201);
        }
        if (request.method == 'DELETE') {
          userFavorites.remove(eid);
          return http.Response('', 204);
        }
      }

      final matchBook = RegExp(r'^/api/events/(\d+)/book/$').firstMatch(path);
      if (matchBook != null) {
        final id = int.parse(matchBook.group(1)!);
        if (auth != 'Token tok_ali@x.com') {
          return http.Response(jsonEncode({'error': 'Not allowed'}), 403);
        }
        final idx = events.indexWhere((e) => e['id'] == id);
        if (idx == -1) return http.Response('', 404);
        if (request.method == 'POST') {
          events[idx]['booked_by_me'] = true;
          events[idx]['booked_count'] = (events[idx]['booked_count'] as int) + 1;
          events[idx]['available_seats'] =
              (events[idx]['available_seats'] as int) - 1;
          return http.Response(jsonEncode({'message': 'Booked'}), 201);
        }
        if (request.method == 'DELETE') {
          events[idx]['booked_by_me'] = false;
          events[idx]['booked_count'] = (events[idx]['booked_count'] as int) - 1;
          events[idx]['available_seats'] =
              (events[idx]['available_seats'] as int) + 1;
          return http.Response('', 204);
        }
      }

      return http.Response('', 404);
    });
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('MapLauncher builds accurate coordinate URLs', () {
    final withCoords = AppEvent(
      id: 'event_1',
      backendId: 1,
      title: 'CARERHA',
      details: 'D',
      place: 'Cairo Convention Center',
      address: 'Nasr City, Cairo',
      latitude: 30.0686,
      longitude: 31.3095,
      date: DateTime(2026, 12, 22),
      time: '10:00',
      capacity: 240,
      bookedCount: 2,
      availableSeats: 238,
      category: 'Health & Wellness',
    );
    final googleUri = MapLauncher.buildGoogleMapsWebUri(withCoords);
    expect(googleUri?.queryParameters['query'], '30.0686,31.3095');
  });

  testWidgets(
      'User flow: speakers shown, backend-persisted favorites, debounced search, zero prices',
      (tester) async {
    final backend = _FakeBackendState();
    final apiClient = ApiClient(httpClient: backend.createClient());
    final controller = AppController(apiClient: apiClient);
    await controller.init();
    await controller.login(email: 'ali@x.com', password: 'pass123');

    await tester.pumpWidget(EventPulseApp(controller: controller));
    await tester.pumpAndSettle();

    // No price symbols or dev labels on cards
    expect(find.textContaining('\$'), findsNothing);
    expect(find.text('Demo Event'), findsNothing);
    expect(find.text('CARERHA Women Health & Wellness Summit'), findsOneWidget);

    // Search via debounced backend call and handle no-match empty state
    await tester.enterText(find.byType(TextField).first, 'nonexistent');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining('No events found'), findsOneWidget);

    // Clear search -> CARERHA returns
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('CARERHA Women Health & Wellness Summit'), findsOneWidget);

    // Favorite via heart icon -> persists on backend across app restart
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pumpAndSettle();
    expect(controller.favoriteEvents.length, 1);

    final restarted = AppController(apiClient: apiClient);
    await restarted.init();
    expect(restarted.favoriteEvents.length, 1);

    // Open Event Details -> Speakers & Guests section shown, no clickable attendee profiles
    await tester.tap(find.text('CARERHA Women Health & Wellness Summit'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -480));
    await tester.pumpAndSettle();
    expect(find.text('Speakers & Guests'), findsOneWidget);
    expect(find.text('Dr. Salma Nabil'), findsOneWidget);
    expect(find.text('Participant Profile'), findsNothing);

    // Remove favorite from detail view -> updates Favorites list
    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pumpAndSettle();
    expect(controller.favoriteEvents, isEmpty);
  });

  testWidgets('Organizer creates event and manages Speakers & Guests',
      (tester) async {
    final backend = _FakeBackendState();
    final apiClient = ApiClient(httpClient: backend.createClient());
    final controller = AppController(apiClient: apiClient);
    await controller.init();
    await controller.login(email: 'org@x.com', password: 'pass123');

    await tester.pumpWidget(EventPulseApp(controller: controller));
    await tester.pumpAndSettle();

    final created = await controller.createEvent(
      EventRequestPayload(
        title: 'Organizer Summit',
        details: 'Event with cover image and speaker.',
        place: 'Cairo Tech Hub',
        address: 'Downtown Cairo',
        latitude: 30.0444,
        longitude: 31.2357,
        category: 'Tech & Design',
        date: '2027-02-01',
        time: '17:30',
        capacity: 100,
        imageBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        imageFilename: 'cover.jpg',
      ),
    );
    await controller.addEventGuest(
      eventId: created.backendId!,
      payload: const GuestRequestPayload(
        name: 'Eng. Karim Adel',
        title: 'Lead Architect',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      controller.allEvents
          .firstWhere((e) => e.backendId == created.backendId)
          .guests
          .any((g) => g.name == 'Eng. Karim Adel'),
      isTrue,
    );
  });

  testWidgets('Manager changes user role via dropdown with confirmation & persistence',
      (tester) async {
    final backend = _FakeBackendState();
    final apiClient = ApiClient(httpClient: backend.createClient());
    final controller = AppController(apiClient: apiClient);
    await controller.init();
    await controller.login(email: 'boss@x.com', password: 'pass123');

    await tester.pumpWidget(EventPulseApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Event Hub • Role & Access'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -360));
    await tester.pumpAndSettle();
    expect(find.text('Ali Attendee'), findsOneWidget);

    // Open dropdown for Ali Attendee (currently 'User') and select 'Organizer'
    final dropdown = find.byType(DropdownButtonFormField<UserRole>).last;
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Organizer').last);
    await tester.pumpAndSettle();

    // Confirm role change dialog
    expect(find.text('Confirm Role Change'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      backend.users.firstWhere((u) => u['email'] == 'ali@x.com')['role'],
      'organizer',
    );
  });

  testWidgets(
      'Ownership & terminology: Organizer sees only own events, Manager sees all, Participant labels shown',
      (tester) async {
    final backend = _FakeBackendState();
    backend.users.add({
      'id': 4,
      'name': 'Org Two',
      'email': 'org2@x.com',
      'role': 'organizer',
    });
    backend.events.add({
      'id': 2,
      'title': 'Org Two Exclusive Summit',
      'details': 'Owned by Org Two',
      'place': 'Alexandria Hall',
      'address': 'Alexandria',
      'latitude': null,
      'longitude': null,
      'category': 'Tech & Design',
      'date': '2026-12-28',
      'time': '14:00:00',
      'capacity': 50,
      'created_by': 4,
      'organizer_name': 'Org Two',
      'booked_count': 0,
      'available_seats': 50,
      'booked_by_me': false,
      'is_favorited': false,
      'image_url': null,
      'is_demo': false,
      'guests': <Map<String, dynamic>>[],
    });

    final apiClient = ApiClient(httpClient: backend.createClient());
    final controller = AppController(apiClient: apiClient);
    await controller.init();

    // Organizer 1 logs in -> sees only Event 1, never Event 2
    await controller.login(email: 'org@x.com', password: 'pass123');
    await tester.pumpWidget(EventPulseApp(controller: controller));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('My Events'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CARERHA Women Health & Wellness Summit'), findsOneWidget);
    expect(find.text('Org Two Exclusive Summit'), findsNothing);
    expect(find.text('Participants'), findsWidgets);

    // Manager logs in -> sees Participants label and All Events from both organizers
    await controller.login(email: 'boss@x.com', password: 'pass123');
    await tester.pumpAndSettle();
    expect(find.text('Participants'), findsWidgets);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('All Events'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CARERHA Women Health & Wellness Summit'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Org Two Exclusive Summit'), findsOneWidget);
  });
}
