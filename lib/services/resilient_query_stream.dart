import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Live query stream that survives listener failures: if the realtime
/// listener errors, it falls back to a one-time fetch (server, then cache)
/// and re-attaches the listener after [retryAfter].
Stream<QuerySnapshot<Map<String, dynamic>>> resilientQueryStream(
  Query<Map<String, dynamic>> query, {
  Duration retryAfter = const Duration(seconds: 8),
}) {
  late final StreamController<QuerySnapshot<Map<String, dynamic>>> controller;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
  Timer? timer;
  var closed = false;

  Future<void> fallbackFetch() async {
    try {
      final snap = await query.get(const GetOptions(source: Source.server));
      if (!closed) controller.add(snap);
    } catch (_) {
      try {
        final snap = await query.get(const GetOptions(source: Source.cache));
        if (!closed) controller.add(snap);
      } catch (e) {
        if (!closed) controller.addError(e);
      }
    }
  }

  void attach() {
    sub = query.snapshots().listen(
      controller.add,
      onError: (Object e) async {
        await sub?.cancel();
        await fallbackFetch();
        if (!closed) timer = Timer(retryAfter, attach);
      },
    );
  }

  controller = StreamController<QuerySnapshot<Map<String, dynamic>>>(
    onListen: attach,
    onCancel: () {
      closed = true;
      timer?.cancel();
      return sub?.cancel();
    },
  );
  return controller.stream;
}
