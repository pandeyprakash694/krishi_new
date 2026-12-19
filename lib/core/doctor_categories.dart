import 'package:flutter/material.dart';

/// Central definition of doctor categories and their sub-specializations.
/// Used by admin panel, farmer home, and doctor list screens.

class DoctorCategory {
  final String id;
  final String label;
  final String labelNp; // Nepali label
  final IconData icon;
  final String emoji; // Visual emoji for cards
  final List<Color> gradient;
  final List<SubSpecialization> subSpecs;

  const DoctorCategory({
    required this.id,
    required this.label,
    required this.labelNp,
    required this.icon,
    required this.emoji,
    required this.gradient,
    required this.subSpecs,
  });
}

class SubSpecialization {
  final String id;
  final String label;

  const SubSpecialization({required this.id, required this.label});
}

const List<DoctorCategory> kDoctorCategories = [
  DoctorCategory(
    id: 'livestock',
    label: 'Livestock (गाई भैसि बाख्रा भेडा बंगुर)',
    labelNp: 'गाई भैसि बाख्रा भेडा बंगुर',
    icon: Icons.agriculture,
    emoji: '🐄',
    gradient: [Color(0xFF3F4D38), Color(0xFF2F3A2B)],
    subSpecs: [
      SubSpecialization(id: 'cattle', label: 'Cattle (गाई)'),
      SubSpecialization(id: 'buffalo', label: 'Buffalo (भैसि)'),
      SubSpecialization(id: 'goat', label: 'Goat (बाख्रा)'),
      SubSpecialization(id: 'sheep', label: 'Sheep (भेडा)'),
      SubSpecialization(id: 'pig', label: 'Pig (बंगुर)'),
      SubSpecialization(id: 'other_livestock', label: 'Other (अन्य)'),
    ],
  ),
  DoctorCategory(
    id: 'bird',
    label: 'Bird/Poultry (कुखुरा)',
    labelNp: 'कुखुरा',
    icon: Icons.flutter_dash,
    emoji: '🐔',
    // Calmer sky-blue gradient for birds (less bright, bird/sky themed)
    gradient: [Color(0xFF5E3D2E), Color(0xFF47302A)],
    subSpecs: [
      SubSpecialization(id: 'broiler', label: 'Broiler'),
      SubSpecialization(id: 'layers', label: 'Layers'),
      SubSpecialization(id: 'parents', label: 'Parents'),
    ],
  ),
  DoctorCategory(
    id: 'pet',
    label: 'Pet (कुकुर बिरालो)',
    labelNp: 'कुकुर बिरालो',
    icon: Icons.pets,
    emoji: '🐕',
    // Distinct, calmer gradient for pets (soft pink tones)
    gradient: [Color(0xFF3F4D38), Color(0xFF2F3A2B)],
    subSpecs: [
      SubSpecialization(id: 'dog', label: 'Dog (कुकुर)'),
      SubSpecialization(id: 'cat', label: 'Cat (बिरालो)'),
    ],
  ),
  DoctorCategory(
    id: 'crops_flowers',
    label: 'Crops & Flowers (बाली र फूल)',
    labelNp: 'बाली र फूल',
    icon: Icons.local_florist,
    emoji: '🌾',
    gradient: [Color(0xFF5E3D2E), Color(0xFF47302A)],
    subSpecs: [
      SubSpecialization(id: 'crops', label: 'Crops (बाली)'),
      SubSpecialization(id: 'flowers', label: 'Flowers (फूल)'),
    ],
  ),
];

/// Lookup helper — get category by id
DoctorCategory? getCategoryById(String id) {
  try {
    return kDoctorCategories.firstWhere((c) => c.id == id);
  } catch (_) {
    return null;
  }
}

/// Get all sub-specializations for a list of category ids
List<SubSpecialization> getSubSpecsForCategories(List<String> categoryIds) {
  final subs = <SubSpecialization>[];
  for (final catId in categoryIds) {
    final cat = getCategoryById(catId);
    if (cat != null) subs.addAll(cat.subSpecs);
  }
  return subs;
}
