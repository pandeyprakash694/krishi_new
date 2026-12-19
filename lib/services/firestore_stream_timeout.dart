import 'dart:async';

/// Errors out only if the FIRST event does not arrive within [timeout].
/// Firestore streams are legitimately silent once data is loaded, so later
/// idle periods must not be treated as failures.
Stream<T> firestoreStreamWithTimeout<T>(
  Stream<T> stream, {
  Duration timeout = const Duration(seconds: 10),
}) async* {
  final iterator = StreamIterator<T>(stream);
  try {
    final hasFirst = await iterator.moveNext().timeout(
      timeout,
      onTimeout: () => throw TimeoutException(
        'Firebase did not return data within ${timeout.inSeconds} seconds',
      ),
    );
    if (!hasFirst) return;
    yield iterator.current;
    while (await iterator.moveNext()) {
      yield iterator.current;
    }
  } finally {
    await iterator.cancel();
  }
}
