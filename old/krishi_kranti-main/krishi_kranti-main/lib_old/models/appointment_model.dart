import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String id;
  final String farmerId;
  final String farmerName;
  final String farmerPhone;
  final String address;
  final String? doctorId;
  final String? doctorName;
  final String doctorPhone;
  final String problem;
  final String status;
  final String paymentStatus;
  final DateTime? preferredDate;
  final DateTime? createdAt;
  final String? receiptBase64;
  final String? receiptUrl; // ← Storage URL (replaces base64 for new uploads)
  final String? prescriptionBase64;
  final String?
  prescriptionImageUrl; // ← Storage URL (replaces base64 for new uploads)
  final String? prescriptionText; // ← added: text prescription from doctor
  final String? problemVoiceBase64; // ← added: voice note from farmer

  AppointmentModel({
    required this.id,
    required this.farmerId,
    required this.farmerName,
    required this.farmerPhone,
    required this.address,
    this.doctorId,
    this.doctorName,
    this.doctorPhone = '',
    required this.problem,
    this.status = 'pending',
    this.paymentStatus = 'unpaid',
    this.preferredDate,
    this.createdAt,
    this.receiptBase64,
    this.receiptUrl,
    this.prescriptionBase64,
    this.prescriptionImageUrl,
    this.prescriptionText,
    this.problemVoiceBase64,
  });

  factory AppointmentModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppointmentModel(
      id: doc.id,
      farmerId: data['farmerId'] ?? '',
      farmerName: data['farmerName'] ?? 'Unknown',
      farmerPhone: data['farmerPhone'] ?? '',
      address: data['address'] ?? '',
      doctorId: data['doctorId'],
      doctorName: data['doctorName'],
      doctorPhone: data['doctorPhone'] ?? '',
      problem: data['problem'] ?? '',
      status: data['status'] ?? 'pending',
      paymentStatus: data['paymentStatus'] ?? 'unpaid',
      preferredDate: (data['preferredDate'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      receiptBase64: data['receiptBase64'],
      receiptUrl: data['receiptUrl'],
      prescriptionBase64: data['prescriptionBase64'],
      prescriptionImageUrl: data['prescriptionImageUrl'],
      prescriptionText: data['prescriptionText'],
      problemVoiceBase64: data['problemVoiceBase64'],
    );
  }

  bool get isActive =>
      status == 'pending' || status == 'approved' || status == 'in_progress';

  String get formattedDate {
    if (preferredDate == null) return 'Not set';
    return '${preferredDate!.day}/${preferredDate!.month}/${preferredDate!.year}';
  }
}
