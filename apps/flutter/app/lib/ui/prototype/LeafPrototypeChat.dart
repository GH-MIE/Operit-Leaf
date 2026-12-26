import 'dart:async';
import 'dart:math' show max, min, pi;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../ui/common/markdown/StreamMarkdownRendererState.dart';
import '../../ui/features/chat/components/part/StructuredMessagePartRenderer.dart';
import '../../ui/features/chat/components/part/ThinkToolsXmlNodeGrouper.dart';
import '../../ui/features/chat/components/part/ToolCallResultMergeRender.dart';
import '../../ui/features/chat/components/style/MessageHeaderMetadata.dart';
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
  bool _metadataLoading = true;
  bool _showThinking = false;
  List<({String providerId, String modelId, String label})> _models = const [];
  core_proxy.ChatInputMenuSummary? _usage;
  core_proxy.FunctionModelBinding? _binding;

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
    final chatId = _chatId;
    setState(() => _metadataLoading = true);
    try {
      final providers = await viewModel.clients.preferencesModelConfigManager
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
      if (!mounted || _chatId != chatId || widget.viewModel != viewModel) {
        return;
      }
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
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _dismiss,
                      child: Column(
                        children: [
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
                              _title ?? 'Leaf',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(child: _messagesView(safe, processing)),
                        ],
                      ),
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

  Widget _messagesView(
    EdgeInsets safe,
    core_proxy.InputProcessingState? processing,
  ) {
    final busy = _sending ||
        (processing != null && processing.isProcessing && !processing.isError);
    final statusText = processing == null ? '' : processing.displayMessage;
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
            else if (message.sender == 'ai') ...[
              _StatusLine(
                message: message,
                onToggle: () =>
                    setState(() => _showThinking = !_showThinking),
              ),
              _answer(message),
            ] else if (message.displayText.trim().isNotEmpty)
              _systemNote(message.displayText),
          ],
          if (busy && statusText.isNotEmpty) _Status(text: statusText),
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
    return Column(
      key: ValueKey('leaf-ai-$identity'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        StreamingStructuredMessageRenderer(
          parts: message.parts,
          contentStream: message.contentStream,
          isComplete: message.completedAt > 0,
          textColor: LeafPrototypeTokens.on,
          backgroundColor: LeafPrototypeTokens.surface,
          showThinkingProcess: _showThinking,
          nodeGrouper: ThinkToolsXmlNodeGrouper(
            showThinkingProcess: _showThinking,
          ),
          mergeRender: const ToolCallResultMergeRender(),
          streamState: state,
          rendererId: 'leaf-ai-$identity',
          splitMarkdownContent: widget.viewModel.splitMarkdownContent,
        ),
        if (message.completedAt > 0) _Foot(message: message),
      ],
    );
  }

  Widget _systemNote(String text) => Text(
    text,
    style: const TextStyle(color: LeafPrototypeTokens.on3, height: 1.5),
  );

  Widget _composer(BoxConstraints bounds) {
    final usage = widget.popup == LeafPopup.usage;
    final pad = bounds.maxWidth < 255 ? 5.0 : 15.0;
    final maxInputHeight = max(35.0, min(95.0, bounds.maxHeight - 165));
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 5, pad, 15),
      child: Container(
        decoration: BoxDecoration(
          color: LeafPrototypeTokens.s1,
          borderRadius: BorderRadius.circular(LeafPrototypeTokens.rx),
        ),
        padding: EdgeInsets.fromLTRB(pad, 15, pad, 5),
        child: Column(
          spacing: 5,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Expanded(child: _inputField(maxInputHeight)),
                _button('expand', '展开', _dismiss),
              ],
            ),
            Row(
              spacing: 5,
              children: [
                Expanded(child: _modelPicker()),
                _button('sliders', '生成参数', () {
                  _focus.unfocus();
                  widget.onPopup(usage ? null : LeafPopup.usage);
                }),
                _button('plus', '附加', _dismiss),
                _button('send', '发送', () => unawaited(_send()), send: true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _inputField(double maxHeight) {
    return Listener(
      onPointerDown: (event) =>
          LeafSwipeLock(event.pointer).dispatch(context),
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: _key,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: TextField(
            controller: _input,
            focusNode: _focus,
            minLines: 1,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onTap: () {
              if (widget.popup != null) widget.onPopup(null);
            },
            cursorColor: Colors.black,
            style: LeafPrototypeTokens.text.copyWith(height: 25 / 15),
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
    );
  }

  Widget _modelPicker() {
    return Align(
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

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.message, required this.onToggle});

  final core_proxy.ChatMessage message;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final thinking = message.parts
        .where((part) => part.kind == core_proxy.MessagePartKind.thinking)
        .length;
    final calls = message.parts
        .where((part) => part.kind == core_proxy.MessagePartKind.toolCall)
        .length;
    final done = message.completedAt > 0;
    return DefaultTextStyle.merge(
      style: const TextStyle(
        color: LeafPrototypeTokens.on2,
        fontWeight: FontWeight.w700,
      ),
      child: LeafTap(
        label: '会话状态',
        onTap: onToggle,
        child: Row(
          spacing: 5,
          children: [
            const Text('状态'),
            if (done) const _Badge(icon: 'check'),
            const Spacer(),
            const Text('思考'),
            _Badge(text: '$thinking'),
            const Text('调用'),
            _Badge(text: calls.toString().padLeft(2, '0')),
            leafIcon('chevron', size: 15, color: LeafPrototypeTokens.on),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({this.text, this.icon});

  final String? text;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final label = text;
    final glyph = icon;
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 17),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: const ShapeDecoration(
        color: LeafPrototypeTokens.on2,
        shape: StadiumBorder(),
      ),
      alignment: Alignment.center,
      child: label != null
          ? Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                height: 17 / 12,
                color: Colors.white,
              ),
            )
          : leafIcon(glyph!, size: 12, color: Colors.white),
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot({required this.message});

  final core_proxy.ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final model = message.modelName.trim();
    final timing = formatCompactTimingStats(message).replaceFirst('◷ ', '');
    return DefaultTextStyle.merge(
      style: const TextStyle(
        color: LeafPrototypeTokens.on3,
        fontWeight: FontWeight.w400,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(model)),
          Text(timing),
        ],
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
              style: const TextStyle(color: LeafPrototypeTokens.error),
            ),
          ),
          LeafTap(
            label: '关闭',
            onTap: onDismiss,
            child: const Padding(
              padding: EdgeInsets.all(5),
              child: Icon(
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
            if (active) leafIcon('check', size: 20),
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
    final used = summary?.currentWindowSize ?? 0;
    final limit = summary?.maxContextTokens ?? 0;
    final ratio = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    final percent = (ratio * 100).round();
    final breakdown = summary?.breakdown;
    final legend = <(Color, String, int)>[
      (
        LeafPrototypeTokens.systemPrompt,
        '系统提示词',
        breakdown?.systemPromptTokens ?? 0,
      ),
      (
        LeafPrototypeTokens.toolResult,
        '工具结果',
        breakdown?.toolResultTokens ?? 0,
      ),
      (
        LeafPrototypeTokens.conversation,
        '会话内容',
        breakdown?.conversationTokens ?? 0,
      ),
      (LeafPrototypeTokens.tool, '工具', breakdown?.toolTokens ?? 0),
      (LeafPrototypeTokens.file, '文件', breakdown?.fileTokens ?? 0),
    ];
    final metrics = <(String, String)>[
      ('上下文窗口', '${_count(used)} / ${_count(limit)}'),
      ('可用余量', _count(limit > 0 ? (limit - used).clamp(0, limit) : 0)),
      (
        '输入输出',
        '${_count(summary?.inputTokenCount ?? 0)} / ${_count(summary?.outputTokenCount ?? 0)}',
      ),
      (
        '缓存命中',
        '${((summary?.cacheHitRate ?? 0) * 100).toStringAsFixed(1)}% (${_count(summary?.cachedInputTokenCount ?? 0)})',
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
                        painter: _Dial(ratio: ratio),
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
                    final narrow = bounds.maxWidth <
                        90 + MediaQuery.textScalerOf(context).scale(15) * 12;
                    if (narrow) {
                      return Column(spacing: 15, children: [gauge, rows]);
                    }
                    return Row(
                      spacing: 15,
                      children: [gauge, Expanded(child: rows)],
                    );
                  },
                ),
                if (breakdown != null)
                  Container(
                    padding: const EdgeInsets.only(top: 15),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: LeafPrototypeTokens.s3),
                      ),
                    ),
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final (color, label, tokens) in legend)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 5,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Text('$label ${_count(tokens)}'),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _count(int value) {
    if (value >= 1000000) return _trim((value / 1000000).toStringAsFixed(1)) + 'M';
    if (value >= 1000) return _trim((value / 1000).toStringAsFixed(1)) + 'k';
    return '$value';
  }

  static String _trim(String text) =>
      text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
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
