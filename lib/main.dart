import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/screens/premium_screen.dart';
import 'package:expense_tracker/screens/settings_screen.dart';
import 'package:expense_tracker/screens/splash.dart';
import 'package:expense_tracker/services/notification_service.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();

  final notif = Get.put(NotificationService());
  final subs = Get.put(SubscriptionService());
  await subs.init();
  final store = Get.put(Store(notifications: notif, subscriptions: subs));
  await notif.init(onTap: (_) {
    store.tab.value = 4; // Navigate to Alerts/Reminders tab
  });
  if (store.reminders.isNotEmpty) {
    final updated = await notif.rescheduleAll(store.reminders.toList());
    store.reminders.assignAll(updated);
  }

  runApp(const ExpenseTrackerApp());
}

class ExpenseTrackerApp extends StatelessWidget {
  const ExpenseTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: blue,
          scaffoldBackgroundColor: Colors.white,
        ),
        getPages: [
          GetPage(name: '/premium', page: () => const PremiumScreen()),
          GetPage(name: '/settings', page: () => const SettingsScreen()),
        ],
        home: const Splash(),
      ),
    );
  }
}
