import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/screens/add_txn.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

const _ink = Color(0xFF101223), _blue = Color(0xFF2F5BFF), _soft = Color(0xFFF4F5F8);
const _muted = Color(0xFF787B88), _green = Color(0xFF17855A);

TextStyle _t(double s, [FontWeight w = FontWeight.w500, Color c = _ink]) =>
    TextStyle(fontSize: s.sp, fontWeight: w, color: c, letterSpacing: s > 20 ? -0.6 : 0);
BoxDecoration _box(Color c, [double r = 24]) =>
    BoxDecoration(color: c, borderRadius: BorderRadius.circular(r.r));

class Home extends StatelessWidget {
  const Home({super.key});

  Store get store => Get.find<Store>();

  String get greeting {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  Future<void> addAccount() async {
    if (!store.canAddAccount) {
      showPremiumGateDialog('Unlimited Accounts');
      return;
    }
    final nameCtrl = TextEditingController();
    final openCtrl = TextEditingController(text: '0');
    var kind = AccountKind.bank;
    var currency = 'PKR';

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('New Account'),
        content: StatefulBuilder(
          builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Account name')),
            TextField(
                controller: openCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Opening balance')),
            DropdownButton<AccountKind>(
              value: kind,
              isExpanded: true,
              items: AccountKind.values
                  .map((k) => DropdownMenuItem(
                      value: k, child: Text('Type: ${k.name.capitalizeFirst}')))
                  .toList(),
              onChanged: (v) => setS(() => kind = v ?? AccountKind.cash),
            ),
            if (store.hasFeature(PremiumFeature.multiCurrency))
              DropdownButton<String>(
                value: currency,
                isExpanded: true,
                items: Money.symbols.keys
                    .map((c) => DropdownMenuItem(value: c, child: Text('Currency: $c')))
                    .toList(),
                onChanged: (v) => setS(() => currency = v ?? 'PKR'),
              ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      store.addAccount(
        name: nameCtrl.text.trim(),
        kind: kind,
        currency: currency,
        openingMinor: Money.parseInput(openCtrl.text),
      );
    }
  }

  Widget title(String text, [String? action, VoidCallback? tap]) => Padding(
        padding: EdgeInsets.only(top: 24.h, bottom: 10.h),
        child: Row(children: [
          Expanded(child: Text(text, style: _t(18, FontWeight.w800))),
          if (action != null)
            GestureDetector(onTap: tap, child: Text(action, style: _t(14, FontWeight.w700, _blue))),
        ]),
      );

  Widget hero(bool hidden) {
    String show(int minor) => hidden ? '••••' : Money.format(minor);
    Widget stat(IconData icon, String label, int minor) => Expanded(
          child: Row(children: [
            CircleAvatar(
                radius: 16.r,
                backgroundColor: Colors.white12,
                child: Icon(icon, size: 16.r, color: Colors.white)),
            SizedBox(width: 8.w),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: _t(12, FontWeight.w500, Colors.white60)),
                FittedBox(child: Text(show(minor), style: _t(15, FontWeight.w700, Colors.white))),
              ]),
            ),
          ]),
        );

    return Container(
      padding: EdgeInsets.all(22.r),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32.r),
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_ink, Color(0xFF1C2A6B)]),
        boxShadow: const [
          BoxShadow(color: Color(0x40101223), blurRadius: 30, offset: Offset(0, 16)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Total balance', style: _t(14, FontWeight.w500, Colors.white70)),
        SizedBox(height: 6.h),
        FittedBox(child: Text(show(store.totalMinor), style: _t(38, FontWeight.w800, Colors.white))),
        SizedBox(height: 20.h),
        Row(children: [
          stat(Icons.south_west, 'Income', store.monthIncomeMinor()),
          stat(Icons.north_east, 'Spent', store.spentMinor()),
        ]),
      ]),
    );
  }

  Widget action(IconData icon, String label, String type) => GestureDetector(
        onTap: () => Get.to(() => AddTxn(initialType: type), fullscreenDialog: true),
        child: Column(children: [
          Container(
              width: 64.r,
              height: 54.r,
              decoration: _box(_soft, 20),
              child: Icon(icon, color: _ink)),
          SizedBox(height: 6.h),
          Text(label, style: _t(13, FontWeight.w600)),
        ]),
      );

  Widget week() {
    final now = DateTime.now();
    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - 6 + i));
    final sums = [
      for (final d in days)
        store.txns
            .where((t) =>
                t.type == TxnType.expense &&
                DateUtils.isSameDay(DateTime.parse(t.dateIso), d))
            .fold<int>(0, (s, t) => s + t.amountMinor)
    ];
    final max = sums.fold<int>(100, (m, v) => v > m ? v : m);
    final totalWeek = sums.fold<int>(0, (a, b) => a + b);

    return Container(
      padding: EdgeInsets.all(18.r),
      decoration: _box(_soft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(store.hide.value ? '••••' : Money.format(totalWeek),
            style: _t(24, FontWeight.w800)),
        Text(store.insight, style: _t(13, FontWeight.w500, _muted)),
        SizedBox(height: 16.h),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 8 + 72 * sums[i] / max),
                  duration: Duration(milliseconds: 500 + i * 70),
                  curve: Curves.easeOutCubic,
                  builder: (_, h, _) => Container(
                      width: 22.w,
                      height: h.h,
                      decoration: _box(i == 6 ? _blue : const Color(0xFFD5DBF0), 8)),
                ),
                SizedBox(height: 6.h),
                Text(DateFormat('E').format(days[i]), style: _t(11, FontWeight.w600, _muted)),
              ]),
            ),
        ]),
      ]),
    );
  }

  Widget row(String icon, String name, String sub, String end,
          [Color color = _ink, VoidCallback? onTap]) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 8.h),
          child: Row(children: [
            Container(
                width: 46.r,
                height: 46.r,
                alignment: Alignment.center,
                decoration: _box(_soft, 16),
                child: Text(icon, style: _t(20))),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w700)),
                Text(sub, style: _t(12, FontWeight.w500, _muted)),
              ]),
            ),
            Text(end, style: _t(15, FontWeight.w800, color)),
          ]),
        ),
      );

  Widget miniChip(String label, String value, Color c, VoidCallback tap) => Expanded(
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(16.r),
          child: Container(
            padding: EdgeInsets.all(12.r),
            decoration: _box(_soft, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: _t(11, FontWeight.w600, _muted)),
              SizedBox(height: 2.h),
              FittedBox(child: Text(value, style: _t(14, FontWeight.w800, c))),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Obx(() {
        final hidden = store.hide.value;
        final spent = store.spentMinor();
        final top = cats.keys
            .map((c) => (c, store.spentMinor(cat: c)))
            .where((e) => e.$2 > 0)
            .toList()
          ..sort((a, b) => b.$2.compareTo(a.$2));

        final activeAlerts = store.reminders.where((r) => !r.done).length;
        final upcomingBills = store.recurrings.where((r) => r.active).length;

        final sections = <Widget>[
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(greeting, style: _t(24, FontWeight.w800)),
                Text(DateFormat('EEEE, d MMMM').format(DateTime.now()),
                    style: _t(13, FontWeight.w500, _muted)),
              ]),
            ),
            IconButton(
              tooltip: 'Premium',
              onPressed: () => Get.toNamed('/premium'),
              icon: Icon(
                store.isPremium ? Icons.workspace_premium : Icons.workspace_premium_outlined,
                color: store.isPremium ? _blue : _ink,
              ),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => Get.toNamed('/settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton.filledTonal(
              style: IconButton.styleFrom(backgroundColor: _soft, foregroundColor: _ink),
              onPressed: () => store.hide.toggle(),
              icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            ),
          ]),
          SizedBox(height: 16.h),
          hero(hidden),
          SizedBox(height: 18.h),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            action(Icons.remove, 'Expense', 'expense'),
            action(Icons.add, 'Income', 'income'),
            action(Icons.swap_horiz, 'Transfer', 'transfer'),
          ]),
          SizedBox(height: 16.h),
          Row(children: [
            miniChip('To Receive', hidden ? '••••' : Money.format(store.totalReceivablesMinor),
                _green, () => store.tab.value = 2),
            SizedBox(width: 8.w),
            miniChip('To Pay', hidden ? '••••' : Money.format(store.totalPayablesMinor),
                red, () => store.tab.value = 2),
            SizedBox(width: 8.w),
            miniChip('Bills / Alerts', '$upcomingBills / $activeAlerts', _blue,
                () => store.tab.value = 4),
          ]),
          title('Last 7 days'),
          week(),
          title('Accounts', 'Add account', addAccount),
          SizedBox(
            height: 96.h,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final a in store.accounts.where((a) => !a.isArchived))
                Container(
                  width: 170.w,
                  margin: EdgeInsets.only(right: 12.w),
                  padding: EdgeInsets.all(16.r),
                  decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE6E8EF)),
                      borderRadius: BorderRadius.circular(22.r)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${a.name} • ${a.kind.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(12, FontWeight.w600, _muted)),
                      FittedBox(
                          child: Text(
                              hidden
                                  ? '••••'
                                  : Money.format(store.balanceMinor(a.id),
                                      currency: a.currency),
                              style: _t(20, FontWeight.w800))),
                    ],
                  ),
                ),
            ]),
          ),
          if (top.isNotEmpty) title('Where it went'),
          for (final e in top.take(3)) ...[
            row(cats[e.$1]!, e.$1,
                '${spent > 0 ? (e.$2 / spent * 100).round() : 0}% of this month',
                hidden ? '••••' : Money.format(e.$2)),
            LinearProgressIndicator(
                value: spent > 0 ? (e.$2 / spent).clamp(0.0, 1.0) : 0,
                color: _blue,
                backgroundColor: _soft,
                minHeight: 4,
                borderRadius: BorderRadius.circular(4)),
          ],
          title('Recent', 'See all', () => store.tab.value = 1),
          if (store.txns.isEmpty)
            Text('Upar Expense dabao aur pehla kharcha likho.',
                style: _t(14, FontWeight.w500, _muted)),
          for (final t in store.txns.take(5))
            txnTile(
              t,
              hidden: hidden,
              onTap: () => Get.to(() => AddTxn(existing: t), fullscreenDialog: true),
            ),
        ];

        return ListView(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 96.h),
          children: sections
              .animate(interval: const Duration(milliseconds: 35))
              .fadeIn(duration: const Duration(milliseconds: 300)),
        );
      });
}
