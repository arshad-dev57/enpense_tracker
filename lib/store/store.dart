import 'dart:math';
import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/notification_service.dart';
import 'package:expense_tracker/services/premium_providers.dart';
import 'package:expense_tracker/services/subscription_service.dart';

class ForecastPoint {
  final int daysAhead;
  final int projectedBalanceMinor;
  final int expectedInflowMinor;
  final int expectedOutflowMinor;

  const ForecastPoint({
    required this.daysAhead,
    required this.projectedBalanceMinor,
    required this.expectedInflowMinor,
    required this.expectedOutflowMinor,
  });
}

class CsvImportResult {
  final int importedCount;
  final int duplicateCount;
  final int skippedInvalidCount;

  const CsvImportResult({
    required this.importedCount,
    required this.duplicateCount,
    required this.skippedInvalidCount,
  });
}

class Store extends GetxController {
  Store({
    NotificationService? notifications,
    SubscriptionService? subscriptions,
    OcrProvider? ocrProvider,
    BankSyncProvider? bankSyncProvider,
    AiAssistantProvider? aiProvider,
  })  : _notif = notifications,
        _subs = subscriptions,
        ocrProvider = ocrProvider ?? UnconfiguredOcrProvider(),
        bankSyncProvider = bankSyncProvider ?? UnconfiguredBankSyncProvider(),
        aiProvider = aiProvider ?? LocalFinanceAiAssistant();

  static const int currentSchemaVersion = 2;

  final box = GetStorage();
  final NotificationService? _notif;
  final SubscriptionService? _subs;
  final OcrProvider ocrProvider;
  final BankSyncProvider bankSyncProvider;
  final AiAssistantProvider aiProvider;

  final accounts = <AccountModel>[].obs;
  final txns = <TxnModel>[].obs;
  final debts = <DebtModel>[].obs;
  final loans = <LoanModel>[].obs;
  final recurrings = <RecurringModel>[].obs;
  final goals = <GoalModel>[].obs;
  final budgets = <String, BudgetModel>{}.obs;
  final reminders = <ReminderModel>[].obs;
  final rules = <CategorizationRule>[].obs;
  final householdMembers = <HouseholdMember>[].obs;

  final hide = false.obs;
  final tab = 0.obs;
  final activeMemberId = 'owner'.obs;
  final showSharedOnly = false.obs;

  NotificationService? get notifications => _notif ??
      (Get.isRegistered<NotificationService>()
          ? Get.find<NotificationService>()
          : null);

  SubscriptionService? get subscriptions => _subs ??
      (Get.isRegistered<SubscriptionService>()
          ? Get.find<SubscriptionService>()
          : null);

  bool get isPremium => subscriptions?.isPremium ?? false;

  bool hasFeature(PremiumFeature feature) => isPremium;

  bool get canAddAccount =>
      isPremium || accounts.where((a) => !a.isArchived).length < FreeTierLimits.maxAccounts;

  bool get canAddReminder =>
      isPremium || reminders.where((r) => !r.done).length < FreeTierLimits.maxActiveReminders;

  bool get canAddBudget =>
      isPremium || budgets.length < FreeTierLimits.maxBudgets;

  bool get canAddGoal =>
      isPremium || goals.length < FreeTierLimits.maxGoals;

  @override
  void onInit() {
    super.onInit();
    _loadAndMigrate();
    _bindPersistence();
    _processBudgetRollovers();
  }

  void _loadAndMigrate() {
    final schema = (box.read('schemaVersion') as num?)?.toInt() ?? 1;
    if (schema < currentSchemaVersion) {
      _migrateV1ToV2();
      box.write('schemaVersion', currentSchemaVersion);
    } else {
      _loadV2();
    }

    if (accounts.isEmpty) {
      accounts.add(const AccountModel(
          id: 'cash', name: 'Cash', kind: AccountKind.cash, openingMinor: 0));
    }
    if (householdMembers.isEmpty) {
      householdMembers.add(const HouseholdMember(
          id: 'owner', name: 'Me (Owner)', role: HouseholdRole.admin));
    }
  }

  void _migrateV1ToV2() {
    final rawAccounts = List<Map>.from(box.read('accounts') ??
        [
          {'id': 'cash', 'name': 'Cash', 'opening': 0}
        ]);
    accounts.assignAll(rawAccounts
        .map((e) => AccountModel.fromJson(Map<String, dynamic>.from(e))));

    final rawTxns = List<Map>.from(box.read('txns') ?? const []);
    txns.assignAll(
        rawTxns.map((e) => TxnModel.fromJson(Map<String, dynamic>.from(e))));

    final rawItems = List<Map>.from(box.read('items') ?? const []);
    final migratedDebts = <DebtModel>[];
    final migratedGoals = <GoalModel>[];
    final migratedRecurrings = <RecurringModel>[];

    for (final raw in rawItems) {
      final m = Map<String, dynamic>.from(raw);
      final type = m['type'] as String? ?? '';
      final id = m['id'] as String? ?? newId();
      final name = m['name'] as String? ?? 'Item';
      final amountMinor = Money.fromMajor((m['amount'] as num?) ?? 0);
      if (type == 'goal') {
        final savedMinor = Money.fromMajor((m['saved'] as num?) ?? 0);
        migratedGoals.add(GoalModel(
          id: id,
          name: name,
          targetMinor: amountMinor,
          savedMinor: savedMinor,
        ));
      } else if (type == 'lene' || type == 'dene') {
        final nowIso = DateTime.now().toIso8601String();
        migratedDebts.add(DebtModel(
          id: id,
          kind: type == 'lene' ? DebtKind.receivable : DebtKind.payable,
          person: name,
          amountMinor: amountMinor,
          issueDateIso: nowIso,
          dueDateIso:
              DateTime.now().add(const Duration(days: 30)).toIso8601String(),
        ));
      } else if (type == 'bill') {
        migratedRecurrings.add(RecurringModel(
          id: id,
          title: name,
          type: TxnType.expense,
          amountMinor: amountMinor,
          category: 'Bills',
          accountId: accounts.isNotEmpty ? accounts.first.id : 'cash',
          frequency: RepeatFrequency.monthly,
          nextDueDateIso: DateTime.now().toIso8601String(),
          lastPostedPeriod: m['paid'] as String?,
        ));
      }
    }
    debts.assignAll(migratedDebts);
    goals.assignAll(migratedGoals);
    recurrings.assignAll(migratedRecurrings);

    final rawBudgets = Map<String, dynamic>.from(box.read('budgets') ?? {});
    final migratedBudgets = <String, BudgetModel>{};
    for (final e in rawBudgets.entries) {
      final limitMinor = Money.fromMajor((e.value as num?) ?? 0);
      if (limitMinor > 0) {
        migratedBudgets[e.key] =
            BudgetModel(category: e.key, limitMinor: limitMinor);
      }
    }
    budgets.assignAll(migratedBudgets);
  }

  void _loadV2() {
    accounts.assignAll((box.read('accounts_v2') as List? ?? const [])
        .map((e) => AccountModel.fromJson(Map<String, dynamic>.from(e as Map))));
    txns.assignAll((box.read('txns_v2') as List? ?? const [])
        .map((e) => TxnModel.fromJson(Map<String, dynamic>.from(e as Map))));
    debts.assignAll((box.read('debts_v2') as List? ?? const [])
        .map((e) => DebtModel.fromJson(Map<String, dynamic>.from(e as Map))));
    loans.assignAll((box.read('loans_v2') as List? ?? const [])
        .map((e) => LoanModel.fromJson(Map<String, dynamic>.from(e as Map))));
    recurrings.assignAll((box.read('recurrings_v2') as List? ?? const [])
        .map((e) =>
            RecurringModel.fromJson(Map<String, dynamic>.from(e as Map))));
    goals.assignAll((box.read('goals_v2') as List? ?? const [])
        .map((e) => GoalModel.fromJson(Map<String, dynamic>.from(e as Map))));
    final rawB = Map<String, dynamic>.from(box.read('budgets_v2') ?? {});
    budgets.assignAll(rawB.map((k, v) =>
        MapEntry(k, BudgetModel.fromJson(Map<String, dynamic>.from(v as Map)))));
    reminders.assignAll((box.read('reminders_v2') as List? ?? const [])
        .map((e) =>
            ReminderModel.fromJson(Map<String, dynamic>.from(e as Map))));
    rules.assignAll((box.read('rules_v2') as List? ?? const [])
        .map((e) =>
            CategorizationRule.fromJson(Map<String, dynamic>.from(e as Map))));
    householdMembers.assignAll((box.read('members_v2') as List? ?? const [])
        .map((e) =>
            HouseholdMember.fromJson(Map<String, dynamic>.from(e as Map))));
  }

  void _bindPersistence() {
    ever(accounts,
        (v) => box.write('accounts_v2', v.map((e) => e.toJson()).toList()));
    ever(txns, (v) => box.write('txns_v2', v.map((e) => e.toJson()).toList()));
    ever(debts, (v) => box.write('debts_v2', v.map((e) => e.toJson()).toList()));
    ever(loans, (v) => box.write('loans_v2', v.map((e) => e.toJson()).toList()));
    ever(recurrings,
        (v) => box.write('recurrings_v2', v.map((e) => e.toJson()).toList()));
    ever(goals, (v) => box.write('goals_v2', v.map((e) => e.toJson()).toList()));
    ever(budgets, (v) => box.write(
        'budgets_v2', v.map((k, val) => MapEntry(k, val.toJson()))));
    ever(reminders,
        (v) => box.write('reminders_v2', v.map((e) => e.toJson()).toList()));
    ever(rules, (v) => box.write('rules_v2', v.map((e) => e.toJson()).toList()));
    ever(householdMembers,
        (v) => box.write('members_v2', v.map((e) => e.toJson()).toList()));
  }

  // ---------------- BALANCES & AGGREGATIONS ----------------

  int balanceMinor(String accountId) {
    final acc = accounts.firstWhereOrNull((a) => a.id == accountId);
    if (acc == null) return 0;
    var bal = acc.openingMinor;
    for (final t in txns) {
      switch (t.type) {
        case TxnType.income:
        case TxnType.refund:
        case TxnType.debtCollection:
        case TxnType.goalWithdrawal:
          if (t.accountId == accountId) bal += t.amountMinor;
        case TxnType.expense:
        case TxnType.debtPayment:
        case TxnType.goalContribution:
          if (t.accountId == accountId) bal -= t.amountMinor;
        case TxnType.transfer:
          if (t.accountId == accountId) bal -= t.amountMinor;
          if (t.toAccountId == accountId) bal += t.amountMinor;
        case TxnType.loanDisbursement:
          if (t.accountId == accountId) {
            final loan = loans.firstWhereOrNull((l) => l.id == t.linkedLoanId);
            final isBorrowed = loan?.direction == LoanDirection.borrowed;
            bal += isBorrowed ? t.amountMinor : -t.amountMinor;
          }
        case TxnType.loanRepayment:
          if (t.accountId == accountId) {
            final loan = loans.firstWhereOrNull((l) => l.id == t.linkedLoanId);
            final isBorrowed = loan?.direction != LoanDirection.lent;
            bal += isBorrowed ? -t.amountMinor : t.amountMinor;
          }
      }
    }
    return bal;
  }

  double balance(String accountId) => Money.toMajor(balanceMinor(accountId));

  int get totalMinor => accounts
      .where((a) => !a.isArchived)
      .fold<int>(0, (s, a) => s + Money.convertToPkrEstimate(balanceMinor(a.id), a.currency));

  double get total => Money.toMajor(totalMinor);

  int monthIncomeMinor({int back = 0}) {
    final m = DateTime(DateTime.now().year, DateTime.now().month - back);
    var total = 0;
    for (final t in txns) {
      final d = DateTime.tryParse(t.dateIso);
      if (d == null || d.year != m.year || d.month != m.month) continue;
      if (t.type == TxnType.income) {
        total += t.amountMinor;
      } else if (t.type == TxnType.loanRepayment) {
        final loan = loans.firstWhereOrNull((l) => l.id == t.linkedLoanId);
        if (loan?.direction == LoanDirection.lent) {
          // Only interest portion of lent loan repayment is income.
          final interest = _extractInterestFromNoteOrMatch(t, loan!);
          total += interest;
        }
      }
    }
    return total;
  }

  int spentMinor({String? cat, int back = 0}) {
    final m = DateTime(DateTime.now().year, DateTime.now().month - back);
    var total = 0;
    for (final t in txns) {
      final d = DateTime.tryParse(t.dateIso);
      if (d == null || d.year != m.year || d.month != m.month) continue;
      if (t.type == TxnType.expense) {
        if (t.splits.isNotEmpty) {
          for (final sp in t.splits) {
            if (cat == null || sp.category == cat) total += sp.amountMinor;
          }
        } else if (cat == null || t.category == cat) {
          total += t.amountMinor;
        }
      } else if (t.type == TxnType.refund) {
        if (cat == null || t.category == cat) total -= t.amountMinor;
      } else if (t.type == TxnType.loanRepayment &&
          (cat == null || cat == 'Bills' || cat == 'Other')) {
        final loan = loans.firstWhereOrNull((l) => l.id == t.linkedLoanId);
        if (loan != null && loan.direction == LoanDirection.borrowed && cat == null) {
          total += _extractInterestFromNoteOrMatch(t, loan);
        }
      }
    }
    return total < 0 ? 0 : total;
  }

  int _extractInterestFromNoteOrMatch(TxnModel t, LoanModel loan) {
    final idx = loan.installments
        .indexWhere((i) => i.paidDateIso == t.dateIso && i.totalMinor == t.amountMinor);
    if (idx >= 0) return loan.installments[idx].interestMinor;
    return 0;
  }

  double spent({String? cat, int back = 0}) =>
      Money.toMajor(spentMinor(cat: cat, back: back));

  int get totalReceivablesMinor => debts
      .where((d) => d.kind == DebtKind.receivable)
      .fold<int>(0, (s, d) => s + d.remainingMinor);

  int get totalPayablesMinor => debts
      .where((d) => d.kind == DebtKind.payable)
      .fold<int>(0, (s, d) => s + d.remainingMinor);

  int get totalBorrowedRemainingMinor => loans
      .where((l) => l.direction == LoanDirection.borrowed)
      .fold<int>(0, (s, l) => s + l.remainingPrincipalMinor);

  int get totalLentRemainingMinor => loans
      .where((l) => l.direction == LoanDirection.lent)
      .fold<int>(0, (s, l) => s + l.remainingPrincipalMinor);

  int get totalAssetsMinor =>
      totalMinor +
      totalReceivablesMinor +
      totalLentRemainingMinor +
      goals.fold<int>(0, (s, g) => s + g.savedMinor);

  int get totalLiabilitiesMinor =>
      totalPayablesMinor + totalBorrowedRemainingMinor;

  int get netWorthMinor => totalAssetsMinor - totalLiabilitiesMinor;

  String get insight {
    final now = DateTime.now();
    final limit =
        budgets.values.fold<int>(0, (s, b) => s + b.effectiveLimitMinor);
    if (limit > 0) {
      final left = limit - spentMinor();
      final days = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
      return left < 0
          ? 'Budget se ${Money.format(-left)} zyada kharch ho chuka hai'
          : 'Aaj ${Money.format((left / days).round())} tak kharch karna safe hai';
    }
    final last = spentMinor(back: 1);
    if (last > 0) {
      return 'Pichle mahine ka ${(spentMinor() / last * 100).round()}% kharch ho chuka hai';
    }
    return 'Plan tab mein budget set karo, daily limit yahan dikhegi';
  }

  // ---------------- ACCOUNTS ----------------

  bool addAccount({
    required String name,
    AccountKind kind = AccountKind.cash,
    String currency = 'PKR',
    int openingMinor = 0,
    bool householdShared = false,
  }) {
    if (!canAddAccount) return false;
    final chosenCurrency =
        hasFeature(PremiumFeature.multiCurrency) ? currency : 'PKR';
    accounts.add(AccountModel(
      id: newId(),
      name: name,
      kind: kind,
      currency: chosenCurrency,
      openingMinor: openingMinor,
      householdShared: householdShared,
    ));
    return true;
  }

  // ---------------- TRANSACTIONS ----------------

  void addTxn(TxnModel txn) {
    txns.insert(0, txn);
  }

  void updateTxn(TxnModel updated) {
    final idx = txns.indexWhere((t) => t.id == updated.id);
    if (idx >= 0) {
      txns[idx] = updated;
      txns.refresh();
    }
  }

  void refundOrReverseTxn(TxnModel original, {int? refundMinor}) {
    final amt = refundMinor ?? original.amountMinor;
    if (amt <= 0 || amt > original.amountMinor) return;
    txns.insert(
      0,
      TxnModel(
        id: newId(),
        title: 'Refund: ${original.title}',
        amountMinor: amt,
        type: TxnType.refund,
        accountId: original.accountId,
        category: original.category,
        dateIso: DateTime.now().toIso8601String(),
        notes: 'Reversal of ${original.id}',
        reversedTxnId: original.id,
      ),
    );
  }

  void removeTxn(TxnModel t, {bool showSnackbar = true}) {
    final i = txns.indexOf(t);
    if (i < 0) return;
    txns.removeAt(i);
    if (showSnackbar && Get.context != null) {
      Get.snackbar(
        'Deleted',
        t.title,
        snackPosition: SnackPosition.BOTTOM,
        mainButton: TextButton(
          onPressed: () => txns.insert(i.clamp(0, txns.length), t),
          child: const Text('Undo'),
        ),
      );
    }
  }

  void remove(TxnModel t) => removeTxn(t);

  // ---------------- RECEIVABLES & PAYABLES ----------------

  void addDebt({
    required DebtKind kind,
    required String person,
    required int amountMinor,
    String reason = '',
    DateTime? issueDate,
    DateTime? dueDate,
    String notes = '',
    List<String> attachments = const [],
    bool alsoRecordAsExpenseOnCreation = false,
    String? accountId,
  }) {
    final id = newId();
    final now = DateTime.now();
    debts.insert(
      0,
      DebtModel(
        id: id,
        kind: kind,
        person: person,
        amountMinor: amountMinor,
        reason: reason,
        issueDateIso: (issueDate ?? now).toIso8601String(),
        dueDateIso:
            (dueDate ?? now.add(const Duration(days: 30))).toIso8601String(),
        notes: notes,
        attachments: attachments,
      ),
    );
    // Optional: if user bought an item on credit, record the expense once here;
    // subsequent DebtPayment settles the liability without double-counting expense.
    if (kind == DebtKind.payable && alsoRecordAsExpenseOnCreation) {
      txns.insert(
        0,
        TxnModel(
          id: newId(),
          title: reason.isNotEmpty ? reason : 'Credit purchase ($person)',
          amountMinor: amountMinor,
          type: TxnType.expense,
          accountId: accountId ?? accounts.first.id,
          category: 'Other',
          dateIso: (issueDate ?? now).toIso8601String(),
          linkedDebtId: id,
        ),
      );
    }
  }

  /// Collects a receivable or pays a payable (full or partial).
  /// Updates account balance without counting principal as income/expense.
  bool recordDebtPayment({
    required String debtId,
    required int amountMinor,
    required String accountId,
    String note = '',
  }) {
    final idx = debts.indexWhere((d) => d.id == debtId);
    if (idx < 0 || amountMinor <= 0) return false;
    final debt = debts[idx];
    if (amountMinor > debt.remainingMinor) return false;

    final txnId = newId();
    final nowIso = DateTime.now().toIso8601String();
    final txnType = debt.kind == DebtKind.receivable
        ? TxnType.debtCollection
        : TxnType.debtPayment;

    txns.insert(
      0,
      TxnModel(
        id: txnId,
        title: debt.kind == DebtKind.receivable
            ? 'Collected from ${debt.person}'
            : 'Paid to ${debt.person}',
        amountMinor: amountMinor,
        type: txnType,
        accountId: accountId,
        category: 'Other',
        dateIso: nowIso,
        notes: note.isNotEmpty ? note : debt.reason,
        linkedDebtId: debt.id,
      ),
    );

    final payment = DebtPayment(
      id: newId(),
      amountMinor: amountMinor,
      dateIso: nowIso,
      accountId: accountId,
      note: note,
      txnId: txnId,
    );
    debts[idx] = debt.copyWith(payments: [...debt.payments, payment]);
    debts.refresh();
    return true;
  }

  // ---------------- LOANS & INSTALLMENTS ----------------

  void addLoan({
    required LoanDirection direction,
    required String counterparty,
    required int principalMinor,
    double interestRatePercent = 0,
    required int termMonths,
    required String accountId,
    DateTime? startDate,
    String notes = '',
    bool recordDisbursementTxn = true,
  }) {
    final start = startDate ?? DateTime.now();
    final totalInterestMinor =
        (principalMinor * (interestRatePercent / 100.0)).round();
    final basePrincipal = principalMinor ~/ termMonths;
    final remPrincipal = principalMinor % termMonths;
    final baseInterest = totalInterestMinor ~/ termMonths;
    final remInterest = totalInterestMinor % termMonths;

    final schedule = <LoanInstallment>[
      for (var i = 0; i < termMonths; i++)
        LoanInstallment(
          index: i + 1,
          dueDateIso: DateTime(start.year, start.month + i + 1, start.day)
              .toIso8601String(),
          principalMinor: basePrincipal + (i == termMonths - 1 ? remPrincipal : 0),
          interestMinor: baseInterest + (i == termMonths - 1 ? remInterest : 0),
        ),
    ];

    final loanId = newId();
    loans.insert(
      0,
      LoanModel(
        id: loanId,
        direction: direction,
        counterparty: counterparty,
        principalMinor: principalMinor,
        interestRatePercent: interestRatePercent,
        startDateIso: start.toIso8601String(),
        termMonths: termMonths,
        accountId: accountId,
        installments: schedule,
        notes: notes,
      ),
    );

    if (recordDisbursementTxn) {
      txns.insert(
        0,
        TxnModel(
          id: newId(),
          title: direction == LoanDirection.borrowed
              ? 'Loan received: $counterparty'
              : 'Loan given: $counterparty',
          amountMinor: principalMinor,
          type: TxnType.loanDisbursement,
          accountId: accountId,
          category: 'Other',
          dateIso: start.toIso8601String(),
          linkedLoanId: loanId,
        ),
      );
    }
  }

  bool payLoanInstallment({
    required String loanId,
    required int installmentIndex,
    required String accountId,
  }) {
    final lIdx = loans.indexWhere((l) => l.id == loanId);
    if (lIdx < 0) return false;
    final loan = loans[lIdx];
    final instIdx =
        loan.installments.indexWhere((i) => i.index == installmentIndex);
    if (instIdx < 0 || loan.installments[instIdx].paid) return false;

    final inst = loan.installments[instIdx];
    final nowIso = DateTime.now().toIso8601String();
    final updatedInst = inst.copyWith(paid: true, paidDateIso: nowIso);
    final updatedList = [...loan.installments];
    updatedList[instIdx] = updatedInst;
    loans[lIdx] = loan.copyWith(installments: updatedList);
    loans.refresh();

    txns.insert(
      0,
      TxnModel(
        id: newId(),
        title:
            '${loan.counterparty} installment #${inst.index} (Principal ${Money.format(inst.principalMinor)}, Interest ${Money.format(inst.interestMinor)})',
        amountMinor: inst.totalMinor,
        type: TxnType.loanRepayment,
        accountId: accountId,
        category: 'Bills',
        dateIso: nowIso,
        linkedLoanId: loan.id,
      ),
    );
    return true;
  }

  // ---------------- RECURRING ITEMS ----------------

  String periodKeyFor(DateTime date, RepeatFrequency freq) {
    switch (freq) {
      case RepeatFrequency.daily:
        return DateFormat('yyyy-MM-dd').format(date);
      case RepeatFrequency.weekly:
        final week = ((date.day - 1) ~/ 7) + 1;
        return '${DateFormat('yyyy-MM').format(date)}-W$week';
      case RepeatFrequency.monthly:
      case RepeatFrequency.once:
        return DateFormat('yyyy-MM').format(date);
      case RepeatFrequency.yearly:
        return DateFormat('yyyy').format(date);
    }
  }

  DateTime _advanceDueDate(DateTime from, RepeatFrequency freq) {
    switch (freq) {
      case RepeatFrequency.daily:
        return from.add(const Duration(days: 1));
      case RepeatFrequency.weekly:
        return from.add(const Duration(days: 7));
      case RepeatFrequency.monthly:
      case RepeatFrequency.once:
        return DateTime(from.year, from.month + 1, from.day);
      case RepeatFrequency.yearly:
        return DateTime(from.year + 1, from.month, from.day);
    }
  }

  void addRecurring(RecurringModel item) {
    recurrings.insert(0, item);
  }

  /// Posts a recurring item for its current period. Guards against duplicate posting.
  bool postRecurring(String recurringId, {DateTime? now}) {
    final idx = recurrings.indexWhere((r) => r.id == recurringId);
    if (idx < 0) return false;
    final rec = recurrings[idx];
    final refDate = now ?? DateTime.now();
    final period = periodKeyFor(refDate, rec.frequency);

    // Prevent duplicate creation in the same period.
    if (rec.lastPostedPeriod == period) return false;
    final alreadyExists = txns.any((t) =>
        t.linkedRecurringId == rec.id &&
        periodKeyFor(DateTime.parse(t.dateIso), rec.frequency) == period);
    if (alreadyExists) return false;

    txns.insert(
      0,
      TxnModel(
        id: newId(),
        title: rec.title,
        amountMinor: rec.amountMinor,
        type: rec.type,
        accountId: rec.accountId,
        category: rec.category,
        dateIso: refDate.toIso8601String(),
        linkedRecurringId: rec.id,
      ),
    );

    final curDue = DateTime.tryParse(rec.nextDueDateIso) ?? refDate;
    recurrings[idx] = rec.copyWith(
      lastPostedPeriod: period,
      nextDueDateIso: _advanceDueDate(curDue, rec.frequency).toIso8601String(),
    );
    recurrings.refresh();
    return true;
  }

  // ---------------- BUDGETS ----------------

  bool setBudget(String category, int limitMinor, {bool rolloverEnabled = false}) {
    if (!budgets.containsKey(category) && !canAddBudget) return false;
    final existing = budgets[category];
    budgets[category] = BudgetModel(
      category: category,
      limitMinor: limitMinor,
      rolloverEnabled: rolloverEnabled,
      rolloverMinor: existing?.rolloverMinor ?? 0,
      lastRolloverMonth: existing?.lastRolloverMonth ??
          DateFormat('yyyy-MM').format(DateTime.now()),
    );
    return true;
  }

  void _processBudgetRollovers() {
    final currentMonth = DateFormat('yyyy-MM').format(DateTime.now());
    for (final entry in budgets.entries.toList()) {
      final b = entry.value;
      if (!b.rolloverEnabled) continue;
      if (b.lastRolloverMonth != null && b.lastRolloverMonth != currentMonth) {
        final lastSpent = spentMinor(cat: b.category, back: 1);
        final unused = max(0, b.effectiveLimitMinor - lastSpent);
        budgets[entry.key] = b.copyWith(
          rolloverMinor: unused,
          lastRolloverMonth: currentMonth,
        );
      }
    }
  }

  // ---------------- SAVINGS GOALS ----------------

  bool addGoal({
    required String name,
    required int targetMinor,
    DateTime? targetDate,
    String? linkedAccountId,
  }) {
    if (!canAddGoal) return false;
    goals.add(GoalModel(
      id: newId(),
      name: name,
      targetMinor: targetMinor,
      targetDateIso: targetDate?.toIso8601String(),
      linkedAccountId: linkedAccountId,
    ));
    return true;
  }

  /// Moves money into a savings goal without counting it as an expense.
  bool contributeToGoal({
    required String goalId,
    required int amountMinor,
    String? fromAccountId,
    String note = '',
  }) {
    final idx = goals.indexWhere((g) => g.id == goalId);
    if (idx < 0 || amountMinor <= 0) return false;
    final g = goals[idx];
    final txnId = newId();
    final nowIso = DateTime.now().toIso8601String();
    final accId = fromAccountId ?? g.linkedAccountId ?? accounts.first.id;

    txns.insert(
      0,
      TxnModel(
        id: txnId,
        title: 'Goal: ${g.name}',
        amountMinor: amountMinor,
        type: TxnType.goalContribution,
        accountId: accId,
        category: 'Other',
        dateIso: nowIso,
        notes: note,
        linkedGoalId: g.id,
      ),
    );

    final contrib = DebtPayment(
      id: newId(),
      amountMinor: amountMinor,
      dateIso: nowIso,
      accountId: accId,
      note: note,
      txnId: txnId,
    );
    goals[idx] = g.copyWith(
      savedMinor: g.savedMinor + amountMinor,
      contributions: [...g.contributions, contrib],
    );
    goals.refresh();
    return true;
  }

  // ---------------- REMINDERS & NOTIFICATIONS ----------------

  Future<bool> addOrUpdateReminder(ReminderModel reminder) async {
    final isNew = !reminders.any((r) => r.id == reminder.id);
    if (isNew && !canAddReminder) return false;
    if (reminder.repeat != RepeatFrequency.once &&
        !hasFeature(PremiumFeature.advancedRepeatingReminders) &&
        reminder.preAlertsMinutes.length > 1) {
      // Free tier supports 1 pre-alert; multi-alert repeating requires Premium.
      reminder = reminder.copyWith(
          preAlertsMinutes: reminder.preAlertsMinutes.take(1).toList());
    }

    final ids =
        await notifications?.scheduleReminder(reminder) ?? const <int>[];
    final saved = reminder.copyWith(notificationIds: ids);

    final idx = reminders.indexWhere((r) => r.id == saved.id);
    if (idx >= 0) {
      reminders[idx] = saved;
      reminders.refresh();
    } else {
      reminders.insert(0, saved);
    }
    return true;
  }

  Future<void> snoozeReminder(String id, Duration duration) async {
    final idx = reminders.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final r = reminders[idx];
    final snoozed = r.copyWith(
      snoozedUntilIso: DateTime.now().add(duration).toIso8601String(),
      done: false,
    );
    await addOrUpdateReminder(snoozed);
  }

  Future<void> toggleReminderDone(String id) async {
    final idx = reminders.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final r = reminders[idx];
    final updated = r.copyWith(done: !r.done, clearSnooze: true);
    if (updated.done) {
      await notifications?.cancelReminder(r);
      reminders[idx] = updated.copyWith(notificationIds: const []);
      reminders.refresh();
    } else {
      await addOrUpdateReminder(updated);
    }
  }

  Future<void> deleteReminder(String id) async {
    final idx = reminders.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final r = reminders[idx];
    await notifications?.cancelReminder(r);
    reminders.removeAt(idx);
  }

  // ---------------- PREMIUM: FORECAST, CSV IMPORT, RULES ----------------

  List<ForecastPoint> cashForecast({List<int> horizons = const [7, 30, 90]}) {
    final now = DateTime.now();
    final startBal = totalMinor;
    return [
      for (final days in horizons)
        () {
          final cutoff = now.add(Duration(days: days));
          var inflow = 0;
          var outflow = 0;

          // Expected recurring items within horizon
          for (final r in recurrings.where((r) => r.active)) {
            var due = DateTime.tryParse(r.nextDueDateIso);
            if (due == null) continue;
            var guard = 0;
            while (!due!.isAfter(cutoff) && guard < 120) {
              if (!due.isBefore(DateTime(now.year, now.month, now.day))) {
                if (r.type == TxnType.income) {
                  inflow += r.amountMinor;
                } else {
                  outflow += r.amountMinor;
                }
              }
              due = _advanceDueDate(due, r.frequency);
              guard++;
            }
          }

          // Expected receivables & payables due within horizon
          for (final d in debts.where((d) => !d.isSettled)) {
            final due = DateTime.tryParse(d.dueDateIso);
            if (due != null && !due.isAfter(cutoff)) {
              if (d.kind == DebtKind.receivable) {
                inflow += d.remainingMinor;
              } else {
                outflow += d.remainingMinor;
              }
            }
          }

          return ForecastPoint(
            daysAhead: days,
            projectedBalanceMinor: startBal + inflow - outflow,
            expectedInflowMinor: inflow,
            expectedOutflowMinor: outflow,
          );
        }(),
    ];
  }

  String guessCategory(String note, {TxnType type = TxnType.expense}) {
    final lower = note.toLowerCase();
    for (final rule in rules) {
      if (rule.type == type &&
          rule.keyword.isNotEmpty &&
          lower.contains(rule.keyword.toLowerCase())) {
        return rule.category;
      }
    }
    const words = {
      'Food': ['chai', 'khana', 'biryani', 'lunch', 'pizza', 'coffee', 'dinner'],
      'Transport': ['petrol', 'bykea', 'careem', 'indrive', 'bus', 'uber', 'fuel'],
      'Bills': ['bijli', 'gas', 'internet', 'mobile', 'netflix', 'rent'],
      'Health': ['dawa', 'doctor', 'pharmacy', 'hospital'],
    };
    for (final e in words.entries) {
      if (e.value.any(lower.contains)) return e.key;
    }
    return type == TxnType.income ? 'Salary' : 'Food';
  }

  void addRule(String keyword, String category, {TxnType type = TxnType.expense}) {
    if (!hasFeature(PremiumFeature.autoCategorizationRules)) return;
    rules.add(CategorizationRule(
      id: newId(),
      keyword: keyword.trim(),
      category: category,
      type: type,
    ));
  }

  List<String> detectRecurringCandidates() {
    final counts = <String, int>{};
    for (final t in txns.where((t) => t.type == TxnType.expense)) {
      final key = '${t.title.toLowerCase()}|${t.amountMinor}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts.entries
        .where((e) => e.value >= 2)
        .map((e) => e.key.split('|').first)
        .toList();
  }

  /// Imports CSV rows (columns: date, title, amount, [type], [category]) with duplicate detection.
  CsvImportResult importStatementCsv({
    required String csvText,
    required String accountId,
  }) {
    if (!hasFeature(PremiumFeature.csvImportAndReconciliation)) {
      return const CsvImportResult(
          importedCount: 0, duplicateCount: 0, skippedInvalidCount: 0);
    }
    final rows = const CsvDecoder().convert(csvText);
    var imported = 0;
    var duplicates = 0;
    var invalid = 0;

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.length < 3) {
        invalid++;
        continue;
      }
      final dateStr = row[0].toString().trim();
      final title = row[1].toString().trim();
      final amountStr = row[2].toString().trim();
      if (i == 0 && dateStr.toLowerCase().contains('date')) continue;

      final parsedDate = DateTime.tryParse(dateStr);
      final parsedAmount = Money.parseInput(amountStr);
      if (parsedDate == null || title.isEmpty || parsedAmount == 0) {
        invalid++;
        continue;
      }

      final isExpense = parsedAmount < 0 ||
          (row.length > 3 &&
              row[3].toString().toLowerCase().contains('expense'));
      final absMinor = parsedAmount.abs();
      final type = isExpense ? TxnType.expense : TxnType.income;

      final isDup = txns.any((t) {
        final td = DateTime.tryParse(t.dateIso);
        return td != null &&
            DateUtils.isSameDay(td, parsedDate) &&
            t.amountMinor == absMinor &&
            t.title.toLowerCase() == title.toLowerCase() &&
            t.accountId == accountId;
      });
      if (isDup) {
        duplicates++;
        continue;
      }

      final cat = row.length > 4 && cats.containsKey(row[4].toString().trim())
          ? row[4].toString().trim()
          : guessCategory(title, type: type);

      txns.insert(
        0,
        TxnModel(
          id: newId(),
          title: title,
          amountMinor: absMinor,
          type: type,
          accountId: accountId,
          category: cat,
          dateIso: parsedDate.toIso8601String(),
          notes: 'Imported from CSV',
        ),
      );
      imported++;
    }

    return CsvImportResult(
      importedCount: imported,
      duplicateCount: duplicates,
      skippedInvalidCount: invalid,
    );
  }
}

Store get store => Get.find<Store>();
