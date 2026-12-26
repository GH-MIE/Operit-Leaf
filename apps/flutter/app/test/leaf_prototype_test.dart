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
  final sent = <String>[];
  List<Object?> _snapshot = const [];

  static const chatId = 'chat-1';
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
            'currentWindowSize': 0,
            'maxContextTokens': 0,
            'inputTokenCount': 0,
            'outputTokenCount': 0,
            'cacheHitRate': null,
            'cachedInputTokenCount': null,
            'breakdown': null,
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
        modelName: '',
        inputTokens: 0,
        outputTokens: 0,
        cachedInputTokens: 0,
        sentAt: 0,
        outputDurationMs: 0,
        waitDurationMs: 0,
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
    expect(find.text('缓存命中'), findsOneWidget);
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
    bridge.publishState();
    await tester.pumpAndSettle();
    expect(find.text('来自 Core 的真实回复'), findsOneWidget);
    expect(find.text('已接收：真实问题'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('drawer, workspace and settings preserve the prototype layout', (
    tester,
  ) async {
    final bridge = _ChatContractBridge();
    addTearDown(bridge.dispose);
    await _start(tester, ChatViewModel(bridge: bridge));
    final drawer = find.byType(LeafPrototypeDrawer);
    final workspace = find.byType(LeafPrototypeWorkspace);
    final gesture = await tester.startGesture(const Offset(35, 185));
    await gesture.moveBy(const Offset(85, 0));
    await tester.pump();
    expect(
      tester.getSize(drawer).width,
      closeTo(LeafPrototypeDrawer.widthFor(390), 0.01),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('全局设置'), findsOneWidget);
    await tester.tap(_control('返回'));
    await tester.pumpAndSettle();
    await _swipe(tester, -125);
    expect(workspace, findsOneWidget);
    await tester.tap(find.text('终端'));
    await tester.pumpAndSettle();
    await _swipe(tester, 155);
    expect(workspace, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
