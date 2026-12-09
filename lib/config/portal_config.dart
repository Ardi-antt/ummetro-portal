class PortalConfig {
  static const String appName = 'UMMetro Portal';

  static const String spadaHomeUrl = 'https://spada.ummetro.ac.id/';
  static const String spadaDashboardUrl = 'https://spada.ummetro.ac.id/my/';
  static const String spadaCoursesUrl = 'https://spada.ummetro.ac.id/my/courses.php';
  static const String spadaCalendarUrl = 'https://spada.ummetro.ac.id/calendar/view.php';
  static const String spadaLoginUrl = 'https://spada.ummetro.ac.id/login/index.php';

  static const String siakadLoginUrl = 'https://siakad.ummetro.ac.id/auth/login';
  static const String siakadHomeUrl = 'https://siakad.ummetro.ac.id/';

  static const List<String> internalHosts = [
    'siakad.ummetro.ac.id',
    'spada.ummetro.ac.id',
  ];

  static bool isInternalHost(String? host) {
    if (host == null || host.isEmpty) return false;
    final lower = host.toLowerCase();
    return internalHosts.any((h) => lower == h || lower.endsWith('.$h'));
  }
}
