import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/payment_session.dart';
import '../providers/app_provider.dart';
import 'flow_screens.dart' show confirmDialog;
import 'home_screen.dart';
import 'payment/payment_result_screen.dart';
import 'categories_screen.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import '../widgets/whatsapp_fab.dart';
import '../core/utils/responsive.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final _homeScroll = ScrollController();
  final _categoriesScroll = ScrollController();
  final _visitedTabs = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerPaymentResume());
  }

  /// After a restart, offers to finish an online payment that was started
  /// but whose outcome the customer never saw.
  Future<void> _offerPaymentResume() async {
    final app = context.read<AppProvider>();
    final orderId = app.pendingPaymentOrderId;
    if (orderId == null || !app.authenticated) return;
    final PaymentSession session;
    try {
      session = await app.orderPayment(orderId);
    } catch (_) {
      return;
    }
    if (!mounted ||
        !session.canPay ||
        !const {'pending', 'failed', 'not_started', 'balance_due'}
            .contains(session.result)) {
      return;
    }
    final resume = await confirmDialog(context,
        title: 'طلب بانتظار الدفع',
        message:
            'لم يكتمل دفع طلبك ${session.orderNumber} بعد. هل تريد إكمال الدفع الآن؟ يمكنك أيضاً إكماله لاحقاً من طلباتي.',
        confirmLabel: 'إكمال الدفع',
        icon: Icons.payment_outlined);
    if (!resume || !mounted) return;
    Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => PaymentResultScreen(
                orderId: orderId,
                summary: app.orders
                    .where((order) => order.serverId == orderId)
                    .firstOrNull
                    ?.summary,
                startPayment: true)));
  }

  @override
  void dispose() {
    _homeScroll.dispose();
    _categoriesScroll.dispose();
    super.dispose();
  }

  static const _labels = ['الرئيسية', 'الأقسام', 'السلة', 'الطلبات', 'حسابي'];
  static const _icons = ['home', 'categories', 'cart', 'orders', 'profile'];

  void _select(AppProvider app, int i) {
    final scroll = switch (i) {
      0 => _homeScroll,
      1 => _categoriesScroll,
      _ => null,
    };
    if (scroll != null && scroll.hasClients) {
      scroll.jumpTo(0);
    }
    app.setTab(i);
  }

  Widget _tabIcon(AppProvider app, int i, bool selected) => SizedBox(
      width: 24,
      height: 26,
      child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            SvgPicture.asset(
                'assets/images/nav_${i == 0 && selected ? 'home_active' : _icons[i]}${selected && i > 0 ? '_selected' : ''}.svg',
                width: 24,
                height: 24),
            if (i == 2 && app.cartItems.isNotEmpty)
              Positioned(
                  top: -4,
                  right: -8,
                  child: Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      height: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: const Color(0xFFE45353),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0x66E45353),
                                blurRadius: 6,
                                offset: Offset(0, 2))
                          ]),
                      child: Text('${app.cartItems.length}',
                          style: const TextStyle(
                              fontSize: 10,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              color: Colors.white)))),
          ]));

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    _visitedTabs.add(app.currentTab);
    final rail = context.windowSize == WindowSize.expanded;
    final pages = [
      HomeScreen(scrollController: _homeScroll),
      CategoriesScreen(scrollController: _categoriesScroll),
      CartScreen(navigationClearance: rail ? 0 : 86),
      const OrdersScreen(),
      const ProfileScreen()
    ];
    final content = IndexedStack(
        index: app.currentTab,
        children: List.generate(
            pages.length,
            (i) => TickerMode(
                enabled: app.currentTab == i,
                child: _visitedTabs.contains(i)
                    ? pages[i]
                    : const SizedBox.shrink())));
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // Inherit the theme's Arabic font; a bare TextStyle would drop it.
    final labelStyle = Theme.of(context).textTheme.labelMedium!;
    final cartBar = app.currentTab == 2 && app.cartItems.isNotEmpty;
    // One tree shape for both layouts, so rotating or unfolding across the
    // rail breakpoint keeps every tab's state (cart slot, notes, scroll).
    return Scaffold(
        body: Row(children: [
      if (rail) ...[
        NavigationRail(
            backgroundColor: Colors.white,
            selectedIndex: app.currentTab,
            onDestinationSelected: (i) => _select(app, i),
            labelType: NavigationRailLabelType.all,
            groupAlignment: 0,
            indicatorColor: const Color(0xFFFAF2F6),
            selectedLabelTextStyle: labelStyle.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF741018)),
            unselectedLabelTextStyle: labelStyle.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF8E827E)),
            destinations: [
              for (var i = 0; i < _labels.length; i++)
                NavigationRailDestination(
                    icon: _tabIcon(app, i, false),
                    selectedIcon: _tabIcon(app, i, true),
                    label: AppText(_labels[i])),
            ]),
        const VerticalDivider(width: 1, thickness: 1),
      ],
      Expanded(
          key: const ValueKey('tab-content'),
          child: Stack(children: [
            content,
            Positioned(
                left: 16,
                // Above the cart's «أكمل الطلب» bar (and the bottom bar on phones).
                bottom: (rail
                        ? (cartBar ? 84.0 : 16.0)
                        : (cartBar ? 158.0 : 96.0)) +
                    bottomInset,
                child: const WhatsAppFab()),
            if (!rail)
              Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14 + bottomInset,
                  child: Center(
                      child: Container(
                    constraints: const BoxConstraints(maxWidth: 390),
                    height: 66,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xA6E4DCD6)),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x1F2D1E1E),
                              blurRadius: 36,
                              spreadRadius: -4,
                              offset: Offset(0, 12)),
                          BoxShadow(
                              color: Color(0x0A000000),
                              blurRadius: 10,
                              offset: Offset(0, 2)),
                        ]),
                    child: Row(
                        children: List.generate(5, (i) {
                      final selected = app.currentTab == i;
                      final color = selected
                          ? const Color(0xFF741018)
                          : const Color(0xFF8E827E);
                      return Expanded(
                          child: Semantics(
                        selected: selected,
                        button: true,
                        label: _labels[i],
                        child: InkWell(
                            borderRadius: BorderRadius.circular(30),
                            onTap: () => _select(app, i),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _tabIcon(app, i, selected),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: AppText(_labels[i],
                                          style: TextStyle(
                                              fontSize: 11,
                                              letterSpacing: -.2,
                                              height: 1.1,
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: color))),
                                ])),
                      ));
                    })),
                  ))),
          ])),
    ]));
  }
}
