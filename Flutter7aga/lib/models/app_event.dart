import 'dart:typed_data';

import 'event_guest.dart';

class AppEvent {
  const AppEvent({
    required this.id,
    required this.title,
    required this.details,
    required this.place,
    required this.date,
    required this.time,
    required this.capacity,
    required this.bookedCount,
    required this.availableSeats,
    required this.category,
    this.backendId,
    this.createdBy,
    this.address = '',
    this.latitude,
    this.longitude,
    this.imageUrl,
    this.organizerName,
    this.bookedByMe = false,
    this.isFavorited = false,
    this.isDemoRecord = false,
    this.guests = const [],
  });

  final String id;
  final int? backendId;
  final String title;
  final String details;
  final String place;
  final String address;
  final double? latitude;
  final double? longitude;
  final DateTime date;
  final String time;
  final int capacity;
  final int bookedCount;
  final int availableSeats;
  final int? createdBy;
  final String category;
  final String? imageUrl;
  final String? organizerName;
  final bool bookedByMe;
  final bool isFavorited;
  final bool isDemoRecord;
  final List<EventGuest> guests;

  bool get isFull => availableSeats <= 0;
  bool get hasCoordinates => latitude != null && longitude != null;

  String get readableLocation {
    if (address.trim().isNotEmpty) return '$place, $address';
    return place;
  }

  String get formattedDateShort {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  String get monthShort {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[date.month - 1];
  }

  String get formattedApiDate {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  String get formattedTime12h {
    final parts = time.split(':');
    if (parts.length < 2) return time;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  String get formattedTime24h {
    final parts = time.split(':');
    if (parts.length < 2) return time;
    final hour = (int.tryParse(parts[0]) ?? 0).toString().padLeft(2, '0');
    final minute = (int.tryParse(parts[1]) ?? 0).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  AppEvent copyWith({
    bool? isFavorited,
    bool? bookedByMe,
    int? bookedCount,
    int? availableSeats,
    List<EventGuest>? guests,
  }) {
    return AppEvent(
      id: id,
      backendId: backendId,
      title: title,
      details: details,
      place: place,
      address: address,
      latitude: latitude,
      longitude: longitude,
      date: date,
      time: time,
      capacity: capacity,
      bookedCount: bookedCount ?? this.bookedCount,
      availableSeats: availableSeats ?? this.availableSeats,
      createdBy: createdBy,
      category: category,
      imageUrl: imageUrl,
      organizerName: organizerName,
      bookedByMe: bookedByMe ?? this.bookedByMe,
      isFavorited: isFavorited ?? this.isFavorited,
      isDemoRecord: isDemoRecord,
      guests: guests ?? this.guests,
    );
  }

  factory AppEvent.fromBackendJson(
    Map<String, dynamic> json, {
    String? baseUrl,
  }) {
    final rawId = (json['id'] as num).toInt();
    final rawDate = (json['date'] ?? '').toString();
    final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();

    String? resolvedImageUrl = json['image_url']?.toString();
    if (resolvedImageUrl != null &&
        resolvedImageUrl.isNotEmpty &&
        resolvedImageUrl.startsWith('/') &&
        baseUrl != null &&
        baseUrl.isNotEmpty) {
      resolvedImageUrl = '$baseUrl$resolvedImageUrl';
    }

    final rawGuests = json['guests'];
    final guestList = rawGuests is List
        ? rawGuests
            .whereType<Map<String, dynamic>>()
            .map((g) => EventGuest.fromJson(g, baseUrl: baseUrl))
            .toList()
        : const <EventGuest>[];

    return AppEvent(
      id: 'event_$rawId',
      backendId: rawId,
      title: (json['title'] ?? '').toString(),
      details: (json['details'] ?? '').toString(),
      place: (json['place'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      time: (json['time'] ?? '00:00').toString(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      bookedCount: (json['booked_count'] as num?)?.toInt() ?? 0,
      availableSeats: (json['available_seats'] as num?)?.toInt() ?? 0,
      createdBy: (json['created_by'] as num?)?.toInt(),
      organizerName: json['organizer_name']?.toString(),
      category: (json['category'] ?? 'General').toString(),
      imageUrl: (resolvedImageUrl == null || resolvedImageUrl.isEmpty)
          ? null
          : resolvedImageUrl,
      bookedByMe: json['booked_by_me'] == true,
      isFavorited: json['is_favorited'] == true,
      isDemoRecord: json['is_demo'] == true,
      guests: guestList,
    );
  }
}

class EventRequestPayload {
  const EventRequestPayload({
    required this.title,
    required this.details,
    required this.place,
    required this.date,
    required this.time,
    required this.capacity,
    this.address = '',
    this.latitude,
    this.longitude,
    this.category = 'General',
    this.imageBytes,
    this.imageFilename,
    this.clearImage = false,
  });

  final String title;
  final String details;
  final String place;
  final String address;
  final double? latitude;
  final double? longitude;
  final String category;
  final String date; // YYYY-MM-DD
  final String time; // HH:MM
  final int capacity;
  final Uint8List? imageBytes;
  final String? imageFilename;
  final bool clearImage;

  bool get hasImageUpload =>
      imageBytes != null && imageBytes!.isNotEmpty && imageFilename != null;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'title': title.trim(),
      'details': details.trim(),
      'place': place.trim(),
      'address': address.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'date': date,
      'time': time,
      'capacity': capacity,
    };
    if (latitude != null && longitude != null) {
      map['latitude'] = latitude;
      map['longitude'] = longitude;
    } else {
      map['latitude'] = null;
      map['longitude'] = null;
    }
    if (clearImage) {
      map['clear_image'] = true;
    }
    return map;
  }

  Map<String, String> toMultipartFields() {
    final fields = <String, String>{
      'title': title.trim(),
      'details': details.trim(),
      'place': place.trim(),
      'address': address.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'date': date,
      'time': time,
      'capacity': capacity.toString(),
    };
    if (latitude != null && longitude != null) {
      fields['latitude'] = latitude.toString();
      fields['longitude'] = longitude.toString();
    }
    if (clearImage) {
      fields['clear_image'] = 'true';
    }
    return fields;
  }
}
