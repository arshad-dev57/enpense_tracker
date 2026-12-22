import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class Plan extends StatelessWidget {
  const Plan({super.key});

  Future<void> addDebt(DebtKind kind) async {
    final personCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    DateTime due = DateTime.now().add(const Duration(days: 14));
    bool recordExpense = false;

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: Text(kind == DebtKind.receivable
            ? 'New Receivable (Lene hain)'
            : 'New Payable (Dene hain)'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: personCtrl,
                  decoration: const InputDecoration(labelText: 'Person')),
              TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount')),
              TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(labelText: 'Reason / Notes')),
              TextButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: due,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (d != null) setS(() => due = d);
                },
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text('Due: ${DateFormat('d MMM yyyy').format(due)}'),
              ),
              if (kind == DebtKind.payable)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Record as expense now (prevent double-count on pay)'),
                  value: recordExpense,
                  onChanged: (v) => setS(() => recordExpense = v ?? false),
                ),
            ]),
          ),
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
    if (ok == true) {
      final minor = Money.parseInput(amountCtrl.text);
      if (personCtrl.text.trim().isNotEmpty && minor > 0) {
        store.addDebt(
          kind: kind,
          person: personCtrl.text.trim(),
          amountMinor: minor,
          reason: reasonCtrl.text.trim(),
          dueDate: due,
          alsoRecordAsExpenseOnCreation: recordExpense,
        );
      }
    }
  }

  Future<void> openDebt(DebtModel d) async {
    final amtCtrl =
        TextEditingController(text: Money.toMajor(d.remainingMinor).toString());
    String accId = store.accounts.first.id;

    await Get.dialog(
      AlertDialog(
        title: Text('${d.person} (${d.kind.name.capitalizeFirst})'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total: ${Money.format(d.amountMinor)}'),
                Text('Paid/Collected: ${Money.format(d.paidMinor)}'),
                Text('Remaining: ${Money.format(d.remainingMinor)}',
                    style: ts(15, FontWeight.w800, d.isOverdue ? red : ink)),
                Text('Status: ${d.agingBucket}'),
                if (d.reason.isNotEmpty) Text('Reason: ${d.reason}'),
                const Divider(),
                if (!d.isSettled) ...[
                  TextField(
                    controller: amtCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: d.kind == DebtKind.receivable
                          ? 'Collect amount'
                          : 'Pay amount',
                    ),
                  ),
                  DropdownButton<String>(
                    value: accId,
                    isExpanded: true,
                    items: store.accounts
                        .map((a) => DropdownMenuItem(
                            value: a.id, child: Text(a.name)))
                        .toList(),
                    onChanged: (v) => setS(() => accId = v ?? accId),
                  ),
                ],
                if (d.payments.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  Text('History:', style: ts(13, FontWeight.w700)),
                  for (final p in d.payments)
                    Text(
                      '• ${Money.format(p.amountMinor)} on ${DateFormat('d MMM').format(DateTime.parse(p.dateIso))}',
                      style: ts(12, FontWeight.w400, muted),
                    ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
          if (!d.isSettled)
            FilledButton(
              onPressed: () {
                final minor = Money.parseInput(amtCtrl.text);
                final ok = store.recordDebtPayment(
                  debtId: d.id,
                  amountMinor: minor,
                  accountId: accId,
                );
                if (!ok) {
                  Get.snackbar('Invalid amount',
                      'Enter an amount up to ${Money.format(d.remainingMinor)}');
                  return;
                }
                Get.back();
              },
              child: Text(
                  d.kind == DebtKind.receivable ? 'Collect' : 'Record Payment'),
            ),
        ],
      ),
    );
  }

  Future<void> addLoanDialog() async {
    final partyCtrl = TextEditingController();
    final principalCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '0');
    final monthsCtrl = TextEditingController(text: '12');
    var dir = LoanDirection.borrowed;
    var accId = store.accounts.first.id;

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('New Loan / Installment'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<LoanDirection>(
                segments: const [
                  ButtonSegment(
                      value: LoanDirection.borrowed, label: Text('Borrowed')),
                  ButtonSegment(value: LoanDirection.lent, label: Text('Lent')),
                ],
                selected: {dir},
                onSelectionChanged: (s) => setS(() => dir = s.first),
              ),
              TextField(
                  controller: partyCtrl,
                  decoration: const InputDecoration(labelText: 'Lender / Borrower')),
              TextField(
                  controller: principalCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Principal amount')),
              TextField(
                  controller: rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Total interest % (optional)')),
              TextField(
                  controller: monthsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Term (months)')),
              DropdownButton<String>(
                value: accId,
                isExpanded: true,
                items: store.accounts
                    .map((a) =>
                        DropdownMenuItem(value: a.id, child: Text(a.name)))
                    .toList(),
                onChanged: (v) => setS(() => accId = v ?? accId),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Create')),
        ],
      ),
    );

    if (ok == true) {
      final principalMinor = Money.parseInput(principalCtrl.text);
      final months = int.tryParse(monthsCtrl.text) ?? 1;
      final rate = double.tryParse(rateCtrl.text) ?? 0;
      if (partyCtrl.text.trim().isNotEmpty &&
          principalMinor > 0 &&
          months > 0) {
        store.addLoan(
          direction: dir,
          counterparty: partyCtrl.text.trim(),
          principalMinor: principalMinor,
          interestRatePercent: rate,
          termMonths: months,
          accountId: accId,
        );
      }
    }
  }

  Future<void> openLoan(LoanModel loan) async {
    await Get.dialog(
      AlertDialog(
        title: Text('${loan.counterparty} (${loan.direction.name})'),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Principal: ${Money.format(loan.principalMinor)}'),
                Text('Paid Principal: ${Money.format(loan.paidPrincipalMinor)}'),
                Text('Paid Interest: ${Money.format(loan.paidInterestMinor)}'),
                Text('Remaining Principal: ${Money.format(loan.remainingPrincipalMinor)}',
                    style: ts(14, FontWeight.w800)),
                const Divider(),
                for (final inst in loan.installments)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        '#${inst.index} • ${Money.format(inst.totalMinor)}'),
                    subtitle: Text(
                        'P: ${Money.format(inst.principalMinor)} | I: ${Money.format(inst.interestMinor)} • Due ${DateFormat('d MMM').format(DateTime.parse(inst.dueDateIso))}'),
                    trailing: inst.paid
                        ? const Icon(Icons.check_circle, color: green)
                        : TextButton(
                            onPressed: () {
                              store.payLoanInstallment(
                                loanId: loan.id,
                                installmentIndex: inst.index,
                                accountId: loan.accountId,
                              );
                              Get.back();
                            },
                            child: const Text('Pay'),
                          ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('Close')),
        ],
      ),
    );
  }

  Future<void> addRecurringDialog() async {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    var type = TxnType.expense;
    var cat = 'Bills';
    var freq = RepeatFrequency.monthly;
    var accId = store.accounts.first.id;

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('New Recurring Item'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SegmentedButton<TxnType>(
                segments: const [
                  ButtonSegment(value: TxnType.expense, label: Text('Bill / Expense')),
                  ButtonSegment(value: TxnType.income, label: Text('Salary / Income')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setS(() => type = s.first),
              ),
              TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title')),
              TextField(
                  controller: amtCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount')),
              DropdownButton<RepeatFrequency>(
                value: freq,
                isExpanded: true,
                items: [
                  RepeatFrequency.daily,
                  RepeatFrequency.weekly,
                  RepeatFrequency.monthly,
                  RepeatFrequency.yearly,
                ]
                    .map((f) => DropdownMenuItem(
                        value: f, child: Text(f.name.capitalizeFirst!)))
                    .toList(),
                onChanged: (v) => setS(() => freq = v ?? RepeatFrequency.monthly),
              ),
              DropdownButton<String>(
                value: accId,
                isExpanded: true,
                items: store.accounts
                    .map((a) =>
                        DropdownMenuItem(value: a.id, child: Text(a.name)))
                    .toList(),
                onChanged: (v) => setS(() => accId = v ?? accId),
              ),
            ]),
          ),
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
    if (ok == true) {
      final minor = Money.parseInput(amtCtrl.text);
      if (titleCtrl.text.trim().isNotEmpty && minor > 0) {
        store.addRecurring(RecurringModel(
          id: newId(),
          title: titleCtrl.text.trim(),
          type: type,
          amountMinor: minor,
          category: type == TxnType.income ? 'Salary' : cat,
          accountId: accId,
          frequency: freq,
          nextDueDateIso: DateTime.now().toIso8601String(),
        ));
      }
    }
  }

  Future<void> addGoalDialog() async {
    if (!store.canAddGoal) {
      showPremiumGateDialog('Unlimited Savings Goals');
      return;
    }
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    DateTime? targetDate = DateTime.now().add(const Duration(days: 180));

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('New Savings Goal'),
        content: StatefulBuilder(
          builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Goal name')),
            TextField(
                controller: targetCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Target amount')),
            TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: targetDate ?? DateTime.now(),
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2040),
                );
                if (d != null) setS(() => targetDate = d);
              },
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(targetDate == null
                  ? 'Pick target date'
                  : 'Target: ${DateFormat('d MMM yyyy').format(targetDate!)}'),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Create')),
        ],
      ),
    );
    if (ok == true) {
      final minor = Money.parseInput(targetCtrl.text);
      if (nameCtrl.text.trim().isNotEmpty && minor > 0) {
        store.addGoal(
          name: nameCtrl.text.trim(),
          targetMinor: minor,
          targetDate: targetDate,
        );
      }
    }
  }

  Future<void> editBudget(String category) async {
    final existing = store.budgets[category];
    if (existing == null && !store.canAddBudget) {
      showPremiumGateDialog('Unlimited Category Budgets');
      return;
    }
    final amtCtrl = TextEditingController(
        text: existing == null ? '' : Money.toMajor(existing.limitMinor).toString());
    var rollover = existing?.rolloverEnabled ?? false;

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: Text('$category Monthly Budget'),
        content: StatefulBuilder(
          builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: amtCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Monthly limit'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rollover unused to next month'),
              value: rollover,
              onChanged: (v) => setS(() => rollover = v),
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
    if (ok == true) {
      final minor = Money.parseInput(amtCtrl.text);
      if (minor > 0) {
        store.setBudget(category, minor, rolloverEnabled: rollover);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() => ListView(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 96.h),
        children: [
          header('Budgets'),
          for (final c in cats.keys.where((c) => c != 'Salary'))
            Builder(builder: (_) {
              final b = store.budgets[c];
              final spent = store.spentMinor(cat: c);
              final limit = b?.effectiveLimitMinor ?? 0;
              final over = limit > 0 && spent > limit;
              final remaining = limit - spent;
              final sub = limit == 0
                  ? 'Spent ${Money.format(spent)}'
                  : over
                      ? 'Overspent by ${Money.format(-remaining)}'
                      : 'Remaining ${Money.format(remaining)}${b!.rolloverEnabled ? ' • Rollover on' : ''}';
              return Column(children: [
                tile(
                  cats[c]!,
                  c,
                  sub,
                  limit > 0 ? Money.format(limit) : 'Set',
                  color: over ? red : ink,
                  onTap: () => editBudget(c),
                ),
                if (limit > 0)
                  LinearProgressIndicator(
                    value: (spent / limit).clamp(0.0, 1.0),
                    color: over ? red : blue,
                    backgroundColor: soft,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                  ),
              ]);
            }),
          header('Recurring Items & Bills', 'Add', addRecurringDialog),
          if (store.recurrings.isEmpty)
            Text('No recurring items yet.', style: ts(13, FontWeight.w400, muted)),
          for (final r in store.recurrings)
            tile(
              r.type == TxnType.income ? '💼' : '🧾',
              r.title,
              '${r.frequency.name.capitalizeFirst} • Due ${DateFormat('d MMM').format(DateTime.parse(r.nextDueDateIso))}',
              Money.format(r.amountMinor),
              color: r.type == TxnType.income ? green : ink,
              onTap: () {
                final posted = store.postRecurring(r.id);
                Get.snackbar(
                  posted ? 'Posted' : 'Already posted',
                  posted
                      ? '${r.title} recorded for this period.'
                      : '${r.title} was already posted for this period.',
                );
              },
            ),
          header('Savings Goals', 'Add', addGoalDialog),
          if (store.goals.isEmpty)
            Text('No savings goals yet.', style: ts(13, FontWeight.w400, muted)),
          for (final g in store.goals) ...[
            Builder(builder: (_) {
              final monthly = g.estimatedMonthlyNeededMinor;
              final sub =
                  '${Money.format(g.savedMinor)} saved (${(g.progress * 100).round()}%)'
                  '${monthly != null && monthly > 0 ? ' • Need ${Money.format(monthly)}/mo' : ''}';
              return Column(children: [
                tile('🎯', g.name, sub, Money.format(g.targetMinor),
                    onTap: () async {
                  final r = await ask('Contribute to ${g.name}', ['Amount']);
                  final minor = Money.parseInput(r?[0] ?? '');
                  if (minor > 0) {
                    store.contributeToGoal(goalId: g.id, amountMinor: minor);
                  }
                }),
                LinearProgressIndicator(
                  value: g.progress,
                  color: green,
                  backgroundColor: soft,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                ),
              ]);
            }),
          ],
          header('Receivables (Lene hain)', 'Add',
              () => addDebt(DebtKind.receivable)),
          for (final d in store.debts.where((d) => d.kind == DebtKind.receivable))
            tile(
              '🤝',
              d.person,
              '${d.agingBucket} • Due ${DateFormat('d MMM').format(DateTime.parse(d.dueDateIso))}',
              Money.format(d.remainingMinor),
              color: d.isOverdue ? red : green,
              onTap: () => openDebt(d),
            ),
          header(
              'Payables (Dene hain)', 'Add', () => addDebt(DebtKind.payable)),
          for (final d in store.debts.where((d) => d.kind == DebtKind.payable))
            tile(
              '💸',
              d.person,
              '${d.agingBucket} • Due ${DateFormat('d MMM').format(DateTime.parse(d.dueDateIso))}',
              Money.format(d.remainingMinor),
              color: d.isOverdue ? red : ink,
              onTap: () => openDebt(d),
            ),
          header('Loans & Installments', 'Add', addLoanDialog),
          if (store.loans.isEmpty)
            Text('No active loans recorded.', style: ts(13, FontWeight.w400, muted)),
          for (final l in store.loans)
            tile(
              '🏦',
              '${l.counterparty} (${l.direction.name})',
              'Principal left ${Money.format(l.remainingPrincipalMinor)}',
              Money.format(l.principalMinor),
              onTap: () => openLoan(l),
            ),
        ],
      ));
}
