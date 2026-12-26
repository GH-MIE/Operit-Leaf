import 'dart:math' show min;

import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeDrawer extends StatelessWidget {
  const LeafPrototypeDrawer({
    super.key,
    required this.conversations,
    required this.selected,
    required this.onSessionTap,
    required this.onPluginsTap,
    required this.onSettingsTap,
  });

  final List<String> conversations;
  final String? selected;
  final ValueChanged<String> onSessionTap;
  final VoidCallback onPluginsTap;
  final VoidCallback onSettingsTap;

  static double widthFor(double screenWidth) => min(
    LeafPrototypeTokens.drawerWidthMax,
    screenWidth * LeafPrototypeTokens.drawerWidthVwRatio,
  );

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: LeafPrototypeTokens.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(LeafPrototypeTokens.drawerPadding),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: LayoutBuilder(builder: _content),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, BoxConstraints bounds) {
    return SingleChildScrollView(
      primary: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: bounds.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 30,
          children: [
            Column(
              spacing: 5,
              children: [
                _group(bounds.maxWidth),
                for (final title in conversations) _session(title),
              ],
            ),
            Row(
              spacing: 5,
              children: [
                _footerButton('package', '插件', onPluginsTap),
                _footerButton('settings', '设置', onSettingsTap),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(double width) {
    const color = LeafPrototypeTokens.on2;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Row(
        spacing: 5,
        children: [
          leafIcon('folder', size: 15, color: color),
          const Expanded(
            child: Text('其他', style: TextStyle(color: color)),
          ),
          for (final icon in const ['more', 'chevron'])
            LeafTap(
              scale: true,
              child: Container(
                constraints: BoxConstraints(
                  minWidth: min(50.0, width / 4),
                  minHeight: 50,
                ),
                alignment: Alignment.center,
                child: leafIcon(icon, size: 15, color: color),
              ),
            ),
        ],
      ),
    );
  }

  Widget _session(String title) {
    final active = title == selected;
    return LeafTap(
      onTap: () => onSessionTap(title),
      selected: active,
      background: active ? LeafPrototypeTokens.on : Colors.transparent,
      hover: active ? LeafPrototypeTokens.on : LeafPrototypeTokens.s1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Row(
          spacing: 5,
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: active ? Colors.white : LeafPrototypeTokens.on,
                ),
              ),
            ),
            LeafTap(
              onTap: () => onSessionTap(title),
              scale: true,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: leafIcon(
                  'more',
                  size: 15,
                  color: active ? Colors.white : LeafPrototypeTokens.on,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footerButton(String icon, String label, VoidCallback onTap) {
    return Expanded(
      child: LeafTap(
        onTap: onTap,
        radius: LeafPrototypeTokens.rl,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 5,
            children: [
              leafIcon(icon, size: 20),
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}
