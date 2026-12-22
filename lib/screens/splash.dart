import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/screens/onboarding.dart';
import 'package:expense_tracker/screens/shell.dart';

Duration _d(int v) => Duration(milliseconds: v);

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    Future.delayed(_d(2400), () {
      if (!mounted) return;
      final seen = GetStorage().read('seenOnboarding') == true;
      Get.off(() => seen ? const Shell() : const Onboarding(),
          transition: Transition.fadeIn, duration: _d(500));
    });
  }

  // Logo ki ek bar, neeche se ubharti hai
  Widget bar(double height, int delay, Color color) => Container(
        width: 12.w,
        height: height.h,
        margin: EdgeInsets.symmetric(horizontal: 3.w),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      ).animate(delay: _d(delay)).scaleY(
          begin: 0, end: 1, alignment: Alignment.bottomCenter,
          duration: _d(600), curve: Curves.easeOutBack);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 104.r,
              height: 104.r,
              padding: EdgeInsets.only(bottom: 24.r),
              decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(30.r)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  bar(24, 500, Colors.white),
                  bar(38, 650, Colors.white),
                  bar(54, 800, blue),
                ],
              ),
            )
                .animate()
                .fadeIn(duration: _d(500))
                .scale(begin: const Offset(.6, .6), duration: _d(700), curve: Curves.easeOutBack)
                .shimmer(delay: _d(1500), duration: _d(700)),
            SizedBox(height: 20.h),
            Text('Kharcha', style: ts(32, FontWeight.w900))
                .animate(delay: _d(1000))
                .fadeIn(duration: _d(500))
                .slideY(begin: .4, end: 0, curve: Curves.easeOut),
          ]),
        ),
      );
}

