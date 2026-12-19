import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String id;
  final String farmerId;
  final String farmerName;
  final String farmerEmail;
  final String farmerPhone;
  final String address;
  final String? doctorId;
  final String? doctorName;
  final String doctorPhone;
  final String problem;
  final String serviceType;
  final String serviceLabel;
  final int? serviceFee;
  final String status;
  final String paymentStatus;
  final DateTime? preferredDate;
  final DateTime? createdAt;
  final String? receiptBase64;
  final String? prescriptionBase64;
  final String? prescriptionPdfBase64;
  final String? prescriptionText;
  final String? prescriptionProblem;
  final String? prescriptionSolution;
  final String? doctorQualification;
  final String? doctorExperience;
  final String? doctorNmcNumber;
  final DateTime? prescribedAt;
  final DateTime? caseClosedAt;
  final String? caseClosedBy;
  final String? problemVoiceBase64;

  AppointmentModel({
    required this.id,
    required this.farmerId,
    required this.farmerName,
    this.farmerEmail = '',
    required this.farmerPhone,
    required this.address,
    this.doctorId,
    this.doctorName,
    this.doctorPhone = '',
    required this.problem,
    this.serviceType = 'medical',
    this.serviceLabel = 'Medical',
    this.serviceFee,
    this.status = 'pending',
    this.paymentStatus = 'unpaid',
    this.preferredDate,
    this.createdAt,
    this.receiptBase64,
    this.prescriptionBase64,
    this.prescriptionPdfBase64,
    this.prescriptionText,
    this.prescriptionProblem,
    this.prescriptionSolution,
    this.doctorQualification,
    this.doctorExperience,
    this.doctorNmcNumber,
    this.prescribedAt,
    this.caseClosedAt,
    this.caseClosedBy,
    this.problemVoiceBase64,
  });

  factory AppointmentModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppointmentModel(
      id: doc.id,
      farmerId: data['farmerId'] ?? '',
      farmerName: data['farmerName'] ?? 'Unknown',
      farmerEmail: data['farmerEmail'] ?? '',
      farmerPhone: data['farmerPhone'] ?? '',
      address: data['address'] ?? '',
      doctorId: data['doctorId'],
      doctorName: data['doctorName'],
      doctorPhone: data['doctorPhone'] ?? '',
      problem: data['problem'] ?? '',
      serviceType: (data['serviceType'] ?? 'medical').toString(),
      serviceLabel: (data['serviceLabel'] ?? 'Medical').toString(),
      serviceFee: (data['serviceFee'] as num?)?.toInt(),
      status: data['status'] ?? 'pending',
      paymentStatus: data['paymentStatus'] ?? 'unpaid',
      preferredDate: (data['preferredDate'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      receiptBase64: data['receiptBase64'],
      prescriptionBase64: data['prescriptionBase64'],
      prescriptionPdfBase64: data['prescriptionPdfBase64'],
      prescriptionText: data['prescriptionText'],
      prescriptionProblem: data['prescriptionProblem'],
      prescriptionSolution: data['prescriptionSolution'],
      doctorQualification: data['doctorQualification'],
      doctorExperience: data['doctorExperience'],
      doctorNmcNumber: (data['doctorNvcNumber'] ?? data['doctorNmcNumber'])
          ?.toString(),
      prescribedAt: (data['prescribedAt'] as Timestamp?)?.toDate(),
      caseClosedAt: (data['caseClosedAt'] as Timestamp?)?.toDate(),
      caseClosedBy: data['caseClosedBy'],
      problemVoiceBase64: data['problemVoiceBase64'],
    );
  }

  bool get isActive =>
      status == 'pending' || status == 'approved' || status == 'in_progress';

  bool get hasPrescriptionContent {
    return (prescriptionProblem != null &&
            prescriptionProblem!.trim().isNotEmpty) ||
        (prescriptionSolution != null &&
            prescriptionSolution!.trim().isNotEmpty) ||
        (prescriptionText != null && prescriptionText!.trim().isNotEmpty) ||
        prescriptionPdfBase64 != null ||
        prescriptionBase64 != null;
  }

  String get resolvedPrescriptionProblem {
    final structured = prescriptionProblem?.trim();
    if (structured != null && structured.isNotEmpty) return structured;
    return problem;
  }

  String get resolvedPrescriptionSolution {
    final structured = prescriptionSolution?.trim();
    if (structured != null && structured.isNotEmpty) return structured;
    final legacy = prescriptionText?.trim();
    if (legacy != null && legacy.isNotEmpty) return legacy;
    return '';
  }

  String get formattedDate {
    if (preferredDate == null) return 'Not set';
    return '${preferredDate!.day}/${preferredDate!.month}/${preferredDate!.year}';
  }
}
