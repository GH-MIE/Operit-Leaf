import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeDrawer extends StatelessWidget {
  const LeafPrototypeDrawer({
    super.key,
    this.onSettingsTap,
    this.onPluginsTap,
    this.onSessionTap,
  });

  final VoidCallback? onSettingsTap;
  final VoidCallback? onPluginsTap;
  final VoidCallback? onSessionTap;

  static double widthFor(double screenWidth) {
    final vw = screenWidth * LeafPrototypeTokens.drawerWidthVwRatio;
    return vw < LeafPrototypeTokens.drawerWidthMax
        ? vw
        : LeafPrototypeTokens.drawerWidthMax;
  }

  @override
  Widget build(BuildContext context) {
    final width = widthFor(MediaQuery.sizeOf(context).width);
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: width,
        height: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(LeafPrototypeTokens.drawerRadius),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(LeafPrototypeTokens.drawerPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '其他',
                      style: TextStyle(
                        color: const Color(0xFF767676),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildSession(),
                  const Spacer(),
                  _buildFooterItem(
                    icon: Icons.extension_outlined,
                    label: '插件',
                    onTap: onPluginsTap,
                  ),
                  _buildFooterItem(
                    icon: Icons.settings_outlined,
                    label: '设置',
                    onTap: onSettingsTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSession() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.pillRadius),
        onTap: onSessionTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(LeafPrototypeTokens.pillRadius),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.chat_bubble_outline,
                size: 20,
                color: Colors.white,
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  '限流测试',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: LeafPrototypeTokens.captionSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooterItem({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.cardRadius),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            children: <Widget>[
              const SizedBox(width: 10),
              Icon(icon, size: 20, color: Colors.black),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: LeafPrototypeTokens.captionSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeafPrototypeDrawerHost extends StatelessWidget {
  const LeafPrototypeDrawerHost({
    super.key,
    required this.child,
    required this.drawerOpen,
    this.onDrawerToggle,
    this.onSettingsTap,
    this.onPluginsTap,
    this.onSessionTap,
  });

  final Widget child;
  final bool drawerOpen;
  final VoidCallback? onDrawerToggle;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onPluginsTap;
  final VoidCallback? onSessionTap;

  @override
  Widget build(BuildContext context) {
    final drawer = LeafPrototypeDrawer(
      onSettingsTap: onSettingsTap,
      onPluginsTap: onPluginsTap,
      onSessionTap: onSessionTap,
    );
    return Stack(
      children: <Widget>[
        child,
        AnimatedOpacity(
          opacity: drawerOpen ? LeafPrototypeTokens.scrimOpacity : 0,
          duration: LeafPrototypeTokens.motionFast,
          curve: Curves.easeOut,
          child: AbsorbPointer(
            absorbing: !drawerOpen,
            child: GestureDetector(
              onTap: onDrawerToggle,
              child: ColoredBox(
                color: Colors.black,
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
        AnimatedSlide(
          offset: drawerOpen ? Offset.zero : const Offset(-1, 0),
          duration: LeafPrototypeTokens.motionSlow,
          curve: const Cubic(0.2, 0, 0, 1),
          child: IgnorePointer(ignoring: !drawerOpen, child: drawer),
        ),
      ],
    );
  }
}
