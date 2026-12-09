import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../config/portal_config.dart';
import '../models/spada_deadline.dart';
import '../services/notification_service.dart';
import '../services/spada_sync_service.dart';
import '../widgets/portal_webview.dart';
import 'tools_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<PortalWebViewState> _spadaKey = GlobalKey<PortalWebViewState>();
  final GlobalKey<PortalWebViewState> _siakadKey = GlobalKey<PortalWebViewState>();

  int _currentIndex = 0;
  DateTime? _lastBackPress;
  DateTime? _lastAutoSyncAt;
  bool _syncingSpada = false;
  bool _showHelperBar = true;

  String _spadaSubtitle = 'Presensi, Materi & Tugas';
  String _siakadSubtitle = 'KRS, KHS & Akademik';
  bool _spadaCanBack = false;
  bool _spadaCanForward = false;
  bool _siakadCanBack = false;
  bool _siakadCanForward = false;

  @override
  void initState() {
    super.initState();
    SpadaSyncService.instance.ensureLoaded();
    NotificationService.instance.init(
      onTapNotification: _handleNotificationPayload,
    );
  }

  void _handleNotificationPayload(String? payload) {
    if (!mounted || payload == null) return;
    if (payload == 'siakad') {
      setState(() => _currentIndex = 1);
    } else if (payload == 'spada') {
      setState(() => _currentIndex = 0);
    } else if (payload.startsWith('spada_url|')) {
      final targetUrl = payload.substring('spada_url|'.length);
      _openPortalShortcut(0, targetUrl);
    }
  }

  PortalWebViewState? get _activeWebView {
    if (_currentIndex == 0) return _spadaKey.currentState;
    if (_currentIndex == 1) return _siakadKey.currentState;
    return null;
  }

  bool get _activeCanBack {
    if (_currentIndex == 0) return _spadaCanBack;
    if (_currentIndex == 1) return _siakadCanBack;
    return false;
  }

  bool get _activeCanForward {
    if (_currentIndex == 0) return _spadaCanForward;
    if (_currentIndex == 1) return _siakadCanForward;
    return false;
  }

  bool get _activeWideMode => _activeWebView?.isWideMode ?? false;

  String get _appBarTitle {
    switch (_currentIndex) {
      case 0:
        return 'SPADA UM Metro';
      case 1:
        return 'SIAKAD UM Metro';
      default:
        return 'Jadwal & Alat';
    }
  }

  String? get _appBarSubtitle {
    switch (_currentIndex) {
      case 0:
        return _spadaSubtitle;
      case 1:
        return _siakadSubtitle;
      default:
        return 'Pintasan & Pengingat Lokal';
    }
  }

  String _sanitizeTitle(String? rawTitle, String fallback) {
    final trimmed = rawTitle?.trim() ?? '';
    if (trimmed.isEmpty) return fallback;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.contains('ummetro.ac.id/')) {
      return fallback;
    }
    return trimmed;
  }

  Future<void> _clearAllSessions() async {
    await CookieManager.instance().deleteAllCookies();
    await InAppWebViewController.clearAllCache();
    await SpadaSyncService.instance.clearAll();
    await _spadaKey.currentState?.loadUrl(PortalConfig.spadaHomeUrl);
    await _siakadKey.currentState?.loadUrl(PortalConfig.siakadLoginUrl);
  }

  void _openPortalShortcut(int tabIndex, String url) {
    setState(() => _currentIndex = tabIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (tabIndex == 0) {
        _spadaKey.currentState?.loadUrl(url);
      } else if (tabIndex == 1) {
        _siakadKey.currentState?.loadUrl(url);
      }
    });
  }

  Future<void> _toggleWideMode() async {
    final active = _activeWebView;
    if (active == null) return;
    final enabled = await active.toggleWideMode();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enabled
              ? 'Mode Layar Lebar (Desktop) diaktifkan.'
              : 'Kembali ke Mode Mobile.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _syncSpada({
    InAppWebViewController? controller,
    Uri? url,
    bool manual = false,
  }) async {
    if (_syncingSpada) return;
    if (!manual && _lastAutoSyncAt != null) {
      if (DateTime.now().difference(_lastAutoSyncAt!) <
          const Duration(seconds: 25)) {
        return;
      }
    }

    final host = url?.host.toLowerCase();
    if (!manual && host != null && !host.contains('spada.ummetro.ac.id')) {
      return;
    }

    _syncingSpada = true;
    try {
      final result = controller != null
          ? await controller.callAsyncJavaScript(
              functionBody: SpadaSyncService.extractEventsJs,
            )
          : await _spadaKey.currentState
              ?.runAsyncJs(SpadaSyncService.extractEventsJs);

      final syncResult = await SpadaSyncService.instance.ingestRawResult(
        result?.value,
      );

      if (syncResult.loggedIn) {
        _lastAutoSyncAt = DateTime.now();
        if (!mounted) return;
        if (manual) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                syncResult.totalActive > 0
                    ? 'Sinkron selesai: ${syncResult.totalActive} aktivitas SPADA (${syncResult.notificationsScheduled} pengingat aktif).'
                    : 'Sudah login SPADA, belum ada tugas/absen mendatang dalam 21 hari ke depan.',
              ),
            ),
          );
        } else if (syncResult.newlyAdded > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${syncResult.newlyAdded} deadline/absen baru SPADA dijadwalkan ke notifikasi HP.',
              ),
            ),
          );
        }
      } else if (manual && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Silakan login di SPADA terlebih dahulu untuk menyinkronkan tugas & absen.',
            ),
            action: SnackBarAction(
              label: 'Buka SPADA',
              onPressed: () => setState(() => _currentIndex = 0),
            ),
          ),
        );
      }
    } catch (_) {
      if (manual && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menyinkronkan SPADA. Pastikan halaman sudah termuat.'),
          ),
        );
      }
    } finally {
      _syncingSpada = false;
    }
  }

  Future<void> _showDeadlinesQuickSheet() async {
    await SpadaSyncService.instance.ensureLoaded();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tugas & Absen Mendatang',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _syncSpada(manual: true);
                    },
                    icon: const Icon(Icons.sync, size: 18),
                    label: const Text('Sinkron'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<List<SpadaDeadline>>(
                valueListenable: SpadaSyncService.instance.deadlinesNotifier,
                builder: (context, items, _) {
                  if (items.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withAlpha(120),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Belum ada tugas atau jadwal absen yang tersinkron.\n'
                        'Pastikan Anda sudah login di SPADA lalu tekan "Sinkron" atau buka halaman Dashboard.',
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final item = items[i];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          tileColor: colorScheme.surfaceContainerLow,
                          leading: CircleAvatar(
                            backgroundColor: colorScheme.primaryContainer,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            child: Icon(
                              item.moduleType == 'attendance'
                                  ? Icons.fact_check_outlined
                                  : item.moduleType == 'quiz'
                                      ? Icons.quiz_outlined
                                      : Icons.assignment_outlined,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${item.typeLabel} • ${item.courseName}\nBatas: ${item.formattedDueDate}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _openPortalShortcut(0, item.url);
                          },
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showGuideDialog({required bool isSpada}) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isSpada ? 'Panduan Cepat SPADA' : 'Panduan Cepat SIAKAD'),
        content: SingleChildScrollView(
          child: Text(
            isSpada
                ? '1. Masuk memakai akun SPADA Anda.\n'
                  '2. Gunakan tombol "Dashboard" atau "Kursus" di bilah cepat untuk langsung menuju kelas.\n'
                  '3. Untuk presensi, buka aktivitas Attendance di mata kuliah lalu pilih "Submit attendance".\n'
                  '4. Untuk kumpul tugas, tekan "Add submission" lalu pilih file PDF/dokumen/foto langsung dari HP.\n'
                  '5. Daftar tugas & absen otomatis tersinkron ke notifikasi HP (H-1 hari & H-2 jam).'
                : '1. Login memakai NIM dan kata sandi SIAKAD Anda.\n'
                  '2. Jika tabel KRS/KHS/Nilai terlihat kepotong di layar HP, aktifkan "Mode KRS/KHS" (layar lebar) dari bilah cepat.\n'
                  '3. Berkas PDF yang diunduh (KRS/KHS/Kartu Ujian) otomatis memunculkan dialog Simpan atau Bagikan ke WhatsApp.\n'
                  '4. Gunakan tab SPADA untuk absen harian & pengumpulan tugas kuliah.',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAssistantSheet() async {
    final isSpada = _currentIndex == 0;
    final wideActive = _activeWideMode;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: colorScheme.primaryContainer,
                      foregroundColor: colorScheme.onPrimaryContainer,
                      child: Icon(
                        isSpada
                            ? Icons.school_outlined
                            : Icons.account_balance_outlined,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSpada
                                ? 'Menu Bantuan SPADA'
                                : 'Menu Bantuan SIAKAD',
                            style: Theme.of(ctx)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Pintasan cepat & alat bantu navigasi portal',
                            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isSpada) ...[
                  _HelperMenuTile(
                    icon: Icons.dashboard_outlined,
                    title: 'Buka Dashboard SPADA',
                    subtitle: 'Lihat ringkasan mata kuliah & timeline terbaru',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _spadaKey.currentState
                          ?.loadUrl(PortalConfig.spadaDashboardUrl);
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.menu_book_outlined,
                    title: 'Daftar Mata Kuliah Saya',
                    subtitle: 'Langsung menuju daftar kelas yang diikuti',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _spadaKey.currentState
                          ?.loadUrl(PortalConfig.spadaCoursesUrl);
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.calendar_month_outlined,
                    title: 'Kalender & Jadwal Tenggat',
                    subtitle: 'Cek tanggal absen, kuis, dan deadline tugas',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _spadaKey.currentState
                          ?.loadUrl(PortalConfig.spadaCalendarUrl);
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.assignment_turned_in_outlined,
                    title: 'Daftar Tugas & Absen Tersinkron',
                    subtitle: 'Buka daftar deadline & langsung lompat ke tugas',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showDeadlinesQuickSheet();
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.sync,
                    title: 'Sinkronkan Notifikasi Deadline Sekarang',
                    subtitle: 'Perbarui pengingat H-1 hari & H-2 jam di HP',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _syncSpada(manual: true);
                    },
                  ),
                ] else ...[
                  _HelperMenuTile(
                    icon: Icons.home_outlined,
                    title: 'Beranda / Login SIAKAD',
                    subtitle: 'Kembali ke halaman awal portal akademik',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _siakadKey.currentState?.goHome();
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.school_outlined,
                    title: 'Pindah ke SPADA (Absen & Tugas)',
                    subtitle: 'Buka portal perkuliahan daring UM Metro',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() => _currentIndex = 0);
                    },
                  ),
                  _HelperMenuTile(
                    icon: Icons.notifications_active_outlined,
                    title: 'Atur Pengingat Jadwal Kuliah',
                    subtitle: 'Kelola pengingat mingguan di tab Jadwal & Alat',
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() => _currentIndex = 2);
                    },
                  ),
                ],
                const Divider(height: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.desktop_windows_outlined),
                  title: Text(
                    isSpada
                        ? 'Mode Layar Lebar (Desktop)'
                        : 'Mode KRS / KHS (Layar Lebar)',
                  ),
                  subtitle: const Text(
                    'Muat tampilan lebar bila tabel atau menu terpotong',
                  ),
                  value: wideActive,
                  onChanged: (_) async {
                    Navigator.of(ctx).pop();
                    await _toggleWideMode();
                  },
                ),
                _HelperMenuTile(
                  icon: Icons.vertical_align_top,
                  title: 'Gulir ke Paling Atas',
                  subtitle: 'Kembali ke bagian atas halaman',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _activeWebView?.scrollToTop();
                  },
                ),
                _HelperMenuTile(
                  icon: Icons.help_outline,
                  title: isSpada
                      ? 'Panduan Absen & Upload Tugas'
                      : 'Panduan Cek KRS, KHS & Unduh PDF',
                  subtitle: 'Langkah singkat pemakaian fitur portal',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showGuideDialog(isSpada: isSpada);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickHelperBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSpada = _currentIndex == 0;
    final wideActive = _activeWideMode;

    final chips = isSpada
        ? <Widget>[
            _QuickPillButton(
              icon: Icons.auto_awesome,
              label: 'Bantuan',
              highlighted: true,
              onTap: _showAssistantSheet,
            ),
            _QuickPillButton(
              icon: Icons.dashboard_outlined,
              label: 'Dashboard',
              onTap: () => _spadaKey.currentState
                  ?.loadUrl(PortalConfig.spadaDashboardUrl),
            ),
            _QuickPillButton(
              icon: Icons.menu_book_outlined,
              label: 'Kursus',
              onTap: () => _spadaKey.currentState
                  ?.loadUrl(PortalConfig.spadaCoursesUrl),
            ),
            _QuickPillButton(
              icon: Icons.assignment_turned_in_outlined,
              label: 'Tugas & Absen',
              onTap: _showDeadlinesQuickSheet,
            ),
            _QuickPillButton(
              icon: Icons.calendar_month_outlined,
              label: 'Kalender',
              onTap: () => _spadaKey.currentState
                  ?.loadUrl(PortalConfig.spadaCalendarUrl),
            ),
            _QuickPillButton(
              icon: Icons.desktop_windows_outlined,
              label: 'Mode Lebar',
              highlighted: wideActive,
              onTap: _toggleWideMode,
            ),
            _QuickPillButton(
              icon: Icons.vertical_align_top,
              label: 'Ke Atas',
              onTap: () => _spadaKey.currentState?.scrollToTop(),
            ),
          ]
        : <Widget>[
            _QuickPillButton(
              icon: Icons.auto_awesome,
              label: 'Bantuan',
              highlighted: true,
              onTap: _showAssistantSheet,
            ),
            _QuickPillButton(
              icon: Icons.home_outlined,
              label: 'Beranda',
              onTap: () => _siakadKey.currentState?.goHome(),
            ),
            _QuickPillButton(
              icon: Icons.desktop_windows_outlined,
              label: 'Mode KRS/KHS',
              highlighted: wideActive,
              onTap: _toggleWideMode,
            ),
            _QuickPillButton(
              icon: Icons.help_outline,
              label: 'Panduan',
              onTap: () => _showGuideDialog(isSpada: false),
            ),
            _QuickPillButton(
              icon: Icons.vertical_align_top,
              label: 'Ke Atas',
              onTap: () => _siakadKey.currentState?.scrollToTop(),
            ),
          ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant.withAlpha(110)),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < chips.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                chips[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSystemBack() async {
    final activeWeb = _activeWebView;
    if (activeWeb != null && await activeWeb.canGoBack()) {
      await activeWeb.goBack();
      return;
    }

    if (_currentIndex != 0) {
      setState(() => _currentIndex = 0);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tekan kembali sekali lagi untuk keluar'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isWebTab = _currentIndex == 0 || _currentIndex == 1;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleSystemBack();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _appBarTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_appBarSubtitle != null)
                Text(
                  _appBarSubtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
            ],
          ),
          actions: isWebTab
              ? [
                  if (_activeCanBack)
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () => _activeWebView?.goBack(),
                      icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                    ),
                  if (_activeCanForward)
                    IconButton(
                      tooltip: 'Maju',
                      onPressed: () => _activeWebView?.goForward(),
                      icon: const Icon(Icons.arrow_forward_ios, size: 18),
                    ),
                  IconButton(
                    tooltip: _showHelperBar
                        ? 'Sembunyikan bilah bantu'
                        : 'Tampilkan bilah bantu',
                    onPressed: () {
                      setState(() => _showHelperBar = !_showHelperBar);
                    },
                    icon: Icon(
                      _showHelperBar
                          ? Icons.widgets
                          : Icons.widgets_outlined,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang',
                    onPressed: () => _activeWebView?.reload(),
                    icon: const Icon(Icons.refresh),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'assistant') {
                        await _showAssistantSheet();
                      } else if (value == 'home') {
                        await _activeWebView?.goHome();
                      } else if (value == 'wide') {
                        await _toggleWideMode();
                      } else if (value == 'sync') {
                        await _syncSpada(manual: true);
                      } else if (value == 'clear') {
                        await _clearAllSessions();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Sesi & cache telah dibersihkan.'),
                            ),
                          );
                        }
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'assistant',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.auto_awesome_outlined),
                          title: Text('Menu Bantuan Interaktif'),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'home',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.home_outlined),
                          title: Text('Halaman Awal Portal'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'wide',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.desktop_windows_outlined),
                          title: Text(
                            _activeWideMode
                                ? 'Matikan Mode Layar Lebar'
                                : 'Aktifkan Mode Layar Lebar',
                          ),
                        ),
                      ),
                      if (_currentIndex == 0)
                        const PopupMenuItem(
                          value: 'sync',
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.notifications_active_outlined),
                            title: Text('Sinkronkan Deadline SPADA'),
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'clear',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.cleaning_services_outlined),
                          title: Text('Hapus Cache & Logout Sesi'),
                        ),
                      ),
                    ],
                  ),
                ]
              : null,
        ),
        body: Column(
          children: [
            if (isWebTab && _showHelperBar) _buildQuickHelperBar(context),
            Expanded(
              child: IndexedStack(
                index: _currentIndex,
                children: [
                  PortalWebView(
                    key: _spadaKey,
                    initialUrl: PortalConfig.spadaHomeUrl,
                    portalName: 'SPADA UM Metro',
                    onNavigationStateChanged: (title, url, canBack, canForward) {
                      if (!mounted) return;
                      setState(() {
                        _spadaSubtitle = _sanitizeTitle(
                          title,
                          'Presensi, Materi & Tugas',
                        );
                        _spadaCanBack = canBack;
                        _spadaCanForward = canForward;
                      });
                    },
                    onPageReady: (controller, url) async {
                      await _syncSpada(controller: controller, url: url);
                    },
                  ),
                  PortalWebView(
                    key: _siakadKey,
                    initialUrl: PortalConfig.siakadLoginUrl,
                    portalName: 'SIAKAD UM Metro',
                    onNavigationStateChanged: (title, url, canBack, canForward) {
                      if (!mounted) return;
                      setState(() {
                        _siakadSubtitle = _sanitizeTitle(
                          title,
                          'KRS, KHS & Akademik',
                        );
                        _siakadCanBack = canBack;
                        _siakadCanForward = canForward;
                      });
                    },
                  ),
                  ToolsScreen(
                    onOpenPortalUrl: _openPortalShortcut,
                    onClearSession: _clearAllSessions,
                    onSyncSpadaNow: () => _syncSpada(manual: true),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) {
            setState(() => _currentIndex = idx);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school),
              label: 'SPADA',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_outlined),
              selectedIcon: Icon(Icons.account_balance),
              label: 'SIAKAD',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune),
              label: 'Jadwal & Alat',
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  const _QuickPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = highlighted
        ? colorScheme.primaryContainer
        : colorScheme.surface;
    final fg = highlighted
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurface;

    return Material(
      color: bg,
      shape: StadiumBorder(
        side: BorderSide(
          color: highlighted
              ? colorScheme.primary.withAlpha(90)
              : colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HelperMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HelperMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
