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
import 'package:operit2/ui/features/settings/models/SettingsModels.dart';
import 'package:operit2/ui/prototype/LeafPrototypeChat.dart';
import 'package:operit2/ui/prototype/LeafPrototypeDrawer.dart';
import 'package:operit2/ui/prototype/LeafPrototypeHost.dart';
import 'package:operit2/ui/prototype/LeafPrototypeSettings.dart';
import 'package:operit2/ui/prototype/LeafPrototypeTokens.dart';
import 'package:operit2/ui/prototype/LeafPrototypeWorkspace.dart';

import 'support/semantic_markdown_fixture.dart';

Finder _control(String label) => find.byWidgetPredicate(
  (widget) => widget is LeafTap && widget.label == label,
);

class _ChatContractBridge extends OperitRuntimeBridge {
  final calls = <CoreCallRequest>[];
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
    Stream<T> changes,
  ) => Stream.multi((controller) {
    final subscription = changes.listen(
      (value) => controller.add(_event(request, value)),
      onError: controller.addError,
      onDone: controller.close,
    );
    controller.add(_event(request, initial));
    controller.onCancel = subscription.cancel;
  });

  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) {
    return switch (request.propertyName) {
      'currentChatIdFlow' => Stream.value(_event(request, chatId)),
      'chatMessagesFlow' => _flow(request, _snapshot, messages.stream),
      'chatStateFlow' => _flow(request, _state, states.stream),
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
        sent.add((request.args as Map)['messageText'] as String);
        publishMessage();
        return encodeCoreLink({'Ok': null});
      case 'dispatchChatInputSubmitRequested':
        return encodeCoreLink({
          'Ok': {
            'action': 'Allow',
            'text': null,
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
        return encodeCoreLink({
          'Ok': {
            'providerId': 'provider-1',
            'modelId': 'model-1',
            'followsChat': false,
          },
        });
      case 'getProviderProfiles':
        return encodeCoreLink({'Ok': <Object?>[]});
      case 'attachments':
        return encodeCoreLink({'Ok': <Object?>[]});
      case 'switchChat':
        return encodeCoreLink({'Ok': null});
      case 'createNewChat':
        return encodeCoreLink({'Ok': otherChatId});
      case 'updateChatTitle':
        return encodeCoreLink({'Ok': null});
      case 'deleteChatHistory':
        return encodeCoreLink({'Ok': true});
      case 'listWorkspaceFiles':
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

  CoreEvent _event(CoreWatchRequest request, Object? value) => CoreEvent.raw(
    requestId: request.requestId,
    target: request.target,
    propertyName: request.propertyName,
    kind: 'Snapshot',
    valueBytes: encodeCoreLink(value),
    decodeValue: (bytes) => decodeCoreLink<Object?>(bytes),
  );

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

  void publishState() => states.add(_state);

  Future<void> dispose() async {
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
    expect(find.text('本地演示，未执行操作。'), findsNothing);
    expect(find.text('model-1'), findsOneWidget);
    await tester.tap(_control('生成参数'));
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
    expect(find.text('01'), findsOneWidget);
    bridge.publishState();
    await tester.pumpAndSettle();
    expect(find.text('来自 Core 的真实回复'), findsOneWidget);
    expect(find.text('已接收：真实问题'), findsNothing);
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
    expect(
      bridge.calls.any((call) => call.methodName == 'switchChat'),
      isTrue,
    );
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
    expect(find.text('AAswordman'), findsWidgets);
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
}
