// SYNC W5 (transparency UI): unit tests for the PURE relativeSyncTime helper
// that drives the SyncStatusPill's "Synced <relative> ago" label. The widget
// itself is mostly presentation; the only logic worth pinning down is the
// bucketing of a duration into a casual label, which we exercise here across
// every bucket boundary.

import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/widgets/sync_status_pill.dart';

void main() {
  // A fixed "now" so the tests are deterministic — relativeSyncTime takes both
  // instants, so there's no real clock involved.
  final now = DateTime(2026, 6, 5, 12, 0, 0);

  DateTime ago({int days = 0, int hours = 0, int minutes = 0, int seconds = 0}) {
    return now.subtract(Duration(
      days: days,
      hours: hours,
      minutes: minutes,
      seconds: seconds,
    ));
  }

  group('relativeSyncTime', () {
    test('< 10s → "just now"', () {
      expect(relativeSyncTime(now, ago(seconds: 0)), 'ahora mismo');
      expect(relativeSyncTime(now, ago(seconds: 9)), 'ahora mismo');
    });

    test('a future timestamp (clock skew) clamps to "just now"', () {
      expect(
        relativeSyncTime(now, now.add(const Duration(seconds: 5))),
        'ahora mismo',
      );
    });

    test('10–59s → "Ns ago"', () {
      expect(relativeSyncTime(now, ago(seconds: 10)), 'hace 10 s');
      expect(relativeSyncTime(now, ago(seconds: 42)), 'hace 42 s');
      expect(relativeSyncTime(now, ago(seconds: 59)), 'hace 59 s');
    });

    test('1–59m → "Nm ago"', () {
      expect(relativeSyncTime(now, ago(minutes: 1)), 'hace 1 min');
      expect(relativeSyncTime(now, ago(minutes: 2)), 'hace 2 min');
      expect(relativeSyncTime(now, ago(minutes: 59)), 'hace 59 min');
    });

    test('60s boundary rolls into minutes', () {
      expect(relativeSyncTime(now, ago(seconds: 60)), 'hace 1 min');
    });

    test('1–23h → "Nh ago"', () {
      expect(relativeSyncTime(now, ago(hours: 1)), 'hace 1 h');
      expect(relativeSyncTime(now, ago(hours: 5)), 'hace 5 h');
      expect(relativeSyncTime(now, ago(hours: 23)), 'hace 23 h');
    });

    test('60m boundary rolls into hours', () {
      expect(relativeSyncTime(now, ago(minutes: 60)), 'hace 1 h');
    });

    test('>= 24h → "Nd ago"', () {
      expect(relativeSyncTime(now, ago(hours: 24)), 'hace 1 d');
      expect(relativeSyncTime(now, ago(days: 2)), 'hace 2 d');
      expect(relativeSyncTime(now, ago(days: 10)), 'hace 10 d');
    });
  });
}
