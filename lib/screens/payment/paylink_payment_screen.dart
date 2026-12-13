import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/constants/colors.dart';
import '../../core/utils/responsive.dart';
import '../../widgets/app_content_widgets.dart';
import '../../widgets/design_widgets.dart';
import '../flow_screens.dart' show confirmDialog, showSnack;

/// Why the payment page closed. The outcome itself always comes from the
/// server (`GET orders/{id}/payment`), never from the page.
enum PaylinkExit {
  /// Paylink redirected to the backend return URL.
  returned,

  /// The customer closed the page.
  closed,

  /// The page was handed to the external browser (e.g. for Apple Pay).
  browser,

  /// Loading failed and the customer asked to open the invoice again.
  retry,
}

/// Hosts the Paylink hosted payment page. Card data is entered on Paylink's
/// page only; the app never reads it, injects JavaScript or adds channels
/// (JS injection would also disable Apple Pay in WKWebView).
class PaylinkPaymentScreen extends StatefulWidget {
  const PaylinkPaymentScreen(
      {super.key, required this.paymentUrl, required this.returnUrl});

  final Uri paymentUrl;
  final String returnUrl;

  @override
  State<PaylinkPaymentScreen> createState() => _PaylinkPaymentScreenState();
}

class _PaylinkPaymentScreenState extends State<PaylinkPaymentScreen> {
  static const _loadTimeout = Duration(seconds: 30);

  late final WebViewController _controller;
  Timer? _timeout;
  int _progress = 0;
  bool _loading = true;
  bool _failed = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _onNavigationRequest,
        onPageStarted: (url) {
          if (_isReturnUrl(url)) {
            _close(PaylinkExit.returned);
            return;
          }
          _startTimeout();
          if (mounted) setState(() => _loading = true);
        },
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
        onPageFinished: (_) {
          _timeout?.cancel();
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          // -999 / 102: iOS reports navigations we cancelled ourselves.
          if (_closing ||
              error.isForMainFrame == false ||
              error.errorCode == -999 ||
              error.errorCode == 102) {
            return;
          }
          _fail();
        },
      ))
      ..loadRequest(widget.paymentUrl);
    _startTimeout();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  bool _isReturnUrl(String url) =>
      widget.returnUrl.isNotEmpty && url.startsWith(widget.returnUrl);

  /// Only https pages may load: Paylink itself and the card issuer's
  /// 3-D Secure pages, which live on arbitrary bank domains.
  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final url = request.url;
    if (_isReturnUrl(url)) {
      _close(PaylinkExit.returned);
      return NavigationDecision.prevent;
    }
    final scheme = Uri.tryParse(url)?.scheme.toLowerCase();
    if (scheme == 'https') return NavigationDecision.navigate;
    // Empty frames that payment and 3-D Secure pages create for themselves.
    if (!request.isMainFrame &&
        (url == 'about:blank' || url == 'about:srcdoc')) {
      return NavigationDecision.navigate;
    }
    return NavigationDecision.prevent;
  }

  void _startTimeout() {
    _timeout?.cancel();
    _timeout = Timer(_loadTimeout, () {
      if (_loading) _fail();
    });
  }

  void _fail() {
    _timeout?.cancel();
    if (mounted && !_closing) setState(() => _failed = true);
  }

  void _close(PaylinkExit exit) {
    if (_closing || !mounted) return;
    _closing = true;
    _timeout?.cancel();
    Navigator.pop(context, exit);
  }

  Future<void> _handleBack() async {
    if (_closing) return;
    if (!_failed && await _controller.canGoBack()) {
      await _controller.goBack();
      return;
    }
    if (!mounted) return;
    final confirmed = await confirmDialog(context,
        title: 'إغلاق صفحة الدفع',
        message: 'هل تريد إغلاق صفحة الدفع؟ لن يُلغى طلبك',
        confirmLabel: 'إغلاق',
        icon: Icons.close);
    if (confirmed) _close(PaylinkExit.closed);
  }

  Future<void> _openInBrowser() async {
    var launched = false;
    try {
      launched = await launchUrl(widget.paymentUrl,
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    if (launched) {
      _close(PaylinkExit.browser);
    } else {
      showSnack(context, 'تعذّر فتح المتصفح.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          leading: IconButton(
              tooltip: 'إغلاق',
              icon: const Icon(Icons.close),
              onPressed: _handleBack),
          title: const AppText('الدفع الإلكتروني',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          actions: [
            if (narrow)
              IconButton(
                  tooltip: 'الدفع عبر المتصفح',
                  icon: const Icon(Icons.open_in_browser),
                  onPressed: _openInBrowser)
            else
              TextButton.icon(
                  onPressed: _openInBrowser,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.deerBlood500),
                  icon: const Icon(Icons.open_in_browser, size: 18),
                  label: const AppText('الدفع عبر المتصفح',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700))),
          ],
          bottom: _loading && !_failed
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                      minHeight: 3,
                      value: _progress == 0 ? null : _progress / 100,
                      color: AppColors.deerBlood500,
                      backgroundColor: AppColors.deerBlood50))
              : null,
        ),
        body: SafeArea(
          top: false,
          child: ContentWidth(
            maxWidth: 720,
            child: _failed
                ? _errorView()
                : Stack(children: [
                    WebViewWidget(controller: _controller),
                    if (_loading && _progress < 10)
                      const Center(
                          child: CircularProgressIndicator(
                              color: AppColors.deerBlood500)),
                  ]),
          ),
        ),
      ),
    );
  }

  Widget _errorView() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircleAvatar(
                radius: 32,
                backgroundColor: AppColors.deerBlood50,
                child: Icon(Icons.wifi_off_rounded,
                    size: 30, color: AppColors.deerBlood500)),
            const SizedBox(height: 14),
            const AppText('تعذّر تحميل صفحة الدفع',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const AppText(
                'تحقق من اتصالك بالإنترنت ثم أعد المحاولة. طلبك محفوظ ولن يُلغى.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, height: 1.7, color: AppColors.textMuted)),
            const SizedBox(height: 20),
            PrimaryButton(
                label: 'إعادة المحاولة',
                height: 50,
                onPressed: () => _close(PaylinkExit.retry)),
            const SizedBox(height: 10),
            PrimaryButton(
                label: 'الدفع عبر المتصفح',
                height: 50,
                outlined: true,
                onPressed: _openInBrowser),
          ]),
        ),
      );
}
