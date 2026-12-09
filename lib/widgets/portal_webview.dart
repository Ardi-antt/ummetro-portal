import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/portal_config.dart';
import '../services/download_service.dart';

class PortalWebView extends StatefulWidget {
  final String initialUrl;
  final String portalName;
  final void Function(String? title, String? url, bool canGoBack, bool canGoForward)?
      onNavigationStateChanged;
  final Future<void> Function(InAppWebViewController controller, Uri? url)?
      onPageReady;

  const PortalWebView({
    super.key,
    required this.initialUrl,
    required this.portalName,
    this.onNavigationStateChanged,
    this.onPageReady,
  });

  @override
  State<PortalWebView> createState() => PortalWebViewState();
}

class PortalWebViewState extends State<PortalWebView>
    with AutomaticKeepAliveClientMixin {
  InAppWebViewController? _controller;
  PullToRefreshController? _pullToRefreshController;

  double _progress = 0;
  bool _hasError = false;
  bool _wideMode = false;
  String? _errorDescription;
  String _currentUrl = '';

  @override
  bool get wantKeepAlive => true;

  bool get isWideMode => _wideMode;

  InAppWebViewSettings _buildSettings({required bool wideMode}) {
    return InAppWebViewSettings(
      javaScriptEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,
      thirdPartyCookiesEnabled: true,
      useOnDownloadStart: true,
      allowFileAccess: true,
      allowContentAccess: true,
      supportMultipleWindows: true,
      javaScriptCanOpenWindowsAutomatically: true,
      supportZoom: true,
      builtInZoomControls: true,
      displayZoomControls: false,
      useHybridComposition: true,
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      useWideViewPort: true,
      loadWithOverviewMode: wideMode,
      horizontalScrollBarEnabled: false,
      preferredContentMode: wideMode
          ? UserPreferredContentMode.DESKTOP
          : UserPreferredContentMode.RECOMMENDED,
    );
  }

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    if (!kIsWeb) {
      _pullToRefreshController = PullToRefreshController(
        settings: PullToRefreshSettings(color: const Color(0xFF0E6B47)),
        onRefresh: () async {
          await reload();
        },
      );
    }
  }

  Future<bool> canGoBack() async {
    return await _controller?.canGoBack() ?? false;
  }

  Future<void> goBack() async {
    if (await canGoBack()) {
      await _controller?.goBack();
    }
  }

  Future<void> goForward() async {
    if (await _controller?.canGoForward() ?? false) {
      await _controller?.goForward();
    }
  }

  Future<void> reload() async {
    if (_hasError && mounted) {
      setState(() {
        _hasError = false;
        _errorDescription = null;
      });
    }
    await _controller?.reload();
  }

  Future<void> loadUrl(String url) async {
    if (_hasError && mounted) {
      setState(() {
        _hasError = false;
        _errorDescription = null;
      });
    }
    await _controller?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  Future<void> goHome() async {
    await loadUrl(widget.initialUrl);
  }

  Future<void> scrollToTop() async {
    await _controller?.scrollTo(x: 0, y: 0, animated: true);
  }

  Future<bool> toggleWideMode() async {
    final next = !_wideMode;
    if (mounted) {
      setState(() => _wideMode = next);
    }
    await _controller?.setSettings(settings: _buildSettings(wideMode: next));
    await _controller?.reload();
    return next;
  }

  Future<CallAsyncJavaScriptResult?> runAsyncJs(String functionBody) async {
    final controller = _controller;
    if (controller == null) return null;
    return controller.callAsyncJavaScript(functionBody: functionBody);
  }

  String get currentUrl => _currentUrl;

  Future<void> _notifyNavState() async {
    if (_controller == null || widget.onNavigationStateChanged == null) return;
    final title = await _controller!.getTitle();
    final url = (await _controller!.getUrl())?.toString() ?? _currentUrl;
    final back = await _controller!.canGoBack();
    final forward = await _controller!.canGoForward();
    widget.onNavigationStateChanged!(title, url, back, forward);
  }

  Future<void> _openExternal(Uri uri) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka aplikasi tujuan.')),
      );
    }
  }

  Future<void> _handleDownload(DownloadStartRequest request) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Mengunduh ${request.suggestedFilename ?? 'berkas'}...',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    try {
      final savedName = await DownloadService.instance.downloadAndShare(request);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Berkas siap disimpan/dibagikan: $savedName')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Unduhan gagal, coba buka lewat pengelola unduhan HP.'),
            action: SnackBarAction(
              label: 'Buka',
              onPressed: () => _openExternal(request.url),
            ),
          ),
        );
      }
    }
  }

  bool _shouldStayInWebView(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    return PortalConfig.isInternalHost(host) || host.endsWith('ummetro.ac.id');
  }

  Future<void> _injectNativeFeelCss(InAppWebViewController controller) async {
    try {
      await controller.evaluateJavascript(
        source: '''
          (function() {
            if (document.getElementById('ummetro-app-polish')) return;
            var style = document.createElement('style');
            style.id = 'ummetro-app-polish';
            style.textContent = 'html, body { overscroll-behavior-y: contain; -webkit-tap-highlight-color: transparent; }';
            (document.head || document.documentElement).appendChild(style);
          })();
        ''',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        InAppWebView(
          initialUrlRequest: URLRequest(url: WebUri(widget.initialUrl)),
          pullToRefreshController: _pullToRefreshController,
          initialSettings: _buildSettings(wideMode: _wideMode),
          onWebViewCreated: (controller) {
            _controller = controller;
          },
          onLoadStart: (controller, url) {
            if (!mounted) return;
            setState(() {
              _hasError = false;
              _errorDescription = null;
              _currentUrl = url?.toString() ?? _currentUrl;
            });
            _notifyNavState();
          },
          onLoadStop: (controller, url) async {
            _pullToRefreshController?.endRefreshing();
            if (!mounted) return;
            setState(() {
              _progress = 1.0;
              _currentUrl = url?.toString() ?? _currentUrl;
            });
            await _injectNativeFeelCss(controller);
            await _notifyNavState();
            if (widget.onPageReady != null) {
              await widget.onPageReady!(controller, url);
            }
          },
          onProgressChanged: (controller, progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress / 100.0;
            });
          },
          onReceivedError: (controller, request, error) {
            _pullToRefreshController?.endRefreshing();
            if (request.isForMainFrame != true) return;
            if (!mounted) return;
            setState(() {
              _hasError = true;
              _errorDescription = error.description;
            });
          },
          shouldOverrideUrlLoading: (controller, navigationAction) async {
            final uri = navigationAction.request.url;
            if (uri == null) return NavigationActionPolicy.ALLOW;

            if (_shouldStayInWebView(uri)) {
              return NavigationActionPolicy.ALLOW;
            }

            if (navigationAction.isForMainFrame) {
              await _openExternal(uri);
              return NavigationActionPolicy.CANCEL;
            }
            return NavigationActionPolicy.ALLOW;
          },
          onCreateWindow: (controller, createWindowAction) async {
            final uri = createWindowAction.request.url;
            if (uri != null) {
              if (_shouldStayInWebView(uri)) {
                await controller.loadUrl(
                  urlRequest: URLRequest(url: uri),
                );
              } else {
                await _openExternal(uri);
              }
            }
            return false;
          },
          onDownloadStarting: (controller, downloadStartRequest) async {
            await _handleDownload(downloadStartRequest);
            return null;
          },
        ),
        if (_progress > 0 && _progress < 1.0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 3,
              backgroundColor: Colors.transparent,
              color: colorScheme.primary,
            ),
          ),
        if (_hasError)
          Positioned.fill(
            child: Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wifi_off_rounded,
                        size: 56,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Gagal terhubung ke ${widget.portalName}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorDescription?.isNotEmpty == true
                            ? 'Pastikan koneksi internet aktif lalu coba muat ulang.'
                            : 'Periksa koneksi internet Anda atau coba muat ulang beberapa saat lagi.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: reload,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba Lagi'),
                          ),
                          OutlinedButton.icon(
                            onPressed: goHome,
                            icon: const Icon(Icons.home_outlined),
                            label: const Text('Halaman Awal'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
