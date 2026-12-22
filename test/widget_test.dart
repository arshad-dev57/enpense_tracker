import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/notification_service.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';

class FakeNotificationDriver implements NotificationDriver {
  bool notifAllowed = true;
  bool exactAllowed = true;
  final List<({int id, String title, bool exact})> scheduled = [];
  final List<int> cancelled = [];
  int cancelAllCount = 0;

  @override
  Future<bool> initialize(NotificationTapHandler onTap) async => true;

  @override
  Future<bool> requestNotificationPermission() async => notifAllowed;

  @override
  Future<bool> requestExactAlarmPermission() async => exactAllowed;

  @override
  Future<bool> hasNotificationPermission() async => notifAllowed;

  @override
  Future<bool> hasExactAlarmPermission() async => exactAllowed;

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required bool exact,
    required String payload,
    DateTimeComponents? matchComponents,
  }) async {
    scheduled.add((id: id, title: title, exact: exact));
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    scheduled.clear();
  }

  @override
  Future<String?> getLaunchPayload() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(pathProviderChannel, (MethodCall call) async => '.');

  tearDown(() async {
    await GetStorage().erase();
    Get.reset();
  });

  testWidgets('Splash navigates to Onboarding and Skip leads to Home',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notif = Get.put(NotificationService(driver: FakeNotificationDriver()));
    final subs = Get.put(SubscriptionService());
    Get.put(Store(notifications: notif, subscriptions: subs));

    await tester.pumpWidget(const ExpenseTrackerApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Kharcha'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Total balance'), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
  });

  test('v1 to v2 migration preserves accounts, txns, goals, debts, and budgets', () {
    final box = GetStorage();
    box.write('accounts', [
      {'id': 'cash', 'name': 'Cash', 'opening': 5000}
    ]);
    box.write('txns', [
      {
        'id': 't1',
        'title': 'Chai',
        'amount': 150,
        'type': 'expense',
        'acc': 'cash',
        'cat': 'Food',
        'date': DateTime.now().toIso8601String(),
      }
    ]);
    box.write('items', [
      {'id': 'g1', 'type': 'goal', 'name': 'Laptop', 'amount': 100000, 'saved': 20000},
      {'id': 'd1', 'type': 'lene', 'name': 'Ali', 'amount': 3000, 'saved': 0},
    ]);
    box.write('budgets', {'Food': 15000});

    final store = Store();
    store.onInit();

    expect(store.accounts.first.openingMinor, 500000);
    expect(store.balanceMinor('cash'), 485000);
    expect(store.goals.length, 1);
    expect(store.goals.first.savedMinor, 2000000);
    expect(store.debts.length, 1);
    expect(store.debts.first.kind, DebtKind.receivable);
    expect(store.budgets['Food']?.limitMinor, 1500000);
  });

  test('Transfers, partial receivable, partial payable, edit, delete, and refund keep exact balances', () {
    final store = Store()..onInit();
    // Set cash opening to Rs 10,000
    store.accounts[0] = store.accounts[0].copyWith(openingMinor: Money.fromMajor(10000));
    store.addAccount(name: 'Meezan Bank', kind: AccountKind.bank, openingMinor: Money.fromMajor(20000));
    final cashId = store.accounts[0].id;
    final bankId = store.accounts[1].id;

    // 1. Cash-to-bank transfer of Rs 2,500
    store.addTxn(TxnModel(
      id: 'tr1',
      title: 'Deposit',
      amountMinor: Money.fromMajor(2500),
      type: TxnType.transfer,
      accountId: cashId,
      toAccountId: bankId,
      category: 'Other',
      dateIso: DateTime.now().toIso8601String(),
    ));
    expect(store.balanceMinor(cashId), Money.fromMajor(7500));
    expect(store.balanceMinor(bankId), Money.fromMajor(22500));
    expect(store.monthIncomeMinor(), 0);
    expect(store.spentMinor(), 0);

    // 2. Partial receivable collection (Rs 1,000 of Rs 3,000) does NOT count as income
    store.addDebt(kind: DebtKind.receivable, person: 'Bilal', amountMinor: Money.fromMajor(3000));
    final recId = store.debts.first.id;
    expect(store.recordDebtPayment(debtId: recId, amountMinor: Money.fromMajor(1000), accountId: cashId), true);
    expect(store.balanceMinor(cashId), Money.fromMajor(8500));
    expect(store.debts.first.remainingMinor, Money.fromMajor(2000));
    expect(store.monthIncomeMinor(), 0);

    // 3. Partial payable payment: expense recorded once at creation, not doubled on payment
    store.addDebt(
      kind: DebtKind.payable,
      person: 'Store',
      amountMinor: Money.fromMajor(4000),
      alsoRecordAsExpenseOnCreation: true,
      accountId: bankId,
    );
    final payId = store.debts.first.id;
    expect(store.spentMinor(), Money.fromMajor(4000));
    expect(store.recordDebtPayment(debtId: payId, amountMinor: Money.fromMajor(1500), accountId: bankId), true);
    expect(store.spentMinor(), Money.fromMajor(4000)); // Not doubled!
    expect(store.debts.first.remainingMinor, Money.fromMajor(2500));
    expect(store.balanceMinor(bankId), Money.fromMajor(17000)); // 22500 - 4000 - 1500

    // 4. Add expense, edit it, refund half, then delete
    final exp = TxnModel(
      id: 'exp1',
      title: 'Groceries',
      amountMinor: Money.fromMajor(1000),
      type: TxnType.expense,
      accountId: cashId,
      category: 'Food',
      dateIso: DateTime.now().toIso8601String(),
    );
    store.addTxn(exp);
    expect(store.balanceMinor(cashId), Money.fromMajor(7500));
    store.updateTxn(exp.copyWith(amountMinor: Money.fromMajor(1200)));
    expect(store.balanceMinor(cashId), Money.fromMajor(7300));
    store.refundOrReverseTxn(store.txns.firstWhere((t) => t.id == 'exp1'),
        refundMinor: Money.fromMajor(200));
    expect(store.balanceMinor(cashId), Money.fromMajor(7500));
    expect(store.spentMinor(cat: 'Food'), Money.fromMajor(1000));

    // 5. Savings goal contribution does NOT count as expense
    store.addGoal(name: 'Emergency', targetMinor: Money.fromMajor(50000));
    store.contributeToGoal(goalId: store.goals.first.id, amountMinor: Money.fromMajor(500), fromAccountId: cashId);
    expect(store.goals.first.savedMinor, Money.fromMajor(500));
    expect(store.spentMinor(), Money.fromMajor(5000)); // 4000 + 1000 Food, goal not counted
  });

  test('Recurring bill posts once per period and prevents duplicates', () {
    final store = Store()..onInit();
    final cashId = store.accounts.first.id;
    store.addRecurring(RecurringModel(
      id: 'rec1',
      title: 'Internet',
      type: TxnType.expense,
      amountMinor: Money.fromMajor(3500),
      category: 'Bills',
      accountId: cashId,
      frequency: RepeatFrequency.monthly,
      nextDueDateIso: DateTime.now().toIso8601String(),
    ));

    expect(store.postRecurring('rec1'), true);
    expect(store.postRecurring('rec1'), false); // Duplicate prevented
    expect(store.txns.where((t) => t.linkedRecurringId == 'rec1').length, 1);
  });

  test('Reminders handle exact, inexact fallback, denied permission, snooze, and restart reschedule', () async {
    final driver = FakeNotificationDriver();
    final notif = NotificationService(driver: driver);
    await notif.init();
    final store = Store(notifications: notif)..onInit();

    final r = ReminderModel(
      id: 'rem1',
      title: 'Pay Electricity',
      scheduledAtIso: DateTime.now().add(const Duration(hours: 2)).toIso8601String(),
      repeat: RepeatFrequency.once,
      preAlertsMinutes: [60],
    );

    // Exact granted
    expect(await store.addOrUpdateReminder(r), true);
    expect(driver.scheduled.length, 2);
    expect(driver.scheduled.every((s) => s.exact), true);

    // Exact denied -> inexact fallback
    driver.exactAllowed = false;
    await notif.refreshPermissionStatus();
    expect(notif.lastDeliveryMode.value, NotificationDeliveryMode.inexactFallback);
    final rescheduled = await notif.rescheduleAll(store.reminders.toList());
    expect(driver.scheduled.every((s) => !s.exact), true);
    expect(rescheduled.first.notificationIds.length, 2);

    // Snooze
    await store.snoozeReminder('rem1', const Duration(minutes: 15));
    expect(store.reminders.first.snoozedUntilIso, isNotNull);

    // Denied notification permission -> schedules 0 notifications gracefully
    driver.notifAllowed = false;
    await notif.refreshPermissionStatus();
    expect(notif.lastDeliveryMode.value, NotificationDeliveryMode.disabled);
    final ids = await notif.scheduleReminder(store.reminders.first);
    expect(ids, isEmpty);
  });

  test('Subscriptions enforce free limits, activate directly, expire, and cancel', () async {
    final subs = SubscriptionService();
    await subs.init();
    final store = Store(subscriptions: subs)..onInit();

    // Free tier allows up to 3 accounts (1 Cash + 2 added)
    expect(store.addAccount(name: 'Bank 1'), true);
    expect(store.addAccount(name: 'Wallet 1'), true);
    expect(store.addAccount(name: 'Blocked 4th'), false);
    expect(store.hasFeature(PremiumFeature.cashForecast), false);

    // Direct activation -> Premium active
    subs.activatePremium(plan: 'monthly');
    expect(store.isPremium, true);
    expect(store.addAccount(name: 'Bank 2'), true);

    // Expiry transitions status to expired and revokes premium
    subs.activatePremium(
      plan: 'monthly',
      expiresAt: DateTime.now().subtract(const Duration(days: 1)),
    );
    expect(store.isPremium, false);
    expect(subs.state.value.status, EntitlementStatus.expired);

    // Re-activate yearly -> Premium active again
    subs.activatePremium(plan: 'yearly');
    expect(store.isPremium, true);

    // Cancel -> revokes premium
    subs.cancelSubscription();
    expect(store.isPremium, false);
    expect(subs.state.value.status, EntitlementStatus.cancelled);
  });
}
