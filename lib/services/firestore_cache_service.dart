import 'package:cloud_firestore/cloud_firestore.dart';

/// Lightweight in-memory cache for Firestore document reads.
/// Prevents re-fetching the same document multiple times in quick succession.
/// Cache entries expire after [ttlSeconds] seconds (default 60s).
class FirestoreCacheService {
  FirestoreCacheService._();
  static final FirestoreCacheService instance = FirestoreCacheService._();

  final Map<String, _CacheEntry> _cache = {};
  static const int ttlSeconds =
      300; // 5 minutes — reduces repeat Firestore reads

  /// Get a document, using cache if available and fresh.
  Future<DocumentSnapshot> getDoc(
    String collection,
    String docId, {
    int? ttl,
  }) async {
    final key = '$collection/$docId';
    final entry = _cache[key];
    final now = DateTime.now();

    if (entry != null &&
        now.difference(entry.fetchedAt).inSeconds < (ttl ?? ttlSeconds)) {
      return entry.snapshot;
    }

    final snapshot = await FirebaseFirestore.instance
        .collection(collection)
        .doc(docId)
        .get();

    _cache[key] = _CacheEntry(snapshot: snapshot, fetchedAt: now);
    return snapshot;
  }

  /// Manually invalidate a cached entry (e.g. after an update).
  void invalidate(String collection, String docId) {
    _cache.remove('$collection/$docId');
  }

  /// Clear entire cache (e.g. on logout).
  void clearAll() => _cache.clear();
}

class _CacheEntry {
  final DocumentSnapshot snapshot;
  final DateTime fetchedAt;
  _CacheEntry({required this.snapshot, required this.fetchedAt});
}
