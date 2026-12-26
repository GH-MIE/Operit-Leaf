import 'dart:async';

import 'package:flutter/material.dart';
import 'package:operit_folder_access/operit_folder_access.dart';

import '../../core/application/CoreApplicationService.dart';
import '../../core/backup/ChatBackupService.dart';
import 'LeafSettingsContent.dart';
import '../../core/host/ComposeWebViewControllerBridge.dart';
import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/runtime/RuntimeBootstrapManager.dart';
import '../../core/host/browser/RuntimeBrowserOwnerHost.dart';
import '../common/AppPeerDialogHost.dart';
import '../features/onboarding/OnboardingAgreement.dart';
import '../features/packages/screens/ToolPkgComposeDslWebView.dart';
import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentBootstrap extends StatefulWidget {
  const LeafAgentBootstrap({
    super.key,
    required this.clients,
    required this.child,
  });

  final GeneratedCoreProxyClients clients;
  final Widget child;

  @override
  State<LeafAgentBootstrap> createState() => _LeafAgentBootstrapState();
}

class _LeafAgentBootstrapState extends State<LeafAgentBootstrap> with WidgetsBindingObserver {
  final _runtime = RuntimeBootstrapManager.instance;
  final _runtimeRoot = TextEditingController();
  final _workspaceRoot = TextEditingController();
  StreamSubscription<Object>? _startupErrors;
  void Function()? _unregisterCompose;
  String? _error;
  String? _serviceError;
  late String _identity;
  bool _accepted = false;
  bool _ready = false;
  bool _busy = true;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _identity = _runtime.activeIdentity.id;
    _runtime.addListener(_runtimeChanged);
    _serviceError = CoreApplicationService.instance
        .consumeStartupError()
        ?.toString();
    _startupErrors = CoreApplicationService.instance.startupErrors.listen((
      error,
    ) {
      if (mounted) setState(() => _serviceError = error.toString());
    });
    _unregisterCompose = const ComposeWebViewControllerBridge().registerHandler(
      ComposeDslWebViewHostRegistry.handleControllerCommand,
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _epoch++;
    _runtime.removeListener(_runtimeChanged);
    _startupErrors?.cancel();
    _unregisterCompose?.call();
    _runtimeRoot.dispose();
    _workspaceRoot.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ready && state == AppLifecycleState.resumed) unawaited(ChatBackupService.instance.checkAndBackup());
  }

  void _runtimeChanged() {
    final identity = _runtime.activeIdentity.id;
    if (identity != _identity) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
    if (identity != _identity || !_runtime.runtimeConfigured && _ready) {
      _identity = identity;
      _accepted = false;
      _ready = false;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_runtime.runtimeConfigured) {
        final version = await widget.clients.preferencesPreferenceStorageManager
            .getPreference(
              fileName: 'onboarding_preferences',
              key: 'accepted_agreement_version',
            );
        if (!mounted || epoch != _epoch) return;
        _accepted = version == OnboardingAgreement.version;
        _ready = _accepted;
        if (_ready) {
          await LeafSettingsContent.loadScale(widget.clients);
          unawaited(ChatBackupService.instance.checkAndBackup());
        }
      } else {
        final paths = await _runtime.localRuntimeStorageDefaultPaths();
        if (!mounted || epoch != _epoch) return;
        _runtimeRoot.text = paths.runtimeRoot;
        _workspaceRoot.text = paths.workspaceRoot;
      }
    } catch (error) {
      if (mounted && epoch == _epoch) _error = error.toString();
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    if (_busy || !_accepted) return;
    final epoch = ++_epoch;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!_runtime.runtimeConfigured) {
        final runtimeRoot = _runtimeRoot.text.trim();
        final workspaceRoot = _workspaceRoot.text.trim();
        if (runtimeRoot.isEmpty || workspaceRoot.isEmpty) {
          throw const FormatException('请填写运行目录与工作目录');
        }
        await _runtime.localRuntimeStoragePathsForRoots(
          runtimeRoot,
          workspaceRoot,
        );
        await _runtime.confirmLocalRuntimeStorage(runtimeRoot, workspaceRoot);
      }
      if (!mounted || epoch != _epoch) return;
      await widget.clients.preferencesPreferenceStorageManager.setPreference(
        fileName: 'onboarding_preferences',
        key: 'accepted_agreement_version',
        value: OnboardingAgreement.version,
      );
      if (mounted && epoch == _epoch) _ready = true;
    } catch (error) {
      if (mounted && epoch == _epoch) _error = error.toString();
    } finally {
      if (mounted && epoch == _epoch) setState(() => _busy = false);
    }
  }

  Future<void> _agreement() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('用户协议'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 15,
        children: [
          for (final paragraph in OnboardingAgreement.paragraphs['zh']!)
            Text(paragraph),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return RuntimeBrowserOwnerHost(
        child: LocalDirectoryPickerHost(stringsFor: localDirectoryPickerCopy, child: AppPeerDialogHost(
          key: ValueKey(_identity),
          clients: widget.clients,
          enabled: true,
          child: Column(
            children: [
              if (_serviceError case final String error)
                MaterialBanner(
                  content: Text('运行服务异常：$error'),
                  actions: [
                    TextButton(
                      onPressed: () => setState(() => _serviceError = null),
                      child: const Text('关闭'),
                    ),
                  ],
                ).safe(bottom: false),
              (widget.child).expanded(),
            ],
          ),
        )),
      );
    }
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(25),
        children: [
          const Text(
            '启用 Agent',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 15),
            child: Text(
              '模型负责规划，Core 负责执行。工具使用遵循权限设置，敏感操作需确认。',
              style: TextStyle(color: LeafStyle.on2),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (!_runtime.runtimeConfigured) ...[
            TextField(
              controller: _runtimeRoot,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: '运行目录'),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _workspaceRoot,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: '工作目录'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Text('请使用不同目录。只在确认后初始化本机运行环境。'),
            ),
          ],
          TextButton(onPressed: _agreement, child: const Text('阅读用户协议')),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('已阅读并同意用户协议'),
            value: _accepted,
            onChanged: _busy
                ? null
                : (value) => setState(() => _accepted = value == true),
          ),
          if (_error case final String error)
            SelectableText(
              error,
              style: const TextStyle(color: LeafStyle.error),
            ),
          const SizedBox(height: 15),
          FilledButton(
            onPressed: !_busy && _accepted ? _confirm : null,
            child: const Text('确认启用'),
          ),
          if (_error != null)
            TextButton(
              onPressed: _busy ? null : _load,
              child: const Text('重新加载'),
            ),
        ],
      ).safe(),
    );
  }
}
