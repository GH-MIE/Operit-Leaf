import 'dart:async';

import 'package:flutter/material.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeWorkspace extends StatefulWidget {
  const LeafPrototypeWorkspace({
    super.key,
    this.radius = LeafPrototypeTokens.drawerRadius,
  });

  final double radius;

  @override
  State<LeafPrototypeWorkspace> createState() =>
      _LeafPrototypeWorkspaceState();
}

class _LeafPrototypeWorkspaceState extends State<LeafPrototypeWorkspace>
    with SingleTickerProviderStateMixin {
  static const List<String> _tabs = <String>['文件', '浏览', '终端'];
  static const List<String> _terminalLines = <String>[
    r'$ operit status --space',
    'core: connected · 3 nodes',
    r'$ ls -la ./workspace',
    'operit-demo.html  34.2k',
    r'$ echo "ready"',
    'ready',
  ];
  static const Duration _terminalFade = Duration(milliseconds: 250);
  static const Duration _terminalStep = Duration(milliseconds: 260);
  static const Curve _terminalCurve = Cubic(0.05, 0.7, 0.1, 1);

  late final AnimationController _terminalController;
  int _tabIndex = 0;
  String _hudMessage = '';
  bool _hudVisible = false;
  Timer? _hudTimer;

  @override
  void initState() {
    super.initState();
    _terminalController = AnimationController(
      vsync: this,
      duration: _terminalFade + _terminalStep * (_terminalLines.length - 1),
    );
  }

  @override
  void dispose() {
    _hudTimer?.cancel();
    _terminalController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _tabIndex = index);
    if (index == 2) {
      _terminalController
        ..reset()
        ..forward();
    }
  }

  void _showHud(String message) {
    _hudTimer?.cancel();
    setState(() {
      _hudMessage = message;
      _hudVisible = true;
    });
    _hudTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) {
        return;
      }
      setState(() => _hudVisible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius.clamp(0.0, LeafPrototypeTokens.drawerRadius);
    return ClipRRect(
      borderRadius: BorderRadius.horizontal(
        left: Radius.circular(radius),
      ),
      child: ColoredBox(
        color: _tabIndex == 2 ? Colors.black : Colors.white,
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  _buildTabBar(),
                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: <Widget>[
                        _buildFilesPage(),
                        _buildBrowserPage(),
                        _buildTerminalPage(),
                      ],
                    ),
                  ),
                ],
              ),
              _buildHud(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHud() {
    return AnimatedOpacity(
      opacity: _hudVisible ? 1 : 0,
      duration: LeafPrototypeTokens.motionFast,
      curve: Curves.easeOut,
      child: IgnorePointer(
        ignoring: !_hudVisible,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 28),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF262626),
                borderRadius:
                    BorderRadius.circular(LeafPrototypeTokens.pillRadius),
              ),
              child: Text(
                _hudMessage,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    final isTerminal = _tabIndex == 2;
    return SizedBox(
      height: 56,
      child: Row(
        children: <Widget>[
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: <Widget>[
                for (var i = 0; i < _tabs.length; i++) ...<Widget>[
                  _buildTab(i, isTerminal),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }

  Widget _buildTab(int index, bool isTerminal) {
    final selected = _tabIndex == index;
    final fg = isTerminal ? Colors.white : Colors.black;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(LeafPrototypeTokens.pillRadius),
          onTap: () => _selectTab(index),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: selected
                  ? (isTerminal
                      ? const Color(0xFF262626)
                      : const Color(0xFFF2F2F2))
                  : Colors.transparent,
              borderRadius:
                  BorderRadius.circular(LeafPrototypeTokens.pillRadius),
            ),
            alignment: Alignment.center,
            child: Text(
              _tabs[index],
              style: TextStyle(
                color: fg,
                fontSize: LeafPrototypeTokens.captionSize,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilesPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: Row(
            children: <Widget>[
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                color: Colors.black,
                onPressed: () => _showHud('返回上一级'),
                tooltip: '返回',
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.note_add_outlined, size: 22),
                color: Colors.black,
                onPressed: () => _showHud('新建文件'),
                tooltip: '新建文件',
              ),
              IconButton(
                icon: const Icon(Icons.create_new_folder_outlined, size: 22),
                color: Colors.black,
                onPressed: () => _showHud('新建文件夹'),
                tooltip: '新建文件夹',
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(15, 8, 15, 24),
            children: <Widget>[
              _buildFileRow(
                icon: Icons.folder_outlined,
                label: '其他',
                onTap: () => _showHud('其他'),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: _buildFileRow(
                  icon: Icons.folder_outlined,
                  label: '.operit',
                  onTap: () => _showHud('.operit'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 40),
                child: _buildFileRow(
                  icon: Icons.description_outlined,
                  label: 'operit-demo.html',
                  onTap: () => _showHud('operit-demo.html'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFileRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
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
              Icon(icon, size: 20, color: Colors.black),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.black,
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

  Widget _buildBrowserPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Row(
            children: <Widget>[
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                color: Colors.black,
                onPressed: () => _showHud('返回'),
                tooltip: '返回',
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                color: Colors.black,
                onPressed: () => _showHud('刷新'),
                tooltip: '刷新',
              ),
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F2F2),
                    borderRadius:
                        BorderRadius.circular(LeafPrototypeTokens.pillRadius),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'about:blank',
                    style: TextStyle(
                      color: Color(0xFF767676),
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.star_border, size: 20),
                color: Colors.black,
                onPressed: () => _showHud('收藏'),
                tooltip: '收藏',
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 22),
                color: Colors.black,
                onPressed: () => _showHud('新建标签'),
                tooltip: '新建标签',
              ),
              IconButton(
                icon: const Icon(Icons.more_horiz, size: 22),
                color: Colors.black,
                onPressed: () => _showHud('更多'),
                tooltip: '更多',
              ),
            ],
          ),
        ),
        const Expanded(child: ColoredBox(color: Colors.white)),
      ],
    );
  }

  Widget _buildTerminalPage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var i = 0; i < _terminalLines.length; i++)
            _buildTerminalLine(i),
        ],
      ),
    );
  }

  Widget _buildTerminalLine(int index) {
    return AnimatedBuilder(
      animation: _terminalController,
      builder: (BuildContext context, Widget? child) {
        final elapsedMs = _terminalController.lastElapsedDuration?.inMilliseconds
                .toDouble() ??
            0;
        final delayMs = index * _terminalStep.inMilliseconds;
        final progress = ((elapsedMs - delayMs) /
                _terminalFade.inMilliseconds)
            .clamp(0.0, 1.0);
        final curved = _terminalCurve.transform(progress);
        final isCommand = index.isEven;
        final showCursor = index == _terminalLines.length - 1 && curved > 0;
        return Opacity(
          opacity: curved,
          child: Transform(
            transform: Matrix4.translationValues(0, (1 - curved) * 6, 0),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      _terminalLines[index],
                      style: TextStyle(
                        color: isCommand
                            ? Colors.white
                            : const Color(0xFFB8B8B8),
                        fontSize: 14,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  if (showCursor) const _LeafPrototypeCursor(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LeafPrototypeCursor extends StatefulWidget {
  const _LeafPrototypeCursor();

  @override
  State<_LeafPrototypeCursor> createState() => _LeafPrototypeCursorState();
}

class _LeafPrototypeCursorState extends State<_LeafPrototypeCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 530),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Opacity(
          opacity: _controller.value,
          child: Container(
            width: 8,
            height: 16,
            margin: const EdgeInsets.only(left: 3),
            color: Colors.white,
          ),
        );
      },
    );
  }
}
