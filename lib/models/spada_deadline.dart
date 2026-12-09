import 'dart:convert';

class SpadaDeadline {
  final String id;
  final String title;
  final String courseName;
  final String moduleType; // 'assign', 'attendance', 'quiz', 'other'
  final int dueDateMs;
  final String url;
  final bool enabled;

  const SpadaDeadline({
    required this.id,
    required this.title,
    required this.courseName,
    required this.moduleType,
    required this.dueDateMs,
    required this.url,
    this.enabled = true,
  });

  DateTime get dueDate => DateTime.fromMillisecondsSinceEpoch(dueDateMs);

  SpadaDeadline copyWith({bool? enabled}) {
    return SpadaDeadline(
      id: id,
      title: title,
      courseName: courseName,
      moduleType: moduleType,
      dueDateMs: dueDateMs,
      url: url,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'courseName': courseName,
        'moduleType': moduleType,
        'dueDateMs': dueDateMs,
        'url': url,
        'enabled': enabled,
      };

  factory SpadaDeadline.fromJson(Map<String, dynamic> json) {
    return SpadaDeadline(
      id: json['id'] as String,
      title: json['title'] as String,
      courseName: (json['courseName'] as String?) ?? 'SPADA UM Metro',
      moduleType: (json['moduleType'] as String?) ?? 'other',
      dueDateMs: json['dueDateMs'] as int,
      url: json['url'] as String,
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }

  static String encodeList(List<SpadaDeadline> items) {
    return jsonEncode(items.map((e) => e.toJson()).toList());
  }

  static List<SpadaDeadline> decodeList(String raw) {
    final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => SpadaDeadline.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  String get typeLabel {
    switch (moduleType) {
      case 'assign':
        return 'Tugas';
      case 'attendance':
        return 'Absen';
      case 'quiz':
        return 'Kuis';
      default:
        return 'Aktivitas';
    }
  }

  String get formattedDueDate {
    final dt = dueDate;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hh:$mm WIB';
  }
}
