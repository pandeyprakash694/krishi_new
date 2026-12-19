import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PrescriptionPdfService {
  PrescriptionPdfService._();

  static final PrescriptionPdfService instance = PrescriptionPdfService._();
  static const String _contactNumber = '9849895711';

  Future<Uint8List> buildPrescriptionPdf({
    required String doctorName,
    required String qualification,
    required String experience,
    required String nvcNumber,
    required String problem,
    required String solution,
    DateTime? prescribedAt,
    Uint8List? prescriptionImageBytes,
  }) async {
    final doc = pw.Document();
    final logoData = await rootBundle.load('assets/images/logo.png');
    final logoImage = pw.MemoryImage(logoData.buffer.asUint8List());
    final safeDoctor = doctorName.trim().isEmpty ? 'Doctor' : doctorName.trim();
    final safeQualification = qualification.trim().isEmpty
        ? 'Veterinary Specialist'
        : qualification.trim();
    final safeExperience = experience.trim().isEmpty
        ? 'Experience not provided'
        : experience.trim();
    final safeNvcNumber = nvcNumber.trim().isEmpty
        ? 'Not provided'
        : nvcNumber.trim();
    final safeProblem = problem.trim().isEmpty
        ? 'Not provided'
        : problem.trim();
    final safeSolution = solution.trim().isEmpty
        ? 'Not provided'
        : solution.trim();
    final issuedOn = prescribedAt ?? DateTime.now();

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          buildBackground: (context) {
            return pw.Container(
              color: PdfColor.fromInt(0xFFEEF0FF),
              child: pw.Stack(
                children: [
                  pw.Positioned(
                    top: 28,
                    right: 24,
                    child: pw.Container(
                      width: 120,
                      height: 120,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        color: PdfColor.fromInt(0x114AEAF5),
                      ),
                    ),
                  ),
                  pw.Positioned(
                    bottom: 24,
                    left: 16,
                    child: pw.Container(
                      width: 160,
                      height: 160,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        color: PdfColor.fromInt(0x0F1A1B5E),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        build: (context) => [
          pw.Container(
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: PdfColor.fromInt(0xFFD5D8F5)),
              borderRadius: pw.BorderRadius.circular(12),
            ),
            padding: const pw.EdgeInsets.all(12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _buildHeader(logoImage),
                pw.SizedBox(height: 18),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Dr. $safeDoctor',
                            style: pw.TextStyle(
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            safeQualification,
                            style: const pw.TextStyle(fontSize: 11),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'Experience: $safeExperience',
                            style: const pw.TextStyle(fontSize: 11),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'NVC No: $safeNvcNumber',
                            style: const pw.TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromInt(0xFFF7F8FF),
                        border: pw.Border.all(
                          color: PdfColor.fromInt(0xFFD5D8F5),
                        ),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'Issued On',
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            _formatDate(issuedOn),
                            style: pw.TextStyle(
                              fontSize: 11,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 16),
                _buildSection(
                  title: 'Problem',
                  body: safeProblem,
                  background: PdfColor.fromInt(0xFFF4F6FF),
                  border: PdfColor.fromInt(0xFFD5D8F5),
                  heading: PdfColor.fromInt(0xFF1A1B5E),
                ),
                pw.SizedBox(height: 12),
                _buildSection(
                  title: 'Prescription / Solution',
                  body: safeSolution,
                  background: PdfColor.fromInt(0xFFEFFFFF),
                  border: PdfColor.fromInt(0xFFBFEAF0),
                  heading: PdfColor.fromInt(0xFF0F1040),
                ),
                if (prescriptionImageBytes != null) ...[
                  pw.SizedBox(height: 16),
                  pw.Text(
                    'Attached Prescription Image',
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFF12134A),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColor.fromInt(0xFFD8E0D5),
                      ),
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Image(
                      pw.MemoryImage(prescriptionImageBytes),
                      fit: pw.BoxFit.contain,
                      height: 220,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildHeader(pw.ImageProvider logoImage) {
    return pw.Container(
      height: 86,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromInt(0xFFD5D8F5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 88,
            padding: const pw.EdgeInsets.all(8),
            alignment: pw.Alignment.center,
            child: pw.Container(
              width: 56,
              height: 56,
              decoration: pw.BoxDecoration(
                shape: pw.BoxShape.circle,
                border: pw.Border.all(
                  color: PdfColor.fromInt(0xFF00D4E0),
                  width: 3,
                ),
              ),
              child: pw.ClipOval(
                child: pw.Image(logoImage, fit: pw.BoxFit.cover),
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Container(
              height: double.infinity,
              color: PdfColor.fromInt(0xFF1A1B5E),
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    'Krishi Kranti',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Chandragiri-10, Kathmandu Nepal',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Contact No. $_contactNumber',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      color: PdfColor.fromInt(0xFF00D4E0),
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          pw.Container(
            width: 114,
            height: double.infinity,
            color: PdfColor.fromInt(0xFFF7F8FF),
            alignment: pw.Alignment.center,
            padding: const pw.EdgeInsets.all(10),
            child: pw.Text(
              'PAN:109372855\nReg No: 22884',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                color: PdfColor.fromInt(0xFF12134A),
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSection({
    required String title,
    required String body,
    required PdfColor background,
    required PdfColor border,
    required PdfColor heading,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: background,
        border: pw.Border.all(color: border),
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              color: heading,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            body,
            style: const pw.TextStyle(fontSize: 12, lineSpacing: 3),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final year = value.year.toString();
    return '$day/$month/$year';
  }
}
