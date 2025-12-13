class Contact {
  int? id;
  int clientId;
  String name;
  String? role;
  String? email;
  String? phone;

  Contact({
    this.id,
    required this.clientId,
    required this.name,
    this.role,
    this.email,
    this.phone,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clientId': clientId,
      'name': name,
      'role': role,
      'email': email,
      'phone': phone,
    };
  }

  factory Contact.fromMap(Map<String, dynamic> map) {
    return Contact(
      id: map['id'] as int?,
      clientId: map['clientId'] as int,
      name: map['name'] as String,
      role: map['role'] as String?,
      email: map['email'] as String?,
      phone: map['phone'] as String?,
    );
  }
}
