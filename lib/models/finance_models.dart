enum AccountKind { cash, bank, wallet }

enum TxnType {
  expense,
  income,
  transfer,
  refund,
  debtCollection,
  debtPayment,
  loanDisbursement,
  loanRepayment,
  goalContribution,
  goalWithdrawal,
}

enum DebtKind { receivable, payable }

enum LoanDirection { borrowed, lent }

enum RepeatFrequency { once, daily, weekly, monthly, yearly }

enum ReminderLinkType { none, bill, receivable, payable, loan, goal }

enum HouseholdRole { admin, editor, viewer }

class AccountModel {
  final String id;
  final String name;
  final AccountKind kind;
  final String currency;
  final int openingMinor;
  final bool isArchived;
  final bool householdShared;

  const AccountModel({
    required this.id,
    required this.name,
    this.kind = AccountKind.cash,
    this.currency = 'PKR',
    this.openingMinor = 0,
    this.isArchived = false,
    this.householdShared = false,
  });

  AccountModel copyWith({
    String? name,
    AccountKind? kind,
    String? currency,
    int? openingMinor,
    bool? isArchived,
    bool? householdShared,
  }) =>
      AccountModel(
        id: id,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        currency: currency ?? this.currency,
        openingMinor: openingMinor ?? this.openingMinor,
        isArchived: isArchived ?? this.isArchived,
        householdShared: householdShared ?? this.householdShared,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'currency': currency,
        'openingMinor': openingMinor,
        'isArchived': isArchived,
        'householdShared': householdShared,
      };

  factory AccountModel.fromJson(Map<String, dynamic> j) => AccountModel(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Account',
        kind: AccountKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => AccountKind.cash,
        ),
        currency: j['currency'] as String? ?? 'PKR',
        openingMinor: (j['openingMinor'] as num?)?.toInt() ??
            (((j['opening'] as num?) ?? 0) * 100).round(),
        isArchived: j['isArchived'] as bool? ?? false,
        householdShared: j['householdShared'] as bool? ?? false,
      );
}

class TxnSplit {
  final String category;
  final int amountMinor;

  const TxnSplit({required this.category, required this.amountMinor});

  Map<String, dynamic> toJson() => {
        'category': category,
        'amountMinor': amountMinor,
      };

  factory TxnSplit.fromJson(Map<String, dynamic> j) => TxnSplit(
        category: j['category'] as String? ?? 'Other',
        amountMinor: (j['amountMinor'] as num?)?.toInt() ?? 0,
      );
}

class TxnModel {
  final String id;
  final String title;
  final int amountMinor;
  final TxnType type;
  final String accountId;
  final String? toAccountId;
  final String category;
  final String dateIso;
  final String notes;
  final List<String> tags;
  final List<String> attachments;
  final List<TxnSplit> splits;
  final String? linkedDebtId;
  final String? linkedLoanId;
  final String? linkedGoalId;
  final String? linkedRecurringId;
  final String? reversedTxnId;
  final String? clientName;
  final bool isShared;
  final String? createdByMemberId;

  const TxnModel({
    required this.id,
    required this.title,
    required this.amountMinor,
    required this.type,
    required this.accountId,
    this.toAccountId,
    required this.category,
    required this.dateIso,
    this.notes = '',
    this.tags = const [],
    this.attachments = const [],
    this.splits = const [],
    this.linkedDebtId,
    this.linkedLoanId,
    this.linkedGoalId,
    this.linkedRecurringId,
    this.reversedTxnId,
    this.clientName,
    this.isShared = false,
    this.createdByMemberId,
  });

  TxnModel copyWith({
    String? title,
    int? amountMinor,
    TxnType? type,
    String? accountId,
    String? toAccountId,
    String? category,
    String? dateIso,
    String? notes,
    List<String>? tags,
    List<String>? attachments,
    List<TxnSplit>? splits,
    String? linkedDebtId,
    String? linkedLoanId,
    String? linkedGoalId,
    String? linkedRecurringId,
    String? reversedTxnId,
    String? clientName,
    bool? isShared,
    String? createdByMemberId,
  }) =>
      TxnModel(
        id: id,
        title: title ?? this.title,
        amountMinor: amountMinor ?? this.amountMinor,
        type: type ?? this.type,
        accountId: accountId ?? this.accountId,
        toAccountId: toAccountId ?? this.toAccountId,
        category: category ?? this.category,
        dateIso: dateIso ?? this.dateIso,
        notes: notes ?? this.notes,
        tags: tags ?? this.tags,
        attachments: attachments ?? this.attachments,
        splits: splits ?? this.splits,
        linkedDebtId: linkedDebtId ?? this.linkedDebtId,
        linkedLoanId: linkedLoanId ?? this.linkedLoanId,
        linkedGoalId: linkedGoalId ?? this.linkedGoalId,
        linkedRecurringId: linkedRecurringId ?? this.linkedRecurringId,
        reversedTxnId: reversedTxnId ?? this.reversedTxnId,
        clientName: clientName ?? this.clientName,
        isShared: isShared ?? this.isShared,
        createdByMemberId: createdByMemberId ?? this.createdByMemberId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'amountMinor': amountMinor,
        'type': type.name,
        'accountId': accountId,
        'toAccountId': toAccountId,
        'category': category,
        'dateIso': dateIso,
        'notes': notes,
        'tags': tags,
        'attachments': attachments,
        'splits': splits.map((s) => s.toJson()).toList(),
        'linkedDebtId': linkedDebtId,
        'linkedLoanId': linkedLoanId,
        'linkedGoalId': linkedGoalId,
        'linkedRecurringId': linkedRecurringId,
        'reversedTxnId': reversedTxnId,
        'clientName': clientName,
        'isShared': isShared,
        'createdByMemberId': createdByMemberId,
      };

  factory TxnModel.fromJson(Map<String, dynamic> j) => TxnModel(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Transaction',
        amountMinor: (j['amountMinor'] as num?)?.toInt() ??
            (((j['amount'] as num?) ?? 0) * 100).round(),
        type: TxnType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => TxnType.expense,
        ),
        accountId: (j['accountId'] ?? j['acc'] ?? 'cash') as String,
        toAccountId: (j['toAccountId'] ?? j['to']) as String?,
        category: (j['category'] ?? j['cat'] ?? 'Other') as String,
        dateIso: (j['dateIso'] ?? j['date'] ?? DateTime.now().toIso8601String())
            as String,
        notes: j['notes'] as String? ?? '',
        tags: List<String>.from(j['tags'] ?? const []),
        attachments: List<String>.from(j['attachments'] ?? const []),
        splits: (j['splits'] as List? ?? const [])
            .map((e) => TxnSplit.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        linkedDebtId: j['linkedDebtId'] as String?,
        linkedLoanId: j['linkedLoanId'] as String?,
        linkedGoalId: j['linkedGoalId'] as String?,
        linkedRecurringId: j['linkedRecurringId'] as String?,
        reversedTxnId: j['reversedTxnId'] as String?,
        clientName: j['clientName'] as String?,
        isShared: j['isShared'] as bool? ?? false,
        createdByMemberId: j['createdByMemberId'] as String?,
      );
}

class DebtPayment {
  final String id;
  final int amountMinor;
  final String dateIso;
  final String accountId;
  final String note;
  final String txnId;

  const DebtPayment({
    required this.id,
    required this.amountMinor,
    required this.dateIso,
    required this.accountId,
    this.note = '',
    required this.txnId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'amountMinor': amountMinor,
        'dateIso': dateIso,
        'accountId': accountId,
        'note': note,
        'txnId': txnId,
      };

  factory DebtPayment.fromJson(Map<String, dynamic> j) => DebtPayment(
        id: j['id'] as String,
        amountMinor: (j['amountMinor'] as num?)?.toInt() ?? 0,
        dateIso: j['dateIso'] as String? ?? DateTime.now().toIso8601String(),
        accountId: j['accountId'] as String? ?? 'cash',
        note: j['note'] as String? ?? '',
        txnId: j['txnId'] as String? ?? '',
      );
}

class DebtModel {
  final String id;
  final DebtKind kind;
  final String person;
  final int amountMinor;
  final String reason;
  final String issueDateIso;
  final String dueDateIso;
  final String notes;
  final List<String> attachments;
  final List<DebtPayment> payments;

  const DebtModel({
    required this.id,
    required this.kind,
    required this.person,
    required this.amountMinor,
    this.reason = '',
    required this.issueDateIso,
    required this.dueDateIso,
    this.notes = '',
    this.attachments = const [],
    this.payments = const [],
  });

  int get paidMinor => payments.fold<int>(0, (s, p) => s + p.amountMinor);
  int get remainingMinor => (amountMinor - paidMinor).clamp(0, amountMinor);
  bool get isSettled => remainingMinor == 0;

  bool get isOverdue {
    if (isSettled) return false;
    final due = DateTime.tryParse(dueDateIso);
    if (due == null) return false;
    final today = DateTime.now();
    final dueDay = DateTime(due.year, due.month, due.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    return todayDay.isAfter(dueDay);
  }

  String get agingBucket {
    if (isSettled) return 'Settled';
    final due = DateTime.tryParse(dueDateIso);
    if (due == null) return 'Current';
    final diff = DateTime.now().difference(due).inDays;
    if (diff <= 0) return 'Current';
    if (diff <= 30) return '1-30d overdue';
    if (diff <= 60) return '31-60d overdue';
    return '61+d overdue';
  }

  DebtModel copyWith({
    String? person,
    int? amountMinor,
    String? reason,
    String? issueDateIso,
    String? dueDateIso,
    String? notes,
    List<String>? attachments,
    List<DebtPayment>? payments,
  }) =>
      DebtModel(
        id: id,
        kind: kind,
        person: person ?? this.person,
        amountMinor: amountMinor ?? this.amountMinor,
        reason: reason ?? this.reason,
        issueDateIso: issueDateIso ?? this.issueDateIso,
        dueDateIso: dueDateIso ?? this.dueDateIso,
        notes: notes ?? this.notes,
        attachments: attachments ?? this.attachments,
        payments: payments ?? this.payments,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'person': person,
        'amountMinor': amountMinor,
        'reason': reason,
        'issueDateIso': issueDateIso,
        'dueDateIso': dueDateIso,
        'notes': notes,
        'attachments': attachments,
        'payments': payments.map((p) => p.toJson()).toList(),
      };

  factory DebtModel.fromJson(Map<String, dynamic> j) => DebtModel(
        id: j['id'] as String,
        kind: DebtKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => DebtKind.receivable,
        ),
        person: j['person'] as String? ?? 'Unknown',
        amountMinor: (j['amountMinor'] as num?)?.toInt() ?? 0,
        reason: j['reason'] as String? ?? '',
        issueDateIso:
            j['issueDateIso'] as String? ?? DateTime.now().toIso8601String(),
        dueDateIso:
            j['dueDateIso'] as String? ?? DateTime.now().toIso8601String(),
        notes: j['notes'] as String? ?? '',
        attachments: List<String>.from(j['attachments'] ?? const []),
        payments: (j['payments'] as List? ?? const [])
            .map((e) => DebtPayment.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class LoanInstallment {
  final int index;
  final String dueDateIso;
  final int principalMinor;
  final int interestMinor;
  final bool paid;
  final String? paidDateIso;

  const LoanInstallment({
    required this.index,
    required this.dueDateIso,
    required this.principalMinor,
    required this.interestMinor,
    this.paid = false,
    this.paidDateIso,
  });

  int get totalMinor => principalMinor + interestMinor;

  LoanInstallment copyWith({bool? paid, String? paidDateIso}) => LoanInstallment(
        index: index,
        dueDateIso: dueDateIso,
        principalMinor: principalMinor,
        interestMinor: interestMinor,
        paid: paid ?? this.paid,
        paidDateIso: paidDateIso ?? this.paidDateIso,
      );

  Map<String, dynamic> toJson() => {
        'index': index,
        'dueDateIso': dueDateIso,
        'principalMinor': principalMinor,
        'interestMinor': interestMinor,
        'paid': paid,
        'paidDateIso': paidDateIso,
      };

  factory LoanInstallment.fromJson(Map<String, dynamic> j) => LoanInstallment(
        index: (j['index'] as num?)?.toInt() ?? 1,
        dueDateIso:
            j['dueDateIso'] as String? ?? DateTime.now().toIso8601String(),
        principalMinor: (j['principalMinor'] as num?)?.toInt() ?? 0,
        interestMinor: (j['interestMinor'] as num?)?.toInt() ?? 0,
        paid: j['paid'] as bool? ?? false,
        paidDateIso: j['paidDateIso'] as String?,
      );
}

class LoanModel {
  final String id;
  final LoanDirection direction;
  final String counterparty;
  final int principalMinor;
  final double interestRatePercent;
  final String startDateIso;
  final int termMonths;
  final String accountId;
  final List<LoanInstallment> installments;
  final String notes;

  const LoanModel({
    required this.id,
    required this.direction,
    required this.counterparty,
    required this.principalMinor,
    this.interestRatePercent = 0,
    required this.startDateIso,
    required this.termMonths,
    required this.accountId,
    required this.installments,
    this.notes = '',
  });

  int get totalScheduledMinor =>
      installments.fold<int>(0, (s, i) => s + i.totalMinor);
  int get paidPrincipalMinor =>
      installments.where((i) => i.paid).fold<int>(0, (s, i) => s + i.principalMinor);
  int get paidInterestMinor =>
      installments.where((i) => i.paid).fold<int>(0, (s, i) => s + i.interestMinor);
  int get paidTotalMinor => paidPrincipalMinor + paidInterestMinor;
  int get remainingPrincipalMinor =>
      (principalMinor - paidPrincipalMinor).clamp(0, principalMinor);
  int get remainingTotalMinor =>
      (totalScheduledMinor - paidTotalMinor).clamp(0, totalScheduledMinor);

  LoanModel copyWith({List<LoanInstallment>? installments, String? notes}) =>
      LoanModel(
        id: id,
        direction: direction,
        counterparty: counterparty,
        principalMinor: principalMinor,
        interestRatePercent: interestRatePercent,
        startDateIso: startDateIso,
        termMonths: termMonths,
        accountId: accountId,
        installments: installments ?? this.installments,
        notes: notes ?? this.notes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'direction': direction.name,
        'counterparty': counterparty,
        'principalMinor': principalMinor,
        'interestRatePercent': interestRatePercent,
        'startDateIso': startDateIso,
        'termMonths': termMonths,
        'accountId': accountId,
        'installments': installments.map((i) => i.toJson()).toList(),
        'notes': notes,
      };

  factory LoanModel.fromJson(Map<String, dynamic> j) => LoanModel(
        id: j['id'] as String,
        direction: LoanDirection.values.firstWhere(
          (e) => e.name == j['direction'],
          orElse: () => LoanDirection.borrowed,
        ),
        counterparty: j['counterparty'] as String? ?? 'Lender',
        principalMinor: (j['principalMinor'] as num?)?.toInt() ?? 0,
        interestRatePercent: (j['interestRatePercent'] as num?)?.toDouble() ?? 0,
        startDateIso:
            j['startDateIso'] as String? ?? DateTime.now().toIso8601String(),
        termMonths: (j['termMonths'] as num?)?.toInt() ?? 1,
        accountId: j['accountId'] as String? ?? 'cash',
        installments: (j['installments'] as List? ?? const [])
            .map((e) =>
                LoanInstallment.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        notes: j['notes'] as String? ?? '',
      );
}

class RecurringModel {
  final String id;
  final String title;
  final TxnType type;
  final int amountMinor;
  final String category;
  final String accountId;
  final RepeatFrequency frequency;
  final String nextDueDateIso;
  final String? lastPostedPeriod;
  final bool active;

  const RecurringModel({
    required this.id,
    required this.title,
    required this.type,
    required this.amountMinor,
    required this.category,
    required this.accountId,
    required this.frequency,
    required this.nextDueDateIso,
    this.lastPostedPeriod,
    this.active = true,
  });

  RecurringModel copyWith({
    String? title,
    TxnType? type,
    int? amountMinor,
    String? category,
    String? accountId,
    RepeatFrequency? frequency,
    String? nextDueDateIso,
    String? lastPostedPeriod,
    bool? active,
  }) =>
      RecurringModel(
        id: id,
        title: title ?? this.title,
        type: type ?? this.type,
        amountMinor: amountMinor ?? this.amountMinor,
        category: category ?? this.category,
        accountId: accountId ?? this.accountId,
        frequency: frequency ?? this.frequency,
        nextDueDateIso: nextDueDateIso ?? this.nextDueDateIso,
        lastPostedPeriod: lastPostedPeriod ?? this.lastPostedPeriod,
        active: active ?? this.active,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type.name,
        'amountMinor': amountMinor,
        'category': category,
        'accountId': accountId,
        'frequency': frequency.name,
        'nextDueDateIso': nextDueDateIso,
        'lastPostedPeriod': lastPostedPeriod,
        'active': active,
      };

  factory RecurringModel.fromJson(Map<String, dynamic> j) => RecurringModel(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Recurring',
        type: TxnType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => TxnType.expense,
        ),
        amountMinor: (j['amountMinor'] as num?)?.toInt() ?? 0,
        category: j['category'] as String? ?? 'Bills',
        accountId: j['accountId'] as String? ?? 'cash',
        frequency: RepeatFrequency.values.firstWhere(
          (e) => e.name == j['frequency'],
          orElse: () => RepeatFrequency.monthly,
        ),
        nextDueDateIso:
            j['nextDueDateIso'] as String? ?? DateTime.now().toIso8601String(),
        lastPostedPeriod: j['lastPostedPeriod'] as String?,
        active: j['active'] as bool? ?? true,
      );
}

class GoalModel {
  final String id;
  final String name;
  final int targetMinor;
  final int savedMinor;
  final String? targetDateIso;
  final String? linkedAccountId;
  final List<DebtPayment> contributions;

  const GoalModel({
    required this.id,
    required this.name,
    required this.targetMinor,
    this.savedMinor = 0,
    this.targetDateIso,
    this.linkedAccountId,
    this.contributions = const [],
  });

  double get progress =>
      targetMinor <= 0 ? 0 : (savedMinor / targetMinor).clamp(0.0, 1.0);
  int get remainingMinor => (targetMinor - savedMinor).clamp(0, targetMinor);

  int? get estimatedMonthlyNeededMinor {
    if (remainingMinor == 0) return 0;
    final target =
        targetDateIso == null ? null : DateTime.tryParse(targetDateIso!);
    if (target == null) return null;
    final now = DateTime.now();
    final months = ((target.year - now.year) * 12 + (target.month - now.month))
        .clamp(1, 600);
    return (remainingMinor / months).ceil();
  }

  GoalModel copyWith({
    String? name,
    int? targetMinor,
    int? savedMinor,
    String? targetDateIso,
    String? linkedAccountId,
    List<DebtPayment>? contributions,
  }) =>
      GoalModel(
        id: id,
        name: name ?? this.name,
        targetMinor: targetMinor ?? this.targetMinor,
        savedMinor: savedMinor ?? this.savedMinor,
        targetDateIso: targetDateIso ?? this.targetDateIso,
        linkedAccountId: linkedAccountId ?? this.linkedAccountId,
        contributions: contributions ?? this.contributions,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetMinor': targetMinor,
        'savedMinor': savedMinor,
        'targetDateIso': targetDateIso,
        'linkedAccountId': linkedAccountId,
        'contributions': contributions.map((c) => c.toJson()).toList(),
      };

  factory GoalModel.fromJson(Map<String, dynamic> j) => GoalModel(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Goal',
        targetMinor: (j['targetMinor'] as num?)?.toInt() ?? 0,
        savedMinor: (j['savedMinor'] as num?)?.toInt() ?? 0,
        targetDateIso: j['targetDateIso'] as String?,
        linkedAccountId: j['linkedAccountId'] as String?,
        contributions: (j['contributions'] as List? ?? const [])
            .map((e) => DebtPayment.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class BudgetModel {
  final String category;
  final int limitMinor;
  final bool rolloverEnabled;
  final int rolloverMinor;
  final String? lastRolloverMonth;

  const BudgetModel({
    required this.category,
    required this.limitMinor,
    this.rolloverEnabled = false,
    this.rolloverMinor = 0,
    this.lastRolloverMonth,
  });

  int get effectiveLimitMinor => limitMinor + (rolloverEnabled ? rolloverMinor : 0);

  BudgetModel copyWith({
    int? limitMinor,
    bool? rolloverEnabled,
    int? rolloverMinor,
    String? lastRolloverMonth,
  }) =>
      BudgetModel(
        category: category,
        limitMinor: limitMinor ?? this.limitMinor,
        rolloverEnabled: rolloverEnabled ?? this.rolloverEnabled,
        rolloverMinor: rolloverMinor ?? this.rolloverMinor,
        lastRolloverMonth: lastRolloverMonth ?? this.lastRolloverMonth,
      );

  Map<String, dynamic> toJson() => {
        'category': category,
        'limitMinor': limitMinor,
        'rolloverEnabled': rolloverEnabled,
        'rolloverMinor': rolloverMinor,
        'lastRolloverMonth': lastRolloverMonth,
      };

  factory BudgetModel.fromJson(Map<String, dynamic> j) => BudgetModel(
        category: j['category'] as String? ?? 'Other',
        limitMinor: (j['limitMinor'] as num?)?.toInt() ?? 0,
        rolloverEnabled: j['rolloverEnabled'] as bool? ?? false,
        rolloverMinor: (j['rolloverMinor'] as num?)?.toInt() ?? 0,
        lastRolloverMonth: j['lastRolloverMonth'] as String?,
      );
}

class ReminderModel {
  final String id;
  final String title;
  final String body;
  final String scheduledAtIso;
  final RepeatFrequency repeat;
  final List<int> preAlertsMinutes;
  final bool done;
  final String? snoozedUntilIso;
  final ReminderLinkType linkedType;
  final String? linkedId;
  final List<int> notificationIds;

  const ReminderModel({
    required this.id,
    required this.title,
    this.body = '',
    required this.scheduledAtIso,
    this.repeat = RepeatFrequency.once,
    this.preAlertsMinutes = const [],
    this.done = false,
    this.snoozedUntilIso,
    this.linkedType = ReminderLinkType.none,
    this.linkedId,
    this.notificationIds = const [],
  });

  DateTime get effectiveDateTime {
    final snoozed =
        snoozedUntilIso == null ? null : DateTime.tryParse(snoozedUntilIso!);
    if (snoozed != null) return snoozed;
    return DateTime.tryParse(scheduledAtIso) ?? DateTime.now();
  }

  ReminderModel copyWith({
    String? title,
    String? body,
    String? scheduledAtIso,
    RepeatFrequency? repeat,
    List<int>? preAlertsMinutes,
    bool? done,
    String? snoozedUntilIso,
    bool clearSnooze = false,
    ReminderLinkType? linkedType,
    String? linkedId,
    List<int>? notificationIds,
  }) =>
      ReminderModel(
        id: id,
        title: title ?? this.title,
        body: body ?? this.body,
        scheduledAtIso: scheduledAtIso ?? this.scheduledAtIso,
        repeat: repeat ?? this.repeat,
        preAlertsMinutes: preAlertsMinutes ?? this.preAlertsMinutes,
        done: done ?? this.done,
        snoozedUntilIso:
            clearSnooze ? null : (snoozedUntilIso ?? this.snoozedUntilIso),
        linkedType: linkedType ?? this.linkedType,
        linkedId: linkedId ?? this.linkedId,
        notificationIds: notificationIds ?? this.notificationIds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'scheduledAtIso': scheduledAtIso,
        'repeat': repeat.name,
        'preAlertsMinutes': preAlertsMinutes,
        'done': done,
        'snoozedUntilIso': snoozedUntilIso,
        'linkedType': linkedType.name,
        'linkedId': linkedId,
        'notificationIds': notificationIds,
      };

  factory ReminderModel.fromJson(Map<String, dynamic> j) => ReminderModel(
        id: j['id'] as String,
        title: j['title'] as String? ?? 'Reminder',
        body: j['body'] as String? ?? '',
        scheduledAtIso:
            j['scheduledAtIso'] as String? ?? DateTime.now().toIso8601String(),
        repeat: RepeatFrequency.values.firstWhere(
          (e) => e.name == j['repeat'],
          orElse: () => RepeatFrequency.once,
        ),
        preAlertsMinutes:
            List<int>.from((j['preAlertsMinutes'] as List? ?? const []).map((e) => (e as num).toInt())),
        done: j['done'] as bool? ?? false,
        snoozedUntilIso: j['snoozedUntilIso'] as String?,
        linkedType: ReminderLinkType.values.firstWhere(
          (e) => e.name == j['linkedType'],
          orElse: () => ReminderLinkType.none,
        ),
        linkedId: j['linkedId'] as String?,
        notificationIds:
            List<int>.from((j['notificationIds'] as List? ?? const []).map((e) => (e as num).toInt())),
      );
}

class CategorizationRule {
  final String id;
  final String keyword;
  final String category;
  final TxnType type;

  const CategorizationRule({
    required this.id,
    required this.keyword,
    required this.category,
    this.type = TxnType.expense,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'keyword': keyword,
        'category': category,
        'type': type.name,
      };

  factory CategorizationRule.fromJson(Map<String, dynamic> j) =>
      CategorizationRule(
        id: j['id'] as String,
        keyword: j['keyword'] as String? ?? '',
        category: j['category'] as String? ?? 'Other',
        type: TxnType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => TxnType.expense,
        ),
      );
}

class HouseholdMember {
  final String id;
  final String name;
  final HouseholdRole role;

  const HouseholdMember({
    required this.id,
    required this.name,
    this.role = HouseholdRole.editor,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role.name,
      };

  factory HouseholdMember.fromJson(Map<String, dynamic> j) => HouseholdMember(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Member',
        role: HouseholdRole.values.firstWhere(
          (e) => e.name == j['role'],
          orElse: () => HouseholdRole.editor,
        ),
      );
}

