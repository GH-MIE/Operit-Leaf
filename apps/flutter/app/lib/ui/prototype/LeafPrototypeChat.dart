import 'dart:async';
import 'dart:math' show max, min, pi;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../ui/common/markdown/StreamMarkdownRendererState.dart';
import '../../ui/features/chat/components/part/ThinkToolsXmlNodeGrouper.dart';
import '../../ui/features/chat/components/part/ToolCallResultMergeRender.dart';
import '../../ui/features/chat/components/part/StructuredMessagePartRenderer.dart';
import '../../ui/features/chat/viewmodel/ChatViewModel.dart';
import 'LeafPrototypeTokens.dart';

class LeafPrototypeChat extends StatefulWidget {
  const LeafPrototypeChat({
    super.key,
    required this.viewModel,
    required this.popup,
    required this.onPopup,
    required this.onTitleChanged,
  });

  final ChatViewModel viewModel;
  final LeafPopup? popup;
  final ValueChanged<LeafPopup?> onPopup;
  final ValueChanged<String?> onTitleChanged;

  @override
  State<LeafPrototypeChat> createState() => _LeafPrototypeChatState();
}

class _LeafPrototypeChatState extends State<LeafPrototypeChat> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _streamStates = <String, StreamMarkdownRendererState>{};
  StreamSubscription<String?>? _chatIdSub;
  StreamSubscription<ChatWindowUpdate>? _windowSub;
  List<core_proxy.ChatMessage> _messages = const [];
  core_proxy.ChatState? _state;
  String? _chatId;
  String? _title;
  String? _error;
  bool _sending = false;
  List<({String providerId, String modelId, String label})> _models = const [];
  core_proxy.ChatInputMenuSummary? _usage;
  core_proxy.FunctionModelBinding? _binding;
  bool _metadataLoading = true;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(covariant LeafPrototypeChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) {
      _cancelSubscriptions();
      _bind();
    }
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _cancelSubscriptions() {
    _chatIdSub?.cancel();
    _windowSub?.cancel();
    _chatIdSub = null;
    _windowSub = null;
  }

  void _bind() {
    _chatIdSub = widget.viewModel.watchCurrentChatId().distinct().listen(
      (chatId) {
        if (!mounted) return;
        _windowSub?.cancel();
        _windowSub = null;
        _chatId = chatId;
        _messages = const [];
        _state = null;
        if (chatId == null || chatId.trim().isEmpty) {
          widget.onTitleChanged(null);
          _loadMetadata();
          return;
        }
        _windowSub = widget.viewModel
            .watchChatWindow(chatId)
            .listen(
              (update) {
                if (!mounted || _chatId != chatId) return;
                setState(() {
                  _messages = update.messages ?? _messages;
                  _state = update.state ?? _state;
                  if (update.state?.currentChatTitle case final String t
                      when t.trim().isNotEmpty) {
                    _title = t;
                    widget.onTitleChanged(t);
                  }
                  if (update.state?.inputProcessingState.isError == true) {
                    _error = update.state!.inputProcessingState.displayMessage;
                  } else if (_error != null && update.state != null) {
                    _error = null;
                  }
                });
                _scheduleScroll();
              },
              onError: (Object error, StackTrace _) {
                if (mounted && _chatId == chatId) {
                  setState(() => _error = error.toString());
                }
              },
            );
        _loadMetadata();
      },
      onError: (Object error, StackTrace _) {
        if (mounted) setState(() => _error = error.toString());
      },
    );
  }

  Future<void> _loadMetadata() async {
    final viewModel = widget.viewModel;
    final clients = viewModel.clients;
    final chatId = _chatId;
    setState(() => _metadataLoading = true);
    try {
      final providers = await clients.preferencesModelConfigManager
          .getProviderProfiles();
      final models = <({String providerId, String modelId, String label})>[
        for (final provider in providers)
          for (final model in provider.models)
            (providerId: provider.id, modelId: model.id, label: model.id),
      ];
      final hasChat = chatId != null && chatId.trim().isNotEmpty;
      final usage = hasChat
          ? await viewModel.chatCore.chatInputMenuSummary(chatId: chatId)
          : null;
      final binding = hasChat
          ? await viewModel.chatCore.chatModelBinding(chatId: chatId)
          : null;
      if (!mounted || _chatId != chatId || widget.viewModel != viewModel)
        return;
      setState(() {
        _models = models;
        _usage = usage;
        _binding = binding;
      });
    } catch (_) {}
    if (mounted && _chatId == chatId && widget.viewModel == viewModel) {
      setState(() => _metadataLoading = false);
    }
  }

  void _dismiss() {
    _focus.unfocus();
    if (widget.popup != null) widget.onPopup(null);
  }

  void _scheduleScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final spacing = 125 + MediaQuery.paddingOf(context).bottom;
      _scroll.jumpTo(max(0.0, _scroll.position.maxScrollExtent - spacing));
    });
  }

  Future<void> _send() async {
    final id = _chatId;
    final text = _input.text.trim();
    if (id == null || id.trim().isEmpty || text.isEmpty || _sending) return;
    if (widget.popup != null) widget.onPopup(null);
    final value = _input.value;
    final selection = value.selection;
    try {
      final decision = await widget.viewModel.dispatchChatInputSubmitRequested(
        chatId: id,
        text: text,
        selectionStart: selection.isValid ? selection.start : text.length,
        selectionEnd: selection.isValid ? selection.end : text.length,
        attachments: const [],
        replyToMessageTimestamp: null,
      );
      if (!mounted || _chatId != id) return;
      if (decision != null) {
        if (decision.action == chatInputActionBlock ||
            decision.action == chatInputActionConsume) {
          if (decision.action == chatInputActionConsume &&
              decision.clearInput) {
            _input.clear();
          }
          return;
        }
        if (decision.action == chatInputActionReplace &&
            decision.text != null) {
          _input.value = TextEditingValue(
            text: decision.text!,
            selection: TextSelection.collapsed(offset: decision.text!.length),
          );
        }
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
      return;
    }
    final submitted = _input.text.trim();
    if (submitted.isEmpty || _chatId != id || _sending) return;
    _input.clear();
    _focus.unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.viewModel.sendUserMessage(submitted, chatIdOverride: id);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    final value = _input.value;
    if (!value.composing.isCollapsed) return KeyEventResult.ignored;
    if (HardwareKeyboard.instance.isShiftPressed) {
      final selection = value.selection;
      final start = selection.isValid ? selection.start : value.text.length;
      final end = selection.isValid ? selection.end : start;
      _input.value = TextEditingValue(
        text: value.text.replaceRange(start, end, '\n'),
        selection: TextSelection.collapsed(offset: start + 1),
      );
    } else {
      unawaited(_send());
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final sheet = widget.popup == LeafPopup.models;
    final processing = _state?.inputProcessingState;
    final statusText = processing == null || processing.isError
        ? ''
        : processing.displayMessage;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: sheet,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (_, bounds) => Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _dismiss,
                          child: Column(
                            children: [
                              if (bounds.maxHeight >= 185)
                                Container(
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                    vertical: 5,
                                  ),
                                  constraints: BoxConstraints(
                                    minHeight: max(0.0, 45 - safe.top),
                                  ),
                                  child: Text(
                                    _title ?? '对话',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      height: 1.25,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              Expanded(child: _messagesView(safe, statusText)),
                            ],
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: LeafReveal(
                              visible: widget.popup == LeafPopup.usage,
                              child: GestureDetector(
                                onTap: _dismiss,
                                child: _Usage(summary: _usage),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: bounds.maxHeight),
                    child: SingleChildScrollView(
                      reverse: true,
                      primary: false,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _dismiss,
                        child: _composer(bounds),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(end: sheet ? 1.0 : 0.0),
          duration: LeafPrototypeTokens.motion250,
          curve: LeafPrototypeTokens.motionCurve,
          builder: (context, value, child) {
            if (value == 0) return const SizedBox.shrink();
            return Listener(
              onPointerDown: (event) =>
                  LeafSwipeLock(event.pointer).dispatch(context),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                    child: Semantics(label: '关闭', button: true),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionalTranslation(
                      translation: Offset(0, 1.02 * (1 - value)),
                      child: IgnorePointer(ignoring: !sheet, child: child),
                    ),
                  ),
                ],
              ),
            );
          },
          child: _ModelSheet(
            models: _models,
            selected: _binding?.modelId,
            loading: _metadataLoading,
            onSelect: (option) async {
              final id = _chatId;
              if (id == null || id.trim().isEmpty) return;
              try {
                final binding = core_proxy.FunctionModelBinding(
                  providerId: option.providerId,
                  modelId: option.modelId,
                  followsChat: false,
                );
                await widget.viewModel.chatCore.setChatModelBinding(
                  chatId: id,
                  binding: binding,
                );
                if (!mounted || _chatId != id) return;
                setState(() => _binding = binding);
                widget.onPopup(null);
              } catch (error) {
                if (mounted) setState(() => _error = error.toString());
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _messagesView(EdgeInsets safe, String statusText) {
    return SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(15, 15 + safe.top, 15, 125 + safe.bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 15,
        children: [
          if (_error case final String error)
            _ErrorBanner(
              error: error,
              onDismiss: () => setState(() => _error = null),
            ),
          for (final message in _messages) ...[
            if (message.sender == 'user')
              _bubble(message.displayText)
            else if (message.sender == 'ai')
              _answer(message)
            else if (message.displayText.trim().isNotEmpty)
              _systemNote(message.displayText),
          ],
          if (statusText.isNotEmpty) _Status(text: statusText),
        ],
      ),
    );
  }

  Widget _bubble(String text) {
    return LayoutBuilder(
      builder: (_, bounds) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: bounds.maxWidth * 0.85),
          padding: const EdgeInsets.all(15),
          decoration: const BoxDecoration(
            color: LeafPrototypeTokens.on,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(15),
              topRight: Radius.circular(15),
              bottomLeft: Radius.circular(15),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(color: Colors.white, height: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _answer(core_proxy.ChatMessage message) {
    final identity = '${message.timestamp}-${message.selectedVariantIndex}';
    final state = _streamStates.putIfAbsent(
      identity,
      StreamMarkdownRendererState.new,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: LeafPrototypeTokens.motion250,
      curve: LeafPrototypeTokens.emphasisCurve,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 5 * (1 - value)),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey('leaf-ai-$identity'),
        child: StreamingStructuredMessageRenderer(
          parts: message.parts,
          contentStream: message.contentStream,
          isComplete: message.completedAt > 0,
          textColor: LeafPrototypeTokens.on,
          backgroundColor: LeafPrototypeTokens.surface,
          showThinkingProcess: false,
          nodeGrouper: const ThinkToolsXmlNodeGrouper(
            showThinkingProcess: false,
          ),
          mergeRender: const ToolCallResultMergeRender(),
          streamState: state,
          rendererId: 'leaf-ai-$identity',
          splitMarkdownContent: widget.viewModel.splitMarkdownContent,
        ),
      ),
    );
  }

  Widget _systemNote(String text) => Text(
    text,
    style: const TextStyle(color: LeafPrototypeTokens.on3, height: 1.5),
  );

  Widget _composer(BoxConstraints bounds) {
    final usage = widget.popup == LeafPopup.usage;
    final compact = bounds.maxHeight < 185;
    final pad = bounds.maxWidth < 255 ? 5.0 : 15.0;
    final maxInputHeight = max(35.0, min(95.0, bounds.maxHeight - 165));
    final submit = _button('send', '发送', () => unawaited(_send()), send: true);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 5, pad, compact ? 5 : 15),
      child: Container(
        decoration: BoxDecoration(
          color: LeafPrototypeTokens.s1,
          borderRadius: BorderRadius.circular(LeafPrototypeTokens.rx),
        ),
        padding: EdgeInsets.fromLTRB(pad, compact ? 5 : 15, pad, 5),
        child: Column(
          spacing: 5,
          children: [
            Row(
              crossAxisAlignment: compact
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Expanded(
                  child: Listener(
                    onPointerDown: (event) =>
                        LeafSwipeLock(event.pointer).dispatch(context),
                    child: Focus(
                      canRequestFocus: false,
                      onKeyEvent: _key,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: maxInputHeight),
                        child: TextField(
                          controller: _input,
                          focusNode: _focus,
                          minLines: 1,
                          maxLines: null,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => unawaited(_send()),
                          onTap: () {
                            if (usage) widget.onPopup(null);
                          },
                          cursorColor: Colors.black,
                          style: LeafPrototypeTokens.text.copyWith(
                            height: 25 / 15,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: '输入问题',
                            hintStyle: TextStyle(
                              color: LeafPrototypeTokens.on3,
                              fontSize: 15,
                              height: 25 / 15,
                            ),
                            contentPadding: EdgeInsets.symmetric(vertical: 5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (compact) submit else _button('expand', '展开', _dismiss),
              ],
            ),
            if (!compact)
              Row(
                spacing: 5,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: LeafTap(
                        onTap: () {
                          _focus.unfocus();
                          widget.onPopup(LeafPopup.models);
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 35),
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              _activeModelLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LeafPrototypeTokens.on2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _button('sliders', '生成参数', () {
                    _focus.unfocus();
                    widget.onPopup(usage ? null : LeafPopup.usage);
                  }),
                  _button('plus', '附加', _dismiss),
                  submit,
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _activeModelLabel() {
    final binding = _binding;
    if (binding != null) {
      for (final option in _models) {
        if (option.providerId == binding.providerId &&
            option.modelId == binding.modelId) {
          return option.label;
        }
      }
      return binding.modelId;
    }
    return _models.isNotEmpty ? _models.first.label : '选择模型';
  }

  Widget _button(
    String icon,
    String label,
    VoidCallback onTap, {
    bool send = false,
  }) {
    return LeafTap(
      label: label,
      scale: true,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.all(send ? 10 : 7.5),
        child: leafIcon(icon, size: send ? 30 : 20),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(color: LeafPrototypeTokens.on2),
      child: Row(
        spacing: 5,
        children: [
          leafIcon('check', size: 12, color: LeafPrototypeTokens.on2),
          Flexible(
            child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.error, required this.onDismiss});

  final String error;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: LeafPrototypeTokens.s1,
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.rl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Expanded(
            child: Text(
              error,
              style: const TextStyle(color: Color(0xFFB3261E)),
            ),
          ),
          LeafTap(
            label: '关闭',
            onTap: onDismiss,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: const Icon(
                Icons.close_rounded,
                size: 15,
                color: LeafPrototypeTokens.on,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelSheet extends StatelessWidget {
  const _ModelSheet({
    required this.models,
    required this.selected,
    required this.loading,
    required this.onSelect,
  });

  final List<({String providerId, String modelId, String label})> models;
  final String? selected;
  final bool loading;
  final ValueChanged<({String providerId, String modelId})> onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        decoration: const BoxDecoration(
          color: LeafPrototypeTokens.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
          boxShadow: LeafPrototypeTokens.shadow,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.fromLTRB(15, 15, 15, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(5, 0, 5, 15),
                  child: Text(
                    '选择模型',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                if (loading && models.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(15),
                    child: LinearProgressIndicator(),
                  ),
                for (final option in models) _option(option),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(({String providerId, String modelId, String label}) option) {
    final active = option.modelId == selected;
    return LeafTap(
      radius: LeafPrototypeTokens.rl,
      selected: active,
      background: active ? LeafPrototypeTokens.s1 : Colors.transparent,
      hover: LeafPrototypeTokens.s1,
      onTap: () =>
          onSelect((providerId: option.providerId, modelId: option.modelId)),
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 10,
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            leafIcon('spark', size: 20),
            Flexible(
              child: Text(
                option.label,
                style: TextStyle(
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
            if (active) leafIcon('check', size: 20, color: Colors.black),
          ],
        ),
      ),
    );
  }
}

class _Usage extends StatelessWidget {
  const _Usage({this.summary});

  final core_proxy.ChatInputMenuSummary? summary;
  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    final used = summary?.currentWindowSize;
    final limit = summary?.maxContextTokens;
    final ratio = limit != null && limit > 0 ? (used ?? 0) / limit : 0.0;
    final percent = (ratio * 100).round();
    final metrics = <(String, String)>[
      ('上下文窗口', '${used ?? 0} / ${limit ?? 0}'),
      (
        '可用余量',
        '${summary != null && limit != null ? (limit - (used ?? 0)).clamp(0, limit) : 0}',
      ),
      (
        '输入输出',
        '${summary?.inputTokenCount ?? 0} / ${summary?.outputTokenCount ?? 0}',
      ),
      (
        '缓存命中',
        '${summary == null ? '0%' : '${((summary.cacheHitRate ?? 0) * 100).toStringAsFixed(1)}% (${summary.cachedInputTokenCount ?? 0})'}',
      ),
    ];
    return Semantics(
      label: '用量详情',
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: LeafPrototypeTokens.s1,
          borderRadius: BorderRadius.circular(15),
          boxShadow: LeafPrototypeTokens.shadow,
        ),
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.all(15),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              color: LeafPrototypeTokens.on2,
              height: 1.35,
            ),
            child: Column(
              spacing: 15,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, bounds) {
                    final gauge = SizedBox.square(
                      dimension: min(75.0, bounds.maxWidth),
                      child: CustomPaint(
                        painter: _Dial(ratio: ratio.clamp(0.0, 1.0)),
                        child: Center(
                          child: Text(
                            '$percent%',
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                    final rows = Column(
                      spacing: 5,
                      children: [
                        for (final (label, value) in metrics)
                          Row(
                            spacing: 5,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Text(label)),
                              Flexible(
                                child: Text(
                                  value,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    );
                    if (bounds.maxWidth <
                        90 + MediaQuery.textScalerOf(context).scale(15) * 12) {
                      return Column(spacing: 15, children: [gauge, rows]);
                    }
                    return Row(
                      spacing: 15,
                      children: [
                        gauge,
                        Expanded(child: rows),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dial extends CustomPainter {
  const _Dial({required this.ratio});

  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.4;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius / 4
      ..strokeCap = StrokeCap.round
      ..color = LeafPrototypeTokens.s3;
    canvas.drawCircle(center, radius, paint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * ratio,
      false,
      paint..color = LeafPrototypeTokens.on,
    );
  }

  @override
  bool shouldRepaint(_Dial oldDelegate) => oldDelegate.ratio != ratio;
}
