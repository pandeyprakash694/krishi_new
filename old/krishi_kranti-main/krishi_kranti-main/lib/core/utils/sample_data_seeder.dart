import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';

class CsvDataSeeder {
  /// Pick a CSV file and seed the given Firestore [collection].
  /// Returns the number of rows imported, or -1 if cancelled.
  ///
  /// CSV format for **products**:
  /// ```
  /// name,category,price,unit,description,available
  /// Fresh Roma Tomatoes,Vegetables,65,kg,Juicy tomatoes,true
  /// ```
  ///
  /// CSV format for **ads**:
  /// ```
  /// title,description,link,targetAudience,active
  /// Kisan Karja,Flexible loans...,https://adbl.gov.np/,farmer,true
  /// ```
  static Future<int> pickAndSeed(String collection) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );

    if (result == null || result.files.single.bytes == null) return -1;

    final csvString = utf8.decode(result.files.single.bytes!);
    final rows = const CsvToListConverter().convert(csvString, eol: '\n');

    if (rows.length < 2) return 0; // header only or empty

    final headers = rows.first
        .map((h) => h.toString().trim().toLowerCase())
        .toList();
    final col = FirebaseFirestore.instance.collection(collection);
    int count = 0;

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.length != headers.length) continue; // skip malformed rows

      final Map<String, dynamic> doc = {};
      for (int j = 0; j < headers.length; j++) {
        final key = headers[j];
        final raw = row[j];

        // Type inference
        if (collection == 'products' && key == 'price') {
          doc[key] = double.tryParse(raw.toString()) ?? 0.0;
        } else if (key == 'available' || key == 'active') {
          doc[key] = raw.toString().trim().toLowerCase() == 'true';
        } else {
          doc[key] = raw.toString().trim();
        }
      }

      doc['createdAt'] = FieldValue.serverTimestamp();
      await col.add(doc);
      count++;
    }

    return count;
  }
}
