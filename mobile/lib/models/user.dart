class User {
  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String? street;
  final String? city;
  final String? region;
  final String? country;
  final String? birthDate;
  final double impact;
  final String? createdAt;

  User({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.street,
    this.city,
    this.region,
    this.country,
    this.birthDate,
    this.impact = 0,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      firstName: json['first_name'],
      lastName: json['last_name'],
      email: json['email'],
      street: json['street'],
      city: json['city'],
      region: json['region'],
      country: json['country'],
      birthDate: json['birth_date'],
      impact: (json['impact'] ?? 0).toDouble(),
      createdAt: json['created_at'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'street': street,
      'city': city,
      'region': region,
      'country': country,
      'birth_date': birthDate,
    };
  }

  String get fullName => '$firstName $lastName';
}



