import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/store/store.dart';

Widget pill(String text, bool on, VoidCallback tap) => Padding(
      padding: EdgeInsets.only(right: 8.w),
      child: ChoiceChip(
        label: Text(text, style: ts(13, FontWeight.w600, on ? Colors.white : ink)),
        selected: on,
        onSelected: (_) => tap(),
        showCheckmark: false,
        selectedColor: ink,
        backgroundColor: soft,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
    );

Widget header(String t, [String? action, VoidCallback? tap]) => Padding(
      padding: EdgeInsets.only(top: 22.h, bottom: 8.h),
      child: Row(children: [
        Expanded(child: Text(t, style: ts(19, FontWeight.w800))),
        if (action != null) TextButton(onPressed: tap, child: Text(action)),
      ]),
    );

Widget tile(String icon, String title, String sub, String end,
        {Color color = ink, VoidCallback? onTap}) =>
    ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(
          radius: 22.r, backgroundColor: soft, child: Text(icon, style: ts(18))),
      title: Text(title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ts(15, FontWeight.w600)),
      subtitle: Text(sub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ts(12, FontWeight.w400, muted)),
      trailing: Text(end, style: ts(15, FontWeight.w700, color)),
    );

String _txnEmoji(TxnModel t) {
  switch (t.type) {
    case TxnType.transfer:
      return '🔁';
    case TxnType.refund:
      return '↩️';
    case TxnType.debtCollection:
      return '🤝';
    case TxnType.debtPayment:
      return '💸';
    case TxnType.loanDisbursement:
    case TxnType.loanRepayment:
      return '🏦';
    case TxnType.goalContribution:
    case TxnType.goalWithdrawal:
      return '🎯';
    case TxnType.income:
    case TxnType.expense:
      return cats[t.category] ?? '📦';
  }
}

bool _isInflow(TxnType type) =>
    type == TxnType.income ||
    type == TxnType.refund ||
    type == TxnType.debtCollection ||
    type == TxnType.goalWithdrawal;

Widget txnTile(TxnModel t, {VoidCallback? onTap, bool hidden = false}) {
  final sign = t.type == TxnType.transfer
      ? ''
      : (_isInflow(t.type) ? '+ ' : '- ');
  final acc = store.accounts.firstWhereOrNull((a) => a.id == t.accountId);
  final currency = acc?.currency ?? 'PKR';
  final dateStr = DateFormat('EEE, d MMM').format(DateTime.parse(t.dateIso));
  final extra = [
    if (t.splits.isNotEmpty) 'Split (${t.splits.length})',
    if (t.tags.isNotEmpty) t.tags.map((e) => '#$e').join(' '),
    if (t.attachments.isNotEmpty) '📎${t.attachments.length}',
    if (t.isShared) 'Shared',
  ].join(' • ');
  final sub = extra.isEmpty ? dateStr : '$dateStr • $extra';

  return Dismissible(
    key: ValueKey(t.id),
    direction: DismissDirection.endToStart,
    onDismissed: (_) => store.removeTxn(t),
    background: const Align(
        alignment: Alignment.centerRight, child: Icon(Icons.delete, color: red)),
    child: tile(
      _txnEmoji(t),
      t.title,
      sub,
      hidden ? '••••' : '$sign${Money.format(t.amountMinor, currency: currency)}',
      color: _isInflow(t.type) ? green : ink,
      onTap: onTap,
    ),
  );
}

/// Bottom sheet form helper: returns trimmed values or null on cancel.
Future<List<String>?> ask(String title, List<String> labels,
    {List<String>? initial}) {
  final c = List.generate(
    labels.length,
    (i) => TextEditingController(text: initial != null && i < initial.length ? initial[i] : ''),
  );
  return showModalBottomSheet<List<String>>(
    context: Get.context!,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: ts(22, FontWeight.w800)),
            for (var i = 0; i < labels.length; i++)
              TextField(
                controller: c[i],
                keyboardType: labels[i].toLowerCase().contains('amount') ||
                        labels[i].toLowerCase().contains('balance') ||
                        labels[i].toLowerCase().contains('rate') ||
                        labels[i].toLowerCase().contains('months')
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                decoration: InputDecoration(labelText: labels[i]),
              ),
            SizedBox(height: 16.h),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: ink),
              onPressed: () =>
                  Navigator.of(ctx).pop(c.map((e) => e.text.trim()).toList()),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    ),
  );
}

void showPremiumGateDialog(String featureName) {
  Get.defaultDialog(
    title: 'Premium Feature',
    middleText:
        '$featureName is part of Kharcha Premium. Free tier covers core tracking, up to 3 accounts, 5 reminders, 3 budgets, and 2 goals.',
    textConfirm: 'View Plans',
    textCancel: 'Close',
    onConfirm: () {
      Get.back();
      Get.toNamed('/premium');
    },
  );
}
