import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import 'LeafPrototypeTokens.dart';

class LeafPrototypeWorkspace extends StatefulWidget {
  const LeafPrototypeWorkspace({
    super.key,
    required this.active,
    required this.workspaceBound,
    required this.files,
    this.error,
    required this.onOpenFolder,
    required this.onOpenFile,
    required this.onCreateFile,
    required this.onCreateFolder,
    required this.onRefresh,
  });

  final bool active;
  final bool workspaceBound;
  final List<({core_proxy.WorkspaceFileEntry entry, int depth})> files;
  final String? error;
  final ValueChanged<String> onOpenFolder;
  final ValueChanged<String> onOpenFile;
  final VoidCallback onCreateFile;
  final VoidCallback onCreateFolder;
  final VoidCallback onRefresh;

  @override
  State<LeafPrototypeWorkspace> createState() => _LeafPrototypeWorkspaceState();
}

class _LeafPrototypeWorkspaceState extends State<LeafPrototypeWorkspace> {
  static const _tabs = ['文件', '浏览', '终端'];
  int _tab = 0;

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
                  children: [for (var i = 0; i < 3; i++) _tabButton(i, dark)],
                ),
              ),
              Expanded(
                child: switch (_tab) {
                  0 => _files(),
                  1 => _placeholder('浏览暂未开放'),
                  _ => const Padding(
                    padding: EdgeInsets.all(15),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: _TerminalLine(text: '终端暂未开放', prompt: false),
                    ),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(int index, bool dark) {
    final on = _tab == index;
    final fill = dark
        ? LeafPrototypeTokens.terminalTabOn
        : LeafPrototypeTokens.s2;
    return LeafTap(
      key: ValueKey('leaf-work-tab-${_tabs[index]}'),
      selected: on,
      background: on ? fill : Colors.transparent,
      hover: on
          ? fill
          : dark
          ? LeafPrototypeTokens.terminalTabHover
          : LeafPrototypeTokens.hover,
      onTap: () => setState(() => _tab = index),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: AnimatedDefaultTextStyle(
            duration: LeafPrototypeTokens.motion200,
            curve: LeafPrototypeTokens.motionCurve,
            style: DefaultTextStyle.of(context).style.copyWith(
              color: on
                  ? (dark
                        ? LeafPrototypeTokens.surface
                        : LeafPrototypeTokens.on)
                  : (dark
                        ? LeafPrototypeTokens.terminalTabIdle
                        : LeafPrototypeTokens.on2),
              fontWeight: FontWeight.w700,
            ),
            child: Text(_tabs[index], maxLines: 1),
          ),
        ),
      ),
    );
  }

  Widget _iconButton(String icon, String label, {VoidCallback? onTap}) =>
      LeafTap(
        label: label,
        scale: true,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12.5),
          child: leafIcon(icon, size: 20),
        ),
      );

  Widget _placeholder(String text) => Center(
    child: Text(text, style: TextStyle(color: LeafPrototypeTokens.on2)),
  );

  Widget _files() {
    final rows = widget.files;
    final empty = !widget.workspaceBound
        ? '未绑定工作区'
        : rows.isEmpty
        ? '空文件夹'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            spacing: 5,
            children: [
              _iconButton(
                'arrow-back',
                '返回上级',
                onTap: () => widget.onOpenFolder(''),
              ),
              _iconButton('refresh', '刷新', onTap: widget.onRefresh),
              const Spacer(),
              _iconButton('note-add', '新建文件', onTap: widget.onCreateFile),
              _iconButton('new-folder', '新建文件夹', onTap: widget.onCreateFolder),
            ],
          ),
        ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 5, 15, 0),
            child: Text(
              widget.error!,
              style: const TextStyle(color: LeafPrototypeTokens.error),
            ),
          ),
        if (empty != null)
          Expanded(child: _placeholder(empty))
        else
          Expanded(
            child: ListView.builder(
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: 5),
              itemCount: rows.length,
              itemBuilder: (_, index) => _entry(rows[index]),
            ),
          ),
      ],
    );
  }

  Widget _entry(({core_proxy.WorkspaceFileEntry entry, int depth}) row) {
    final entry = row.entry;
    final directory = entry.isDirectory;
    final indent = 15.0 + (row.depth > 0 ? 20.0 * row.depth : 0);
    return LeafTap(
      radius: 0,
      hover: LeafPrototypeTokens.s1,
      onTap: () => directory
          ? widget.onOpenFolder(entry.relativePath)
          : widget.onOpenFile(entry.relativePath),
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: EdgeInsets.only(
          left: directory ? indent : indent + 20,
          right: 15,
        ),
        decoration: directory
            ? null
            : const BoxDecoration(
                border: Border(left: BorderSide(color: LeafPrototypeTokens.s3)),
              ),
        child: Row(
          spacing: 10,
          children: [
            if (directory)
              leafIcon('expand-more', size: 15, color: LeafPrototypeTokens.on3),
            leafIcon(
              directory ? 'folder' : 'note-add',
              size: 20,
              color: directory
                  ? LeafPrototypeTokens.folderGlyph
                  : LeafPrototypeTokens.fileGlyph,
            ),
            Expanded(
              child: Text(
                entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TerminalLine extends StatelessWidget {
  const _TerminalLine({required this.text, required this.prompt});

  final String text;
  final bool prompt;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: const TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: ['Menlo', 'Consolas'],
      height: 1.5,
      color: LeafPrototypeTokens.surface,
    ),
    child: Row(
      spacing: 5,
      children: [
        Text(
          prompt ? '➜' : ' ',
          style: const TextStyle(color: LeafPrototypeTokens.terminalPrompt),
        ),
        Flexible(child: Text(text)),
      ],
    ),
  );
}
