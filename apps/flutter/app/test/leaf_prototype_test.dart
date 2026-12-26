import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/bridge/OperitRuntimeBridge.dart';
import 'package:operit2/core/link/CoreLinkCodec.dart';
import 'package:operit2/core/link/CoreLinkProtocol.dart';
import 'package:operit2/core/logging/ClientLogger.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart'
    as core_proxy;
import 'package:operit2/ui/features/chat/viewmodel/ChatViewModel.dart';
import 'package:operit2/ui/prototype/LeafPrototypeDrawer.dart';
import 'package:operit2/ui/prototype/LeafPrototypeHost.dart';
import 'package:operit2/ui/prototype/LeafPrototypeSettings.dart';
import 'package:operit2/ui/prototype/LeafPrototypeTokens.dart';
import 'package:operit2/ui/prototype/LeafPrototypeWorkspace.dart';
import 'package:operit2/ui/agent/LeafAgentSession.dart';
import 'package:operit2/ui/agent/LeafAgentModels.dart';
import 'package:operit2/ui/agent/LeafAgentTools.dart';

import 'support/semantic_markdown_fixture.dart';

Finder _control(String label) => find.byWidgetPredicate(
  (widget) => widget is LeafTap && widget.label == label,
);

Map<String, Object?> _modelFixture(String id) => {
  'id': id,
  'custom': true,
  'pricingOverride': null,
  'contextOverride': null,
  'capabilitiesOverride': {
    'directImage': null,
    'directAudio': null,
    'directVideo': null,
    'toolCall': true,
  },
  'builtinToolsOverride': null,
  'requestOverride': {
    'supportsStructuredTools': true,
    'anthropicPromptCachePolicy': null,
  },
  'listed': null,
  'thinkingOverride': null,
  'thinkingLevel': null,
  'parameters': [],
  'summary': {'enableSummary': true, 'summaryTokenThreshold': 0.85},
  'localRuntime': {
    'inferenceBindingKey': '',
    'mnnForwardType': 0,
    'mnnThreadCount': 4,
    'llamaThreadCount': 4,
    'llamaContextSize': 2048,
    'llamaBatchSize': 512,
    'llamaUBatchSize': 512,
    'llamaGpuLayers': 0,
    'llamaUseMmap': false,
    'llamaFlashAttention': false,
    'llamaKvUnified': true,
    'llamaOffloadKqv': false,
  },
};

Map<String, Object?> _providerFixture() => {
  'id': 'provider-1',
  'name': '测试服务',
  'providerTypeId': 'OPENAI_GENERIC',
  'providerType': 'OPENAI_GENERIC',
  'authMethodId': 'api_key',
  'endpoint': 'https://example.test/v1/chat/completions',
  'apiKey': 'fixture-key',
  'useMultipleApiKeys': false,
  'apiKeyPool': [],
  'currentKeyIndex': 0,
  'keyRotationMode': 'STICKY_FAILOVER',
  'customHeaders': '{"X-Fixture":"keep"}',
  'requestLimitPerMinute': 15,
  'maxConcurrentRequests': 5,
  'anthropicPromptCachePolicy': 'FiveMinutes',
  'priceRate': null,
  'rateWindows': [],
  'models': [_modelFixture('model-1')],
};

class _ChatContractBridge extends OperitRuntimeBridge {
  _ChatContractBridge({String? currentId = chatId})
    : _currentId = currentId,
      _currentState = {..._state, 'currentChatId': currentId};
  String? _currentId;
  Map<String, Object?> _currentState;
  final selections = StreamController<String?>.broadcast();
  final profiles = <Map<String, Object?>>[_providerFixture()];
  String boundModel = 'model-1',
      permissionMode = 'ReadOnly',
      submitAction = 'Allow';
  String? replacement;
  Object? sendFailure;
  bool enableTools = true;
  Completer<void>? listGate;
  Completer<void>? hookGate, cancelGate, createGate;
  final _stateDeltas = <String, Map<String, Object?>>{};
  final calls = <CoreCallRequest>[];
  final watches = <String, int>{};
  final messages = StreamController<List<Object?>>.broadcast();
  final states = StreamController<Map<String, Object?>>.broadcast();
  final histories = StreamController<List<Object?>>.broadcast();
  final sent = <String>[];
  List<Object?> _snapshot = const [];

  static const chatId = 'chat-1';
  static const otherChatId = 'chat-2';
  static final _state = <String, Object?>{
    'currentChatId': chatId,
    'currentChatTitle': '真实会话',
    'currentWorkspacePath': null,
    'currentFileDirectory': null,
    'isLoading': false,
    'inputProcessingState': core_proxy.InputProcessingState.idle().toJson(),
    'hasOlderDisplayHistory': false,
    'hasNewerDisplayHistory': false,
    'isLoadingDisplayWindow': false,
    'pendingQueueMessages': [],
    'isPendingQueueExpanded': false,
    'toolPermissionRequests': [],
  };
  static final _histories = <Object?>[
    {
      'id': chatId,
      'title': '真实会话',
      'group': null,
      'parentChatId': null,
      'updatedAt': '',
      'displayOrder': 0,
      'messageCount': 0,
      'workspaceId': null,
      'workspaceName': null,
      'locked': false,
      'pinned': false,
    },
    {
      'id': otherChatId,
      'title': '另一会话',
      'group': null,
      'parentChatId': null,
      'updatedAt': '',
      'displayOrder': 1,
      'messageCount': 0,
      'workspaceId': null,
      'workspaceName': null,
      'locked': false,
      'pinned': false,
    },
  ];

  Stream<CoreEvent> _flow<T>(
    CoreWatchRequest request,
    T initial,
    Stream<T> changes, [
    Map<String, Object?>? deltas,
  ]) {
    return Stream.multi((controller) {
      final subscription = changes.listen(
        (value) => controller.add(_event(request, value, deltas)),
        onError: controller.addError,
        onDone: controller.close,
      );
      controller.add(_event(request, initial, deltas));
      controller.onCancel = subscription.cancel;
    });
  }

  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) {
    watches.update(
      request.propertyName,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    _stateDeltas.removeWhere((key, _) => key.startsWith(request.propertyName));
    return switch (request.propertyName) {
      'currentChatIdFlow' => _flow(
        request,
        _currentId,
        selections.stream,
        _stateDeltas.putIfAbsent(
          'currentChatIdFlow',
          () => <String, Object?>{},
        ),
      ),
      'enableToolsFlow' => Stream.value(_event(request, enableTools)),
      'chatMessagesFlow' => _flow(request, _snapshot, messages.stream),
      'chatStateFlow' => _flow(
        request,
        _currentState,
        states.stream,
        _stateDeltas.putIfAbsent('chatStateFlow', () => <String, Object?>{}),
      ),
      'chatHistoryListItemsFlow' => _flow(
        request,
        _histories,
        histories.stream,
      ),
      _ => throw StateError('Unexpected watch ${request.propertyName}'),
    };
  }

  @override
  Future<CorePushSink> push(CorePushRequest request) =>
      throw UnimplementedError();

  @override
  Future<CoreEvent> watchSnapshot(CoreWatchRequest request) =>
      throw UnimplementedError();

  @override
  Future<Object> callBytes(CoreCallRequest request) async {
    calls.add(request);
    switch (request.methodName) {
      case 'sendUserMessage':
        if (sendFailure != null) throw sendFailure!;
        sent.add((request.args as Map)['messageText'] as String);
        publishMessage();
        return encodeCoreLink({'Ok': null});
      case 'dispatchChatInputSubmitRequested':
        if (hookGate != null) await hookGate!.future;
        return encodeCoreLink({
          'Ok': {
            'action': submitAction,
            'text': replacement,
            'message': null,
            'clearInput': false,
            'timedOut': false,
          },
        });
      case 'chatInputMenuSummary':
        return encodeCoreLink({
          'Ok': {
            'currentWindowSize': 31600,
            'maxContextTokens': 512000,
            'inputTokenCount': 576000,
            'outputTokenCount': 8500,
            'cacheHitRate': 0.927,
            'cachedInputTokenCount': 534000,
            'breakdown': {
              'systemPromptTokens': 1800,
              'toolResultTokens': 21600,
              'conversationTokens': 263,
              'toolTokens': 8700,
              'fileTokens': 455,
            },
            'summaryThresholdRatio': null,
          },
        });
      case 'chatModelBinding':
      case 'getModelBindingForFunction':
        return encodeCoreLink({
          'Ok': {
            'providerId': 'provider-1',
            'modelId': boundModel,
            'followsChat': false,
          },
        });
      case 'getProviderProfiles':
        return encodeCoreLink({'Ok': profiles});
      case 'getProviderProfile':
        return encodeCoreLink({'Ok': profiles.first});
      case 'updateProviderProfile':
      case 'createProviderProfile':
        final raw = (request.args as Map)['provider'];
        final profile = raw is core_proxy.ProviderProfile
            ? raw.toJson()
            : Map<String, Object?>.from(raw as Map);
        profile['id'] = 'provider-1';
        profiles[0] = profile;
        return encodeCoreLink({'Ok': profile});
      case 'getModelProfile':
        final id = (request.args as Map)['modelId'];
        return encodeCoreLink({
          'Ok': (profiles[0]['models'] as List).firstWhere(
            (model) => (model as Map)['id'] == id,
          ),
        });
      case 'updateModelProfile':
        final raw = (request.args as Map)['model'];
        final model = raw is core_proxy.ModelProfile
            ? raw.toJson()
            : Map<String, Object?>.from(raw as Map);
        profiles[0]['models'] = [
          for (final existing in profiles[0]['models'] as List)
            (existing as Map)['id'] == model['id'] ? model : existing,
        ];
        return encodeCoreLink({'Ok': model});
      case 'createProviderModel':
        final id = (request.args as Map)['modelId'] as String;
        profiles[0]['models'] = [
          ...profiles[0]['models'] as List,
          _modelFixture(id),
        ];
        return encodeCoreLink({'Ok': id});
      case 'setModelForFunction':
        boundModel = (request.args as Map)['modelId'] as String;
        return encodeCoreLink({'Ok': null});
      case 'setChatModelBinding':
      case 'mutateWorkspaceFile':
        return encodeCoreLink({'Ok': null});
      case 'cancelMessage':
        if (cancelGate != null) await cancelGate!.future;
        publishState(loading: false, requests: []);
        return encodeCoreLink({'Ok': null});
      case 'respondChatToolPermission':
        publishState(loading: false, requests: []);
        if ((request.args as Map)['result'] != 'deny')
          publishMessage(text: 'Core 工具结果');
        return encodeCoreLink({'Ok': null});
      case 'saveEnableTools':
        enableTools = (request.args as Map)['isEnabled'] as bool;
        return encodeCoreLink({'Ok': null});
      case 'getAiPermissionMode':
        return encodeCoreLink({'Ok': permissionMode});
      case 'saveAiPermissionMode':
        permissionMode = (request.args as Map)['mode'] as String;
        return encodeCoreLink({'Ok': null});
      case 'runtimeHostDescriptor':
        return encodeCoreLink({
          'Ok': {
            'id': 'fixture',
            'displayName': '契约主机',
            'platform': 'Macos',
            'privilege': 'Normal',
            'isolation': 'None',
            'pathStyleDescriptionEn': '',
            'pathStyleDescriptionCn': '',
            'examplePaths': [],
            'usesEnvironmentParameter': false,
            'environmentParameterDescriptionEn': '',
            'environmentParameterDescriptionCn': '',
            'capabilities': [],
            'structuredCapabilities': [],
            'workspaceRoots': [],
            'onboardingRequirements': [],
            for (final field in [
              'fileSystemHost',
              'webVisitHost',
              'systemOperationHost',
              'audioPlaybackHost',
              'ttsSynthesisHost',
              'ttsPlaybackHost',
              'systemTtsPlaybackHost',
              'managedRuntimeHost',
              'runtimeStorageHost',
              'runtimeSqliteHost',
              'browserAutomationHost',
              'composeDslWebViewHost',
              'terminalHost',
              'hostRuntimeEventHost',
            ])
              field: true,
          },
        });
      case 'attachments':
        return encodeCoreLink({'Ok': <Object?>[]});
      case 'switchChat':
        select((request.args as Map)['chatId'] as String);
        return encodeCoreLink({'Ok': null});
      case 'createNewChat':
        if (createGate != null) await createGate!.future;
        select(otherChatId);
        return encodeCoreLink({'Ok': otherChatId});
      case 'updateChatTitle':
        return encodeCoreLink({'Ok': null});
      case 'deleteChatHistory':
        return encodeCoreLink({'Ok': true});
      case 'listWorkspaceFiles':
        if (listGate != null) await listGate!.future;
        return encodeCoreLink({
          'Ok': [
            {
              'name': '.operit',
              'path': '.operit',
              'relativePath': '.operit',
              'isDirectory': true,
              'size': 0,
              'lastModified': '',
            },
            {
              'name': 'notes.md',
              'path': 'notes.md',
              'relativePath': 'notes.md',
              'isDirectory': false,
              'size': 34200,
              'lastModified': '',
            },
          ],
        });
      case 'splitMarkdownContent':
        final content = (request.args as Map)['content'] as String;
        final events = semanticMarkdownEvents('同');
        return encodeCoreLink({
          'Ok': [
            for (final event in events)
              {...event.toJson(), if (event.value != null) 'value': content},
          ],
        });
      default:
        throw StateError('Unexpected call ${request.methodName}');
    }
  }

  CoreEvent _event(
    CoreWatchRequest request,
    Object? value, [
    Map<String, Object?>? deltas,
  ]) {
    if (deltas == null) {
      return CoreEvent.raw(
        requestId: request.requestId,
        target: request.target,
        propertyName: request.propertyName,
        kind: 'Snapshot',
        valueBytes: encodeCoreLink(value),
        decodeValue: (bytes) => decodeCoreLink<Object?>(bytes),
      );
    }
    final next = value is Map ? value.cast<String, Object?>() : null;
    if (next == null) {
      return CoreEvent.raw(
        requestId: request.requestId,
        target: request.target,
        propertyName: request.propertyName,
        kind: 'Snapshot',
        valueBytes: encodeCoreLink(value),
        decodeValue: (bytes) => decodeCoreLink<Object?>(bytes),
      );
    }
    final previous = switch (deltas['value']) {
      Map<String, Object?> map => map,
      Map map => map.cast<String, Object?>(),
      _ => const <String, Object?>{},
    };
    final patch = <String, Object?>{};
    for (final entry in next.entries) {
      if (previous[entry.key] != entry.value) patch[entry.key] = entry.value;
    }
    for (final key in previous.keys) {
      if (!next.containsKey(key)) patch[key] = null;
    }
    final first = deltas.isEmpty;
    deltas['value'] = next;
    return CoreEvent.raw(
      requestId: request.requestId,
      target: request.target,
      propertyName: request.propertyName,
      kind: first ? 'Snapshot' : 'Delta',
      valueBytes: encodeCoreLink(
        first
            ? next
            : {
                r'$coreDelta': [
                  {'op': 'set', 'path': <Object?>[], 'value': patch},
                ],
              },
      ),
      decodeValue: (bytes) => decodeCoreLink<Object?>(bytes),
    );
  }

  void publishMessage({String text = '真实回复'}) {
    _snapshot = [
      core_proxy.ChatMessage(
        sender: 'ai',
        parts: [
          core_proxy.MessagePart(
            partId: 'part-1',
            sequence: 0,
            kind: core_proxy.MessagePartKind.thinking,
            content: '先想一步',
            toolCallId: null,
            toolName: null,
            attributes: const {},
          ),
          core_proxy.MessagePart(
            partId: 'part-2',
            sequence: 1,
            kind: core_proxy.MessagePartKind.markdown,
            content: text,
            toolCallId: null,
            toolName: null,
            attributes: const {},
          ),
        ],
        timestamp: 1,
        roleName: '',
        pluginExtensions: const {},
        selectedVariantIndex: 0,
        variantCount: 1,
        provider: '',
        modelName: 'Leaf Model',
        inputTokens: 0,
        outputTokens: 0,
        cachedInputTokens: 0,
        sentAt: 0,
        outputDurationMs: 815000,
        waitDurationMs: 3500,
        completedAt: 1,
        displayMode: core_proxy.ChatMessageDisplayMode.normal,
        isFavorite: false,
        contentStream: null,
      ).toJson(),
    ];
    messages.add(_snapshot);
  }

  void select(String? id) {
    _currentId = id;
    _snapshot = const [];
    _currentState = {..._state, 'currentChatId': id};
    selections.add(id);
    states.add(_currentState);
  }

  void publishState({String? title, bool? loading, List<Object?>? requests}) {
    _currentState = {
      ..._currentState,
      if (title != null) 'currentChatTitle': title,
      if (loading != null) 'isLoading': loading,
      if (requests != null) 'toolPermissionRequests': requests,
    };
    states.add(_currentState);
  }

  void requestPermission({String? owner}) => publishState(
    loading: true,
    requests: [
      {
        'requestId': 'approval-1',
        'chatId': owner ?? _currentId,
        'description': '写入工作文件',
        'requestedAtMillis': 1,
        'tool': {
          'name': 'write_file',
          'parameters': [
            {'name': 'path', 'value': 'notes.txt'},
          ],
        },
      },
    ],
  );

  Future<void> dispose() async {
    await selections.close();
    await messages.close();
    await states.close();
    await histories.close();
  }
}

Future<void> _start(WidgetTester tester, ChatViewModel viewModel) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 845);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(LeafPrototypeHost(viewModel: viewModel));
  await tester.pumpAndSettle();
}

Future<void> _swipe(WidgetTester tester, double dx) async {
  await tester.dragFrom(const Offset(155, 185), Offset(dx, 0));
  await tester.pumpAndSettle();
}

Future<LeafAgentSession> _agentFor(_ChatContractBridge bridge) async {
  final agent = LeafAgentSession(ChatViewModel(bridge: bridge))..start();
  addTearDown(agent.dispose);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  return agent;
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(ClientLogger.initialize);

  testWidgets('sends through the chat view model and renders Core snapshots', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    expect(find.text('真实会话'), findsOneWidget);
    expect(bridge.watches['chatMessagesFlow'], 1);
    expect(bridge.watches['chatStateFlow'], 1);
    expect(find.text('本地演示，未执行操作。'), findsNothing);
    expect(find.text('model-1'), findsOneWidget);
    await tester.tap(_control('生成参数'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('上下文窗口'), findsOneWidget);
    expect(find.text('31.6k / 512k'), findsOneWidget);
    expect(find.textContaining('系统提示词 1.8k'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(_control('生成参数'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '真实问题');
    await tester.tap(_control('发送'));
    await tester.pumpAndSettle();
    expect(bridge.sent, ['真实问题']);
    expect(
      bridge.calls.any(
        (call) => call.methodName == 'dispatchChatInputSubmitRequested',
      ),
      isTrue,
    );
    bridge.publishMessage(text: '来自 Core 的真实回复');
    await tester.pumpAndSettle();
    expect(find.text('来自 Core 的真实回复'), findsOneWidget);
    expect(find.text('Leaf Model'), findsOneWidget);
    expect(find.text('3.5s+13m35s'), findsOneWidget);
    expect(find.text('00'), findsOneWidget);
    bridge.publishState(title: '标题更新');
    await tester.pumpAndSettle();
    expect(find.text('来自 Core 的真实回复'), findsOneWidget);
    expect(find.text('已接收：真实问题'), findsNothing);
    expect(find.text('标题更新'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('drawer lists Core conversations and switches chats', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    final drawer = find.byType(LeafPrototypeDrawer);
    final gesture = await tester.startGesture(const Offset(35, 185));
    await gesture.moveBy(const Offset(85, 0));
    await tester.pump();
    expect(
      tester.getSize(drawer).width,
      closeTo(LeafPrototypeDrawer.widthFor(390), 0.01),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('另一会话'), findsOneWidget);
    await tester.tap(find.text('另一会话'));
    await tester.pumpAndSettle();
    expect(bridge.calls.any((call) => call.methodName == 'switchChat'), isTrue);
    expect(drawer, findsNothing);
  });

  testWidgets('settings cards open the matching real panel', (tester) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    await _swipe(tester, 125);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(LeafPrototypeSettings), findsOneWidget);
    await tester.tap(find.text('关于软件'));
    await tester.pumpAndSettle();
    expect(find.text('关于软件 由 Core 配置提供'), findsOneWidget);
    await tester.tap(_control('返回'));
    await tester.pumpAndSettle();
    expect(find.text('外观交互'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('workspace lists Core files and creates a folder', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    final workspace = find.byType(LeafPrototypeWorkspace);
    await _swipe(tester, -125);
    expect(workspace, findsOneWidget);
    expect(find.text('.operit'), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);
    await tester.tap(_control('新建文件夹'));
    await tester.pumpAndSettle();
    expect(
      bridge.calls.any((call) => call.methodName == 'mutateWorkspaceFile'),
      isTrue,
    );
    await tester.tap(find.text('终端'));
    await tester.pumpAndSettle();
    await _swipe(tester, 155);
    expect(workspace, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('workspace survives a late chat binding refresh', (tester) async {
    final bridge = _ChatContractBridge()..listGate = Completer<void>();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    await _swipe(tester, -125);
    expect(find.text('未绑定工作区'), findsOneWidget);
    bridge.select(_ChatContractBridge.chatId);
    await tester.pumpAndSettle();
    expect(find.text('.operit'), findsOneWidget);
    bridge.listGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('notes.md'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'first Agent submission creates a conversation and sends once',
    () async {
      final bridge = _ChatContractBridge(currentId: null);
      addTearDown(bridge.dispose);
      final agent = await _agentFor(bridge);
      final result = await agent.submit(
        '读取目录',
        selectionStart: 4,
        selectionEnd: 4,
      );
      expect(result.clearInput, isTrue);
      expect(agent.chatId, _ChatContractBridge.otherChatId);
      expect(bridge.sent, ['读取目录']);
      expect(
        bridge.calls.where((call) => call.methodName == 'createNewChat'),
        hasLength(1),
      );
      final send = bridge.calls.singleWhere(
        (call) => call.methodName == 'sendUserMessage',
      );
      expect(
        (send.args as Map)['chatIdOverride'],
        _ChatContractBridge.otherChatId,
      );
    },
  );

  test(
    'canceling a pending hook prevents late or duplicate submissions',
    () async {
      final bridge = _ChatContractBridge()..hookGate = Completer<void>();
      addTearDown(bridge.dispose);
      final agent = await _agentFor(bridge);
      final pending = agent.submit('仅发一次', selectionStart: 4, selectionEnd: 4);
      await Future<void>.delayed(Duration.zero);
      final duplicate = await agent.submit(
        '重复内容',
        selectionStart: 4,
        selectionEnd: 4,
      );
      expect(duplicate.clearInput, isFalse);
      await agent.cancel();
      bridge.hookGate!.complete();
      expect((await pending).clearInput, isFalse);
      expect(bridge.sent, isEmpty);
      expect(
        bridge.calls.where((call) => call.methodName == 'cancelMessage'),
        hasLength(1),
      );
    },
  );

  test('Agent remains busy until Core cancellation finishes', () async {
    final bridge = _ChatContractBridge()..cancelGate = Completer<void>();
    addTearDown(bridge.dispose);
    final agent = await _agentFor(bridge);
    final cancel = agent.cancel();
    expect(agent.busy, isTrue);
    await agent.submit('不得抢发', selectionStart: 4, selectionEnd: 4);
    expect(bridge.sent, isEmpty);
    bridge.cancelGate!.complete();
    await cancel;
    expect(agent.canceling, isFalse);
  });

  test('switching chats discards a previous hook result', () async {
    final bridge = _ChatContractBridge()..hookGate = Completer<void>();
    addTearDown(bridge.dispose);
    final agent = await _agentFor(bridge);
    final pending = agent.submit('旧会话内容', selectionStart: 5, selectionEnd: 5);
    await Future<void>.delayed(Duration.zero);
    bridge.select(_ChatContractBridge.otherChatId);
    await Future<void>.delayed(Duration.zero);
    bridge.hookGate!.complete();
    expect((await pending).clearInput, isFalse);
    expect(agent.chatId, _ChatContractBridge.otherChatId);
    expect(bridge.sent, isEmpty);
  });

  test('empty replacement never clears an unsent draft', () async {
    final bridge = _ChatContractBridge()
      ..submitAction = 'Replace'
      ..replacement = '';
    addTearDown(bridge.dispose);
    final agent = await _agentFor(bridge);
    final result = await agent.submit(
      '保留原文',
      selectionStart: 4,
      selectionEnd: 4,
    );
    expect(result.clearInput, isFalse);
    expect(result.replacement, isNull);
    expect(bridge.sent, isEmpty);
  });

  test('permission decisions cannot escape the owning chat', () async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    final agent = await _agentFor(bridge);
    bridge.requestPermission(owner: _ChatContractBridge.otherChatId);
    await Future<void>.delayed(Duration.zero);
    final raw =
        (bridge._currentState['toolPermissionRequests'] as List).first as Map;
    final request =
        core_proxy.RuntimeHostInteractionToolPermissionRequest.fromJson(
          Map<String, Object?>.from(raw),
        );
    await expectLater(
      agent.respond(request, ChatToolPermissionResult.allow),
      throwsStateError,
    );
    expect(
      bridge.calls.where(
        (call) => call.methodName == 'respondChatToolPermission',
      ),
      isEmpty,
    );
  });

  testWidgets('failed Agent submission preserves the visible draft', (
    tester,
  ) async {
    final bridge = _ChatContractBridge()
      ..sendFailure = StateError('NETWORK_DOWN');
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    await tester.enterText(find.byType(TextField), '不要丢失输入');
    await tester.tap(_control('发送'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '不要丢失输入',
    );
    expect(find.textContaining('NETWORK_DOWN'), findsOneWidget);
    expect(bridge.sent, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (label, wire) in const [
    ('本次允许', 'allow'),
    ('会话允许', 'allow_session'),
    ('拒绝执行', 'deny'),
  ]) {
    testWidgets('tool approval $wire reaches the owning Core route', (
      tester,
    ) async {
      final bridge = _ChatContractBridge();
      addTearDown(bridge.dispose);
      await _start(tester, ChatViewModel(bridge: bridge));
      bridge.requestPermission();
      await tester.pumpAndSettle();
      expect(find.textContaining('工具授权'), findsOneWidget);
      await tester.tap(find.text('查看参数'));
      await tester.pumpAndSettle();
      expect(find.text('path: notes.txt'), findsOneWidget);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final call = bridge.calls.singleWhere(
        (call) => call.methodName == 'respondChatToolPermission',
      );
      expect((call.args as Map)['chatId'], _ChatContractBridge.chatId);
      expect((call.args as Map)['requestId'], 'approval-1');
      expect((call.args as Map)['result'], wire);
      expect(find.textContaining('工具授权'), findsNothing);
      expect(
        find.text('Core 工具结果'),
        wire == 'deny' ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('tool settings never grant full access without confirmation', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    await tester.tap(_control('工具权限'));
    await tester.pumpAndSettle();
    expect(find.byType(LeafAgentTools), findsOneWidget);
    expect(
      bridge.calls.where((call) => call.methodName == 'saveAiPermissionMode'),
      isEmpty,
    );
    await tester.tap(find.text('完全访问'));
    await tester.pump(const Duration(milliseconds: 355));
    expect(find.text('确认完全访问'), findsOneWidget);
    expect(
      bridge.calls.where((call) => call.methodName == 'saveAiPermissionMode'),
      isEmpty,
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(
      bridge.calls.where((call) => call.methodName == 'saveAiPermissionMode'),
      isEmpty,
    );
    await tester.tap(find.text('完全访问'));
    await tester.pump(const Duration(milliseconds: 355));
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(bridge.permissionMode, 'Full');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'model configuration writes Core and preserves advanced settings',
    (tester) async {
      final bridge = _ChatContractBridge();
      addTearDown(bridge.dispose);
      await _start(tester, ChatViewModel(bridge: bridge));
      await tester.tap(find.text('model-1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('模型设置'));
      await tester.pumpAndSettle();
      expect(find.byType(LeafAgentModels), findsOneWidget);
      final keyField = _field('API Key · 留空保留原值');
      expect(tester.widget<TextField>(keyField).obscureText, isTrue);
      expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
      await tester.enterText(keyField, 'replacement-fixture-key');
      await tester.enterText(_field('模型 ID'), 'new-model');
      await tester.tap(find.text('保存模型配置'));
      await tester.pumpAndSettle();
      expect(find.text('模型配置已保存'), findsOneWidget);
      await tester.ensureVisible(find.text('启用模型工具调用'));
      await tester.tap(find.text('启用模型工具调用'));
      await tester.pumpAndSettle();
      final toolModel =
          (bridge.profiles[0]['models'] as List).firstWhere(
                (model) => (model as Map)['id'] == 'new-model',
              )
              as Map;
      expect((toolModel['capabilitiesOverride'] as Map)['toolCall'], isTrue);
      expect(
        (toolModel['requestOverride'] as Map)['supportsStructuredTools'],
        isTrue,
      );

      expect(bridge.boundModel, 'new-model');
      expect(bridge.profiles[0]['customHeaders'], '{"X-Fixture":"keep"}');
      expect(bridge.profiles[0]['requestLimitPerMinute'], 15);
      expect(
        (bridge.profiles[0]['models'] as List).map(
          (model) => (model as Map)['id'],
        ),
        containsAll(['model-1', 'new-model']),
      );
      expect(
        bridge.calls.where((call) => call.methodName == 'setChatModelBinding'),
        hasLength(1),
      );
      await tester.tap(_control('返回'));
      await tester.pumpAndSettle();
      expect(find.text('new-model'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('stop control cancels the active Core generation', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    bridge.publishState(loading: true);
    await tester.pumpAndSettle();
    await tester.tap(_control('停止执行'));
    await tester.pumpAndSettle();
    final cancel = bridge.calls.singleWhere(
      (call) => call.methodName == 'cancelMessage',
    );
    expect((cancel.args as Map)['chatId'], _ChatContractBridge.chatId);
    expect(_control('发送'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('global tool visibility is changed only by an explicit switch', (
    tester,
  ) async {
    final bridge = _ChatContractBridge()..enableTools = false;
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    await tester.tap(_control('工具权限'));
    await tester.pumpAndSettle();
    expect(bridge.enableTools, isFalse);
    expect(
      bridge.calls.where((call) => call.methodName == 'saveEnableTools'),
      isEmpty,
    );
    await tester.tap(find.text('工具开关'));
    await tester.pumpAndSettle();
    expect(bridge.enableTools, isTrue);
    expect(bridge.permissionMode, 'ReadOnly');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
