import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/screens/shell.dart';

Duration _d(int v) => Duration(milliseconds: v);

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final controller = PageController();
  int page = 0;

  // title, subtitle, background, demo rows (icon, name, value)
  static const pages = [
    (
      'All your money,\none clear view',
      'Cash, bank and wallet accounts together with a live total.',
      Color(0xFFE9EEFF),
      [('💵', 'Cash', 'Rs 8,500'), ('🏦', 'Bank', 'Rs 64,200'), ('📱', 'Wallet', 'Rs 3,150')],
    ),
    (
      'Add a spend\nin seconds',
      'Type a short note and the category is picked for you.',
      Color(0xFFFFF0E0),
      [('🍔', 'Chai', '- Rs 120'), ('🛵', 'Petrol', '- Rs 900'), ('💡', 'Bijli bill', '- Rs 6,400')],
    ),
    (
      'Plan ahead,\nworry less',
      'Set budgets, save for goals and keep track of udhaar.',
      Color(0xFFE3F5EA),
      [('🎯', 'New phone', '60%'), ('🤝', 'Ali se lene', 'Rs 2,000'), ('🧾', 'Internet', 'Due')],
    ),
  ];

  void finish() {
    GetStorage().write('seenOnboarding', true);
    Get.off(() => const Shell(), transition: Transition.fadeIn);
  }

  void move(int to) =>
      controller.animateToPage(to, duration: _d(450), curve: Curves.easeInOutCubic);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget demoCard((String, String, String) row, int i) => Container(
        width: 280.w,
        margin: EdgeInsets.symmetric(vertical: 7.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: const [
            BoxShadow(color: Color(0x14000000), blurRadius: 24, offset: Offset(0, 10)),
          ],
        ),
        child: Row(children: [
          Text(row.$1, style: ts(24)),
          SizedBox(width: 12.w),
          Expanded(child: Text(row.$2, style: ts(15, FontWeight.w600))),
          Text(row.$3, style: ts(15, FontWeight.w800)),
        ]),
      )
          .animate(delay: _d(150 + i * 140))
          .fadeIn(duration: _d(400))
          .slideY(begin: .5, end: 0, curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: EdgeInsets.all(20.r),
                child: Column(children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Visibility(
                      visible: page < 2,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: TextButton(
                          onPressed: finish,
                          child: Text('Skip', style: ts(15, FontWeight.w600, muted))),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: controller,
                      itemCount: pages.length,
                      onPageChanged: (i) => setState(() => page = i),
                      itemBuilder: (_, i) {
                        final (title, subtitle, color, rows) = pages[i];
                        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(16.r),
                              decoration: BoxDecoration(
                                  color: color, borderRadius: BorderRadius.circular(32.r)),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(children: [
                                  for (var j = 0; j < rows.length; j++) demoCard(rows[j], j),
                                ]),
                              ),
                            ),
                          ),
                          SizedBox(height: 28.h),
                          Text(title, style: ts(32, FontWeight.w900))
                              .animate()
                              .fadeIn(duration: _d(500))
                              .slideX(begin: .1, end: 0),
                          SizedBox(height: 10.h),
                          Text(subtitle, style: ts(16, FontWeight.w400, muted)),
                        ]);
                      },
                    ),
                  ),
                  SizedBox(height: 24.h),
                  SmoothPageIndicator(
                    controller: controller,
                    count: pages.length,
                    effect: const ExpandingDotsEffect(
                        activeDotColor: ink, dotColor: soft, dotHeight: 8, dotWidth: 8),
                  ),
                  SizedBox(height: 20.h),
                  Row(children: [
                    if (page > 0)
                      TextButton(
                          onPressed: () => move(page - 1),
                          child: Text('Back', style: ts(15, FontWeight.w700))),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: ink,
                          minimumSize: Size(150.w, 52.h),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r))),
                      onPressed: () => page == 2 ? finish() : move(page + 1),
                      child: Text(page == 2 ? 'Get started' : 'Next'),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}

