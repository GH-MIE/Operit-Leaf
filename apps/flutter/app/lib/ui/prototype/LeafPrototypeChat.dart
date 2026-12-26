import 'dart:async';
import 'dart:math' show max, min;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/host/SelectedFileInput.dart';
import '../../core/proxy/generated/CoreProxyModels.g.dart' as core;
import '../common/markdown/StreamMarkdownRendererState.dart';
import '../features/chat/components/part/StructuredMessagePartRenderer.dart';
import '../features/chat/components/part/ThinkToolsXmlNodeGrouper.dart';
import '../features/chat/components/part/ToolCallResultMergeRender.dart';
import '../features/chat/components/style/MessageHeaderMetadata.dart';
import '../features/chat/viewmodel/ChatViewModel.dart';
import '../agent/LeafAgentSession.dart';
import '../agent/LeafToolApproval.dart';
import 'LeafPrototypeTokens.dart';

class LeafPrototypeChat extends StatefulWidget {
  const LeafPrototypeChat({
    super.key,
    required this.viewModel,
    required this.popup,
    required this.onPopup,
    this.onConfigureModels,
    this.onConfigureTools,
    this.configurationRevision = 0,
  });
  final ChatViewModel viewModel;
  final LeafPopup? popup;
  final ValueChanged<LeafPopup?> onPopup;
  final VoidCallback? onConfigureModels, onConfigureTools;
  final int configurationRevision;

  @override
  State<LeafPrototypeChat> createState() => _ChatState();
}

class _ChatState extends State<LeafPrototypeChat> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _composerLink = LayerLink();
  final _renderers = <String, StreamMarkdownRendererState>{};
  final _thinking = <int>{};
  late LeafAgentSession _agent;
  List<core.AttachmentInfo> _attachments = [];
  String? _error, _observedId;
  List<core.ChatMessage>? _observedMessages;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _agent = LeafAgentSession(widget.viewModel)..addListener(_changed);
    _agent.start();
  }

  void _changed() {
    if (!mounted) return;
    if (_observedId != _agent.chatId) {
      _renderers.clear();
      _thinking.clear();
      _attachments = [];
      _error = null;
    }
    final changed = !identical(_observedMessages, _agent.messages);
    _observedId = _agent.chatId;
    _observedMessages = _agent.messages;
    setState(() {});
    if (changed)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients)
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
  }

  @override
  void didUpdateWidget(covariant LeafPrototypeChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) {
      _agent.removeListener(_changed);
      _agent.dispose();
      _bind();
    } else if (oldWidget.configurationRevision !=
        widget.configurationRevision) {
      unawaited(_agent.refreshMetadata());
    }
  }

  @override
  void dispose() {
    _agent.removeListener(_changed);
    _agent.dispose();
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _dismiss() {
    _focus.unfocus();
    widget.onPopup(null);
  }

  Future<void> _run<T>(Future<T> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  Future<void> _send() async {
    if (_uploading || _agent.busy || _input.text.trim().isEmpty) return;
    final value = _input.value;
    _dismiss();
    final result = await _agent.submit(
      value.text,
      selectionStart: value.selection.isValid
          ? value.selection.start
          : value.text.length,
      selectionEnd: value.selection.isValid
          ? value.selection.end
          : value.text.length,
    );
    if (!mounted || _input.text != value.text || result.chatId != _agent.chatId)
      return;
    if (result.clearInput) {
      _input.clear();
      setState(() => _attachments = []);
    } else if (result.replacement case final text?) {
      _input.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  Future<void> _expand() async {
    _dismiss();
    final value = await leafPrompt(
      context,
      '编辑输入',
      initial: _input.text,
      multiline: true,
    );
    if (mounted && value != null)
      _input.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
  }

  Future<void> _attach() async {
    if (_uploading || _agent.busy) return;
    _dismiss();
    final choice = await leafChoices(
      context,
      '附加内容',
      const ['附加文件', '附加图片', '工具权限'],
    );
    if (!mounted || choice == null) return;
    if (choice == '工具权限') {
      widget.onConfigureTools?.call();
      return;
    }
    setState(() => _uploading = true);
    var files = <SelectedFileInput>[];
    try {
      final id = await _agent.prepareChat();
      if (!mounted || id == null) return;
      files = await SelectedFileInput.pick(imagesOnly: choice == '附加图片');
      for (final file in files) {
        if (!mounted || _agent.chatId != id) break;
        await widget.viewModel.attachSelectedFile(
          file,
          expectedChatId: id,
          isCancelled: () => !mounted || _agent.chatId != id,
        );
      }
      final attachments = await widget.viewModel.attachments();
      if (mounted && _agent.chatId == id)
        setState(() => _attachments = attachments);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      for (final file in files) {
        try {
          await file.close();
        } catch (_) {}
      }
      if (mounted) setState(() => _uploading = false);
    }
  }

  KeyEventResult _key(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent ||
        ![
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ].contains(event.logicalKey) ||
        !_input.value.composing.isCollapsed)
      return KeyEventResult.ignored;
    if (HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
    unawaited(_send());
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final models = widget.popup == LeafPopup.models;
      final pad = bounds.maxWidth < 255 ? 5.0 : 15.0;
      return Stack(fit: StackFit.expand, children: [
        Column(children: [
          LeafHeader(title: _agent.title ?? 'Leaf'),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _dismiss,
            child: _messages(),
          ).expanded(),
          _composerAnchor(bounds, pad),
        ]),
        _usageAnchor(bounds, pad),
        TweenAnimationBuilder<double>(
          tween: Tween(end: models ? 1.0 : 0.0),
          duration: LeafStyle.motion250,
          curve: LeafStyle.motionCurve,
          builder: (_, value, child) => value == 0
              ? const SizedBox.shrink()
              : Stack(fit: StackFit.expand, children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                  ),
                  FractionalTranslation(
                    translation: Offset(0, 1.02 * (1 - value)),
                    child: IgnorePointer(ignoring: !models, child: child),
                  ).aligned(Alignment.bottomCenter),
                ]),
          child: _models(bounds.maxHeight * 0.85),
        ),
      ]);
    },
  ).safe();

  Widget _composerAnchor(BoxConstraints bounds, double pad) =>
      CompositedTransformTarget(
        link: _composerLink,
        child: _composer(bounds, pad)
            .scrolled(reverse: true)
            .constrained(BoxConstraints(maxHeight: bounds.maxHeight * 0.75)),
      );

  Widget _usageAnchor(BoxConstraints bounds, double pad) =>
      CompositedTransformFollower(
        link: _composerLink,
        targetAnchor: Alignment.topLeft,
        followerAnchor: Alignment.bottomLeft,
        offset: const Offset(0, -5),
        child: LeafReveal(
          visible: widget.popup == LeafPopup.usage,
          child: _Usage(summary: _agent.usage).constrained(
            BoxConstraints.tightFor(width: max(0, bounds.maxWidth - 2 * pad))
                .copyWith(maxHeight: bounds.maxHeight * 0.65),
          ),
        ),
      );

  Widget _messages() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 15,
    children: [
      if (_error ?? _agent.displayError case final error?) _errorLine(error),
      for (final msg in _agent.messages)
        if (!msg.isHiddenUserPlaceholder) ..._message(msg),
      if (_agent.busy)
        if (_agent.state?.inputProcessingState.displayMessage
            case final text? when text.isNotEmpty)
          Text(text, style: const TextStyle(color: LeafStyle.on2)),
    ],
  ).scrolled(
    padding: const EdgeInsets.fromLTRB(15, 15, 15, 125),
    controller: _scroll,
  );

  Widget _errorLine(String error) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SelectableText(error, style: const TextStyle(color: LeafStyle.error))
          .expanded(),
      IconButton(
        tooltip: '关闭错误',
        onPressed: () {
          setState(() => _error = null);
          _agent.dismissError();
        },
        icon: const Icon(Icons.close_rounded, size: 15),
      ),
    ],
  );

  List<Widget> _message(core.ChatMessage msg) => switch (msg.sender) {
    'user' => [
      LayoutBuilder(
        builder: (_, bounds) => Container(
          constraints: BoxConstraints(maxWidth: bounds.maxWidth * 0.85),
          padding: const EdgeInsets.all(15),
          decoration: const BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(15),
              topRight: Radius.circular(15),
              bottomLeft: Radius.circular(15),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Text(
            msg.displayText,
            style: const TextStyle(color: Colors.white, height: 1.5),
          ),
        ).aligned(Alignment.centerRight),
      ),
    ],
    'ai' => [
      _StatusLine(
        message: msg,
        onToggle: () => setState(() {
          if (!_thinking.add(msg.timestamp)) _thinking.remove(msg.timestamp);
        }),
      ),
      _answer(msg),
    ],
    _ => msg.displayText.trim().isNotEmpty
        ? [Text(msg.displayText, style: const TextStyle(color: LeafStyle.on3))]
        : const [],
  };

  Widget _answer(core.ChatMessage message) {
    final id = '${message.timestamp}-${message.selectedVariantIndex}';
    final thinking = _thinking.contains(message.timestamp);
    return Column(
      key: ValueKey('leaf-ai-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        StreamingStructuredMessageRenderer(
          parts: message.parts,
          contentStream: message.contentStream,
          isComplete: message.completedAt > 0,
          textColor: LeafStyle.on,
          backgroundColor: LeafStyle.surface,
          showThinkingProcess: thinking,
          nodeGrouper: ThinkToolsXmlNodeGrouper(showThinkingProcess: thinking),
          mergeRender: const ToolCallResultMergeRender(),
          streamState: _renderers.putIfAbsent(
            id,
            StreamMarkdownRendererState.new,
          ),
          rendererId: 'leaf-ai-$id',
          splitMarkdownContent: widget.viewModel.splitMarkdownContent,
        ),
        if (message.completedAt > 0)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(message.modelName.trim())),
              Text(formatCompactTimingStats(message).replaceFirst('◷ ', '')),
            ],
          ).styled(const TextStyle(color: LeafStyle.on3)),
      ],
    );
  }

  Widget _composer(BoxConstraints bounds, double pad) => Container(
    decoration: BoxDecoration(
      color: LeafStyle.s1,
      borderRadius: BorderRadius.circular(25),
    ),
    padding: EdgeInsets.fromLTRB(pad, 15, pad, 5),
    child: Column(spacing: 5, children: [
      if (_agent.requests.firstOrNull case final request?)
        LeafToolApproval(
          key: ValueKey('${request.chatId}/${request.requestId}'),
          request: request,
          respond: (decision) => _agent.respond(request, decision),
        ),
      if (_uploading) const LinearProgressIndicator(),
      _attachmentsRow(),
      _inputRow(bounds),
      _actionsRow(),
    ]),
  ).padded(EdgeInsets.fromLTRB(pad, 5, pad, 15));

  Widget _attachmentsRow() => Wrap(
    spacing: 5,
    runSpacing: 5,
    children: [
      for (final a in _attachments)
        InputChip(
          label: Text(a.fileName),
          onDeleted: () => unawaited(
            _run(() async {
              await widget.viewModel.removeAttachment(a.filePath);
              if (mounted) setState(() => _attachments.remove(a));
            }),
          ),
        ),
    ],
  );

  Widget _inputRow(BoxConstraints bounds) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 5,
    children: [
      Listener(
        onPointerDown: (e) => LeafSwipeLock(e.pointer).dispatch(context),
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _key,
          child: TextField(
            controller: _input,
            focusNode: _focus,
            minLines: 1,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onTap: () => widget.onPopup(null),
            onChanged: (text) => unawaited(
              _run(
                () => widget.viewModel.dispatchChatInputChanged(
                  chatId: _agent.chatId,
                  text: text,
                  selectionStart: _input.selection.start,
                  selectionEnd: _input.selection.end,
                  attachmentCount: _attachments.length,
                ),
              ),
            ),
            style: LeafStyle.text.copyWith(height: 25 / 15),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: '输入问题',
              hintStyle: TextStyle(color: LeafStyle.on3),
              contentPadding: EdgeInsets.symmetric(vertical: 5),
            ),
          ).constrained(
            BoxConstraints(maxHeight: max(35, min(95, bounds.maxHeight - 165))),
          ),
        ),
      ).expanded(),
      LeafIconButton(icon: 'expand', label: '展开', onTap: _expand),
    ],
  );

  Widget _actionsRow() => Row(
    spacing: 5,
    children: [
      LeafTap(
        onTap: () {
          _focus.unfocus();
          widget.onPopup(LeafPopup.models);
          unawaited(_agent.refreshMetadata());
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 35),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Text(
            _agent.binding?.modelId ?? '选择模型',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: LeafStyle.on2,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ).expanded(),
      LeafIconButton(
        icon: 'sliders',
        label: '生成参数',
        onTap: () {
          _focus.unfocus();
          widget.onPopup(
            widget.popup == LeafPopup.usage ? null : LeafPopup.usage,
          );
        },
      ),
      LeafIconButton(icon: 'plus', label: '附加', onTap: _attach),
      if (_agent.busy)
        LeafTap(
          label: '停止执行',
          onTap: _agent.cancel,
          child: const Padding(
            padding: EdgeInsets.all(10),
            child: Icon(
              Icons.stop_circle_rounded,
              size: 30,
              color: Colors.black,
            ),
          ),
        )
      else
        LeafIconButton(
          icon: 'send',
          label: '发送',
          size: 30,
          padding: 10,
          onTap: _send,
        ),
    ],
  );

  bool _selected(LeafModelOption o) =>
      o.providerId == _agent.binding?.providerId &&
      o.modelId == _agent.binding?.modelId;

  Widget _option(LeafModelOption o) {
    final selected = _selected(o);
    return LeafTap(
      selected: selected,
      radius: 15,
      background: selected ? LeafStyle.s1 : Colors.transparent,
      onTap: () async {
        if (await _agent.selectModel((
              providerId: o.providerId,
              modelId: o.modelId,
            )) &&
            mounted)
          widget.onPopup(null);
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(spacing: 10, children: [
          leafIcon('spark', size: 20),
          Text(o.label).expanded(),
          if (selected) leafIcon('check', size: 20),
        ]),
      ),
    );
  }

  Widget _models(double height) => Container(
    constraints: BoxConstraints(maxHeight: height),
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      boxShadow: LeafStyle.shadow,
    ),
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
        if (_agent.loading && _agent.models.isEmpty)
          const LinearProgressIndicator(),
        if (!_agent.loading && _agent.models.isEmpty)
          const Text('尚未配置模型服务'),
        for (final o in _agent.models) _option(o),
        TextButton(
          onPressed: widget.onConfigureModels,
          child: const Text('模型设置'),
        ),
      ],
    ).scrolled(padding: const EdgeInsets.fromLTRB(15, 15, 15, 20)),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.message, required this.onToggle});

  final core.ChatMessage message;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => LeafTap(
    label: '会话状态',
    onTap: onToggle,
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      children: [
        const Text('状态'),
        if (message.completedAt > 0) const _Badge(check: true),
        const Text('思考'),
        _Badge(
          text:
              '${message.parts.where((p) => p.kind == core.MessagePartKind.thinking).length}',
        ),
        const Text('调用'),
        _Badge(
          text:
              '${message.parts.where((p) => p.kind == core.MessagePartKind.toolCall).length}'
                  .padLeft(2, '0'),
        ),
        leafIcon('chevron', size: 12, color: LeafStyle.on2),
      ],
    ).styled(const TextStyle(color: LeafStyle.on2, fontWeight: FontWeight.w700)),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({this.text, this.check = false});

  final String? text;
  final bool check;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minWidth: check ? 17 : 20, minHeight: 17),
    padding: EdgeInsets.symmetric(horizontal: check ? 2.5 : 5),
    decoration: const ShapeDecoration(
      color: LeafStyle.on2,
      shape: StadiumBorder(),
    ),
    child: check
        ? leafIcon('check', size: 12, color: Colors.white)
        : Text(
            text!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 17 / 12,
            ),
          ),
  );
}

class _Usage extends StatelessWidget {
  const _Usage({this.summary});

  final core.ChatInputMenuSummary? summary;

  @override
  Widget build(BuildContext context) {
    final used = summary?.currentWindowSize ?? 0,
        limit = summary?.maxContextTokens ?? 0;
    final ratio = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    final breakdown = summary?.breakdown;
    final metrics = [
      ('上下文窗口', '${_count(used)} / ${_count(limit)}'),
      ('可用余量', _count(max(0, limit - used))),
      (
        '输入输出',
        '${_count(summary?.inputTokenCount ?? 0)} / ${_count(summary?.outputTokenCount ?? 0)}',
      ),
      (
        '缓存命中',
        '${((summary?.cacheHitRate ?? 0) * 100).toStringAsFixed(1)}% (${_count(summary?.cachedInputTokenCount ?? 0)})',
      ),
    ];
    final legend = [
      (LeafStyle.systemPrompt, '系统提示词', breakdown?.systemPromptTokens ?? 0),
      (LeafStyle.toolResult, '工具结果', breakdown?.toolResultTokens ?? 0),
      (LeafStyle.conversation, '会话内容', breakdown?.conversationTokens ?? 0),
      (LeafStyle.tool, '工具', breakdown?.toolTokens ?? 0),
      (LeafStyle.file, '文件', breakdown?.fileTokens ?? 0),
    ];
    return Semantics(
      label: '用量详情',
      child: Container(
        decoration: BoxDecoration(
          color: LeafStyle.s1,
          borderRadius: BorderRadius.circular(15),
          boxShadow: LeafStyle.shadow,
        ),
        child: Column(spacing: 15, children: [
          LayoutBuilder(
            builder: (_, bounds) {
              final gauge = _gauge(ratio, min(75, bounds.maxWidth));
              final rows = Column(
                spacing: 5,
                children: [for (final (l, v) in metrics) _metric(l, v)],
              );
              return bounds.maxWidth < 315
                  ? Column(spacing: 15, children: [gauge, rows])
                  : Row(spacing: 15, children: [gauge, rows.expanded()]);
            },
          ),
          if (breakdown != null)
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [for (final (c, l, n) in legend) _legend(c, l, n)],
            )
                .padded(const EdgeInsets.only(top: 15))
                .decorated(const BoxDecoration(
                  border: Border(top: BorderSide(color: LeafStyle.s3)),
                )),
        ]).scrolled(padding: const EdgeInsets.all(15)),
      ),
    );
  }

  Widget _gauge(double ratio, double size) => Stack(
    alignment: Alignment.center,
    fit: StackFit.expand,
    children: [
      CircularProgressIndicator(
        value: ratio,
        strokeWidth: 7.5,
        strokeCap: StrokeCap.round,
        color: Colors.black,
        backgroundColor: LeafStyle.s3,
      ).padded(const EdgeInsets.all(7.5)),
      Text(
        '${(ratio * 100).round()}%',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ).centered(),
    ],
  ).constrained(BoxConstraints.tightFor(width: size, height: size));

  Widget _metric(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 5,
    children: [
      Flexible(
        child: Text(label, style: const TextStyle(color: LeafStyle.on2)),
      ),
      Flexible(child: Text(value, textAlign: TextAlign.end)),
    ],
  );

  Widget _legend(Color color, String label, int count) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 5,
    children: [
      Icon(Icons.circle, size: 10, color: color),
      Text(
        '$label ${_count(count)}',
        style: const TextStyle(color: LeafStyle.on2),
      ),
    ],
  );

  static String _count(int value) => value < 1000
      ? '$value'
      : '${(value / (value < 1000000 ? 1000 : 1000000)).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}${value < 1000000 ? 'k' : 'M'}';
}
