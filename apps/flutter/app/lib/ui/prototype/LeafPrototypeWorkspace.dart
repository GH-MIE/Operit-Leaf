import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeWorkspace extends StatefulWidget {
  const LeafPrototypeWorkspace({
    super.key,
    required this.active,
    required this.files,
    required this.onOpenFile,
    required this.onCreateFile,
    required this.onCreateFolder,
    required this.onBack,
    required this.browserUrl,
    required this.onNavigate,
    required this.onRefresh,
    required this.onNewTab,
    required this.onMore,
    required this.terminalLines,
    required this.onTerminalInput,
  });

  final bool active;
  final List<({String name, bool isDirectory, int depth})> files;
  final ValueChanged<String> onOpenFile;
  final VoidCallback onCreateFile;
  final VoidCallback onCreateFolder;
  final VoidCallback onBack;
  final String browserUrl;
  final ValueChanged<String> onNavigate;
  final VoidCallback onRefresh;
  final VoidCallback onNewTab;
  final VoidCallback onMore;
  final List<String> terminalLines;
  final ValueChanged<String> onTerminalInput;

  @override
  State<LeafPrototypeWorkspace> createState() => _LeafPrototypeWorkspaceState();
}

class _LeafPrototypeWorkspaceState extends State<LeafPrototypeWorkspace> {
  static const _tabs = ['文件', '浏览', '终端'];
  int _tab = 0;
  Key _page = UniqueKey();
  final _address = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _select(int index) {
    setState(() {
      _tab = index;
      _page = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = _tab == 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
      child: ColoredBox(
        color: dark ? LeafPrototypeTokens.on : LeafPrototypeTokens.surface,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 5,
                ),
                child: Row(
                  spacing: 5,
                  children: [
                    for (var i = 0; i < _tabs.length; i++) _label(i, dark),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: _page,
                  primary: false,
                  child: switch (_tab) {
                    0 => _files(),
                    1 => _browser(),
                    _ =>
                      widget.active
                          ? _Terminal(
                              lines: widget.terminalLines,
                              onInput: widget.onTerminalInput,
                            )
                          : const SizedBox.shrink(),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(int index, bool dark) {
    final selected = _tab == index;
    final fill = dark ? const Color(0xFF262626) : LeafPrototypeTokens.s2;
    final hover = dark ? const Color(0xFF1A1A1A) : LeafPrototypeTokens.hover;
    final color = selected
        ? (dark ? LeafPrototypeTokens.surface : LeafPrototypeTokens.on)
        : (dark ? const Color(0xFF9E9E9E) : LeafPrototypeTokens.on2);
    return Flexible(
      child: LeafTap(
        selected: selected,
        background: selected ? fill : Colors.transparent,
        hover: selected ? fill : hover,
        onTap: () => _select(index),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedDefaultTextStyle(
              duration: LeafPrototypeTokens.motion200,
              curve: LeafPrototypeTokens.motionCurve,
              style: DefaultTextStyle.of(
                context,
              ).style.copyWith(color: color, fontWeight: FontWeight.w700),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_tabs[index], maxLines: 1),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(String icon, String label, {VoidCallback? onTap}) {
    return LeafTap(
      label: label,
      scale: true,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(_tab == 1 ? 7.5 : 15),
        child: leafIcon(icon, size: 20),
      ),
    );
  }

  Widget _toolbar(List<Widget> children) {
    final browser = _tab == 1;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 15, vertical: browser ? 5 : 0),
      child: LayoutBuilder(
        builder: (context, bounds) => FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: max(bounds.maxWidth, browser ? 225.0 : 165.0),
            ),
            child: Row(spacing: 5, children: children),
          ),
        ),
      ),
    );
  }

  Widget _files() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _toolbar([
          _button('arrow-back', '返回', onTap: widget.onBack),
          const Spacer(),
          _button('note-add', '新建文件', onTap: widget.onCreateFile),
          _button('new-folder', '新建文件夹', onTap: widget.onCreateFolder),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            children: [for (final entry in widget.files) _entry(entry)],
          ),
        ),
      ],
    );
  }

  Widget _entry(({String name, bool isDirectory, int depth}) entry) {
    final indent = 15.0 + entry.depth * 20.0;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: EdgeInsets.only(left: indent, right: 15),
      decoration: entry.isDirectory
          ? null
          : const BoxDecoration(
              border: Border(left: BorderSide(color: LeafPrototypeTokens.s3)),
            ),
      child: Row(
        spacing: 10,
        children: [
          if (entry.isDirectory)
            leafIcon('expand-more', size: 15, color: LeafPrototypeTokens.on3),
          leafIcon(
            entry.isDirectory ? 'folder' : 'note-add',
            size: 20,
            color: entry.isDirectory
                ? const Color(0xFFE0A44B)
                : const Color(0xFFE04B2B),
          ),
          Expanded(child: Text(entry.name)),
        ],
      ),
    );
    return LeafTap(
      radius: 0,
      hover: LeafPrototypeTokens.s1,
      onTap: () => widget.onOpenFile(entry.name),
      child: row,
    );
  }

  Widget _browser() {
    _address.value = _address.value.copyWith(text: widget.browserUrl);
    return _toolbar([
      _button('arrow-back', '返回', onTap: () => widget.onNavigate('')),
      _button('refresh', '刷新', onTap: widget.onRefresh),
      Expanded(
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: const ShapeDecoration(
            shape: StadiumBorder(),
            color: LeafPrototypeTokens.s1,
          ),
          child: Row(
            spacing: 5,
            children: [
              Expanded(
                child: TextField(
                  controller: _address,
                  onSubmitted: widget.onNavigate,
                  maxLines: 1,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: const TextStyle(color: LeafPrototypeTokens.on),
                ),
              ),
              leafIcon('star', size: 20, color: LeafPrototypeTokens.on2),
            ],
          ),
        ),
      ),
      _button('plus', '新建标签', onTap: widget.onNewTab),
      _button('more', '更多', onTap: widget.onMore),
    ]);
  }
}

class _Terminal extends StatefulWidget {
  const _Terminal({required this.lines, required this.onInput});

  final List<String> lines;
  final ValueChanged<String> onInput;

  @override
  State<_Terminal> createState() => _TerminalState();
}

class _TerminalState extends State<_Terminal> {
  final _command = TextEditingController();
  Stream<int>? _visible;
  Stream<bool>? _blink;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant _Terminal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.lines, widget.lines)) _prepare();
  }

  @override
  void dispose() {
    _command.dispose();
    super.dispose();
  }

  void _prepare() {
    final count = widget.lines.length;
    _visible = count <= 1
        ? Stream.value(1)
        : Stream<int>.periodic(
            const Duration(milliseconds: 260),
            (tick) => tick + 2,
          ).take(count - 1);
    _blink = Stream<bool>.periodic(
      const Duration(milliseconds: 900 ~/ 2),
      (tick) => tick.isOdd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.lines;
    return Padding(
      padding: const EdgeInsets.all(15),
      child: DefaultTextStyle.merge(
        style: const TextStyle(
          fontFamily: 'monospace',
          fontFamilyFallback: ['Menlo', 'Consolas'],
          height: 1.5,
          color: LeafPrototypeTokens.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StreamBuilder<int>(
              stream: _visible,
              initialData: lines.isEmpty ? 0 : 1,
              builder: (context, snapshot) => Column(
                spacing: 5,
                children: [
                  for (var i = 0; i < lines.length; i++)
                    if (i < (snapshot.data ?? 0))
                      i == 0
                          ? _line(lines[i], index: i)
                          : TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: LeafPrototypeTokens.motion250,
                              curve: LeafPrototypeTokens.emphasisCurve,
                              child: _line(
                                lines[i],
                                index: i,
                                cursor: i == lines.length - 1,
                              ),
                              builder: (context, value, child) => Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 5 * (1 - value)),
                                  child: child,
                                ),
                              ),
                            ),
                ],
              ),
            ),
            Row(
              spacing: 5,
              children: [
                const Text('➜', style: TextStyle(color: Color(0xFF777777))),
                Expanded(
                  child: TextField(
                    controller: _command,
                    style: const TextStyle(color: Colors.white),
                    cursorColor: Colors.white,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onSubmitted: (value) {
                      widget.onInput(value);
                      _command.clear();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String text, {required int index, bool cursor = false}) {
    return Row(
      spacing: 5,
      children: [
        Text(
          index.isEven ? '➜' : ' ',
          style: const TextStyle(color: Color(0xFF777777)),
        ),
        Flexible(child: Text(text)),
        if (cursor)
          StreamBuilder<bool>(
            stream: _blink,
            initialData: true,
            builder: (context, snapshot) => Container(
              constraints: const BoxConstraints(minWidth: 8, minHeight: 18),
              color: snapshot.data == true
                  ? LeafPrototypeTokens.surface
                  : Colors.transparent,
            ),
          ),
      ],
    );
  }
}
