import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeSettings extends StatelessWidget {
  const LeafPrototypeSettings({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          color: Colors.black,
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          '设置',
          style: TextStyle(
            color: Colors.black,
            fontSize: LeafPrototypeTokens.titleSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        titleSpacing: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(15, 8, 15, 24),
        children: <Widget>[
          _card(
            icon: Icons.tune,
            title: '全局设置',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.palette_outlined,
            title: '外观交互',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.shield_outlined,
            title: '工具权限',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.backup_outlined,
            title: '数据备份',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.memory_outlined,
            title: '本地模型',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.bar_chart_outlined,
            title: '用量报告',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _card(
            icon: Icons.info_outline,
            title: '关于软件',
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _card({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFFF6F6F6),
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(LeafPrototypeTokens.cardRadius),
          onTap: onTap,
          child: SizedBox(
            height: LeafPrototypeTokens.cardHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: LeafPrototypeTokens.badgeSize,
                    height: LeafPrototypeTokens.badgeSize,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        LeafPrototypeTokens.cardRadius,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 22, color: Colors.black),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: LeafPrototypeTokens.titleSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
