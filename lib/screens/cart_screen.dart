import '../widgets/app_content_widgets.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/arabic_numbers.dart';
import '../data/account_api.dart';
import '../models/delivery_slot.dart';
import '../models/order_summary.dart';
import '../providers/app_provider.dart';
import '../widgets/design_widgets.dart';
import '../widgets/delivery_time_picker.dart';
import '../widgets/store_widgets.dart';
import 'account_screens.dart';
import 'checkout_screen.dart';
import 'flow_screens.dart' show showSnack;
import 'product_details_screen.dart';
import '../core/utils/responsive.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.navigationClearance = 0});

  final double navigationClearance;
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  DateTime? date;
  DeliverySlot? slot;
  Future<List<DeliverySlot>>? slots;
  String? scheduleError;
  String? deliveryMethodError;
  final scheduleKey = GlobalKey();
  final deliveryMethodKey = GlobalKey();
  final notes = TextEditingController();
  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  void chooseDate(DateTime day) {
    final nextSlots = context.read<AppProvider>().deliverySlots(day);
    setState(() {
      date = day;
      slot = null;
      slots = nextSlots;
      scheduleError = null;
    });
  }

  DateTime get today => DateUtils.dateOnly(riyadhNow());

  Future<void> openCalendar() async {
    final firstDate = today;
    final selected = date;
    final day = await showDatePicker(
      context: context,
      initialDate: selected != null && !selected.isBefore(firstDate)
          ? selected
          : firstDate,
      firstDate: firstDate,
      lastDate: DateTime(firstDate.year + 2, firstDate.month, firstDate.day),
    );
    if (mounted && day != null) chooseDate(day);
  }

  Future<void> proceed(AppProvider app) async {
    if (app.cartNeedsAddress) {
      showAddresses(context);
      return;
    }
    if (app.deliveryMethods.isNotEmpty && app.deliveryMethod == null) {
      setState(() => deliveryMethodError = 'الرجاء اختيار نوع التوصيل');
      await revealSection(deliveryMethodKey);
      return;
    }
    final selectedDate = date;
    final selectedSlot = slot;
    if (selectedDate == null || selectedSlot == null) {
      await showScheduleError(selectedDate == null
          ? 'الرجاء اختيار يوم التوصيل'
          : 'الرجاء اختيار وقت التوصيل');
      return;
    }
    final scheduledAt = selectedSlot.scheduledAtUtc(selectedDate);
    if (!scheduledAt.isAfter(DateTime.now())) {
      chooseDate(selectedDate);
      await showScheduleError('الموعد المختار لم يعد متاحًا، اختر موعدًا آخر.');
      return;
    }

    final issue = await Navigator.push<CheckoutIssue>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          notes: notes.text.trim(),
          order: OrderSummary(
            subtotal: app.cartSubtotal,
            serverTotal: app.accountApi == null ? null : app.cartTotal,
            currency: app.cartCurrency,
            deliveryFee: app.deliveryFee,
            deliveryMethod: app.deliveryMethod,
            date: selectedDate,
            slot: selectedSlot.label,
            scheduledAt: scheduledAt,
            address: app.currentAddress,
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (issue == CheckoutIssue.deliverySlot) {
      chooseDate(selectedDate);
      await showScheduleError('الموعد المختار لم يعد متاحًا، اختر موعدًا آخر.');
    } else if (issue == CheckoutIssue.deliveryMethod) {
      await refreshDeliveryMethods(app);
    } else if (app.cartItems.isEmpty) {
      setState(clearSchedule);
    }
  }

  void clearSchedule() {
    date = null;
    slot = null;
    slots = null;
    scheduleError = null;
    deliveryMethodError = null;
  }

  Future<void> showScheduleError(String message) async {
    setState(() => scheduleError = message);
    await revealSection(scheduleKey);
  }

  Future<void> revealSection(GlobalKey key) async {
    FocusScope.of(context).unfocus();
    final target = key.currentContext;
    if (target != null) {
      await Scrollable.ensureVisible(target,
          alignment: 0.05, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> selectMethod(AppProvider app, String id) async {
    if (app.cartBusy) return;
    try {
      await app.selectDeliveryMethod(id);
      if (mounted) setState(() => deliveryMethodError = null);
    } catch (_) {
      if (mounted) await refreshDeliveryMethods(app);
    }
  }

  Future<void> refreshDeliveryMethods(AppProvider app) async {
    String message;
    try {
      await app.refreshCart();
      message = 'تغيّرت خيارات التوصيل. راجع الرسوم قبل إتمام الطلب.';
    } catch (_) {
      message = 'تعذّر تحديث خيارات التوصيل. حاول مرة أخرى.';
    }
    if (!mounted) return;
    setState(() => deliveryMethodError = message);
    await revealSection(deliveryMethodKey);
  }

  Widget title(String text, [IconData? icon]) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: AppColors.deerBlood500),
          const SizedBox(width: 8)
        ],
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800))),
      ]));
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final selectedMethod = app.deliveryMethod;
    final needsMethod =
        app.deliveryMethods.isNotEmpty && selectedMethod == null;
    final firstDate = today;
    final selectedDate = date;
    final lastVisibleDate =
        DateTime(firstDate.year, firstDate.month, firstDate.day + 13);
    final stripStart =
        selectedDate != null && selectedDate.isAfter(lastVisibleDate)
            ? selectedDate
            : firstDate;
    return Scaffold(
        backgroundColor: const Color(0xFFF1ECDE),
        bottomNavigationBar: app.cartItems.isEmpty
            ? null
            : Padding(
                padding: EdgeInsets.only(
                    bottom: widget.navigationClearance +
                        MediaQuery.paddingOf(context).bottom),
                child: ColoredBox(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final button = FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            backgroundColor: DeliveryTimePicker.accent,
                          ),
                          onPressed: app.cartBusy ? null : () => proceed(app),
                          child: const Text('أكمل الطلب',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                        );
                        // Wide carts: sits under the summary column.
                        return constraints.maxWidth + 40 >= 840
                            ? Align(
                                alignment: AlignmentDirectional.centerEnd,
                                heightFactor: 1,
                                child: SizedBox(width: 368, child: button))
                            : button;
                      },
                    ),
                  ),
                ),
              ),
        body: SafeArea(
            bottom: false,
            child: Column(children: [
              const StoreHeader(),
              Expanded(
                child: app.cartItems.isEmpty
                    ? const Center(
                        child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                      radius: 42,
                                      backgroundColor: AppColors.deerBlood50,
                                      child: Icon(Icons.shopping_bag_outlined,
                                          size: 42,
                                          color: AppColors.deerBlood500)),
                                  SizedBox(height: 20),
                                  AppText('سلة المشتريات فارغة',
                                      style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800)),
                                  SizedBox(height: 10),
                                  AppText(
                                      'لم تقم بإضافة أي ذبائح أو قطعيات بعد. تصفح تشكيلة اللحوم الطازجة واختر ما يناسبك.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 14,
                                          height: 1.6,
                                          color: AppColors.textMuted)),
                                ])))
                    : LayoutBuilder(builder: (context, constraints) {
                        // Flip cover screens (<300 px) need a smaller thumbnail.
                        final thumbnail = MediaQuery.sizeOf(context).width < 300
                            ? 56.0
                            : 72.0;
                        final intro = <Widget>[
                          const AppText('سلة المشتريات',
                              style: TextStyle(
                                  fontSize: 24, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(
                              'لديك (${ArabicNumbers.convert(app.cartItems.length)}) منتجات جاهزة للتجهيز والتوصيل',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textMuted)),
                          const SizedBox(height: 24),
                        ];
                        final address = <Widget>[
                          DesignPanel(
                              child: Row(children: [
                            Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                    color: AppColors.deerBlood50,
                                    borderRadius: BorderRadius.circular(14)),
                                child: const Icon(Icons.location_on_outlined,
                                    size: 22, color: AppColors.deerBlood500)),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  const AppText('عنوان التوصيل (المنزل)',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textMuted)),
                                  Text(app.deliveryAddress,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800)),
                                  InkWell(
                                      onTap: () {
                                        if (app.addresses.isEmpty) {
                                          showAddresses(context);
                                          return;
                                        }
                                        final next = (app.addresses.indexWhere(
                                                    (a) =>
                                                        a.id ==
                                                        app.currentAddress.id) +
                                                1) %
                                            app.addresses.length;
                                        selectDeliveryAddress(
                                            context, app.addresses[next]);
                                      },
                                      child: const AppText(
                                          'تغيير عنوان التوصيل',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.deerBlood500,
                                              decoration:
                                                  TextDecoration.underline))),
                                ])),
                          ])),
                          const SizedBox(height: 18),
                        ];
                        final schedule = <Widget>[
                          if (app.deliveryMethods.isNotEmpty ||
                              deliveryMethodError != null) ...[
                            DesignPanel(
                              key: deliveryMethodKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  title('نوع التوصيل',
                                      Icons.local_shipping_outlined),
                                  for (final method in app.deliveryMethods)
                                    ChoiceTile(
                                      title: method.name,
                                      subtitle: method.price == 0
                                          ? 'مجاني'
                                          : money(method.price,
                                              currency: app.cartCurrency,
                                              englishDigits: true),
                                      selected: selectedMethod?.id == method.id,
                                      onTap: () => selectMethod(app, method.id),
                                    ),
                                  if (deliveryMethodError case final message?)
                                    Semantics(
                                      liveRegion: true,
                                      child: Text(message,
                                          style: const TextStyle(
                                              color: AppColors.error,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                          DeliveryTimePicker(
                            key: scheduleKey,
                            days: List.generate(
                                14,
                                (index) => DateTime(stripStart.year,
                                    stripStart.month, stripStart.day + index)),
                            date: date,
                            slot: slot,
                            slots: slots,
                            error: scheduleError,
                            onDate: (value) {
                              if (!DateUtils.isSameDay(date, value)) {
                                chooseDate(value);
                              }
                            },
                            onSlot: (value) => setState(() {
                              slot = value;
                              scheduleError = null;
                            }),
                            onCalendar: openCalendar,
                            onRetry: () => chooseDate(date!),
                          ),
                          const SizedBox(height: 18),
                        ];
                        final items = <Widget>[
                          title('المنتجات المختارة'),
                          for (int i = 0; i < app.cartItems.length; i++)
                            Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: DesignPanel(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 14),
                                    child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              child: CatalogImage(
                                                  app.cartItems[i].product
                                                      .mainImage,
                                                  width: thumbnail,
                                                  height: thumbnail,
                                                  fit: BoxFit.cover)),
                                          const SizedBox(width: 14),
                                          Expanded(
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                Text(
                                                    app.cartItems[i].product
                                                        .title,
                                                    style: const TextStyle(
                                                        fontSize: 16,
                                                        height: 1.3,
                                                        fontWeight:
                                                            FontWeight.w800)),
                                                const SizedBox(height: 4),
                                                Text(
                                                    [
                                                      app.cartItems[i]
                                                          .weightLabel,
                                                      app.cartItems[i].cut,
                                                      app.cartItems[i]
                                                          .packaging,
                                                      app.cartItems[i]
                                                          .preferences
                                                          .join('، '),
                                                      app.cartItems[i].notes,
                                                    ]
                                                        .where((label) =>
                                                            label.isNotEmpty)
                                                        .join(' · '),
                                                    style: const TextStyle(
                                                        fontSize: 13,
                                                        height: 1.4,
                                                        color: AppColors
                                                            .textMuted)),
                                                const SizedBox(height: 6),
                                                Text(
                                                    money(
                                                        app.cartItems[i]
                                                            .totalPrice,
                                                        currency: app
                                                            .cartItems[i]
                                                            .product
                                                            .currency),
                                                    style: const TextStyle(
                                                        fontSize: 20,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: AppColors
                                                            .deerBlood500)),
                                              ])),
                                          const SizedBox(width: 6),
                                          Column(children: [
                                            Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                      tooltip: 'تعديل المنتج',
                                                      onPressed: app.cartBusy
                                                          ? null
                                                          : () =>
                                                              editItem(app, i),
                                                      icon: const Icon(
                                                          Icons.edit_outlined,
                                                          size: 15,
                                                          color: AppColors
                                                              .deerBlood500)),
                                                  IconButton(
                                                      tooltip:
                                                          'حذف المنتج من السلة',
                                                      onPressed: app.cartBusy
                                                          ? null
                                                          : () =>
                                                              changeQuantity(
                                                                  app, i, 0),
                                                      icon: const Icon(
                                                          Icons.delete_outline,
                                                          size: 15,
                                                          color:
                                                              AppColors.error)),
                                                ]),
                                            Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  _step(
                                                      Icons.remove,
                                                      'إنقاص',
                                                      app.cartBusy
                                                          ? null
                                                          : () => changeQuantity(
                                                              app,
                                                              i,
                                                              app.cartItems[i]
                                                                      .quantity -
                                                                  1)),
                                                  Padding(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 4),
                                                      child: Text(
                                                          ArabicNumbers.convert(
                                                              app.cartItems[i]
                                                                  .quantity),
                                                          style: const TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800))),
                                                  _step(
                                                      Icons.add,
                                                      'زيادة',
                                                      app.cartBusy
                                                          ? null
                                                          : () => changeQuantity(
                                                              app,
                                                              i,
                                                              app.cartItems[i]
                                                                      .quantity +
                                                                  1)),
                                                ]),
                                          ]),
                                        ]))),
                          const SizedBox(height: 6),
                          DesignPanel(
                              child: Column(children: [
                            title('ملاحظات التقطيع والتجهيز',
                                Icons.description_outlined),
                            TextField(
                                controller: notes,
                                maxLines: 3,
                                decoration: designInput(
                                    'مثال: يرجى تقطيع الذبيحة أرباع، تغليف كل 2 كجم على حدة، وفصل الشحم...'))
                          ])),
                          const SizedBox(height: 18),
                        ];
                        final summary = <Widget>[
                          DesignPanel(
                              child: Column(children: [
                            title('ملخص الحساب'),
                            bill(
                                'المجموع الفرعي للطلب',
                                money(app.cartSubtotal,
                                    currency: app.cartCurrency)),
                            bill(
                                'رسوم التوصيل',
                                needsMethod
                                    ? 'بعد اختيار النوع'
                                    : app.cartNeedsAddress
                                        ? 'بعد اختيار العنوان'
                                        : app.deliveryFee == 0
                                            ? 'مجاني'
                                            : money(app.deliveryFee,
                                                currency: app.cartCurrency,
                                                englishDigits: true)),
                            if (app.accountApi == null)
                              bill('ضريبة القيمة المضافة (شاملة)', 'مشمولة'),
                            if (app.cartDiscount > 0)
                              bill('الخصم',
                                  '- ${money(app.cartDiscount, currency: app.cartCurrency)}'),
                            if (app.cartTax > 0)
                              bill(
                                  'ضريبة القيمة المضافة (مشمولة)',
                                  money(app.cartTax,
                                      currency: app.cartCurrency)),
                            const Divider(height: 24),
                            Row(children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    const AppText('الإجمالي النهائي',
                                        style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800)),
                                    Text(
                                        app.accountApi == null
                                            ? 'الدفع عند الاستلام أو مدى / فيزا'
                                            : 'الدفع عند الاستلام',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted)),
                                  ])),
                              Text(
                                  needsMethod
                                      ? '—'
                                      : money(app.cartTotal,
                                          currency: app.cartCurrency,
                                          englishDigits: true),
                                  style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.deerBlood500))
                            ]),
                          ])),
                        ];
                        if (constraints.maxWidth >= 840) {
                          // Tablets: items on one side, delivery and totals on the other.
                          return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                    child: SingleChildScrollView(
                                        padding: const EdgeInsets.fromLTRB(
                                            12, 12, 20, 20),
                                        child: Column(
                                            children: [...intro, ...items]))),
                                SizedBox(
                                    width: 400,
                                    child: SingleChildScrollView(
                                        padding: const EdgeInsets.fromLTRB(
                                            20, 12, 12, 20),
                                        child: Column(children: [
                                          ...address,
                                          ...schedule,
                                          ...summary,
                                        ]))),
                              ]);
                        }
                        return SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            child: ContentWidth(
                                child: Column(children: [
                              ...intro,
                              ...address,
                              ...schedule,
                              ...items,
                              ...summary,
                            ])));
                      }),
              )
            ])));
  }

  /// Reopens the cart line in its product screen with the saved selections.
  Future<void> editItem(AppProvider app, int index) async {
    final item = app.cartItems[index];
    // Cart rows carry a trimmed product; the catalog copy has every option.
    final product = app.products
            .where((product) => product.id == item.product.id)
            .firstOrNull ??
        item.product;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ProductDetailsScreen(
                product: product, editing: item, editingIndex: index)));
  }

  Future<void> changeQuantity(AppProvider app, int index, num quantity) async {
    try {
      await app.changeCartQuantity(index, quantity);
      if (mounted && app.cartItems.isEmpty) setState(clearSchedule);
    } on AccountApiException catch (error) {
      // Stock and quantity limits come with a reason the customer can act on.
      final reason = error.status == 422 && error.code != 'VALIDATION_FAILED'
          ? error.message
          : null;
      if (mounted) showSnack(context, reason ?? 'تعذّر تعديل السلة.');
    } catch (_) {
      if (mounted) showSnack(context, 'تعذّر تعديل السلة.');
    }
  }

  Widget _step(IconData icon, String label, VoidCallback? tap) => SizedBox(
      width: 24,
      height: 24,
      child: IconButton(
          tooltip: label,
          padding: EdgeInsets.zero,
          onPressed: tap,
          icon: Icon(icon, size: 13)));
}

Widget bill(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Expanded(
          child: AppText(label,
              style:
                  const TextStyle(fontSize: 13, color: AppColors.textMuted))),
      const SizedBox(width: 8),
      Text(value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    ]));
