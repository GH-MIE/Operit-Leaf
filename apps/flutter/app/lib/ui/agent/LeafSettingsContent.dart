import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/backup/ChatBackupService.dart';
import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../../core/runtime/RuntimeBootstrapManager.dart';
import '../leaf/LeafStyle.dart';

const _scales = [0.85, 1.0, 1.15, 1.35];
const _sources = [
  core.LocalModelSourceKind.huggingFace,
  core.LocalModelSourceKind.modelScope,
  core.LocalModelSourceKind.hfMirror,
];

Widget leafSettingsContent(String title, GeneratedCoreProxyClients clients) =>
    LeafSettingsContent(title: title, clients: clients);

class LeafSettingsContent extends StatefulWidget {
  const LeafSettingsContent({
    super.key,
    required this.title,
    required this.clients,
  });
  final String title;
  final GeneratedCoreProxyClients clients;
  static final leafTextScale = ValueNotifier<double>(1);

  static Future<void> loadScale(GeneratedCoreProxyClients clients) async {
    final identity = RuntimeBootstrapManager.instance.activeIdentity.id;
    try {
      final value = await clients.preferencesPreferenceStorageManager
          .getPreference(fileName: 'leaf_settings', key: 'leaf_text_scale');
      final scale = double.tryParse('$value');
      if (identity == RuntimeBootstrapManager.instance.activeIdentity.id)
        leafTextScale.value = _scales.contains(scale) ? scale! : 1;
    } catch (_) {}
  }

  @override
  State<LeafSettingsContent> createState() => _SettingsState();
}

class _SettingsState extends State<LeafSettingsContent> {
  final _backup = ChatBackupService.instance;
  late final _identity = RuntimeBootstrapManager.instance.activeIdentity.id;
  bool _busy = false, _polling = false;
  String? _error;
  Timer? _poll;
  List<core.LocalModelCatalogStatus> _catalog = [];
  List<core.LocalModelInstallStatus> _statuses = [];
  List<core.UsageRequestRecord> _records = [];
  core.LocalModelRegistrySnapshot? _registry;
  bool get _active =>
      mounted &&
      _identity == RuntimeBootstrapManager.instance.activeIdentity.id;

  @override
  void initState() {
    super.initState();
    if (!['外观交互', '关于软件'].contains(widget.title)) unawaited(_run(_load));
    if (widget.title == '本地模型')
      _poll = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshStatus(),
      );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _run<T>(
    Future<T> Function() action, {
    bool reload = false,
  }) async {
    if (!_active || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (reload && _active) await _load();
    } catch (error) {
      if (_active) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshStatus() async {
    if (!_active || _polling) return;
    _polling = true;
    try {
      final statuses = await widget.clients.servicesLocalModelService
          .getInstallStatuses();
      if (_active) setState(() => _statuses = statuses);
    } catch (error) {
      if (_active) setState(() => _error = '$error');
    } finally {
      _polling = false;
    }
  }

  Future<void> _load() async {
    switch (widget.title) {
      case '数据备份':
        await _backup.validateDirectory();
      case '本地模型':
        final service = widget.clients.servicesLocalModelService;
        final values = await Future.wait<Object>([
          service.getCatalogStatus(),
          service.getRegistry(),
          service.getInstallStatuses(),
        ]);
        if (!_active) return;
        _catalog = values[0] as List<core.LocalModelCatalogStatus>;
        _registry = values[1] as core.LocalModelRegistrySnapshot;
        _statuses = values[2] as List<core.LocalModelInstallStatus>;
      case '用量报告':
        _records = await widget.clients.repositoryUsageStatisticsStore
            .getAllRequestRecords();
    }
  }

  Future<void> _scale() async {
    final choice = await leafChoices(context, '字体缩放', [
      for (final scale in _scales) '$scale',
    ]);
    if (choice == null) return;
    final scale = double.parse(choice);
    await _run(() async {
      await widget.clients.preferencesPreferenceStorageManager.setPreference(
        fileName: 'leaf_settings',
        key: 'leaf_text_scale',
        value: scale,
      );
      if (_active) LeafSettingsContent.leafTextScale.value = scale;
    });
  }

  Future<void> _source() async {
    const names = ['Hugging Face', 'ModelScope', 'HF 镜像'];
    final choice = await leafChoices(context, '下载来源', names);
    if (choice != null)
      await _run(
        () => widget.clients.servicesLocalModelService.setPreferredSource(
          sourceKind: _sources[names.indexOf(choice)],
        ),
        reload: true,
      );
  }

  core.LocalModelInstallStatus? _status(core.LocalModelCatalogStatus item) =>
      _statuses
          .where(
            (status) =>
                status.modelId == item.manifest.id &&
                status.version == item.manifest.version,
          )
          .firstOrNull;

  Future<void> _model(core.LocalModelCatalogStatus item) async {
    final service = widget.clients.servicesLocalModelService,
        model = item.manifest;
    final running = [
      core.LocalModelInstallPhase.preparing,
      core.LocalModelInstallPhase.engine,
      core.LocalModelInstallPhase.model,
      core.LocalModelInstallPhase.cancelling,
    ].contains(_status(item)?.phase);
    final choice = await leafChoices(
      context,
      model.displayName,
      item.installedModel != null
          ? ['校验', '删除']
          : running
          ? ['暂停下载']
          : item.platformCompatible
          ? ['安装']
          : [],
    );
    if (!_active || choice == null) return;
    if (choice == '删除' &&
        (await leafPrompt(
              context,
              '输入“删除”确认移除 ${model.displayName}',
            ))?.trim() !=
            '删除')
      return;
    await _run(() async {
      switch (choice) {
        case '安装':
          await service.installModel(modelId: model.id, version: model.version);
        case '暂停下载':
          await service.cancelInstall(
            modelId: model.id,
            version: model.version,
          );
        case '校验':
          await service.verifyModel(modelId: model.id, version: model.version);
        case '删除':
          if (model.kind == core.LocalModelKind.chat)
            await service.unloadChatModel();
          if (!_active) return;
          await service.deleteModel(modelId: model.id, version: model.version);
      }
    }, reload: true);
  }

  Future<void> _restore() async => _run(
    () => _backup.restoreSnapshot(
      confirm: (name, preview) async =>
          _active &&
          (await leafPrompt(
                context,
                '恢复 $name：${preview.chats} 会话 ${preview.messages} 消息，输入“恢复”确认',
              ))?.trim() ==
              '恢复',
    ),
  );

  Widget _button(String label, VoidCallback action) =>
      leafAction(label, _busy ? null : action);
  Widget _heading(String title, {bool refresh = false}) => leafRow([
    Text(
      title,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    ).expanded(),
    if (refresh)
      LeafIconButton(
        icon: 'refresh',
        label: '刷新',
        onTap: _busy ? null : () => _run(_load),
      ),
  ], spacing: 0);

  List<Widget> _content() => switch (widget.title) {
    '外观交互' => [
      _heading('固定外观'),
      const Text('白色为主，黑色为辅。沿用示例圆角与动效。'),
      _heading('字体缩放'),
      Text('当前 ${LeafSettingsContent.leafTextScale.value}'),
      _button('选择字号', _scale),
    ],
    '数据备份' => [
      _heading('备份目录'),
      Text(_backup.directory?.label ?? '尚未设置可用目录'),
      if (_backup.error case final error?)
        Text(error, style: LeafStyle.failure),
      Wrap(
        spacing: 5,
        children: [
          _button('选择目录', () => _run(_backup.selectDirectory)),
          _button('立即备份', () => _run(_backup.backupNow)),
          _button('恢复备份', _restore),
        ],
      ),
    ],
    '本地模型' => [
      _heading('本地模型', refresh: true),
      Text(
        '下载源 ${_registry?.preferredSourceKind ?? _sources.first} · 引擎 ${_registry?.installedEngines.length ?? 0}',
      ),
      _button('切换来源', _source),
      for (final item in _catalog)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(item.manifest.displayName),
          subtitle: Text(
            '${item.installedModel != null ? '已安装' : '未安装'} · ${item.platformCompatible ? '兼容' : '不兼容'}${_status(item) == null ? '' : '\n${_status(item)!.phase} ${_status(item)!.downloadedBytes}/${_status(item)!.totalBytes}'}',
          ),
          trailing: _button('操作', () => _model(item)),
        ),
    ],
    '用量报告' => [
      _heading('用量报告', refresh: true),
      Text(
        '总请求 ${_records.length} · 输入 ${_records.fold<int>(0, (sum, record) => sum + record.inputTokens)} · 输出 ${_records.fold<int>(0, (sum, record) => sum + record.outputTokens)}',
      ),
      for (final record in ([
        ..._records,
      ]..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs))).take(15))
        Text(
          '${record.provider} · ${record.modelName} · ${record.inputTokens}/${record.outputTokens}',
        ),
    ],
    '关于软件' => [
      _heading('Operit Leaf'),
      const Text('开源 Agent 客户端 · AGPL-3.0'),
      _heading('致谢'),
      const Text('核心能力来自上游 Operit2，感谢 AAswordman 及其贡献者。'),
      const SelectableText('https://github.com/AAswordman/Operit2'),
    ],
    _ => throw ArgumentError('未知设置项：${widget.title}'),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_backup, LeafSettingsContent.leafTextScale]),
    builder: (_, __) => ListView(
      padding: const EdgeInsets.all(15),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error case final error?)
          SelectableText(error, style: LeafStyle.failure),
        ..._content(),
      ],
    ),
  );
}
