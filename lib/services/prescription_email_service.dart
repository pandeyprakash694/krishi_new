import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

import 'package:krishi_kranti/core/config/smtp_config.dart';
import 'package:krishi_kranti/models/appointment_model.dart';

class PrescriptionEmailResult {
  final bool sent;
  final String message;

  const PrescriptionEmailResult({required this.sent, required this.message});
}

class PrescriptionEmailService {
  PrescriptionEmailService._();

  static final PrescriptionEmailService instance = PrescriptionEmailService._();

  Future<PrescriptionEmailResult> sendPrescription({
    required AppointmentModel appointment,
    required String doctorName,
    required String qualification,
    required String experience,
    required String problem,
    required String solution,
    required List<int> pdfBytes,
  }) async {
    if (!SmtpConfig.isConfigured) {
      return const PrescriptionEmailResult(
        sent: false,
        message:
            'Sender email is not configured. Update lib/core/config/smtp_config.dart first.',
      );
    }

    final farmerEmail = await _resolveFarmerEmail(appointment);
    if (farmerEmail.isEmpty) {
      return const PrescriptionEmailResult(
        sent: false,
        message: 'No registered email found for this farmer.',
      );
    }
    if (!_looksLikeEmail(farmerEmail)) {
      return PrescriptionEmailResult(
        sent: false,
        message: 'Farmer email is invalid: $farmerEmail',
      );
    }

    final smtpServer = SmtpServer(
      SmtpConfig.smtpHost,
      port: SmtpConfig.smtpPort,
      ssl: SmtpConfig.useSsl,
      username: SmtpConfig.normalizedSenderEmail,
      password: SmtpConfig.normalizedSenderPassword,
      allowInsecure: false,
    );

    final message = Message()
      ..from = Address(SmtpConfig.normalizedSenderEmail, SmtpConfig.senderName)
      ..recipients.add(farmerEmail)
      ..subject =
          'Prescription from Krishi Kranti - ${doctorName.trim().isEmpty ? 'Doctor' : doctorName.trim()}'
      ..text = _buildPlainText(
        doctorName: doctorName,
        qualification: qualification,
        experience: experience,
        problem: problem,
        solution: solution,
      )
      ..html = _buildHtml(
        doctorName: doctorName,
        qualification: qualification,
        experience: experience,
        problem: problem,
        solution: solution,
      )
      ..attachments = [
        StreamAttachment(
          Stream<List<int>>.fromIterable([pdfBytes]),
          'application/pdf',
          fileName: 'Krishi_Kranti_Prescription_${appointment.id}.pdf',
        ),
      ];

    try {
      await send(message, smtpServer);
      return PrescriptionEmailResult(
        sent: true,
        message: 'Prescription PDF emailed to $farmerEmail.',
      );
    } catch (e) {
      return PrescriptionEmailResult(
        sent: false,
        message: 'Prescription saved, but email failed: $e',
      );
    }
  }

  Future<String> _resolveFarmerEmail(AppointmentModel appointment) async {
    final fromAppointment = appointment.farmerEmail.trim();
    if (fromAppointment.isNotEmpty && fromAppointment.contains('@')) {
      return fromAppointment;
    }

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(appointment.farmerId)
        .get();
    final data = userDoc.data() ?? <String, dynamic>{};
    return (data['email'] ?? '').toString().trim();
  }

  bool _looksLikeEmail(String value) {
    final email = value.trim();
    return email.contains('@') && email.contains('.');
  }

  String _buildPlainText({
    required String doctorName,
    required String qualification,
    required String experience,
    required String problem,
    required String solution,
  }) {
    return [
      'Krishi Kranti',
      'Chandragiri-10, Kathmandu Nepal',
      '',
      'Doctor: Dr. ${doctorName.trim().isEmpty ? 'Doctor' : doctorName.trim()}',
      'Qualification: ${qualification.trim().isEmpty ? 'Veterinary Specialist' : qualification.trim()}',
      'Experience: ${experience.trim().isEmpty ? 'Experience not provided' : experience.trim()}',
      '',
      'Problem:',
      problem,
      '',
      'Prescription / Solution:',
      solution,
    ].join('\n');
  }

  String _buildHtml({
    required String doctorName,
    required String qualification,
    required String experience,
    required String problem,
    required String solution,
  }) {
    final safeDoctor = _escape(
      doctorName.trim().isEmpty ? 'Doctor' : doctorName.trim(),
    );
    final safeQualification = _escape(
      qualification.trim().isEmpty
          ? 'Veterinary Specialist'
          : qualification.trim(),
    );
    final safeExperience = _escape(
      experience.trim().isEmpty ? 'Experience not provided' : experience.trim(),
    );
    final safeProblem = _escape(problem);
    final safeSolution = _escape(solution);

    return '''
<div style="font-family:Arial,sans-serif;background:#f5f6f7;padding:24px;">
  <div style="max-width:760px;margin:0 auto;background:#ffffff;border:1px solid #dfe4de;">
    <div style="display:flex;min-height:96px;border-bottom:1px solid #dfe4de;">
      <div style="width:120px;background:#ffffff;text-align:center;padding:16px 12px;">
        <div style="width:72px;height:72px;margin:0 auto;border-radius:50%;background:#3b2f88;color:#9be7ff;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:12px;line-height:1.2;border:4px solid #52d0e3;">Krishi<br/>Kranti</div>
      </div>
      <div style="flex:1;background:#df7908;color:#111;padding:16px 20px;text-align:center;display:flex;flex-direction:column;justify-content:center;">
        <div style="font-size:22px;font-weight:700;font-style:italic;">Krishi Kranti</div>
        <div style="font-size:14px;font-weight:700;font-style:italic;">Chandragiri-10, Kathmandu Nepal</div>
      </div>
      <div style="width:150px;background:#b6d24e;color:#1c1c1c;padding:18px 14px;display:flex;align-items:center;justify-content:center;text-align:center;font-size:14px;font-weight:700;line-height:1.5;">
        PAN:109372855<br/>Reg No: 22884
      </div>
    </div>
    <div style="padding:24px;">
      <div style="margin-bottom:18px;font-size:16px;font-weight:700;color:#1e3d28;">Prescription Letter</div>
      <div style="margin-bottom:6px;"><strong>Doctor:</strong> Dr. $safeDoctor</div>
      <div style="margin-bottom:6px;"><strong>Qualification:</strong> $safeQualification</div>
      <div style="margin-bottom:18px;"><strong>Experience:</strong> $safeExperience</div>
      <div style="background:#fff7ea;border:1px solid #f0d9a5;border-radius:10px;padding:14px 16px;margin-bottom:14px;">
        <div style="font-size:13px;font-weight:700;color:#b46a00;margin-bottom:8px;">Problem</div>
        <div style="font-size:14px;line-height:1.6;color:#222;white-space:pre-wrap;">$safeProblem</div>
      </div>
      <div style="background:#eef8ee;border:1px solid #cfe5cf;border-radius:10px;padding:14px 16px;">
        <div style="font-size:13px;font-weight:700;color:#2a7a2a;margin-bottom:8px;">Prescription / Solution</div>
        <div style="font-size:14px;line-height:1.6;color:#222;white-space:pre-wrap;">$safeSolution</div>
      </div>
    </div>
  </div>
</div>
''';
  }

  String _escape(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }
}
