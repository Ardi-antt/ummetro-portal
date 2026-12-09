import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/portal_config.dart';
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

  String _spadaSubtitle = 'spada.ummetro.ac.id';
  String _siakadSubtitle = 'siakad.ummetro.ac.id';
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

  Future<void> _openInExternalBrowser() async {
    final targetUrl = _activeWebView?.currentUrl ??
        (_currentIndex == 1
            ? PortalConfig.siakadLoginUrl
            : PortalConfig.spadaHomeUrl);
    final uri = Uri.tryParse(targetUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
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
              'Silakan login di tab SPADA terlebih dahulu untuk menyinkronkan tugas & absen.',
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
            content: Text('Gagal menyinkronkan SPADA. Pastikan halaman SPADA sudah termuat.'),
          ),
        );
      }
    } finally {
      _syncingSpada = false;
    }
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
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed:
                        _activeCanBack ? () => _activeWebView?.goBack() : null,
                    icon: const Icon(Icons.arrow_back_ios_new, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Maju',
                    onPressed: _activeCanForward
                        ? () => _activeWebView?.goForward()
                        : null,
                    icon: const Icon(Icons.arrow_forward_ios, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang',
                    onPressed: () => _activeWebView?.reload(),
                    icon: const Icon(Icons.refresh),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'home') {
                        await _activeWebView?.goHome();
                      } else if (value == 'sync') {
                        await _syncSpada(manual: true);
                      } else if (value == 'browser') {
                        await _openInExternalBrowser();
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
                        value: 'home',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.home_outlined),
                          title: Text('Halaman Awal Portal'),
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
                        value: 'browser',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.open_in_browser),
                          title: Text('Buka di Browser HP'),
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
        body: IndexedStack(
          index: _currentIndex,
          children: [
            PortalWebView(
              key: _spadaKey,
              initialUrl: PortalConfig.spadaHomeUrl,
              portalName: 'SPADA UM Metro',
              onNavigationStateChanged: (title, url, canBack, canForward) {
                if (!mounted) return;
                setState(() {
                  _spadaSubtitle =
                      (title != null && title.trim().isNotEmpty)
                          ? title.trim()
                          : (url ?? 'spada.ummetro.ac.id');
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
                  _siakadSubtitle =
                      (title != null && title.trim().isNotEmpty)
                          ? title.trim()
                          : (url ?? 'siakad.ummetro.ac.id');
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
