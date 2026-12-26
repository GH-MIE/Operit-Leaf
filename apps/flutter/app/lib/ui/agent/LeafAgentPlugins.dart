import 'package:flutter/material.dart';

import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/runtime/RuntimeBootstrapManager.dart';
import '../features/packages/model/ExtensionCatalogController.dart';
import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentPlugins extends StatefulWidget {
  const LeafAgentPlugins({super.key, required this.clients});
  final GeneratedCoreProxyClients clients;

  @override
  State<LeafAgentPlugins> createState() => _LeafAgentPluginsState();
}

class _LeafAgentPluginsState extends State<LeafAgentPlugins> {
  late final _catalog = ExtensionCatalogController.of(widget.clients);
  String? _error;

  late final String _identity;
  bool get _active =>
      mounted &&
      _identity == RuntimeBootstrapManager.instance.activeIdentity.id;
  void _checkIdentity() {
    if (!_active) throw StateError('运行身份已变更，请重新打开配置');
  }

  @override
  void initState() {
    super.initState();
    _identity = RuntimeBootstrapManager.instance.activeIdentity.id;
    _catalog.attach();
  }

  @override
  void dispose() {
    _catalog.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _catalog,
    builder: (context, _) => ListView(
      padding: const EdgeInsets.all(15),
      children: [
        if (_catalog.loading) const LinearProgressIndicator(),
        if (_error ?? _catalog.error case final error?)
          Text(error, style: const TextStyle(color: LeafPrototypeTokens.error)),
        const Text('仅已启用的扩展会交由 Core 使用；启用不等于授予系统权限。'),
        if (_catalog.snapshot case final snapshot?) ...[
          if (snapshot.installed.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Text('尚未安装扩展'),
            ),
          for (final entry in snapshot.installed)
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 5),
              title: Text(entry.displayName),
              subtitle: Text('${entry.kind} · ${entry.runtimeState}'),
              value:
                  _catalog.pendingEnabled(
                    ExtensionCatalogController.entryKey(entry),
                  ) ??
                  ExtensionCatalogController.isEnabled(entry),
              onChanged:
                  !_active ||
                      _catalog.loading ||
                      _catalog.error != null ||
                      _catalog.isBusy(
                        ExtensionCatalogController.entryKey(entry),
                      )
                  ? null
                  : (enabled) async {
                      if (enabled) {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('启用扩展'),
                            content: Text(
                              '允许 Core 加载「${entry.displayName}」？请先确认来源可信。',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('取消'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('启用'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true || !mounted) return;
                      }
                      try {
                        await _catalog.setEnabled(entry, enabled);
                      } catch (value) {
                        if (mounted) setState(() => _error = value.toString());
                      }
                    },
            ),
        ],
        TextButton(
          onPressed: () => _catalog.refresh(),
          child: const Text('刷新扩展'),
        ),
      ],
    ),
  );
}
