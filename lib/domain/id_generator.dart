/// Focused ID generation (PRD Phase 4). Format unchanged from the
/// previous global counter in models.dart.
class IdGenerator {
  IdGenerator._();
  static int _counter = 0;
  static String next() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_counter++).toRadixString(36)}';
  static void resetForTest() => _counter = 0;
}
