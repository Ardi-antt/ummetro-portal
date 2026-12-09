import 'dart:convert';

class ClassReminder {
  final String id;
  final int notificationId;
  final String courseName;
  final String portalTarget; // 'spada' or 'siakad'
  final int dayOfWeek; // 1 = Monday .. 7 = Sunday
  final int hour;
  final int minute;
  final bool enabled;
  final String note;

  const ClassReminder({
    required this.id,
    required this.notificationId,
    required this.courseName,
    required this.portalTarget,
    required this.dayOfWeek,
    required this.hour,
    required this.minute,
    required this.enabled,
    this.note = '',
  });

  ClassReminder copyWith({
    String? courseName,
    String? portalTarget,
    int? dayOfWeek,
    int? hour,
    int? minute,
    bool? enabled,
    String? note,
  }) {
    return ClassReminder(
      id: id,
      notificationId: notificationId,
      courseName: courseName ?? this.courseName,
      portalTarget: portalTarget ?? this.portalTarget,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      enabled: enabled ?? this.enabled,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'notificationId': notificationId,
        'courseName': courseName,
        'portalTarget': portalTarget,
        'dayOfWeek': dayOfWeek,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
        'note': note,
      };

  factory ClassReminder.fromJson(Map<String, dynamic> json) {
    return ClassReminder(
      id: json['id'] as String,
      notificationId: json['notificationId'] as int,
      courseName: json['courseName'] as String,
      portalTarget: (json['portalTarget'] as String?) ?? 'spada',
      dayOfWeek: json['dayOfWeek'] as int,
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      enabled: (json['enabled'] as bool?) ?? true,
      note: (json['note'] as String?) ?? '',
    );
  }

  static String encodeList(List<ClassReminder> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<ClassReminder> decodeList(String raw) {
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ClassReminder.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  String get dayLabel {
    const names = {
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };
    return names[dayOfWeek] ?? 'Senin';
  }

  String get formattedTime {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return '$hh:$mm WIB';
  }
}
