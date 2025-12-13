class User {
  final int? id;
  final String username;
  final String passwordHash;
  final bool isBiometricEnabled;

  User({
    this.id,
    required this.username,
    required this.passwordHash,
    this.isBiometricEnabled = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'passwordHash': passwordHash,
      'isBiometricEnabled': isBiometricEnabled ? 1 : 0,
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'],
      username: map['username'],
      passwordHash: map['passwordHash'],
      isBiometricEnabled: map['isBiometricEnabled'] == 1,
    );
  }
}
