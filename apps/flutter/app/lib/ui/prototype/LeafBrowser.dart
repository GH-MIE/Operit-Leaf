import 'dart:async';

import 'package:flutter/material.dart';

import '../features/chat/components/workspace/browser/WorkspaceBrowserViewStore.dart';
import '../features/chat/components/workspace/browser/surface/WorkspaceBrowserSurface.dart';
import 'LeafPrototypeTokens.dart';

class LeafBrowser extends StatefulWidget {
  const LeafBrowser({super.key, required this.active});
  final bool active;

  @override
  State<LeafBrowser> createState() => _BrowserState();
}

class _BrowserState extends State<LeafBrowser> {
  final _store = WorkspaceBrowserViewStore.instance;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_run(() => _store.openInitialTab()));
  }

  Future<void> _run<T>(Future<T> Function() action) async {
    try {
      await action();
      if (mounted) setState(() => _error = null);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _more() async {
    final choice = await leafChoices(context, '浏览操作', ['切换标签', '关闭标签', '浏览收藏']);
    if (!mounted || choice == null) return;
    if (choice == '关闭标签') {
      _store.closeCurrentTab();
      return;
    }
    final tabs = _store.tabs;
    final bookmarks = _store.stores.bookmarks.items;
    final labels = choice == '切换标签'
        ? [for (final tab in tabs) tab.title.isEmpty ? tab.url : tab.title]
        : [for (final item in bookmarks) item.title];
    final index = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => ListView.builder(
        shrinkWrap: true,
        itemCount: labels.length,
        itemBuilder: (_, i) => ListTile(
          title: Text(labels[i]),
          onTap: () => Navigator.pop(context, i),
        ),
      ).safe(),
    );
    if (!mounted || index == null || index < 0 || index >= labels.length) return;
    if (choice == '切换标签') {
      if (_store.tabs.any((tab) => tab.id == tabs[index].id)) _store.selectSession(tabs[index].id);
    } else {
      _store.navigateCurrent(bookmarks[index].url);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _store,
    builder: (_, __) {
      final tab = _store.currentTab;
      if (tab == null)
        return Column(
          children: [
            _bar(null),
            if (_error != null)
              SelectableText(_error!).padded(const EdgeInsets.all(15)),
          ],
        );
      return AnimatedBuilder(
        animation: tab,
        builder: (_, __) => Column(
          children: [
            _bar(tab),
            if (_error ?? tab.errorText case final error?)
              SelectableText(error).padded(const EdgeInsets.all(15)),
            if (widget.active)
              WorkspaceBrowserSurface(
                key: ValueKey(tab.id),
                tab: tab,
                store: _store,
              ).expanded(),
          ],
        ),
      );
    },
  );

  Widget _bar(WorkspaceBrowserTabState? tab) => Row(
    spacing: 5,
    children: [
      LeafIconButton(
        icon: 'arrow-back',
        label: '网页后退',
        onTap: tab == null ? null : _store.goBack,
      ),
      LeafIconButton(
        icon: 'refresh',
        label: '刷新网页',
        onTap: tab == null ? null : _store.refreshOrStop,
      ),
      Row(
            children: [
              Listener(
                onPointerDown: (event) =>
                    LeafSwipeLock(event.pointer).dispatch(context),
                child: TextFormField(
                  key: ValueKey(tab?.addressText),
                  initialValue: tab?.addressText ?? 'about:blank',
                  style: LeafStyle.text,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                  onFieldSubmitted: (url) => tab == null
                      ? unawaited(_run(() => _store.openTab(url: url)))
                      : _store.navigateCurrent(url),
                ),
              ).expanded(),
              LeafIconButton(
                icon: 'star',
                label: '收藏网页',
                padding: 0,
                color: tab != null && _store.stores.bookmarks.contains(tab.url)
                    ? Colors.black
                    : LeafStyle.on2,
                onTap: tab == null ? null : _store.toggleBookmark,
              ),
            ],
          )
          .padded(const EdgeInsets.symmetric(horizontal: 10))
          .decorated(
            BoxDecoration(
              color: LeafStyle.s1,
              borderRadius: BorderRadius.circular(995),
            ),
          )
          .expanded(),
      LeafIconButton(
        icon: 'plus',
        label: '新建标签',
        onTap: () => unawaited(_run(() => _store.openTab())),
      ),
      LeafIconButton(
        icon: 'more',
        label: '浏览菜单',
        onTap: tab == null ? null : _more,
      ),
    ],
  ).padded(const EdgeInsets.symmetric(horizontal: 15, vertical: 5));
}
