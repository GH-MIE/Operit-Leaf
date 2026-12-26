import 'dart:math' show min;

import 'package:flutter/material.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'LeafStyle.dart';

class LeafDrawer extends StatefulWidget {
  const LeafDrawer({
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

  final List<core.ChatHistoryListItem> conversations;
  final String? selected;
  final ValueChanged<String> onSessionTap;
  final VoidCallback onNewChat, onPluginsTap, onSettingsTap;
  final ValueChanged<core.ChatHistoryListItem> onRenameChat, onDeleteChat;

  static double widthFor(double width) => min(335, width * 0.88);

  @override
  State<LeafDrawer> createState() => _DrawerState();
}

class _DrawerState extends State<LeafDrawer> {
  bool _expanded = true;

  Future<void> _menu(core.ChatHistoryListItem? item) async {
    final choice = await leafChoices(
      context,
      item == null ? '其他' : '会话操作',
      item == null ? ['新建会话'] : ['重命名会话', '删除会话'],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case '新建会话':
        widget.onNewChat();
      case '重命名会话':
        widget.onRenameChat(item!);
      case '删除会话':
        widget.onDeleteChat(item!);
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: LeafStyle.surface,
    child: leafColumn(
      [
        ListView(
          children: [
            leafRow([
              leafIcon('folder', size: 15, color: LeafStyle.on2),
              const Expanded(
                child: Text('其他', style: TextStyle(color: LeafStyle.on2)),
              ),
              LeafIconButton(
                icon: 'more',
                label: '分组菜单',
                size: 15,
                padding: 17.5,
                onTap: () => _menu(null),
              ),
              LeafIconButton(
                icon: 'chevron',
                label: _expanded ? '收起分组' : '展开分组',
                size: 15,
                padding: 17.5,
                onTap: () => setState(() => _expanded = !_expanded),
              ),
            ]).padded(const EdgeInsets.symmetric(horizontal: 5)),
            if (_expanded)
              for (final item in widget.conversations)
                _session(item).padded(const EdgeInsets.only(top: 5)),
          ],
        ).expanded(),
        leafRow([
          _footer('package', '插件', widget.onPluginsTap),
          _footer('settings', '设置', widget.onSettingsTap),
        ]),
      ],
      spacing: 15,
    ).styled(LeafStyle.bold).padded(const EdgeInsets.all(15)).safe(),
  );

  Widget _session(core.ChatHistoryListItem item) {
    final active = item.id == widget.selected;
    final color = active ? Colors.white : Colors.black;
    return LeafTap(
      key: ValueKey('leaf-conversation-${item.id}'),
      selected: active,
      background: active ? Colors.black : Colors.transparent,
      hover: active ? Colors.black : LeafStyle.s1,
      onTap: () => widget.onSessionTap(item.id),
      onLongPress: () => _menu(item),
      child: leafBox(
        leafRow([
          Text(
            item.title.trim().isEmpty ? '新会话' : item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: active ? FontWeight.w700 : FontWeight.w400,
            ),
          ).expanded(),
          LeafIconButton(
            icon: 'more',
            label: '会话菜单',
            size: 15,
            padding: 10,
            color: color,
            onTap: () => _menu(item),
          ),
        ]),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        minHeight: 50,
      ),
    );
  }

  Widget _footer(String icon, String text, VoidCallback action) => LeafTap(
    radius: 15,
    onTap: action,
    child: leafBox(
      leafRow([
        leafIcon(icon, size: 20),
        Flexible(child: Text(text)),
      ], mainAxisAlignment: MainAxisAlignment.center),
      minHeight: 50,
    ),
  ).expanded();
}
