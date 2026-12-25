import 'package:flutter/material.dart';

import 'ui/prototype/LeafPrototypeChat.dart';
import 'ui/prototype/LeafPrototypeDrawer.dart';
import 'ui/prototype/LeafPrototypeSettings.dart';
import 'ui/prototype/LeafPrototypeWorkspace.dart';

/// 等比复刻 HTML 原型的独立移动壳。
class LeafPrototypeHost extends StatefulWidget {
  const LeafPrototypeHost({super.key});

  @override
  State<LeafPrototypeHost> createState() => _LeafPrototypeHostState();
}

class _LeafPrototypeHostState extends State<LeafPrototypeHost> {
  bool _drawerOpen = false;
  bool _settingsOpen = false;
  bool _workspaceOpen = false;
  double _workspaceRadius = 25;
  String? _hud;

  double _dragStartX = 0;
  double _dragStartY = 0;

  void _snack(String text) {
    setState(() => _hud = text);
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _hud = null);
    });
  }

  void _setWorkspace(bool open) {
    setState(() {
      _workspaceOpen = open;
      _workspaceRadius = open ? 0 : 25;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LeafPrototypeDrawerHost(
      drawerOpen: _drawerOpen,
      onDrawerToggle: (open) => setState(() => _drawerOpen = open),
      onSettingsTap: () {
        setState(() {
          _drawerOpen = false;
          _settingsOpen = true;
        });
      },
      onPluginsTap: () => _snack('插件'),
      onSessionTap: () => setState(() => _drawerOpen = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (details) {
          if (_settingsOpen || _workspaceOpen) return;
          _dragStartX = details.globalPosition.dx;
          _dragStartY = details.globalPosition.dy;
        },
        onHorizontalDragUpdate: (details) {
          if (_settingsOpen || _workspaceOpen) return;
          final dx = details.globalPosition.dx - _dragStartX;
          final dy = details.globalPosition.dy - _dragStartY;
          if (dx.abs() < dy.abs() * 0.5) return;
          if (_drawerOpen) {
            if (dx < -60) setState(() => _drawerOpen = false);
          } else if (dx > 60) {
            setState(() => _drawerOpen = true);
          } else if (dx < -60) {
            _setWorkspace(true);
          }
        },
        child: Stack(
          children: <Widget>[
            LeafPrototypeChat(onSend: (_) {}),
            if (_settingsOpen)
              LeafPrototypeSettings(
                onBack: () => setState(() => _settingsOpen = false),
              ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 250),
              curve: const Cubic(0.2, 0, 0, 1),
              left: _workspaceOpen ? 0 : MediaQuery.sizeOf(context).width,
              top: 0,
              bottom: 0,
              right: 0,
              child: LeafPrototypeWorkspace(
                radius: _workspaceRadius,
              ),
            ),
            if (_hud != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 90,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xD9000000),
                      borderRadius: BorderRadius.circular(995),
                    ),
                    child: Text(
                      _hud!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
