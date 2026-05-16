import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { user, admin, superadmin }

class AppUser {
  final String uid;
  final String name;
  final String email;
  final UserRole role;
  final String? photoUrl;
  final String ucId;
  final String ucName;
  final DateTime createdAt;

  AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.photoUrl,
    this.ucId = '',
    this.ucName = '',
    required this.createdAt,
  });

  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppUser(
      uid: doc.id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.name == data['role'],
        orElse: () => UserRole.user,
      ),
      photoUrl: data['photoUrl'],
      ucId: data['ucId'] ?? '',
      ucName: data['ucName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'role': role.name,
      'photoUrl': photoUrl,
      'ucId': ucId,
      'ucName': ucName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  bool get isAdmin => role == UserRole.admin;
  bool get isSuperAdmin => role == UserRole.superadmin;
  bool get hasAdminAccess => role == UserRole.admin || role == UserRole.superadmin;
}
