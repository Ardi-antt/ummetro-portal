import 'package:flutter_test/flutter_test.dart';
import 'package:ummetro_portal/config/portal_config.dart';
import 'package:ummetro_portal/models/class_reminder.dart';
import 'package:ummetro_portal/models/spada_deadline.dart';

void main() {
  test('PortalConfig recognizes internal UM Metro hosts', () {
    expect(PortalConfig.isInternalHost('siakad.ummetro.ac.id'), isTrue);
    expect(PortalConfig.isInternalHost('spada.ummetro.ac.id'), isTrue);
    expect(PortalConfig.isInternalHost('youtube.com'), isFalse);
    expect(PortalConfig.isInternalHost(null), isFalse);
  });

  test('ClassReminder JSON serialization round-trip', () {
    const reminder = ClassReminder(
      id: '100',
      notificationId: 100,
      courseName: 'Pemrograman Mobile',
      portalTarget: 'spada',
      dayOfWeek: 2,
      hour: 8,
      minute: 30,
      enabled: true,
      note: 'Absen pagi',
    );

    final encoded = ClassReminder.encodeList([reminder]);
    final decoded = ClassReminder.decodeList(encoded);

    expect(decoded.length, 1);
    expect(decoded.first.courseName, 'Pemrograman Mobile');
    expect(decoded.first.dayLabel, 'Selasa');
    expect(decoded.first.formattedTime, '08:30 WIB');
  });

  test('SpadaDeadline JSON serialization and labels', () {
    final due = DateTime(2026, 12, 15, 23, 59).millisecondsSinceEpoch;
    final item = SpadaDeadline(
      id: 'moodle_42',
      title: 'Tugas 3 API',
      courseName: 'Pemrograman Mobile',
      moduleType: 'assign',
      dueDateMs: due,
      url: 'https://spada.ummetro.ac.id/mod/assign/view.php?id=42',
    );

    final decoded = SpadaDeadline.decodeList(SpadaDeadline.encodeList([item]));
    expect(decoded.length, 1);
    expect(decoded.first.typeLabel, 'Tugas');
    expect(decoded.first.formattedDueDate, '15 Des 2026, 23:59 WIB');
  });
}
