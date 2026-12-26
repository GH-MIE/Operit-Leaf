import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:operit2/l10n/AppLocalization.dart';

import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../core/runtime/RuntimeBootstrapManager.dart';
import '../common/host_permission_copy.dart';
import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentTools extends StatefulWidget {
  const LeafAgentTools({super.key, required this.clients});
  final GeneratedCoreProxyClients clients;

  @override
  State<LeafAgentTools> createState() => _LeafAgentToolsState();
}

class _LeafAgentToolsState extends State<LeafAgentTools>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('operit/runtime');
  late final String _identity;
  core.RuntimeHostDescriptor? _host;
  core.AiPermissionMode? _mode;
  bool? _enabled;
  Map<String, String> _statuses = const {};
  bool _busy = false;
  String? _pending, _error;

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
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<Map<String, String>> _snapshot(String id) async {
    final values = await _channel.invokeMapMethod<Object?, Object?>(
      'hostOnboardingPermissionSnapshot',
      {'hostId': id},
    );
    if (values == null) throw StateError('权限快照为空');
    return values.map(
      (key, value) =>
          MapEntry(key as String, (value as Map)['status'] as String),
    );
  }

  Future<void> _load() async {
    if (_busy || !_active) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final host = await widget.clients.servicesRuntimeHostInfoService
          .runtimeHostDescriptor();
      final mode = await widget.clients.permissionsToolPermissionSystem
          .getAiPermissionMode();
      final enabled = await widget.clients.preferencesApiPreferences
          .enableToolsFlow()
          .first;
      final statuses = host.onboardingRequirements.isEmpty
          ? <String, String>{}
          : await _snapshot(host.id);
      if (_active)
        setState(() {
          _host = host;
          _mode = mode;
          _enabled = enabled;
          _statuses = statuses;
        });
    } catch (value) {
      if (mounted) setState(() => _error = value.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmFull() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('确认完全访问'),
          content: Text(
            '${context.l10n.settingsToolsFullAccessDescription}\n仅应用内策略会改变，系统权限仍需您授权。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认'),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _change({core.AiPermissionMode? mode, bool? enabled}) async {
    if (_busy || !_active || mode == _mode && enabled == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if ((mode == core.AiPermissionMode.full ||
              enabled == true && _mode == core.AiPermissionMode.full) &&
          !await _confirmFull())
        return;
      _checkIdentity();
      if (mode != null)
        await widget.clients.permissionsToolPermissionSystem
            .saveAiPermissionMode(mode: mode);
      if (enabled != null)
        await widget.clients.preferencesApiPreferences.saveEnableTools(
          isEnabled: enabled,
        );
      if (_active)
        setState(() {
          if (mode != null) _mode = mode;
          if (enabled != null) _enabled = enabled;
        });
    } catch (value) {
      if (mounted) setState(() => _error = value.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request(String id) async {
    final host = _host;
    if (host == null || _pending != null || _busy || !_active) return;
    setState(() {
      _pending = id;
      _error = null;
    });
    try {
      await _channel.invokeMethod<void>('hostOnboardingRequestPermission', {
        'hostId': host.id,
        'requirementId': id,
      });
      final statuses = await _snapshot(host.id);
      if (_active) setState(() => _statuses = statuses);
    } catch (value) {
      if (mounted) setState(() => _error = value.toString());
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  Widget _modeTile(
    core.AiPermissionMode mode,
    String label,
    String description,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 5),
    leading: Icon(
      _mode == mode
          ? Icons.check_circle_rounded
          : Icons.radio_button_unchecked_rounded,
    ),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(description),
    onTap: _busy || _mode == null ? null : () => _change(mode: mode),
  );

  Widget _permission(core.HostOnboardingRequirement requirement) {
    final status = _statuses[requirement.id] ?? requirement.status.value;
    final action = requirement.action.value;
    final canRequest =
        action == 'OpenSystemSettings' ||
        status != 'Satisfied' &&
            status != 'Unavailable' &&
            ['RuntimePermission', 'HostManaged'].contains(action);
    final copy = hostPermissionCopy(
      context.l10n,
      requirement.id,
      hostTitle: requirement.title,
      hostDescription: requirement.description,
    );
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 5),
      title: Text(copy.title),
      subtitle: Text(
        '${copy.description}\n${switch (status) {
          'Satisfied' => '已授权',
          'Missing' => '未授权',
          'Unavailable' => '不可用',
          _ => status,
        }}',
      ),
      trailing: canRequest
          ? TextButton(
              onPressed: _busy || _pending != null
                  ? null
                  : () => _request(requirement.id),
              child: Text(
                _pending == requirement.id
                    ? '等待授权'
                    : action == 'OpenSystemSettings'
                    ? '打开设置'
                    : '申请授权',
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n, host = _host;
    return ListView(
      padding: const EdgeInsets.all(15),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error != null)
          SelectableText(
            _error!,
            style: const TextStyle(color: LeafPrototypeTokens.error),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('工具开关'),
          subtitle: const Text('允许模型调用工具，执行仍受权限模式与系统授权限制。'),
          value: _enabled ?? false,
          onChanged: _busy || _enabled == null
              ? null
              : (value) => _change(enabled: value),
        ),
        _modeTile(
          core.AiPermissionMode.disabled,
          '禁用工具',
          l10n.settingsToolsDisabledDescription,
        ),
        _modeTile(
          core.AiPermissionMode.readOnly,
          '只读访问',
          l10n.settingsToolsReadOnlyDescription,
        ),
        _modeTile(
          core.AiPermissionMode.workspaceWrite,
          '工作读写',
          l10n.settingsToolsReadWriteDescription,
        ),
        _modeTile(
          core.AiPermissionMode.full,
          '完全访问',
          l10n.settingsToolsFullAccessDescription,
        ),
        if (host != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Text(
              host.displayName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          for (final requirement in host.onboardingRequirements)
            _permission(requirement),
        ],
        TextButton(onPressed: _busy ? null : _load, child: const Text('刷新状态')),
      ],
    );
  }
}
