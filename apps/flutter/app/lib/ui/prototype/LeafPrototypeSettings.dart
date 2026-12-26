import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeSettings extends StatelessWidget {
  const LeafPrototypeSettings({
    super.key,
    required this.onBack,
    required this.onSelect,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: LeafPrototypeTokens.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(),
            Expanded(
              child: SingleChildScrollView(
                primary: false,
                padding: EdgeInsets.fromLTRB(
                  15,
                  15 + insets.top,
                  15,
                  125 + insets.bottom,
                ),
                child: Column(
                  spacing: 5,
                  children: [
                    _card('settings', '全局设置'),
                    _card('palette', '外观交互'),
                    _card('shield', '工具权限'),
                    _card('cloud', '数据备份'),
                    _card('chip', '本地模型'),
                    _card('token', '用量报告'),
                    _card('info', '关于软件'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      child: Row(
        spacing: 5,
        children: [
          LeafTap(
            onTap: onBack,
            label: '返回',
            scale: true,
            child: Padding(
              padding: const EdgeInsets.all(17.5),
              child: leafIcon('arrow_back_2-fill', size: 15),
            ),
          ),
          const Expanded(
            child: Text(
              '设置',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: LeafPrototypeTokens.title,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(String icon, String label) {
    return LeafTap(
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
