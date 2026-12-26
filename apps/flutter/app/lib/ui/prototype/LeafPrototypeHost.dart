import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../core/application/OperitBuildIdentity.dart';
import '../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../ui/features/chat/viewmodel/ChatViewModel.dart';
import '../../ui/features/chat/viewmodel/WorkspaceFileModels.dart';
import 'LeafPrototypeChat.dart';
import '../agent/LeafAgentBootstrap.dart';
import '../agent/LeafAgentModels.dart';
import '../agent/LeafAgentTools.dart';
import '../agent/LeafAgentPlugins.dart';
import '../agent/LeafAgentPage.dart';
import 'LeafPrototypeDrawer.dart';
import 'LeafPrototypeSettings.dart';
import 'LeafPrototypeTokens.dart';
import 'LeafPrototypeWorkspace.dart';

class LeafPrototypeHost extends StatelessWidget {
  const LeafPrototypeHost({super.key, this.viewModel});

  final ChatViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: operitAppDisplayName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh'),
      supportedLocales: const [Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
        overscroll: false,
      ),
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: LeafPrototypeTokens.surface,
        colorScheme: const ColorScheme.light(
          primary: LeafPrototypeTokens.on,
          surface: LeafPrototypeTokens.surface,
          onSurface: LeafPrototypeTokens.on,
        ),
      ),
      home: viewModel != null
          ? _LeafViewport(viewModel: viewModel)
          : const LeafAgentBootstrap(
              clients: GeneratedCoreProxyClients(ProxyCoreRuntimeBridge()),
              child: _LeafViewport(),
            ),
    );
  }
}

enum _Panel { drawer, workspace }

class _LeafViewport extends StatefulWidget {
  const _LeafViewport({this.viewModel});

  final ChatViewModel? viewModel;

  @override
  State<_LeafViewport> createState() => _LeafViewportState();
}

class _LeafViewportState extends State<_LeafViewport>
    with TickerProviderStateMixin {
  late final ChatViewModel _viewModel =
      widget.viewModel ?? ChatViewModel(bridge: ProxyCoreRuntimeBridge());
  late final AnimationController _slide;
  late final AnimationController _shade;
  _Panel? _panel;
  LeafPopup? _popup;
  bool _open = false;
  bool _settings = false;
  double _origin = 0;
  int? _lockedPointer;
  String? _chatId;
  List<core_proxy.ChatHistoryListItem> _conversations = const [];
  String? _filesChatId;
  String _folder = '';
  List<({core_proxy.WorkspaceFileEntry entry, int depth})> _files = const [];
  bool _workspaceBound = false;
  String? _workError;
  String? _settingsCategory;
  int _configurationRevision = 0;
  bool _agentPageOpen = false;
  StreamSubscription<String?>? _chatIdSub;
  StreamSubscription<List<core_proxy.ChatHistoryListItem>>? _listSub;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(vsync: this);
    _shade = AnimationController(vsync: this);
    _bindConversations();
  }

  @override
  void dispose() {
    _chatIdSub?.cancel();
    _listSub?.cancel();
    _slide.dispose();
    _shade.dispose();
    super.dispose();
  }

  void _bindConversations() {
    final core = _viewModel.chatCore;
    _listSub = core.chatHistoryListItemsFlow().listen((items) {
      if (mounted) setState(() => _conversations = items);
    }, onError: (Object _, StackTrace __) {});
    _chatIdSub = _viewModel.watchCurrentChatId().distinct().listen((chatId) {
      if (!mounted) return;
      _chatId = chatId;
      if (chatId == null || chatId.trim().isEmpty) {
        _filesChatId = null;
        _folder = '';
        _files = const [];
        _workspaceBound = false;
        setState(() {});
        return;
      }
      if (_filesChatId != chatId) {
        _filesChatId = chatId;
        _folder = '';
        _files = const [];
        _workspaceBound = false;
      }
      unawaited(_loadFiles(''));
    }, onError: (Object _, StackTrace __) {});
  }

  Future<void> _loadFiles(String folder) async {
    final chatId = _chatId;
    if (chatId == null || chatId.trim().isEmpty) return;
    String? openedFolder;
    List<core_proxy.WorkspaceFileEntry> entries;
    try {
      openedFolder = folder;
      entries = await _viewModel.listWorkspaceFiles(folder);
    } catch (error) {
      if (!mounted || _chatId != chatId) return;
      setState(() {
        _workspaceBound = false;
        _workError = error.toString();
      });
      return;
    }
    if (!mounted || _chatId != chatId || _folder != openedFolder) return;
    setState(() {
      _filesChatId = chatId;
      _folder = openedFolder!;
      _workspaceBound = true;
      _workError = null;
      _files = [
        for (final entry in entries)
          (entry: entry, depth: '/'.allMatches(entry.relativePath).length),
      ];
    });
  }

  Future<bool> _attempt<T>(Future<T> Function() action) async {
    try {
      await action();
      return mounted;
    } catch (error) {
      if (mounted) setState(() => _workError = error.toString());
      return false;
    }
  }

  Future<void> _create(WorkspaceFileOperation op) async {
    if (await _attempt(
      () => _viewModel.mutateWorkspaceFile(op, '$_folder/新建文件', null),
    )) {
      await _loadFiles(_folder);
    }
  }

  Future<void> _switchChat(String id) async {
    if (await _attempt(() => _viewModel.chatCore.switchChat(chatId: id)))
      _settle(false);
  }

  Future<void> _newChat() async {
    await _attempt(() async {
      final id = await _viewModel.chatCore.createNewChat(
        setAsCurrentChat: true,
        sourceChatId: null,
        parentChatId: null,
        workspaceId: null,
        input: null,
      );
      if (mounted && id != null) _settle(false);
    });
  }

  Future<void> _rename(core_proxy.ChatHistoryListItem item) async {
    final controller = TextEditingController(text: item.title);
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名会话'),
        content: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = title?.trim() ?? '';
    if (trimmed.isEmpty || trimmed == item.title) return;
    await _attempt(
      () =>
          _viewModel.chatCore.updateChatTitle(chatId: item.id, title: trimmed),
    );
  }

  Future<void> _delete(core_proxy.ChatHistoryListItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除会话'),
        content: Text('确定删除「${item.title}」？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _attempt(
      () => _viewModel.chatCore.deleteChatHistory(chatId: item.id),
    );
  }

  Future<void> _openAgentPage(String title) async {
    if (_agentPageOpen) return;
    _agentPageOpen = true;
    try {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _popup = null);
      if (_panel != null) {
        _settle(false);
        await Future<void>.delayed(LeafPrototypeTokens.motion250);
        if (!mounted) return;
      }
      final child = switch (title) {
        '全局设置' => LeafAgentModels(clients: _viewModel.clients, chatId: _chatId),
        '工具权限' => LeafAgentTools(clients: _viewModel.clients),
        _ => LeafAgentPlugins(clients: _viewModel.clients),
      };
      await LeafAgentPage.open(context, title, child);
      if (mounted) {
        setState(() => _configurationRevision++);
        unawaited(_loadFiles(_folder));
      }
    } finally {
      _agentPageOpen = false;
    }
  }

  void _selectSettings(String? category) {
    if (category == '全局设置' || category == '工具权限') {
      unawaited(_openAgentPage(category!));
    } else {
      setState(() => _settingsCategory = category);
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
    _slide.value = _origin + (drawer ? dx : -dx) / max(1.0, extent);
    _shade.value = _slide.value;
  }

  void _release(double dx, Duration elapsed, double width, bool canceled) {
    final distance = _panel == _Panel.drawer ? dx : -dx;
    final speed = dx.abs() / max(1.0, elapsed.inMicroseconds / 1000);
    final flick = dx.abs() >= 10 && speed >= 0.12;
    final passed = dx.abs() > max(16.0, width * 0.07);
    _settle(!canceled && (passed || flick) ? distance > 0 : _open);
  }

  void _settle(bool open) {
    setState(() => _open = open);
    if (open && _panel == _Panel.workspace) unawaited(_loadFiles(_folder));
    final target = open ? 1.0 : 0.0;
    _shade.animateTo(
      target,
      duration: LeafPrototypeTokens.motion200,
      curve: LeafPrototypeTokens.motionCurve,
    );
    final motion = _slide.animateTo(
      target,
      duration: LeafPrototypeTokens.motion250,
      curve: LeafPrototypeTokens.motionCurve,
    );
    if (!open) {
      motion.then((_) {
        if (mounted && !_open) setState(() => _panel = null);
      });
    }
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
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: PopScope<Object?>(
        canPop: !_settings && _panel == null && _popup == null,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _back();
        },
        child: Scaffold(
          body: DefaultTextStyle(
            style: LeafPrototypeTokens.text,
            child: LayoutBuilder(builder: _layout),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, BoxConstraints bounds) {
    final width = LeafPrototypeDrawer.widthFor(bounds.maxWidth);
    final distance = max(50.0, width);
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
                  _release(dx, dt, distance, canceled);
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
                        onTitleChanged: (_) {},
                        configurationRevision: _configurationRevision,
                        onConfigureModels: () =>
                            unawaited(_openAgentPage('全局设置')),
                        onConfigureTools: () =>
                            unawaited(_openAgentPage('工具权限')),
                      ),
                    ),
                    LeafReveal(
                      page: true,
                      visible: _settings,
                      child: LeafPrototypeSettings(
                        onBack: () => setState(() => _settings = false),
                        category: _settingsCategory,
                        onSelect: _selectSettings,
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
                      alpha: LeafPrototypeTokens.scrimOpacity,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              key: const ValueKey('workspace'),
              child: _slidingPanel(
                _Panel.workspace,
                LeafPrototypeWorkspace(
                  active: _panel == _Panel.workspace,
                  workspaceBound: _workspaceBound,
                  files: _files,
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
                    onPluginsTap: () => unawaited(_openAgentPage('插件')),
                    onSettingsTap: () {
                      _settle(false);
                      setState(() {
                        _settings = true;
                        _settingsCategory = null;
                      });
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slidingPanel(_Panel panel, Widget child) {
    final drawer = panel == _Panel.drawer;
    return Offstage(
      offstage: _panel != panel,
      child: AnimatedBuilder(
        animation: _slide,
        child: child,
        builder: (_, content) {
          final rest = 1 - _slide.value;
          final radius = drawer
              ? const BorderRadius.horizontal(
                  right: Radius.circular(LeafPrototypeTokens.rx),
                )
              : BorderRadius.horizontal(
                  left: Radius.circular(
                    (LeafPrototypeTokens.rx * rest).roundToDouble(),
                  ),
                );
          return FractionalTranslation(
            translation: Offset(drawer ? -rest : rest, 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: _slide.value == 0
                    ? null
                    : LeafPrototypeTokens.shadow,
              ),
              child: ClipRRect(borderRadius: radius, child: content),
            ),
          );
        },
      ),
    );
  }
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
        !allowed(event.pointer)) {
      return;
    }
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
