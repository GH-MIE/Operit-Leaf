import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../features/chat/viewmodel/ChatViewModel.dart';
import 'LeafBrowser.dart';
import 'LeafTerminal.dart';
import 'LeafPrototypeTokens.dart';

class LeafPrototypeWorkspace extends StatefulWidget {
  const LeafPrototypeWorkspace({
    super.key,
    required this.active,
    required this.workspaceBound,
    required this.files,
    this.folder = '',
    this.error,
    this.viewModel,
    required this.onOpenFolder,
    required this.onOpenFile,
    required this.onCreateFile,
    required this.onCreateFolder,
    required this.onRefresh,
  });
  final bool active, workspaceBound;
  final List<({core.WorkspaceFileEntry entry, int depth})> files;
  final String folder;
  final String? error;
  final ChatViewModel? viewModel;
  final ValueChanged<String> onOpenFolder, onOpenFile;
  final VoidCallback onCreateFile, onCreateFolder, onRefresh;

  @override
  State<LeafPrototypeWorkspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<LeafPrototypeWorkspace> {
  static const _tabs = ['文件', '浏览', '终端'];
  final _visited = <int>{0};
  int _tab = 0;
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final dark = _tab == 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
      child: ColoredBox(
        color: dark ? Colors.black : Colors.white,
        child: Column(
          children: [
            Row(
              spacing: 5,
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  LeafTap(
                    key: ValueKey('leaf-work-tab-${_tabs[i]}'),
                    selected: _tab == i,
                    background: _tab == i
                        ? (dark ? LeafStyle.terminalTabOn : LeafStyle.s2)
                        : Colors.transparent,
                    hover: dark ? LeafStyle.terminalTabHover : LeafStyle.hover,
                    onTap: () => setState(() {
                      _tab = i;
                      _visited.add(i);
                    }),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      child: Text(
                        _tabs[i],
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _tab == i
                              ? (dark ? Colors.white : Colors.black)
                              : (dark
                                    ? LeafStyle.terminalTabIdle
                                    : LeafStyle.on2),
                        ),
                      ),
                    ),
                  ),
              ],
            ).padded(const EdgeInsets.symmetric(horizontal: 15, vertical: 5)),
            IndexedStack(
              index: _tab,
              sizing: StackFit.expand,
              children: [
                _files(),
                if (_visited.contains(1))
                  LeafBrowser(active: widget.active && _tab == 1)
                else
                  const SizedBox.shrink(),
                if (_visited.contains(2) && widget.viewModel != null)
                  TickerMode(
                    enabled: widget.active && _tab == 2,
                    child: LeafTerminal(clients: widget.viewModel!.clients),
                  )
                else
                  const SizedBox.shrink(),
              ],
            ).expanded(),
          ],
        ).safe(),
      ),
    );
  }

  Widget _files() => Column(
    children: [
      Row(
        spacing: 5,
        children: [
          LeafIconButton(
            icon: 'arrow-back',
            label: '返回上级',
            padding: 12.5,
            onTap: () {
              final parts = widget.folder.split('/')..removeLast();
              widget.onOpenFolder(parts.join('/'));
            },
          ),
          const Spacer(),
          LeafIconButton(
            icon: 'note-add',
            label: '新建文件',
            padding: 12.5,
            onTap: widget.onCreateFile,
          ),
          LeafIconButton(
            icon: 'new-folder',
            label: '新建文件夹',
            padding: 12.5,
            onTap: widget.onCreateFolder,
          ),
        ],
      ).padded(const EdgeInsets.symmetric(horizontal: 15)),
      if (widget.error case final error?)
        SelectableText(
          error,
          style: const TextStyle(color: LeafStyle.error),
        ).padded(const EdgeInsets.all(15)),
      RefreshIndicator(
        onRefresh: () async => widget.onRefresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 5),
          children: [
            LeafTap(
              radius: 0,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Row(
                  spacing: 10,
                  children: [
                    RotatedBox(
                      quarterTurns: _expanded ? 0 : 3,
                      child: leafIcon(
                        'expand-more',
                        size: 15,
                        color: LeafStyle.on3,
                      ),
                    ),
                    leafIcon('folder', size: 20, color: LeafStyle.folderGlyph),
                    Text(
                      widget.folder.isEmpty
                          ? '其他'
                          : widget.folder.split('/').last,
                    ).expanded(),
                  ],
                ),
              ),
            ),
            if (!widget.workspaceBound)
              const Padding(
                padding: EdgeInsets.all(15),
                child: Text('未绑定工作区', style: TextStyle(color: LeafStyle.on2)),
              )
            else if (_expanded && widget.files.isEmpty)
              const Padding(
                padding: EdgeInsets.all(15),
                child: Text('空文件夹', style: TextStyle(color: LeafStyle.on2)),
              ),
            if (_expanded)
              for (final row in widget.files) _entry(row.entry),
          ],
        ),
      ).expanded(),
    ],
  );

  Widget _entry(core.WorkspaceFileEntry entry) => LeafTap(
    radius: 0,
    hover: LeafStyle.s1,
    onTap: () => entry.isDirectory
        ? widget.onOpenFolder(entry.relativePath)
        : widget.onOpenFile(entry.relativePath),
    child: Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: EdgeInsets.only(left: entry.isDirectory ? 15 : 35, right: 15),
      decoration: entry.isDirectory
          ? null
          : const BoxDecoration(
              border: Border(left: BorderSide(color: LeafStyle.s3)),
            ),
      child: Row(
        spacing: 10,
        children: [
          if (entry.isDirectory)
            leafIcon('expand-more', size: 15, color: LeafStyle.on3),
          leafIcon(
            entry.isDirectory ? 'folder' : 'note-add',
            size: 20,
            color: entry.isDirectory
                ? LeafStyle.folderGlyph
                : LeafStyle.fileGlyph,
          ),
          Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ).expanded(),
        ],
      ),
    ),
  );
}
