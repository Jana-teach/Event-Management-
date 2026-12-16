import 'dart:typed_data';

class EventGuest {
  const EventGuest({
    required this.id,
    required this.eventId,
    required this.name,
    required this.title,
    required this.bio,
    this.photoUrl,
    this.isSample = false,
  });

  final int id;
  final int eventId;
  final String name;
  final String title;
  final String bio;
  final String? photoUrl;
  final bool isSample;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory EventGuest.fromJson(
    Map<String, dynamic> json, {
    String? baseUrl,
  }) {
    String? resolvedPhoto = json['photo_url']?.toString();
    if (resolvedPhoto != null &&
        resolvedPhoto.isNotEmpty &&
        resolvedPhoto.startsWith('/') &&
        baseUrl != null &&
        baseUrl.isNotEmpty) {
      resolvedPhoto = '$baseUrl$resolvedPhoto';
    }
    return EventGuest(
      id: (json['id'] as num).toInt(),
      eventId: (json['event'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      photoUrl: (resolvedPhoto == null || resolvedPhoto.isEmpty)
          ? null
          : resolvedPhoto,
      isSample: json['is_sample'] == true,
    );
  }
}

class GuestRequestPayload {
  const GuestRequestPayload({
    required this.name,
    this.title = '',
    this.bio = '',
    this.photoBytes,
    this.photoFilename,
    this.clearPhoto = false,
  });

  final String name;
  final String title;
  final String bio;
  final Uint8List? photoBytes;
  final String? photoFilename;
  final bool clearPhoto;

  bool get hasPhotoUpload =>
      photoBytes != null && photoBytes!.isNotEmpty && photoFilename != null;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'name': name.trim(),
      'title': title.trim(),
      'bio': bio.trim(),
    };
    if (clearPhoto) {
      map['clear_photo'] = true;
    }
    return map;
  }

  Map<String, String> toMultipartFields() {
    final fields = <String, String>{
      'name': name.trim(),
      'title': title.trim(),
      'bio': bio.trim(),
    };
    if (clearPhoto) {
      fields['clear_photo'] = 'true';
    }
    return fields;
  }
}
