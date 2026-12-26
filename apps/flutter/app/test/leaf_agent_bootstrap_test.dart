import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/bridge/OperitRuntimeBridge.dart';
import 'package:operit2/core/link/CoreLinkProtocol.dart';
import 'package:operit2/core/logging/ClientLogger.dart';
import 'package:operit2/core/proxy/generated/CoreProxyClients.g.dart';
import 'package:operit2/core/runtime/RuntimeBootstrapManager.dart';
import 'package:operit2/ui/agent/LeafAgentBootstrap.dart';

class _BlockedCore extends OperitRuntimeBridge {
  int calls = 0;

  @override
  Future<Object> callBytes(CoreCallRequest request) async {
    calls++;
    throw StateError('Core accessed before storage approval');
  }

  @override
  Stream<CoreEvent> watchStream(CoreWatchRequest request) =>
      throw StateError('Unexpected Core watch');

  @override
  Future<CoreEvent> watchSnapshot(CoreWatchRequest request) =>
      throw UnimplementedError();

  @override
  Future<CorePushSink> push(CorePushRequest request) =>
      throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('operit/runtime');

  for (final sameRoots in [false, true]) {
    testWidgets(
      sameRoots
          ? 'same roots cannot configure Agent storage'
          : 'denied storage cannot initialize Agent Core',
      (tester) async {
        final bridge = _BlockedCore();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final persisted = <bool>[];
        var storageCalls = 0;
        messenger.setMockMethodCallHandler(
          channel,
          (call) async => switch (call.method) {
            'runtimeBootstrapRead' => jsonEncode({'ok': true, 'value': null}),
            'runtimeBootstrapWrite' => () {
              persisted.add(
                (jsonDecode(call.arguments as String) as Map)['confirmed']
                    as bool,
              );
              return jsonEncode({'ok': true});
            }(),
            'localRuntimeStorageDefaults' => {
              'runtimeRoot': '/runtime',
              'workspaceRoot': sameRoots ? '/runtime' : '/workspaces',
            },
            'localRuntimeStoragePaths' => call.arguments,
            'setLocalRuntimeStorage' => () {
              storageCalls++;
              throw PlatformException(code: 'STORAGE_DENIED');
            }(),
            _ => throw StateError('Unexpected host method ${call.method}'),
          },
        );
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        await ClientLogger.initialize();
        await RuntimeBootstrapManager.instance.initialize();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(395, 845);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: LeafAgentBootstrap(
              clients: GeneratedCoreProxyClients(bridge),
              child: const Text('Agent 已挂载'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(bridge.calls, 0);
        expect(find.text('Agent 已挂载'), findsNothing);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, '确认启用'))
              .onPressed,
          isNull,
        );
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.text('确认启用'));
        await tester.pumpAndSettle();
        expect(RuntimeBootstrapManager.instance.runtimeConfigured, isFalse);
        expect(persisted, everyElement(isFalse));
        expect(storageCalls, sameRoots ? 0 : 1);
        expect(bridge.calls, 0);
        expect(find.text('Agent 已挂载'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
