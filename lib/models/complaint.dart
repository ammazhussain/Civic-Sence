import 'package:cloud_firestore/cloud_firestore.dart';

enum IssueCategory { pothole, garbage, normal }

enum ComplaintStatus { pending, inProgress, resolved, disputed }

class Complaint {
  final String id;
  final String userId;
  final String userName;
  final String description;
  final String imageUrl;
  final String afterImageUrl;
  final IssueCategory category;
  final ComplaintStatus status;
  final double latitude;
  final double longitude;
  final String address;
  final String ucId;
  final String ucName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<StatusUpdate> statusHistory;
  final bool isFlagged;
  final bool verificationPending;
  final int disputeCount;

  Complaint({
    required this.id,
    required this.userId,
    required this.userName,
    required this.description,
    required this.imageUrl,
    this.afterImageUrl = '',
    required this.category,
    required this.status,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.ucId = '',
    this.ucName = '',
    required this.createdAt,
    required this.updatedAt,
    this.statusHistory = const [],
    this.isFlagged = false,
    this.verificationPending = false,
    this.disputeCount = 0,
  });

  factory Complaint.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Complaint(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      afterImageUrl: data['afterImageUrl'] ?? '',
      category: IssueCategory.values.firstWhere(
        (e) => e.name == data['category'],
        orElse: () => IssueCategory.normal,
      ),
      status: ComplaintStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ComplaintStatus.pending,
      ),
      latitude: (data['latitude'] ?? 0).toDouble(),
      longitude: (data['longitude'] ?? 0).toDouble(),
      address: data['address'] ?? '',
      ucId: data['ucId'] ?? '',
      ucName: data['ucName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      statusHistory: (data['statusHistory'] as List<dynamic>?)
              ?.map((e) => StatusUpdate.fromMap(e))
              .toList() ??
          [],
      isFlagged: data['isFlagged'] ?? false,
      verificationPending: data['verificationPending'] ?? false,
      disputeCount: data['disputeCount'] ?? 0,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'userName': userName,
      'description': description,
      'imageUrl': imageUrl,
      'afterImageUrl': afterImageUrl,
      'category': category.name,
      'status': status.name,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'ucId': ucId,
      'ucName': ucName,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'statusHistory': statusHistory.map((e) => e.toMap()).toList(),
      'isFlagged': isFlagged,
      'verificationPending': verificationPending,
      'disputeCount': disputeCount,
    };
  }

  String get categoryLabel {
    switch (category) {
      case IssueCategory.pothole:
        return 'Pothole';
      case IssueCategory.garbage:
        return 'Garbage';
      case IssueCategory.normal:
        return 'Normal';
    }
  }

  String get statusLabel {
    switch (status) {
      case ComplaintStatus.pending:
        return 'Pending';
      case ComplaintStatus.inProgress:
        return 'In Progress';
      case ComplaintStatus.resolved:
        return 'Resolved';
      case ComplaintStatus.disputed:
        return 'Disputed';
    }
  }
}

class StatusUpdate {
  final ComplaintStatus status;
  final DateTime timestamp;
  final String note;

  StatusUpdate({
    required this.status,
    required this.timestamp,
    this.note = '',
  });

  factory StatusUpdate.fromMap(Map<String, dynamic> map) {
    return StatusUpdate(
      status: ComplaintStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ComplaintStatus.pending,
      ),
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: map['note'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'status': status.name,
      'timestamp': Timestamp.fromDate(timestamp),
      'note': note,
    };
  }

  String get statusLabel {
    switch (status) {
      case ComplaintStatus.pending:
        return 'Pending';
      case ComplaintStatus.inProgress:
        return 'In Progress';
      case ComplaintStatus.resolved:
        return 'Resolved';
      case ComplaintStatus.disputed:
        return 'Disputed';
    }
  }
}
