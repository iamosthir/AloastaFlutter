import 'package:flutter/widgets.dart';

class SplashFade extends StatelessWidget {
  const SplashFade({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }
}
