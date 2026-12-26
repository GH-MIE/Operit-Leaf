import 'package:flutter/material.dart';

import '../features/settings/components/SettingsDetailView.dart';
import '../features/settings/models/SettingsModels.dart';
import 'LeafPrototypeTokens.dart';

class LeafPrototypeSettings extends StatelessWidget {
  const LeafPrototypeSettings({
    super.key,
    required this.onBack,
    required this.category,
    required this.onSelect,
  });

  final VoidCallback onBack;
  final SettingsCategory? category;
  final ValueChanged<SettingsCategory?> onSelect;

  static const groups = <String, SettingsCategory>{
    '全局设置': SettingsCategory.globalBehavior,
    '外观交互': SettingsCategory.appearance,
    '工具权限': SettingsCategory.tools,
    '数据备份': SettingsCategory.data,
    '本地模型': SettingsCategory.localModels,
    '用量报告': SettingsCategory.usage,
    '关于软件': SettingsCategory.about,
  };

  @override
  Widget build(BuildContext context) {
    final detail = category;
    return ColoredBox(
      color: LeafPrototypeTokens.surface,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LeafReveal(
            page: true,
            visible: detail == null,
            child: Column(
              children: [
                _header(context, '设置', onBack),
                Expanded(child: _list(context)),
              ],
            ),
          ),
          for (final entry in groups.entries)
            LeafReveal(
              key: ValueKey('leaf-settings-${entry.value.name}'),
              page: true,
              visible: detail == entry.value,
              child: Column(
                children: [
                  _header(context, entry.key, () => onSelect(null)),
                  Expanded(
                    child: SettingsDetailView(
                      category: entry.value,
                      onOpenCategory: onSelect,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String title, VoidCallback back) {
    final top = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(LeafPrototypeTokens.pad, 5 + top, 0, 5),
      child: Row(
        spacing: 5,
        children: [
          LeafTap(
            label: '返回',
            scale: true,
            onTap: back,
            child: Padding(
              padding: const EdgeInsets.all(17.5),
              child: leafIcon('arrow_back_2-fill', size: 15),
            ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: LeafPrototypeTokens.title,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: LeafPrototypeTokens.tap),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SingleChildScrollView(
      primary: false,
      padding: EdgeInsets.fromLTRB(
        LeafPrototypeTokens.pad,
        LeafPrototypeTokens.pad,
        LeafPrototypeTokens.pad,
        LeafPrototypeTokens.composerBottom + bottom,
      ),
      child: Column(
        spacing: 5,
        children: [
          for (final entry in groups.entries)
            _card(_icon(entry.key), entry.key, entry.value),
        ],
      ),
    );
  }

  Widget _card(String icon, String label, SettingsCategory target) {
    return LeafTap(
      key: ValueKey('leaf-settings-card-$label'),
      card: true,
      radius: LeafPrototypeTokens.cardRadius,
      hover: LeafPrototypeTokens.s1,
      onTap: () => onSelect(target),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: LeafPrototypeTokens.cardHeight,
        ),
        padding: const EdgeInsets.all(15),
        child: Row(
          spacing: 15,
          children: [
            Container(
              constraints: const BoxConstraints(
                minWidth: LeafPrototypeTokens.badgeSize,
                minHeight: LeafPrototypeTokens.badgeSize,
              ),
              decoration: const BoxDecoration(
                color: LeafPrototypeTokens.surface,
                borderRadius: BorderRadius.all(
                  Radius.circular(LeafPrototypeTokens.cardRadius),
                ),
              ),
              alignment: Alignment.center,
              child: leafIcon(icon),
            ),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: LeafPrototypeTokens.title,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _icon(String label) => switch (label) {
    '全局设置' => 'settings',
    '外观交互' => 'palette',
    '工具权限' => 'shield',
    '数据备份' => 'cloud',
    '本地模型' => 'chip',
    '用量报告' => 'token',
    _ => 'info',
  };
}
