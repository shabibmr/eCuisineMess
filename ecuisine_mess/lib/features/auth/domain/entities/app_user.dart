import 'package:equatable/equatable.dart';

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    this.isActive = true,
    this.role = 'counter',
  });

  final String id;
  final String username;
  final String displayName;
  final bool isActive;

  /// `admin`, `supervisor` or `counter`, as sent by the server.
  final String role;

  bool get isAdmin => role == 'admin';

  @override
  List<Object?> get props => [id, username, displayName, isActive, role];
}
