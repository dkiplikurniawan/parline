import 'package:parline/core/models/json_reader.dart';

enum UserRole { branchStaff, areaManager }

const _roles = {'branch_staff': UserRole.branchStaff, 'area_manager': UserRole.areaManager};

class UserProfile {
  const UserProfile({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.role,
    required this.branchId,
    required this.areaCode,
    required this.isDemo,
  });

  factory UserProfile.fromJson(JsonReader r) => UserProfile(
    userId: r.integer('user_id'),
    username: r.string('username'),
    displayName: r.string('display_name'),
    role: r.oneOf('role', _roles),
    branchId: r.stringOrNull('branch_id'),
    areaCode: r.string('area_code'),
    isDemo: r.boolean('is_demo'),
  );

  final int userId;
  final String username;
  final String displayName;
  final UserRole role;
  final String? branchId;
  final String areaCode;
  final bool isDemo;

  bool get isManager => role == UserRole.areaManager;

  Json toJson() => {
    'user_id': userId,
    'username': username,
    'display_name': displayName,
    'role': role == UserRole.areaManager ? 'area_manager' : 'branch_staff',
    'branch_id': branchId,
    'area_code': areaCode,
    'is_demo': isDemo,
  };
}

class LoginResult {
  const LoginResult({required this.accessToken, required this.expiresIn, required this.user});

  factory LoginResult.fromJson(JsonReader r) {
    if (r.string('token_type') != 'bearer') {
      throw FormatException('${r.path}.token_type: expected "bearer"');
    }
    return LoginResult(
      accessToken: r.string('access_token'),
      expiresIn: r.integer('expires_in'),
      user: UserProfile.fromJson(r.object('user')),
    );
  }

  final String accessToken;
  final int expiresIn;
  final UserProfile user;
}
