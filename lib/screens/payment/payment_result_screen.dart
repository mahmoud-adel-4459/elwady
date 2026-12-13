import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/colors.dart';
import '../../core/utils/responsive.dart';
import '../../data/account_api.dart';
import '../../models/order_summary.dart';
import '../../models/payment_session.dart';
import '../../providers/app_provider.dart';
import '../../widgets/app_content_widgets.dart';
import '../../widgets/design_widgets.dart';
import '../../widgets/order_financials_panel.dart';
import '../thank_you_screen.dart';
import 'paylink_payment_screen.dart';

enum _Phase {
  starting,
  verifying,
  paid,
  balanceDue,
  failed,
  cancelled,
  refunded,
  timedOut,
  error
}

/// Drives an online payment for one existing order: opens the Paylink page
/// when [startPayment] is set, then polls `GET orders/{id}/payment` (the only
/// source of truth) until the outcome is known. Never cancels the order.
class PaymentResultScreen extends StatefulWidget {
  const PaymentResultScreen(
      {super.key,
      required this.orderId,
      this.summary,
      this.startPayment = false,
      this.balancePayment = false});

  final String orderId;

  /// Paying the extra amount owed after a weight increase: success returns
  /// to the order instead of the thank-you screen.
  final bool balancePayment;

  /// Shown on the thank-you screen once paid; looked up in the orders list
  /// when null.
  final OrderSummary? summary;
  final bool startPayment;

  @override
  State<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends State<PaymentResultScreen>
    with WidgetsBindingObserver {
  static const _pollEvery = Duration(seconds: 3);
  static const _pollFor = Duration(seconds: 90);

  _Phase phase = _Phase.verifying;
  PaymentSession? session;
  String? notice;
  Timer? _timer;
  DateTime _pollUntil = DateTime.now();
  bool _requestActive = false;
  bool _paymentPageOpen = false;
  bool _finished = false;

  /// Whether this screen opened the payment page at least once; until the
  /// webhook lands, a balance order keeps reporting `balance_due`.
  bool _attempted = false;
  late bool _balanceFlow = widget.balancePayment;

  /// False when retrying cannot help (e.g. balance below the gateway minimum).
  bool _retryable = true;

  void _track(PaymentSession result) {
    session = result;
    if (result.isBalancePayment || result.result == 'balance_due') {
      _balanceFlow = true;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.startPayment) {
      phase = _Phase.starting;
      WidgetsBinding.instance.addPostFrameCallback((_) => _startPayment());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _beginPolling());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  /// Back from the browser (Apple Pay fallback) or the background: check again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed ||
        _paymentPageOpen ||
        _finished ||
        const {_Phase.starting, _Phase.cancelled, _Phase.refunded}
            .contains(phase)) {
      return;
    }
    _beginPolling();
  }

  static String _newIdempotencyKey() => List.generate(16,
          (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'))
      .join();

  Future<void> _startPayment() async {
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      phase = _Phase.starting;
      notice = null;
      _retryable = true;
    });
    final app = context.read<AppProvider>();
    try {
      final result = await app.startOrderPayment(widget.orderId,
          idempotencyKey: _newIdempotencyKey());
      if (!mounted) return;
      _track(result);
      final paymentUri = result.trustedPaymentUri;
      final returnUrl = result.returnUrl;
      if (result.result == 'paid' ||
          paymentUri == null ||
          returnUrl == null ||
          returnUrl.isEmpty) {
        _apply(result);
        if (phase == _Phase.starting) _beginPolling();
        return;
      }
      await _openPaymentPage(paymentUri, returnUrl);
    } on AccountApiException catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'PAYMENT_UNDER_RECONCILIATION':
          notice = 'جارٍ التحقق من عملية دفع سابقة…';
          _beginPolling();
        case 'ORDER_NOT_AWAITING_PAYMENT' || 'PAYMENT_EXPIRED':
          // Show the real outcome (it may already be paid or expired).
          notice = error.message;
          _beginPolling();
        case 'ONLINE_PAYMENT_BELOW_MINIMUM':
          _retryable = false;
          final message =
              error.message ?? 'المبلغ أقل من الحد الأدنى للدفع الإلكتروني.';
          // The server's message usually says this already.
          _showError(message.contains('عند الاستلام')
              ? message
              : '$message\nسيتم تحصيل المبلغ نقداً عند الاستلام.');
        case 'PAYMENT_IN_PROGRESS':
          _showError(error.message ??
              'هناك عملية دفع قيد المعالجة، حاول مرة أخرى بعد لحظات.');
        default:
          _showError(error.message ?? 'تعذّر بدء عملية الدفع، حاول مرة أخرى.');
      }
    } catch (_) {
      if (mounted) {
        _showError('تعذّر الاتصال بالخادم. تحقق من اتصالك بالإنترنت.');
      }
    }
  }

  Future<void> _openPaymentPage(Uri paymentUri, String returnUrl) async {
    _paymentPageOpen = true;
    _attempted = true;
    final exit = await Navigator.push<PaylinkExit>(
        context,
        MaterialPageRoute<PaylinkExit>(
            builder: (_) => PaylinkPaymentScreen(
                paymentUrl: paymentUri, returnUrl: returnUrl)));
    _paymentPageOpen = false;
    if (!mounted) return;
    if (exit == PaylinkExit.retry) {
      await _startPayment();
      return;
    }
    _beginPolling();
  }

  void _showError(String message) {
    _timer?.cancel();
    setState(() {
      phase = _Phase.error;
      notice = message;
    });
  }

  void _beginPolling() {
    if (!mounted || _finished) return;
    _timer?.cancel();
    _pollUntil = DateTime.now().add(_pollFor);
    setState(() => phase = _Phase.verifying);
    _poll();
    _timer = Timer.periodic(_pollEvery, (_) => _poll());
  }

  Future<void> _poll() async {
    if (_requestActive || _finished || _paymentPageOpen || !mounted) return;
    _requestActive = true;
    final app = context.read<AppProvider>();
    try {
      final result = await app.orderPayment(widget.orderId);
      if (!mounted) return;
      _track(result);
      _apply(result);
    } catch (_) {
      // A transient error never decides the outcome; keep polling.
    } finally {
      _requestActive = false;
    }
    if (mounted &&
        phase == _Phase.verifying &&
        DateTime.now().isAfter(_pollUntil)) {
      _timer?.cancel();
      setState(() => phase = _Phase.timedOut);
    }
  }

  void _apply(PaymentSession result) {
    final next = switch (result.result) {
      'paid' => _Phase.paid,
      'failed' || 'not_started' => _Phase.failed,
      'cancelled' => _Phase.cancelled,
      'refunded' => _Phase.refunded,
      // After paying, the balance stays due until the gateway confirms:
      // keep verifying like `pending`.
      'balance_due' when !_attempted => _Phase.balanceDue,
      _ => null,
    };
    if (next == null) return;
    _timer?.cancel();
    if (next == _Phase.paid) {
      _paid();
      return;
    }
    setState(() => phase = next);
  }

  void _paid() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    final app = context.read<AppProvider>();
    if (_balanceFlow) {
      unawaited(app.refreshOrders());
      setState(() => phase = _Phase.paid);
      return;
    }
    final summary = widget.summary ??
        app.orders
            .where((order) => order.serverId == widget.orderId)
            .firstOrNull
            ?.summary;
    unawaited(app.refreshOrders());
    if (summary == null) {
      setState(() => phase = _Phase.paid);
      return;
    }
    Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ThankYouScreen(order: summary)));
  }

  void _openOrders() {
    final app = context.read<AppProvider>();
    app.setTab(3);
    unawaited(app.refreshOrders());
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final canPay = session?.canPay ?? true;
    final balance = money(session?.balanceDue ?? 0, currency: 'SAR');
    final (icon, title, body) = switch (phase) {
      _Phase.paid when _balanceFlow => (
          Icons.check_rounded,
          'تم دفع المبلغ الإضافي بنجاح',
          'تمت تسوية فرق الوزن لطلبك.'
        ),
      _Phase.balanceDue => (
          Icons.scale_outlined,
          'يوجد مبلغ إضافي مستحق',
          'الوزن الفعلي لطلبك أعلى من المطلوب. المبلغ الإضافي المستحق: $balance'
        ),
      _Phase.starting => (
          null,
          'جارٍ تجهيز صفحة الدفع…',
          'لحظات وسننقلك إلى صفحة الدفع الآمنة.'
        ),
      _Phase.verifying => (
          null,
          'جارٍ التحقق من الدفع…',
          'لا تغلق التطبيق، قد يستغرق التأكيد لحظات.'
        ),
      _Phase.paid => (
          Icons.check_rounded,
          'تم الدفع بنجاح',
          'تم تأكيد دفع طلبك، تقدر تتابعه من صفحة طلباتي.'
        ),
      _Phase.failed => (
          Icons.close_rounded,
          'لم تكتمل عملية الدفع',
          canPay
              ? 'طلبك محفوظ بانتظار الدفع، يمكنك إعادة المحاولة.'
              : 'لم يعد هذا الطلب بانتظار الدفع.'
        ),
      _Phase.cancelled => (
          Icons.block_rounded,
          'تم إلغاء الدفع',
          'أُلغيت عملية الدفع لهذا الطلب.'
        ),
      _Phase.refunded => switch (session?.paymentStatus) {
          'refund_pending' => (
              Icons.undo_rounded,
              'الاسترداد قيد المعالجة',
              'سيُعاد المبلغ إلى وسيلة الدفع الأصلية بعد اكتمال المعالجة.'
            ),
          'partially_refunded' => (
              Icons.undo_rounded,
              'تم استرداد جزء من المبلغ',
              'أُعيد جزء من مبلغ هذا الطلب إلى وسيلة الدفع الأصلية.'
            ),
          _ => (
              Icons.undo_rounded,
              'تم استرداد المبلغ',
              'أُعيد مبلغ هذا الطلب إلى وسيلة الدفع الأصلية.'
            ),
        },
      _Phase.timedOut => (
          Icons.hourglass_bottom_rounded,
          'لم يصلنا تأكيد الدفع بعد',
          'سيتم تأكيد الدفع تلقائياً فور وصوله'
        ),
      _Phase.error => (
          Icons.error_outline_rounded,
          'تعذّر فتح صفحة الدفع',
          'طلبك محفوظ ولن يُلغى.'
        ),
    };
    final reference = session?.orderNumber ?? widget.summary?.reference;
    final canResume = session?.trustedPaymentUri != null && canPay;
    return Scaffold(
      body: ContentWidth(
        maxWidth: 560,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                    radius: 52,
                    backgroundColor: const Color(0xFFF8EEEE),
                    child: icon == null
                        ? const SizedBox(
                            width: 44,
                            height: 44,
                            child: CircularProgressIndicator(
                                strokeWidth: 3.5,
                                color: AppColors.deerBlood500))
                        : CircleAvatar(
                            radius: 36,
                            backgroundColor: phase == _Phase.paid
                                ? AppColors.deerBlood700
                                : AppColors.deerBlood500,
                            child: Icon(icon, size: 38, color: Colors.white))),
                const SizedBox(height: 24),
                AppText(title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w800)),
                if (reference != null && reference.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(reference,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textMuted)),
                ],
                const SizedBox(height: 10),
                AppText(body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 14, height: 1.8, color: Color(0xFF88807D))),
                if (notice != null) ...[
                  const SizedBox(height: 14),
                  DesignPanel(
                      radius: 12,
                      color: AppColors.surfaceMuted,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Text(notice!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, height: 1.6))),
                ],
                if (phase != _Phase.starting && phase != _Phase.verifying)
                  OrderFinancialsPanel(financials: session?.financials),
                if ((session?.hasCashBalance ?? false) &&
                    phase != _Phase.starting &&
                    phase != _Phase.verifying) ...[
                  const SizedBox(height: 14),
                  Text('مبلغ إضافي يُحصّل نقداً عند الاستلام: $balance',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.deerBlood500)),
                ],
                const SizedBox(height: 28),
                if (phase == _Phase.balanceDue && canPay) ...[
                  PrimaryButton(
                      label: 'دفع المبلغ الإضافي',
                      height: 52,
                      onPressed: _startPayment),
                  const SizedBox(height: 12),
                ],
                if ((phase == _Phase.failed && canPay) ||
                    (phase == _Phase.error && _retryable)) ...[
                  PrimaryButton(
                      label: 'إعادة المحاولة',
                      height: 52,
                      onPressed: _startPayment),
                  const SizedBox(height: 12),
                ],
                if ((phase == _Phase.verifying || phase == _Phase.timedOut) &&
                    canResume) ...[
                  PrimaryButton(
                      label: 'متابعة الدفع',
                      height: 52,
                      outlined: phase == _Phase.verifying,
                      onPressed: _startPayment),
                  const SizedBox(height: 12),
                ],
                if (phase == _Phase.timedOut) ...[
                  PrimaryButton(
                      label: 'تحقق مرة أخرى',
                      height: 52,
                      outlined: true,
                      onPressed: _beginPolling),
                  const SizedBox(height: 12),
                ],
                if (phase != _Phase.starting)
                  PrimaryButton(
                      label: _balanceFlow && phase == _Phase.paid
                          ? 'العودة إلى الطلب'
                          : 'طلباتي',
                      height: 52,
                      outlined: phase != _Phase.paid &&
                          phase != _Phase.cancelled &&
                          phase != _Phase.refunded,
                      onPressed: _openOrders),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
