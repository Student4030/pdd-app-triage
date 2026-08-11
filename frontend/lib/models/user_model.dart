class UserModel {
  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    this.createdAt,
  });

  final int id;
  final String fullName;
  final String email;
  final String? createdAt;

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
    id: json['id'] as int,
    fullName: json['full_name'] as String,
    email: json['email'] as String,
    createdAt: json['created_at'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'full_name': fullName,
    'email': email,
    'created_at': createdAt,
  };
}
