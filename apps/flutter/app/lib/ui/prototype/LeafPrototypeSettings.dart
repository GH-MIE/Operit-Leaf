import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeSettings extends StatelessWidget {
  const LeafPrototypeSettings({
    super.key,
    required this.onBack,
    required this.category,
    required this.onSelect,
  });

  final VoidCallback onBack;
  final String? category;
  final ValueChanged<String?> onSelect;

  static const groups = <(String, String)>[
    ('settings', '全局设置'),
    ('palette', '外观交互'),
    ('shield', '工具权限'),
    ('cloud', '数据备份'),
    ('chip', '本地模型'),
    ('token', '用量报告'),
    ('info', '关于软件'),
  ];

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
          for (final (icon, label) in groups)
            LeafReveal(
              key: ValueKey('leaf-settings-$label'),
              page: true,
              visible: detail == label,
              child: Column(
                children: [
                  _header(context, label, () => onSelect(null)),
                  Expanded(
                    child: SingleChildScrollView(
                      primary: false,
                      padding: EdgeInsets.fromLTRB(
                        LeafPrototypeTokens.pad,
                        LeafPrototypeTokens.pad,
                        LeafPrototypeTokens.pad,
                        LeafPrototypeTokens.composerBottom,
                      ),
                      child: Text(
                        '$label 由 Core 配置提供',
                        style: const TextStyle(
                          color: LeafPrototypeTokens.on2,
                          height: 1.5,
                        ),
                      ),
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
      padding: EdgeInsets.fromLTRB(
        LeafPrototypeTokens.pad,
        5 + top,
        0,
        5,
      ),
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
        children: [for (final (icon, label) in groups) _card(icon, label)],
      ),
    );
  }

  Widget _card(String icon, String label) {
    return LeafTap(
      key: ValueKey('leaf-settings-card-$label'),
      card: true,
      radius: LeafPrototypeTokens.cardRadius,
      hover: LeafPrototypeTokens.s1,
      onTap: () => onSelect(label),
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
}
