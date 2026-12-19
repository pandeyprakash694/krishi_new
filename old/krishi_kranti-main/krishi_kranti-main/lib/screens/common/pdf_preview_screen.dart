import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:krishi_kranti/core/theme/app_theme.dart';

class PdfPreviewScreen extends StatelessWidget {
  final Uint8List pdfBytes;
  final String title;
  final String fileName;

  const PdfPreviewScreen({
    super.key,
    required this.pdfBytes,
    required this.title,
    required this.fileName,
  });

  Future<void> _savePdfToFile(BuildContext context) async {
    try {
      final chosenPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save prescription PDF',
        fileName: fileName,
        bytes: pdfBytes,
      );

      if (chosenPath == null || chosenPath.trim().isEmpty) {
        return;
      }

      final file = File(chosenPath);
      await file.writeAsBytes(pdfBytes, flush: true);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF saved to: ${file.path}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          TextButton.icon(
            onPressed: () => _savePdfToFile(context),
            icon: const Icon(Icons.save_alt_outlined, color: Colors.white),
            label: const Text(
              'Save',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: PdfPreview(
        pdfFileName: fileName,
        canChangePageFormat: false,
        canChangeOrientation: false,
        allowSharing: false,
        allowPrinting: false,
        previewPageMargin: const EdgeInsets.all(12),
        pdfPreviewPageDecoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(12),
        ),
        build: (format) async => pdfBytes,
      ),
    );
  }
}
