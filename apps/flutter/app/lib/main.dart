import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_widgets/desktop_widgets.dart';
import 'package:floating_windows/floating_windows.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:operit_keep_alive/operit_keep_alive.dart';
import 'package:operit_ui/operit_ui.dart'
    show prepareLiquidGlass, OperitDesignCaptureScope;

import 'core/application/CoreApplicationService.dart';
import 'core/application/WorkActivityPresentationService.dart';
import 'core/application/OperitBuildIdentity.dart';
import 'core/bridge/PlatformCoreProxy.dart';
import 'ui/rescue/DataRescueApp.dart';
import 'core/errors/UnhandledErrorReporter.dart';
import 'core/logging/ClientLogger.dart';
import 'core/notifications/NotificationActivationService.dart';
import 'core/host/IncomingAttachmentService.dart';
import 'core/host/HostInteractionProfile.dart';
import 'core/runtime/RuntimeBootstrapManager.dart';
import 'ui/features/packages/screens/GitHubOAuthLoginCallback.dart';
import 'ui/leaf/LeafApp.dart';
import 'ui/window/DetachedChatWindowApp.dart';
import 'ui/window/DesktopWidgetWindowApp.dart';
import 'ui/window/FloatingWindowApp.dart';
import 'ui/window/OperitWindowArguments.dart';
import 'ui/window/OperitWindowPlatform.dart';

const String _appStartupLogTag = 'AppStartup';

void _startupLog(String message) => ClientLogger.v(
  message,
  tag: _appStartupLogTag,
  verboseLevel: VerboseLevel.level1,
);
void main(List<String> arguments) async {
  late Zone startupZone;
  var applicationStarted = false;
  await runZonedGuarded(
    () async {
      startupZone = Zone.current;
      final startupStopwatch = Stopwatch()..start();
      final bindingStopwatch = Stopwatch()..start();
      WidgetsFlutterBinding.ensureInitialized();
      await HostInteraction.initialize();
      final launch =
          await platformCoreProxy.dataRescue({'operation': 'launchMode'})
              as Map;
      final clientOnly = launch['clientOnly'] == true;
      if (isDataRescueLaunch(
        arguments: arguments,
        route: PlatformDispatcher.instance.defaultRouteName,
        uri: Uri.base,
        hostRequested: launch['rescue'] == true,
      )) {
        runApp(
          OperitDesignCaptureScope(
            name: 'Leaf Data Rescue',
            child: DataRescueApp(
              canStopNormalProcess: launch['canStopNormalProcess'] == true,
              canManageFiles: launch['canManageFiles'] == true,
              canMoveSelectedFile: launch['canMoveSelectedFile'] == true,
            ),
          ),
        );
        applicationStarted = true;
        return;
      }
      fvp.registerWith();
      await platformCoreProxy.dataRescue({'operation': 'runtimeLease'});
      consumeGitHubOAuthWebCallbackAtStartup();
      final bindingElapsedMs = bindingStopwatch.elapsedMilliseconds;
      final loggerStopwatch = Stopwatch()..start();
      await ClientLogger.initialize();
      FloatingWindows.onDiagnostic = (message) =>
          ClientLogger.i(message, tag: 'FloatingWindows');
      _startupLog('widgets binding initialized elapsedMs=$bindingElapsedMs');
      _startupLog(
        'client logger initialized elapsedMs=${loggerStopwatch.elapsedMilliseconds}',
      );
      final hooksStopwatch = Stopwatch()..start();
      _installClientLogHooks();
      _startupLog(
        'client log hooks installed elapsedMs=${hooksStopwatch.elapsedMilliseconds}',
      );
      final startsDetachedChatWindow =
          _startsDetachedChatWindow(arguments) ||
          FloatingWindows.parseLaunch(arguments) != null ||
          DesktopWidgets.parseLaunch(arguments) != null;
      if (startsDetachedChatWindow) {
        _startupLog('skip process-owned startup for detached chat window');
        await RuntimeBootstrapManager.instance.initializeForDetachedWindow();
        _startupLog('detached runtime bootstrap state loaded');
      } else {
        NotificationActivationService.instance.initialize(arguments);
        IncomingAttachmentService.instance.initialize();
        final runtimeStopwatch = Stopwatch()..start();
        await RuntimeBootstrapManager.instance.initialize();
        _startupLog(
          'runtime bootstrap initialized elapsedMs=${runtimeStopwatch.elapsedMilliseconds}',
        );
      }
      final glassStopwatch = Stopwatch()..start();
      await prepareLiquidGlass();
      _startupLog(
        'liquid glass initialized elapsedMs=${glassStopwatch.elapsedMilliseconds}',
      );
      await FloatingWindows.run(
        arguments: arguments,
        windowBuilder: (launch) {
          applicationStarted = true;
          return FloatingWindowApp(launch: launch);
        },
        application: () async {
          await DesktopWidgets.run(
            arguments: arguments,
            widgetBuilder: (launch) {
              applicationStarted = true;
              return OperitDesignCaptureScope(
                name: 'Leaf Desktop Widget',
                child: DesktopWidgetWindowApp(launch: launch),
              );
            },
            application: () async {
              final windowStopwatch = Stopwatch()..start();
              final windowArguments = await readOperitWindowArguments();
              _startupLog(
                'window arguments read type=${windowArguments.runtimeType} elapsedMs=${windowStopwatch.elapsedMilliseconds}',
              );
              switch (windowArguments) {
                case MainWindowArguments():
                  await SystemChrome.setEnabledSystemUIMode(
                    SystemUiMode.edgeToEdge,
                  );
                  if (!clientOnly) {
                    await OperitKeepAlive.instance.initialize(
                      KeepAliveOptions(
                        applicationName: operitAppDisplayName,
                        androidServiceClassName: 'app.operit.OperitCoreService',
                        menuLabels: WorkActivityPresentationService.trayLabels,
                      ),
                    );
                  }
                  final coreStopwatch = Stopwatch()..start();
                  CoreApplicationService.instance.initialize(
                    ownsRuntime: !clientOnly,
                  );
                  _startupLog(
                    'core application initialize dispatched elapsedMs=${coreStopwatch.elapsedMilliseconds}',
                  );
                  _runMainWindow();
                  applicationStarted = true;
                case final DetachedChatWindowArguments detachedArguments:
                  _runDetachedChatWindow(detachedArguments);
                  applicationStarted = true;
              }
            },
          );
        },
      );
      ClientLogger.i(
        'startup done elapsedMs=${startupStopwatch.elapsedMilliseconds}',
        tag: _appStartupLogTag,
      );
    },
    (error, stackTrace) {
      startupZone.runGuarded(() {
        if (ClientLogger.isInitialized) {
          ClientLogger.e(
            'Uncaught zone error',
            tag: _appStartupLogTag,
            error: error,
            stackTrace: stackTrace,
          );
        }
        UnhandledErrorReporter.report(
          source: 'Zone',
          error: error,
          stackTrace: stackTrace,
        );
        if (!applicationStarted) {
          runApp(
            const OperitDesignCaptureScope(
              name: 'Leaf Startup Error',
              child: StartupErrorApplication(),
            ),
          );
        }
      });
    },
  );
}

bool _startsDetachedChatWindow(List<String> arguments) {
  if (arguments.length < 3 || arguments[0] != 'multi_window') {
    return false;
  }
  try {
    return OperitWindowArguments.parse(arguments[2])
        is DetachedChatWindowArguments;
  } catch (_) {
    return false;
  }
}

void _runMainWindow() {
  _startupLog('run main window');
  runApp(
    FloatingWindowsHost(
      windowBuilder: (launch) => FloatingWindowApp(launch: launch),
      child: const OperitDesignCaptureScope(child: LeafApp()),
    ),
  );
}

void _runDetachedChatWindow(DetachedChatWindowArguments arguments) {
  _startupLog('run detached chat window');
  runApp(
    OperitDesignCaptureScope(
      name: 'Leaf Detached Chat',
      child: DetachedChatWindowApp(arguments: arguments),
    ),
  );
}

void _installClientLogHooks() {
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null && message.isNotEmpty) {
      ClientLogger.v(
        message,
        verboseLevel: VerboseLevel.level6,
        tag: 'FlutterDebugPrint',
      );
    }
  };

  FlutterError.onError = (FlutterErrorDetails details) {
    ClientLogger.e(
      details.toString(),
      tag: 'FlutterFramework',
      error: details.exception,
      stackTrace: details.stack,
    );
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    ClientLogger.e(
      'Uncaught platform error',
      tag: 'PlatformDispatcher',
      error: error,
      stackTrace: stackTrace,
    );
    UnhandledErrorReporter.report(
      source: 'Platform dispatcher',
      error: error,
      stackTrace: stackTrace,
    );
    return true;
  };
}
