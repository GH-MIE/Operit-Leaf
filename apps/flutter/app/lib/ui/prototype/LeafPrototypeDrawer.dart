import 'dart:math' show min;

import 'package:flutter/material.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import 'LeafPrototypeTokens.dart';

class LeafPrototypeDrawer extends StatelessWidget {
  const LeafPrototypeDrawer({
    super.key,
    required this.conversations,
    required this.selected,
    required this.onSessionTap,
    required this.onNewChat,
    required this.onRenameChat,
    required this.onDeleteChat,
    required this.onPluginsTap,
    required this.onSettingsTap,
  });

  final List<core_proxy.ChatHistoryListItem> conversations;
  final String? selected;
  final ValueChanged<String> onSessionTap;
  final VoidCallback onNewChat;
  final ValueChanged<core_proxy.ChatHistoryListItem> onRenameChat;
  final ValueChanged<core_proxy.ChatHistoryListItem> onDeleteChat;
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
                for (final item in conversations) _session(item),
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
          LeafTap(
            label: '新建会话',
            scale: true,
            onTap: onNewChat,
            child: Container(
              constraints: BoxConstraints(
                minWidth: min(LeafPrototypeTokens.tap, width / 4),
                minHeight: LeafPrototypeTokens.tap,
              ),
              alignment: Alignment.center,
              child: leafIcon('plus', size: 15, color: color),
            ),
          ),
          LeafTap(
            label: '收起分组',
            scale: true,
            child: Container(
              constraints: BoxConstraints(
                minWidth: min(LeafPrototypeTokens.tap, width / 4),
                minHeight: LeafPrototypeTokens.tap,
              ),
              alignment: Alignment.center,
              child: leafIcon('chevron', size: 15, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _session(core_proxy.ChatHistoryListItem item) {
    final active = item.id == selected;
    final title = item.title.trim().isEmpty ? '新会话' : item.title;
    return LeafTap(
      key: ValueKey('leaf-conversation-${item.id}'),
      selected: active,
      onTap: () => onSessionTap(item.id),
      onLongPress: () => onRenameChat(item),
      background: active ? LeafPrototypeTokens.on : Colors.transparent,
      hover: active ? LeafPrototypeTokens.on : LeafPrototypeTokens.s1,
      child: Container(
        constraints: const BoxConstraints(minHeight: LeafPrototypeTokens.tap),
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
              label: '会话菜单',
              scale: true,
              onTap: () => onDeleteChat(item),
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
        child: Container(
          constraints: const BoxConstraints(minHeight: LeafPrototypeTokens.tap),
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
