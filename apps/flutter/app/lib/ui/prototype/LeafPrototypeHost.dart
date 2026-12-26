import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../core/application/OperitBuildIdentity.dart';
import '../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../features/chat/viewmodel/ChatViewModel.dart';
import '../features/chat/viewmodel/WorkspaceFileModels.dart';
import '../agent/LeafAgentBootstrap.dart';
import '../agent/LeafAgentModels.dart';
import '../agent/LeafAgentTools.dart';
import '../agent/LeafAgentPlugins.dart';
import '../agent/LeafAgentPage.dart';
import '../agent/LeafSettingsContent.dart';
import 'LeafPrototypeChat.dart';
import 'LeafPrototypeDrawer.dart';
import 'LeafPrototypeSettings.dart';
import 'LeafPrototypeTokens.dart';
import 'LeafPrototypeWorkspace.dart';

class LeafPrototypeHost extends StatelessWidget {
  const LeafPrototypeHost({super.key, this.viewModel});
  final ChatViewModel? viewModel;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: operitAppDisplayName,
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh'),
    supportedLocales: const [Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => ValueListenableBuilder<double>(valueListenable: LeafSettingsContent.leafTextScale, builder: (_, scale, __) => scale == 1 ? child! : MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale * MediaQuery.textScalerOf(context).scale(15) / 15)), child: child!)),
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      scrollbars: false,
      overscroll: false,
    ),
    theme: ThemeData(
      textTheme: const TextTheme(bodyMedium: LeafStyle.text),
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Colors.black,
        secondary: Colors.black,
        tertiary: Colors.black,
        surface: Colors.white,
        onSurface: Colors.black,
        onPrimary: Colors.white,
        surfaceContainerHigh: LeafStyle.s1,
        surfaceContainerHighest: LeafStyle.s2,
      ),
    ),
    home: viewModel != null
        ? _Viewport(viewModel: viewModel)
        : const LeafAgentBootstrap(
            clients: GeneratedCoreProxyClients(ProxyCoreRuntimeBridge()),
            child: _Viewport(),
          ),
  );
}

enum _Panel { drawer, workspace }

class _Viewport extends StatefulWidget {
  const _Viewport({this.viewModel});
  final ChatViewModel? viewModel;
  @override
  State<_Viewport> createState() => _ViewportState();
}

class _ViewportState extends State<_Viewport> with TickerProviderStateMixin {
  late final _viewModel =
      widget.viewModel ?? ChatViewModel(bridge: ProxyCoreRuntimeBridge());
  late final _slide = AnimationController(vsync: this);
  late final _shade = AnimationController(vsync: this);
  _Panel? _panel;
  LeafPopup? _popup;
  bool _open = false, _settings = false, _routing = false;
  double _origin = 0;
  int? _lockedPointer;
  String? _chatId, _workError;
  String _folder = '';
  int _fileRevision = 0, _configurationRevision = 0;
  bool _workspaceBound = false;
  List<core.ChatHistoryListItem> _conversations = [];
  List<({core.WorkspaceFileEntry entry, int depth})> _files = [];
  StreamSubscription<String?>? _selection;
  StreamSubscription<List<core.ChatHistoryListItem>>? _histories;

  @override
  void initState() {
    super.initState();
    _histories = _viewModel.chatCore.chatHistoryListItemsFlow().listen((items) {
      if (mounted) setState(() => _conversations = items);
    }, onError: _failure);
    _selection = _viewModel.watchCurrentChatId().distinct().listen((id) {
      if (!mounted) return;
      setState(() {
        _chatId = id;
        _folder = '';
        _files = [];
        _workspaceBound = false;
        _workError = null;
      });
      unawaited(_loadFiles(''));
    }, onError: _failure);
  }

  @override
  void dispose() {
    _selection?.cancel();
    _histories?.cancel();
    _slide.dispose();
    _shade.dispose();
    super.dispose();
  }

  void _failure(Object error) {
    if (!mounted) return;
    setState(() => _workError = '$error');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$error')));
  }

  Future<bool> _attempt<T>(Future<T> Function() action) async {
    try {
      await action();
      return mounted;
    } catch (error) {
      _failure(error);
      return false;
    }
  }

  Future<void> _loadFiles(String folder) async {
    final id = _chatId, revision = ++_fileRevision;
    if (id == null || id.isEmpty) return;
    _folder = folder;
    try {
      final entries = await _viewModel.clients.application
          .workspaceService()
          .listWorkspaceFiles(chatId: id, relativePath: folder);
      if (!mounted || id != _chatId || revision != _fileRevision) return;
      setState(() {
        _workspaceBound = true;
        _workError = null;
        _files = [
          for (final entry in entries)
            (entry: entry, depth: '/'.allMatches(entry.relativePath).length),
        ];
      });
    } catch (error) {
      if (mounted && id == _chatId && revision == _fileRevision)
        setState(() {
          _workspaceBound = false;
          _workError = '$error';
        });
    }
  }

  Future<void> _create(WorkspaceFileOperation op) async {
    final id = _chatId, folder = _folder;
    if (id == null) return;
    final name = (await leafPrompt(
      context,
      op == WorkspaceFileOperation.createDirectory ? '新建文件夹' : '新建文件',
    ))?.trim();
    if (!mounted || id != _chatId || name == null || name.isEmpty) return;
    if (name == '.' || name == '..' || name.contains(RegExp(r'[/\\]'))) {
      _failure(const FormatException('请输入单个文件名称'));
      return;
    }
    final path = folder.isEmpty ? name : '$folder/$name';
    if (await _attempt(
          () => _viewModel.clients.application
              .workspaceService()
              .mutateWorkspaceFile(
                chatId: id,
                operation: op.name,
                relativePath: path,
                destinationPath: null,
              ),
        ) &&
        id == _chatId)
      await _loadFiles(folder);
  }

  Future<void> _switchChat(String id) async {
    if (await _attempt(() => _viewModel.chatCore.switchChat(chatId: id)))
      _settle(false);
  }

  Future<void> _newChat() async {
    if (await _attempt(
      () => _viewModel.chatCore.createNewChat(
        setAsCurrentChat: true,
        sourceChatId: null,
        parentChatId: null,
        workspaceId: null,
        input: null,
      ),
    ))
      _settle(false);
  }

  Future<void> _rename(core.ChatHistoryListItem item) async {
    final title = (await leafPrompt(
      context,
      '重命名会话',
      initial: item.title,
    ))?.trim();
    if (mounted && title != null && title.isNotEmpty && title != item.title)
      await _attempt(
        () =>
            _viewModel.chatCore.updateChatTitle(chatId: item.id, title: title),
      );
  }

  Future<void> _delete(core.ChatHistoryListItem item) async {
    final choice = await leafChoices(context, '删除「${item.title}」？', [
      '确认删除',
      '取消操作',
    ]);
    if (mounted && choice == '确认删除')
      await _attempt(
        () => _viewModel.chatCore.deleteChatHistory(chatId: item.id),
      );
  }

  Future<void> _page(String title) async {
    if (_routing) return;
    _routing = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _popup = null);
      if (_panel != null) {
        _settle(false);
        await Future<void>.delayed(LeafStyle.motion250);
      }
      if (!mounted) return;
      final child = switch (title) {
        '全局设置' => LeafAgentModels(clients: _viewModel.clients, chatId: _chatId),
        '工具权限' => LeafAgentTools(clients: _viewModel.clients),
        '插件' => LeafAgentPlugins(clients: _viewModel.clients),
        _ => leafSettingsContent(title, _viewModel.clients),
      };
      await LeafAgentPage.open(context, title, child);
      if (mounted) {
        setState(() => _configurationRevision++);
        unawaited(_loadFiles(_folder));
      }
    } finally {
      _routing = false;
    }
  }

  bool _allowSwipe(int pointer) {
    final blocked = pointer == _lockedPointer;
    _lockedPointer = null;
    return !blocked &&
        !_settings &&
        _popup == null &&
        (_panel == null || _open);
  }

  void _drag(double dx, double width, bool start) {
    if (start) {
      FocusManager.instance.primaryFocus?.unfocus();
      _origin = _slide.value;
      setState(() => _panel ??= dx > 0 ? _Panel.drawer : _Panel.workspace);
    }
    final drawer = _panel == _Panel.drawer;
    final extent = drawer ? LeafPrototypeDrawer.widthFor(width) : width;
    _slide.value = _origin + (drawer ? dx : -dx) / max(1, extent);
    _shade.value = _slide.value;
  }

  void _release(double dx, Duration elapsed, double width, bool canceled) {
    final distance = _panel == _Panel.drawer ? dx : -dx;
    final flick =
        dx.abs() >= 10 &&
        dx.abs() / max(1, elapsed.inMicroseconds / 1000) >= 0.12;
    _settle(
      !canceled && (dx.abs() > max(16, width * 0.07) || flick)
          ? distance > 0
          : _open,
    );
  }

  void _settle(bool open) {
    setState(() => _open = open);
    if (open && _panel == _Panel.workspace) unawaited(_loadFiles(_folder));
    _shade.animateTo(
      open ? 1 : 0,
      duration: LeafStyle.motion200,
      curve: LeafStyle.motionCurve,
    );
    final motion = _slide.animateTo(
      open ? 1 : 0,
      duration: LeafStyle.motion250,
      curve: LeafStyle.motionCurve,
    );
    if (!open)
      motion.then((_) {
        if (mounted && !_open) setState(() => _panel = null);
      });
  }

  void _back() {
    if (_popup != null) {
      setState(() => _popup = null);
    } else if (_panel != null) {
      _settle(false);
    } else if (_settings) {
      setState(() => _settings = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
    child: PopScope<Object?>(
      canPop: !_settings && _panel == null && _popup == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        body: DefaultTextStyle(
          style: LeafStyle.text,
          child: LayoutBuilder(builder: _layout),
        ),
      ),
    ),
  );

  Widget _layout(BuildContext context, BoxConstraints bounds) {
    final width = LeafPrototypeDrawer.widthFor(bounds.maxWidth);
    return NotificationListener<LeafSwipeLock>(
      onNotification: (event) {
        _lockedPointer = event.pointer;
        return true;
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _LeafSwipe: GestureRecognizerFactoryWithHandlers<_LeafSwipe>(
            _LeafSwipe.new,
            (gesture) {
              gesture.allowed = _allowSwipe;
              gesture.drag = (dx, start) => _drag(dx, bounds.maxWidth, start);
              gesture.end = (dx, dt, canceled) =>
                  _release(dx, dt, max(50, width), canceled);
            },
          ),
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              ignoring: _panel != null,
              child: ExcludeSemantics(
                excluding: _panel != null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    LeafReveal(
                      page: true,
                      visible: !_settings,
                      child: LeafPrototypeChat(
                        viewModel: _viewModel,
                        popup: _popup,
                        onPopup: (popup) => setState(() => _popup = popup),
                        configurationRevision: _configurationRevision,
                        onConfigureModels: () => unawaited(_page('全局设置')),
                        onConfigureTools: () => unawaited(_page('工具权限')),
                      ),
                    ),
                    LeafReveal(
                      page: true,
                      visible: _settings,
                      child: LeafPrototypeSettings(
                        onBack: () => setState(() => _settings = false),
                        onSelect: (title) => unawaited(_page(title)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_panel == _Panel.drawer)
              FadeTransition(
                opacity: _shade,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _settle(false),
                  child: ColoredBox(
                    color: Colors.black.withValues(
                      alpha: LeafStyle.scrimOpacity,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('workspace'),
              child: _slidingPanel(
                _Panel.workspace,
                LeafPrototypeWorkspace(
                  active: _panel == _Panel.workspace && _open,
                  viewModel: _viewModel,
                  workspaceBound: _workspaceBound,
                  files: _files,
                  folder: _folder,
                  error: _workError,
                  onOpenFolder: (path) => unawaited(_loadFiles(path)),
                  onOpenFile: (path) => unawaited(
                    _attempt(() => _viewModel.openWorkspaceFile(path)),
                  ),
                  onCreateFile: () =>
                      unawaited(_create(WorkspaceFileOperation.createFile)),
                  onCreateFolder: () => unawaited(
                    _create(WorkspaceFileOperation.createDirectory),
                  ),
                  onRefresh: () => unawaited(_loadFiles(_folder)),
                ),
              ),
            ),
            if (_panel == _Panel.drawer)
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                width: width,
                child: _slidingPanel(
                  _Panel.drawer,
                  LeafPrototypeDrawer(
                    conversations: _conversations,
                    selected: _chatId,
                    onSessionTap: (id) => unawaited(_switchChat(id)),
                    onNewChat: () => unawaited(_newChat()),
                    onRenameChat: (item) => unawaited(_rename(item)),
                    onDeleteChat: (item) => unawaited(_delete(item)),
                    onPluginsTap: () => unawaited(_page('插件')),
                    onSettingsTap: () {
                      _settle(false);
                      setState(() => _settings = true);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slidingPanel(_Panel panel, Widget child) => Offstage(
    offstage: _panel != panel,
    child: AnimatedBuilder(
      animation: _slide,
      child: child,
      builder: (_, child) {
        final drawer = panel == _Panel.drawer, rest = 1 - _slide.value;
        final radius = drawer
            ? const BorderRadius.horizontal(right: Radius.circular(25))
            : BorderRadius.horizontal(
                left: Radius.circular((25 * rest).roundToDouble()),
              );
        return FractionalTranslation(
          translation: Offset(drawer ? -rest : rest, 0),
          child: ClipRRect(borderRadius: radius, child: child).decorated(
            BoxDecoration(
              borderRadius: radius,
              boxShadow: _slide.value == 0 ? null : LeafStyle.shadow,
            ),
          ),
        );
      },
    ),
  );
}

class _LeafSwipe extends OneSequenceGestureRecognizer {
  late bool Function(int) allowed;
  late void Function(double, bool) drag;
  late void Function(double, Duration, bool) end;
  PointerDownEvent? _start;
  bool _moving = false;

  @override
  String get debugDescription => 'Leaf horizontal swipe';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_start != null ||
        event.buttons != kPrimaryButton ||
        !allowed(event.pointer))
      return;
    _start = event;
    _moving = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    final down = _start;
    if (down == null || down.pointer != event.pointer) return;
    final delta = event.position - down.position;
    if (event is PointerMoveEvent) {
      final start = !_moving;
      if (start) {
        if (delta.dy.abs() > 5 && delta.dx.abs() < delta.dy.abs() * 0.5) {
          resolve(GestureDisposition.rejected);
          stopTrackingPointer(event.pointer);
          return;
        }
        if (delta.dx.abs() < 5 || delta.dx.abs() < delta.dy.abs()) return;
        resolve(GestureDisposition.accepted);
        _moving = true;
      }
      drag(delta.dx, start);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (_moving) {
        end(
          delta.dx,
          event.timeStamp - down.timeStamp,
          event is PointerCancelEvent,
        );
      } else {
        resolve(GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void rejectGesture(int pointer) {
    resolvePointer(pointer, GestureDisposition.rejected);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _start = null;
}
