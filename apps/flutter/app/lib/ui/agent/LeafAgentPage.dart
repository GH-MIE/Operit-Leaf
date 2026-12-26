import 'package:flutter/material.dart';

import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentPage extends StatelessWidget {
  const LeafAgentPage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  static Future<void> open(BuildContext context, String title, Widget child) =>
      Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: LeafStyle.motion250,
          reverseTransitionDuration: LeafStyle.motion200,
          pageBuilder: (_, __, ___) =>
              LeafAgentPage(title: title, child: child),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(begin: const Offset(0.05, 0), end: Offset.zero)
                  .animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: LeafStyle.motionCurve,
                    ),
                  ),
              child: child,
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LeafStyle.surface,
    body: Column(
      children: [
        LeafHeader(title: title, onBack: () => Navigator.pop(context)),
        (child).expanded(),
      ],
    ).safe(),
  );
}
