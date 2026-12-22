import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

enum EntitlementStatus {
  free,
  active,
  expired,
  cancelled,
}

enum PremiumFeature {
  unlimitedAccounts,
  unlimitedReminders,
  unlimitedBudgets,
  unlimitedGoals,
  advancedRepeatingReminders,
  cashForecast,
  advancedAnalyticsAndExports,
  householdWorkspace,
  csvImportAndReconciliation,
  receiptOcr,
  autoCategorizationRules,
  aiAssistant,
  multiCurrency,
  clientIncomeTracking,
}

class FreeTierLimits {
  static const int maxAccounts = 3;
  static const int maxActiveReminders = 5;
  static const int maxBudgets = 3;
  static const int maxGoals = 2;
}

class EntitlementState {
  final EntitlementStatus status;
  final String? productId;
  final String? expiresAtIso;
  final String? lastSyncedAtIso;
  final String source;

  const EntitlementState({
    this.status = EntitlementStatus.free,
    this.productId,
    this.expiresAtIso,
    this.lastSyncedAtIso,
    this.source = 'none',
  });

  bool get isPremium {
    if (status != EntitlementStatus.active) return false;
    if (expiresAtIso == null) return true;
    final exp = DateTime.tryParse(expiresAtIso!);
    if (exp == null) return false;
    return exp.isAfter(DateTime.now());
  }

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'productId': productId,
        'expiresAtIso': expiresAtIso,
        'lastSyncedAtIso': lastSyncedAtIso,
        'source': source,
      };

  factory EntitlementState.fromJson(Map<String, dynamic> j) => EntitlementState(
        status: EntitlementStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => EntitlementStatus.free,
        ),
        productId: j['productId'] as String?,
        expiresAtIso: j['expiresAtIso'] as String?,
        lastSyncedAtIso: j['lastSyncedAtIso'] as String?,
        source: j['source'] as String? ?? 'none',
      );
}

class SubscriptionService extends GetxService {
  static const String monthlyProductId = 'kharcha_premium_monthly';
  static const String yearlyProductId = 'kharcha_premium_yearly';
  static const String _storageKey = 'entitlement_v2';

  final box = GetStorage();
  final state = const EntitlementState().obs;
  final lastMessage = ''.obs;

  bool get isPremium {
    evaluateExpiry();
    return state.value.isPremium;
  }

  Future<void> init() async {
    final raw = box.read(_storageKey);
    if (raw is Map) {
      state.value = EntitlementState.fromJson(Map<String, dynamic>.from(raw));
    }
    evaluateExpiry();
  }

  void evaluateExpiry() {
    final cur = state.value;
    if (cur.status == EntitlementStatus.active && cur.expiresAtIso != null) {
      final exp = DateTime.tryParse(cur.expiresAtIso!);
      if (exp != null && !exp.isAfter(DateTime.now())) {
        _persist(EntitlementState(
          status: EntitlementStatus.expired,
          productId: cur.productId,
          expiresAtIso: cur.expiresAtIso,
          lastSyncedAtIso: DateTime.now().toIso8601String(),
          source: cur.source,
        ));
      }
    }
  }

  /// Directly activates Premium without payment/store billing.
  void activatePremium({String plan = 'yearly', DateTime? expiresAt}) {
    final isYearly = plan == 'yearly';
    final exp = expiresAt ??
        DateTime.now().add(Duration(days: isYearly ? 365 : 30));
    _persist(EntitlementState(
      status: EntitlementStatus.active,
      productId: isYearly ? yearlyProductId : monthlyProductId,
      expiresAtIso: exp.toIso8601String(),
      lastSyncedAtIso: DateTime.now().toIso8601String(),
      source: 'direct',
    ));
    evaluateExpiry();
    lastMessage.value =
        isPremium ? 'Premium activated (${isYearly ? 'Yearly' : 'Monthly'}).' : 'Plan expired.';
  }

  void cancelSubscription() {
    final cur = state.value;
    _persist(EntitlementState(
      status: EntitlementStatus.cancelled,
      productId: cur.productId,
      expiresAtIso: cur.expiresAtIso,
      lastSyncedAtIso: DateTime.now().toIso8601String(),
      source: cur.source,
    ));
    lastMessage.value = 'Subscription cancelled.';
  }

  void _persist(EntitlementState next) {
    state.value = next;
    box.write(_storageKey, next.toJson());
  }
}
