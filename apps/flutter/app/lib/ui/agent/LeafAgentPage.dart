import 'package:flutter/material.dart';

import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentPage extends StatelessWidget {
  const LeafAgentPage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  static Future<void> open(BuildContext context, String title, Widget child) =>
      Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          transitionDuration: LeafPrototypeTokens.motion250,
          reverseTransitionDuration: LeafPrototypeTokens.motion200,
          pageBuilder: (_, __, ___) =>
              LeafAgentPage(title: title, child: child),
          transitionsBuilder: (_, animation, __, child) => AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (_, child) {
              final value = LeafPrototypeTokens.motionCurve.transform(
                animation.value,
              );
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(15 * (1 - value), 0),
                  child: child,
                ),
              );
            },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: LeafPrototypeTokens.surface,
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            child: Row(
              spacing: 5,
              children: [
                LeafTap(
                  label: '返回',
                  scale: true,
                  onTap: () => Navigator.pop(context),
                  child: Padding(
                    padding: const EdgeInsets.all(17.5),
                    child: leafIcon('arrow_back_2-fill', size: 15),
                  ),
                ),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    ),
  );
}
