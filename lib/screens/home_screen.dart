import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/portal_config.dart';
import '../services/notification_service.dart';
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

  String _spadaSubtitle = 'spada.ummetro.ac.id';
  String _siakadSubtitle = 'siakad.ummetro.ac.id';
  bool _spadaCanBack = false;
  bool _spadaCanForward = false;
  bool _siakadCanBack = false;
  bool _siakadCanForward = false;

  @override
  void initState() {
    super.initState();
    NotificationService.instance.init(
      onTapNotification: (payload) {
        if (!mounted) return;
        if (payload == 'siakad') {
          setState(() => _currentIndex = 1);
        } else if (payload == 'spada') {
          setState(() => _currentIndex = 0);
        }
      },
    );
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
                    itemBuilder: (ctx) => const [
                      PopupMenuItem(
                        value: 'home',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.home_outlined),
                          title: Text('Halaman Awal Portal'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'browser',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.open_in_browser),
                          title: Text('Buka di Browser HP'),
                        ),
                      ),
                      PopupMenuItem(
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
