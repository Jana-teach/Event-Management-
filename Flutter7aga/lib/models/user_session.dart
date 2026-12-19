enum UserRole {
  user,
  organizer,
  manager,
  unknown;

  static UserRole fromBackend(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'user':
        return UserRole.user;
      case 'organizer':
        return UserRole.organizer;
      case 'manager':
        return UserRole.manager;
      default:
        return UserRole.unknown;
    }
  }

  String get backendValue {
    switch (this) {
      case UserRole.user:
        return 'user';
      case UserRole.organizer:
        return 'organizer';
      case UserRole.manager:
        return 'manager';
      case UserRole.unknown:
        return 'unknown';
    }
  }

  String get displayLabel {
    switch (this) {
      case UserRole.user:
        return 'Participant';
      case UserRole.organizer:
        return 'Organizer';
      case UserRole.manager:
        return 'Manager';
      case UserRole.unknown:
        return 'Unknown';
    }
  }
}

class UserSession {
  const UserSession({
    this.userId,
    required this.token,
    required this.role,
    required this.email,
    required this.displayName,
  });

  final int? userId;
  final String token;
  final UserRole role;
  final String email;
  final String displayName;

  UserSession copyWith({
    int? userId,
    String? token,
    UserRole? role,
    String? email,
    String? displayName,
  }) {
    return UserSession(
      userId: userId ?? this.userId,
      token: token ?? this.token,
      role: role ?? this.role,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
    );
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final int id;
  final String name;
  final String email;
  final UserRole role;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: UserRole.fromBackend(json['role']?.toString()),
    );
  }
}
