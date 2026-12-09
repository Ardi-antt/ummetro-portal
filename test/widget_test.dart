import 'package:flutter_test/flutter_test.dart';
import 'package:ummetro_portal/config/portal_config.dart';
import 'package:ummetro_portal/models/class_reminder.dart';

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
}
