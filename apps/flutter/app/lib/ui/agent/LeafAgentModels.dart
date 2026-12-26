import 'package:flutter/material.dart';

import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/runtime/RuntimeBootstrapManager.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../prototype/LeafPrototypeTokens.dart';

class LeafAgentModels extends StatefulWidget {
  const LeafAgentModels({super.key, required this.clients, this.chatId});
  final GeneratedCoreProxyClients clients;
  final String? chatId;

  @override
  State<LeafAgentModels> createState() => _LeafAgentModelsState();
}

class _LeafAgentModelsState extends State<LeafAgentModels> {
  final _name = TextEditingController(text: '兼容服务');
  final _endpoint = TextEditingController();
  final _key = TextEditingController();
  final _model = TextEditingController();
  List<core.ProviderProfile> _providers = const [];
  List<core.AvailableProviderModel> _models = const [];
  core.FunctionModelBinding? _binding;
  String? _id, _error, _message;
  String _type = 'OPENAI_GENERIC';
  bool _busy = false, _new = false, _reveal = false;

  core.ProviderProfile? get _provider =>
      _providers.where((p) => p.id == _id).firstOrNull;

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
    _run(_read);
  }

  @override
  void dispose() {
    for (final controller in [_name, _endpoint, _key, _model]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? message}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = _message = null;
    });
    try {
      await action();
      if (mounted && message != null) setState(() => _message = message);
    } catch (value) {
      if (mounted) setState(() => _error = value.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _choose(String? id) {
    _id = id;
    _endpoint.text = _provider?.endpoint ?? '';
    _model.text = _provider?.id == _binding?.providerId
        ? _binding!.modelId
        : _provider?.models.firstOrNull?.id ?? '';
    _key.clear();
    _models = const [];
  }

  Future<void> _read() async {
    final providers = await widget.clients.preferencesModelConfigManager
        .getProviderProfiles();
    final binding = await widget.clients.preferencesFunctionalConfigManager
        .getModelBindingForFunction(functionType: core.FunctionType.chat);
    if (!mounted) return;
    setState(() {
      _providers = providers;
      _binding = binding;
      final id = providers.any((p) => p.id == _id)
          ? _id
          : providers.any((p) => p.id == binding.providerId)
          ? binding.providerId
          : providers.firstOrNull?.id;
      _choose(id);
      _new = providers.isEmpty;
    });
  }

  Future<core.ProviderProfile> _persistProvider() async {
    _checkIdentity();
    final endpoint = _endpoint.text.trim(), key = _key.text;
    final uri = Uri.tryParse(endpoint);
    if (uri == null ||
        !uri.hasAuthority ||
        !['https', 'http'].contains(uri.scheme)) {
      throw const FormatException('请填写有效 API Endpoint');
    }
    final manager = widget.clients.preferencesModelConfigManager;
    core.ProviderProfile saved;
    if (_new) {
      final name = _name.text.trim();
      if (name.isEmpty) throw const FormatException('请填写服务名称');
      saved = await widget.clients.application.createProviderProfile(
        provider: core.ProviderProfile(
          id: '',
          name: name,
          providerTypeId: _type,
          providerType: core.ApiProviderType.fromJson(_type),
          authMethodId: null,
          endpoint: endpoint,
          apiKey: key,
          useMultipleApiKeys: false,
          apiKeyPool: const [],
          currentKeyIndex: 0,
          keyRotationMode: 'STICKY_FAILOVER',
          customHeaders: '{}',
          requestLimitPerMinute: 0,
          maxConcurrentRequests: 0,
          anthropicPromptCachePolicy:
              core.AnthropicPromptCachePolicy.fiveMinutes,
          models: const [],
          priceRate: null,
          rateWindows: const [],
        ),
      );
    } else {
      final id = _id;
      if (id == null) throw StateError('请选择模型服务');
      final latest = await manager.getProviderProfile(providerId: id);
      if (key.isNotEmpty &&
          (latest.useMultipleApiKeys ||
              latest.authMethodId != null &&
                  latest.authMethodId != 'api_key')) {
        throw StateError('此服务使用密钥池或独立授权，请留空保留原凭据');
      }
      _checkIdentity();
      saved = core.ProviderProfile.fromJson({
        ...latest.toJson(),
        'endpoint': endpoint,
        if (key.isNotEmpty) 'apiKey': key,
      });
      saved = await manager.updateProviderProfile(provider: saved);
    }
    _checkIdentity();
    if (mounted)
      setState(() {
        _providers = [..._providers.where((p) => p.id != saved.id), saved];
        _id = saved.id;
        _new = false;
        _key.clear();
      });
    return saved;
  }

  Future<void> _save() => _run(() async {
    final model = _model.text.trim(), chatId = widget.chatId;
    if (model.isEmpty) throw const FormatException('请填写模型 ID');
    final available = _models.where((m) => m.modelId == model).firstOrNull;
    final saved = await _persistProvider();
    final manager = widget.clients.preferencesModelConfigManager;
    if (!saved.models.any((m) => m.id == model)) {
      if (available == null) {
        await manager.createProviderModel(providerId: saved.id, modelId: model);
      } else {
        await manager.addProviderModelFromAvailable(
          providerId: saved.id,
          model: available,
        );
      }
    }
    _checkIdentity();
    await widget.clients.preferencesFunctionalConfigManager.setModelForFunction(
      functionType: core.FunctionType.chat,
      providerId: saved.id,
      modelId: model,
    );
    if (chatId != null && chatId.isNotEmpty) {
      await widget.clients.chatRuntimeHolderMain.setChatModelBinding(
        chatId: chatId,
        binding: core.FunctionModelBinding(
          providerId: saved.id,
          modelId: model,
          followsChat: false,
        ),
      );
    }
    await _read();
  }, message: '模型配置已保存');

  Future<void> _fetch() => _run(() async {
    final saved = await _persistProvider();
    final models = await widget.clients.application.getAvailableProviderModels(
      providerId: saved.id,
    );
    if (mounted)
      setState(() {
        _models = models;
        if (models.isEmpty) _message = '未返回模型，可手填模型 ID';
      });
  });

  Future<void> _enableModelTools() => _run(() async {
    final manager = widget.clients.preferencesModelConfigManager;
    final id = _id, modelId = _model.text.trim();
    if (id == null || modelId.isEmpty) throw StateError('请先保存模型配置');
    final model = await manager.getModelProfile(
      providerId: id,
      modelId: modelId,
    );
    final data = model.toJson();
    (data['capabilitiesOverride'] as Map)['toolCall'] = true;
    (data['requestOverride'] as Map)['supportsStructuredTools'] = true;
    _checkIdentity();
    await manager.updateModelProfile(
      providerId: id,
      model: core.ModelProfile.fromJson(data),
    );
  }, message: '模型工具调用已启用');

  Future<void> _test() => _run(() async {
    final id = _id, model = _model.text.trim();
    if (id == null || model.isEmpty) throw StateError('请先保存模型配置');
    final report = await widget.clients.application.testModelConnection(
      providerId: id,
      modelId: model,
    );
    if (!mounted) return;
    setState(
      () => _message = [
        for (final item in report.items)
          '${item.type}：${item.success ? '通过' : item.error ?? '未通过'}',
      ].join('\n'),
    );
  });

  Widget _field(
    String label,
    TextEditingController controller, {
    bool secret = false,
  }) => TextField(
    controller: controller,
    obscureText: secret && !_reveal,
    autocorrect: !secret,
    enableSuggestions: !secret,
    enabled: !_busy,
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(15),
    children: [
      if (_busy) const LinearProgressIndicator(),
      if (_error != null)
        SelectableText(
          _error!,
          style: const TextStyle(color: LeafPrototypeTokens.error),
        ),
      if (_message != null) SelectableText(_message!),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 15,
        children: [
          if (!_new && _providers.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey(_id),
              initialValue: _id,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '模型服务'),
              items: [
                for (final p in _providers)
                  DropdownMenuItem(value: p.id, child: Text(p.name)),
              ],
              onChanged: _busy ? null : (id) => setState(() => _choose(id)),
            ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _new = !_new;
                    _models = const [];
                    _key.clear();
                    if (!_new) _choose(_id);
                  }),
            child: Text(_new ? '选择已有服务' : '新增模型服务'),
          ),
          if (_new) ...[
            _field('服务名称', _name),
            DropdownButtonFormField<String>(
              initialValue: _type,
              isExpanded: true,
              items: [
                for (final type in [
                  'OPENAI_GENERIC',
                  'ANTHROPIC_GENERIC',
                  'GEMINI_GENERIC',
                ])
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: _busy ? null : (type) => setState(() => _type = type!),
            ),
          ],
          _field('API Endpoint', _endpoint),
          Row(
            children: [
              Expanded(child: _field('API Key · 留空保留原值', _key, secret: true)),
              IconButton(
                onPressed: () => setState(() => _reveal = !_reveal),
                icon: Icon(_reveal ? Icons.visibility_off : Icons.visibility),
              ),
            ],
          ),
          _field('模型 ID', _model),
          if (_models.isNotEmpty)
            DropdownButtonFormField<String>(
              key: ValueKey(_models),
              isExpanded: true,
              decoration: const InputDecoration(labelText: '可用模型'),
              items: [
                for (final model in _models)
                  DropdownMenuItem(
                    value: model.modelId,
                    child: Text(model.modelId),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (id) {
                      if (id != null) _model.text = id;
                    },
            ),
          const Text('保存后用于默认聊天与当前会话。自定义模型若支持工具调用，请再启用；高级参数与原凭据保持不变。'),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('保存模型配置'),
          ),
          Wrap(
            spacing: 5,
            children: [
              TextButton(
                onPressed: _busy ? null : _enableModelTools,
                child: const Text('启用模型工具调用'),
              ),
              TextButton(
                onPressed: _busy ? null : _fetch,
                child: const Text('加载模型'),
              ),
              TextButton(
                onPressed: _busy ? null : _test,
                child: const Text('测试连接'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _run(_read),
                child: const Text('重新加载'),
              ),
            ],
          ),
          if (_binding case final binding?) Text('默认模型：${binding.modelId}'),
        ],
      ),
    ],
  );
}
