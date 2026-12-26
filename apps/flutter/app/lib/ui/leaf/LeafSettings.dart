import 'package:flutter/material.dart';

import 'LeafStyle.dart';

class LeafSettings extends StatelessWidget {
  const LeafSettings({super.key, required this.onBack, required this.onSelect});

  final VoidCallback onBack;
  final ValueChanged<String> onSelect;
  static const groups = [
    ('settings', '全局设置'),
    ('palette', '外观交互'),
    ('shield', '工具权限'),
    ('cloud', '数据备份'),
    ('chip', '本地模型'),
    ('token', '用量报告'),
    ('info', '关于软件'),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: LeafStyle.surface,
    child: leafColumn([
      LeafHeader(title: '设置', onBack: onBack),
      ListView.separated(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 125),
        itemCount: groups.length,
        separatorBuilder: (_, __) => const SizedBox(height: 5),
        itemBuilder: (_, index) {
          final (icon, label) = groups[index];
          return LeafTap(
            key: ValueKey('leaf-settings-card-$label'),
            card: true,
            radius: 15,
            hover: LeafStyle.s1,
            onTap: () => onSelect(label),
            child: leafBox(
              leafRow([
                leafIcon(icon).padded(const EdgeInsets.all(10)),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ).expanded(),
              ], spacing: 15),
              padding: const EdgeInsets.all(15),
              minHeight: 70,
            ),
          );
        },
      ).expanded(),
    ], spacing: 0).safe(),
  );
}
