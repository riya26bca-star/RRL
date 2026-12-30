/// Public profile data for a device-local account.
class LocalUser {
  const LocalUser({
    required this.id,
    required this.name,
    required this.email,
  });

  final int id;
  final String name;
  final String email;

  factory LocalUser.fromMap(Map<String, Object?> map) {
    return LocalUser(
      id: map['id']! as int,
      name: map['name']! as String,
      email: map['email']! as String,
    );
  }
}
