import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'LeafPrototypeTokens.dart';

class LeafPrototypeChat extends StatefulWidget {
  const LeafPrototypeChat({
    super.key,
    this.title = '限流测试',
    this.onSend,
  });

  final String title;
  final ValueChanged<String>? onSend;

  @override
  State<LeafPrototypeChat> createState() => _LeafPrototypeChatState();
}

class _LeafPrototypeChatState extends State<LeafPrototypeChat> {
  static const List<String> _models = <String>[
    'DeepSeek V4.1 Flash 1215',
    'DeepSeek V4.1 Pro 1215',
    'Operit Local 5B',
    'Qwen3 15B',
  ];
  static const List<_LegendItem> _legend = <_LegendItem>[
    _LegendItem(Color(0xFF6750A4), '系统提示词 1.8k'),
    _LegendItem(Color(0xFFF57C00), '工具结果 21.6k'),
    _LegendItem(Color(0xFF3949AB), '会话内容 263'),
    _LegendItem(Color(0xFF1A73E8), '工具 8.7k'),
    _LegendItem(Color(0xFF188038), '文件 455'),
  ];
  static const Curve _motion = Cubic(0.2, 0, 0, 1);
  static const Curve _emphasis = Cubic(0.05, 0.7, 0.1, 1);
  static const double _dialRadius = 30;
  static const double _dialPercent = 0.06;

  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  final List<_ChatMessage> _messages = <_ChatMessage>[
    _ChatMessage(
      user: '测试 API 限流阈值',
      status: const _ChatStatus(done: true, thinking: '15', calls: '08'),
      paragraphs: const <String>['本地压测，未改配置。'],
      sections: const <_ChatSection>[
        _ChatSection(
          title: '结论',
          bullets: <String>['并发 15，超限 429。', '请求 605，窗口计数。'],
        ),
        _ChatSection(
          title: '建议',
          bullets: <String>['指数退避，起始 1.5s。', '分片执行，并发 15。'],
        ),
      ],
      closing: '未发真实请求。',
      model: 'DeepSeek V4.1 Flash 1215',
      timing: '3.5s+8m15s',
    ),
  ];

  String _model = _models.first;
  bool _pending = false;
  bool _usageOpen = false;
  bool _sheetOpen = false;
  bool _expanded = false;
  Timer? _replyTimer;
  Timer? _hudTimer;
  String _hud = '';
  bool _hudVisible = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    _hudTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _showHud(String message) {
    _hudTimer?.cancel();
    setState(() {
      _hud = message;
      _hudVisible = true;
    });
    _hudTimer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted) {
        return;
      }
      setState(() => _hudVisible = false);
    });
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) {
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: LeafPrototypeTokens.motionFast,
        curve: _motion,
      );
    });
  }

  void _toggleUsage() {
    setState(() => _usageOpen = !_usageOpen);
  }

  void _openSheet() {
    setState(() {
      _sheetOpen = true;
      _usageOpen = false;
      _focus.unfocus();
    });
  }

  void _closeOverlays() {
    if (!_usageOpen && !_sheetOpen) {
      return;
    }
    setState(() {
      _usageOpen = false;
      _sheetOpen = false;
    });
  }

  void _selectModel(String name) {
    setState(() {
      _model = name;
      _sheetOpen = false;
    });
    _showHud('已切换模型');
  }

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || _pending) {
      return;
    }
    widget.onSend?.call(text);
    _input.clear();
    _focus.unfocus();
    setState(() {
      _pending = true;
      _usageOpen = false;
      _sheetOpen = false;
      _messages.add(
        _ChatMessage(
          user: text,
          status: const _ChatStatus(done: false, thinking: '5', calls: '05'),
        ),
      );
    });
    _scrollToEnd();
    _replyTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _pending = false;
        final last = _messages.last;
        _messages[_messages.length - 1] = _ChatMessage(
          user: last.user,
          status: const _ChatStatus(done: true, thinking: '15', calls: '08'),
          paragraphs: <String>['已接收：$text', '本地演示，未执行操作。'],
          model: _model,
          timing: '5.5s+5m5s',
        );
      });
      _scrollToEnd();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          _closeOverlays();
          _focus.unfocus();
        },
        child: Stack(
          children: <Widget>[
            SafeArea(
              child: Column(
                children: <Widget>[
                  _buildTopBar(),
                  Expanded(child: _buildMessages()),
                  _buildComposer(),
                ],
              ),
            ),
            _buildUsagePop(),
            _buildModelSheet(),
            _buildHud(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return SizedBox(
      height: 45,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 5, 15, 5),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: LeafPrototypeTokens.titleSize,
                  fontWeight: FontWeight.bold,
                  height: 25 / LeafPrototypeTokens.titleSize,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages() {
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(15, 15, 15, 125),
      children: <Widget>[
        for (var i = 0; i < _messages.length; i++) ...<Widget>[
          _buildUserMessage(_messages[i].user),
          const SizedBox(height: 5),
          _buildStatus(_messages[i].status, i),
          const SizedBox(height: 5),
          if (_messages[i].hasBody) _buildBotMessage(_messages[i]),
          if (i != _messages.length - 1) const SizedBox(height: 15),
        ],
      ],
    );
  }

  Widget _buildUserMessage(String text) {
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.85,
        ),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: const BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(LeafPrototypeTokens.cardRadius),
              topRight: Radius.circular(LeafPrototypeTokens.cardRadius),
              bottomLeft: Radius.circular(LeafPrototypeTokens.cardRadius),
              bottomRight: Radius.circular(5),
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: LeafPrototypeTokens.captionSize,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatus(_ChatStatus status, int index) {
    return Row(
      children: <Widget>[
        const Text(
          '状态',
          style: TextStyle(
            color: Color(0xFF5C5C5C),
            fontSize: LeafPrototypeTokens.captionSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (status.done) ...<Widget>[
          const SizedBox(width: 5),
          Container(
            width: 17,
            height: 17,
            decoration: const BoxDecoration(
              color: Color(0xFF5C5C5C),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.check, size: 12, color: Colors.white),
          ),
        ],
        const SizedBox(width: 5),
        const Text(
          '思考',
          style: TextStyle(
            color: Color(0xFF5C5C5C),
            fontSize: LeafPrototypeTokens.captionSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 5),
        _buildPill(status.thinking),
        const SizedBox(width: 5),
        const Text(
          '调用',
          style: TextStyle(
            color: Color(0xFF5C5C5C),
            fontSize: LeafPrototypeTokens.captionSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 5),
        _buildPill(status.calls),
        const SizedBox(width: 5),
        SizedBox(
          width: 12,
          height: 17,
          child: IconButton(
            onPressed: () => _toggleStatus(index),
            icon: const Icon(
              Icons.keyboard_arrow_down,
              size: 12,
              color: Color(0xFF5C5C5C),
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ),
      ],
    );
  }

  Widget _buildPill(String value) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 17),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: const BoxDecoration(
          color: Color(0xFF5C5C5C),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            height: 17 / 12,
          ),
        ),
      ),
    );
  }

  void _toggleStatus(int index) {
    final message = _messages[index];
    if (!message.hasBody) {
      return;
    }
    setState(() {
      _messages[index] = _ChatMessage(
        user: message.user,
        status: message.status,
        paragraphs: message.paragraphs,
        sections: message.sections,
        closing: message.closing,
        model: message.model,
        timing: message.timing,
        collapsed: !message.collapsed,
      );
    });
  }

  Widget _buildBotMessage(_ChatMessage message) {
    return AnimatedSize(
      duration: LeafPrototypeTokens.motionSlow,
      curve: _emphasis,
      alignment: Alignment.topLeft,
      child: message.collapsed
          ? const SizedBox.shrink()
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: LeafPrototypeTokens.motionSlow,
              curve: _emphasis,
              builder: (BuildContext context, double value, Widget? child) {
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, (1 - value) * 5),
                    child: child,
                  ),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final text in message.paragraphs) _buildParagraph(text),
                  for (final section in message.sections) ...<Widget>[
                    const SizedBox(height: 5),
                    _buildHeading(section.title),
                    for (final bullet in section.bullets) ...<Widget>[
                      const SizedBox(height: 5),
                      _buildBullet(bullet),
                    ],
                  ],
                  if (message.closing != null) ...<Widget>[
                    const SizedBox(height: 5),
                    _buildParagraph(message.closing!),
                  ],
                  const SizedBox(height: 10),
                  _buildFooter(message.model, message.timing),
                ],
              ),
            ),
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.black,
        fontSize: LeafPrototypeTokens.captionSize,
        height: 1.5,
      ),
    );
  }

  Widget _buildHeading(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.black,
          fontSize: LeafPrototypeTokens.captionSize,
          fontWeight: FontWeight.bold,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildBullet(String text) {
    final codes = _splitCodes(text);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(width: 20),
        const SizedBox(
          width: 15,
          child: Text(
            '•',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black,
              fontSize: LeafPrototypeTokens.captionSize,
              height: 1.5,
            ),
          ),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                color: Colors.black,
                fontSize: LeafPrototypeTokens.captionSize,
                height: 1.5,
              ),
              children: <InlineSpan>[
                for (var i = 0; i < codes.length; i++) ...<InlineSpan>[
                  if (codes[i].code)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F6F6),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          codes[i].text,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 12.75,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    )
                  else
                    TextSpan(text: codes[i].text),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<_TextPiece> _splitCodes(String text) {
    final parts = text.split(RegExp(r'(`[^`]+`)'));
    return <_TextPiece>[
      for (final part in parts)
        if (part.isNotEmpty)
          _TextPiece(
            part.startsWith('`') && part.endsWith('`')
                ? part.substring(1, part.length - 1)
                : part,
            part.startsWith('`') && part.endsWith('`'),
          ),
    ];
  }

  Widget _buildFooter(String model, String timing) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            model,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF767676),
              fontSize: LeafPrototypeTokens.captionSize,
            ),
          ),
        ),
        const SizedBox(width: 15),
        Text(
          timing,
          style: const TextStyle(
            color: Color(0xFF767676),
            fontSize: LeafPrototypeTokens.captionSize,
          ),
        ),
      ],
    );
  }

  Widget _buildComposer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 5, 15, 15),
      child: Container(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F6F6),
          borderRadius: BorderRadius.circular(LeafPrototypeTokens.drawerRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: _expanded ? 4 : 1,
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: LeafPrototypeTokens.captionSize,
                      height: 25 / LeafPrototypeTokens.captionSize,
                    ),
                    decoration: const InputDecoration(
                      hintText: '输入问题',
                      hintStyle: TextStyle(
                        color: Color(0xFF767676),
                        fontSize: LeafPrototypeTokens.captionSize,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 0,
                        vertical: 5,
                      ),
                      isDense: true,
                      counterText: '',
                      filled: false,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                _iconButton(
                  icon: _expanded
                      ? Icons.close_fullscreen
                      : Icons.open_in_full,
                  size: 20,
                  onTap: () {
                    setState(() => _expanded = !_expanded);
                    _showHud('输入框已展开');
                  },
                  tooltip: '展开',
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: <Widget>[
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(
                      LeafPrototypeTokens.pillRadius,
                    ),
                    onTap: _openSheet,
                    child: Container(
                      height: 35,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              _model,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF5C5C5C),
                                fontSize: LeafPrototypeTokens.captionSize,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                _iconButton(
                  icon: Icons.tune,
                  size: 20,
                  onTap: _toggleUsage,
                  tooltip: '生成参数',
                ),
                const SizedBox(width: 5),
                _iconButton(
                  icon: Icons.add,
                  size: 20,
                  onTap: () => _showHud('已附加文件'),
                  tooltip: '附加',
                ),
                _iconButton(
                  icon: Icons.send,
                  size: 30,
                  onTap: _send,
                  width: 50,
                  height: 50,
                  tooltip: '发送',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconButton({
    required IconData icon,
    required double size,
    required VoidCallback onTap,
    String? tooltip,
    double width = 35,
    double height = 35,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.pillRadius),
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Icon(icon, size: size, color: Colors.black),
          ),
        ),
      ),
    );
  }

  Widget _buildUsagePop() {
    final circumference = 2 * 3.141592653589793 * _dialRadius;
    final offset = circumference * (1 - _dialPercent);
    return Positioned(
      left: 15,
      right: 15,
      bottom: 120,
      child: AnimatedOpacity(
        opacity: _usageOpen ? 1 : 0,
        duration: LeafPrototypeTokens.motionFast,
        curve: _motion,
        child: AnimatedSlide(
          offset: _usageOpen ? Offset.zero : const Offset(0, 0.06),
          duration: LeafPrototypeTokens.motionFast,
          curve: _motion,
          child: IgnorePointer(
            ignoring: !_usageOpen,
            child: GestureDetector(
              onTap: () {},
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F6F6),
                  borderRadius: BorderRadius.circular(
                    LeafPrototypeTokens.cardRadius,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x1A000000),
                      offset: Offset(0, 4),
                      blurRadius: 8,
                    ),
                    BoxShadow(
                      color: Color(0x29000000),
                      offset: Offset(0, 8),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        SizedBox(
                          width: 75,
                          height: 75,
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              SizedBox(
                                width: 75,
                                height: 75,
                                child: CustomPaint(
                                  painter: _DialPainter(
                                    circumference: circumference,
                                    offset: offset,
                                  ),
                                ),
                              ),
                              const Text(
                                '6%',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: LeafPrototypeTokens.captionSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            children: <Widget>[
                              _usageRow('上下文窗口', '31.6k / 512k'),
                              const SizedBox(height: 5),
                              _usageRow('可用余量', '480k'),
                              const SizedBox(height: 5),
                              _usageRow('输入输出', '576k / 8.5k'),
                              const SizedBox(height: 5),
                              _usageRow('缓存命中', '92.7% (534k)'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    const Divider(height: 0, color: Color(0xFFE0E0E0)),
                    Padding(
                      padding: const EdgeInsets.only(top: 15),
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: <Widget>[
                          for (final item in _legend) _legendChip(item),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _usageRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF5C5C5C),
            fontSize: LeafPrototypeTokens.captionSize,
            height: 1.35,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.black,
              fontSize: LeafPrototypeTokens.captionSize,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendChip(_LegendItem item) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: item.color,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          item.label,
          style: const TextStyle(
            color: Color(0xFF5C5C5C),
            fontSize: LeafPrototypeTokens.captionSize,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildModelSheet() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: AnimatedSlide(
        offset: _sheetOpen ? Offset.zero : const Offset(0, 1.02),
        duration: LeafPrototypeTokens.motionSlow,
        curve: _motion,
        child: IgnorePointer(
          ignoring: !_sheetOpen,
          child: GestureDetector(
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.fromLTRB(15, 15, 15, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(LeafPrototypeTokens.drawerRadius),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x1A000000),
                    offset: Offset(0, 4),
                    blurRadius: 8,
                  ),
                  BoxShadow(
                    color: Color(0x29000000),
                    offset: Offset(0, 8),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(5, 0, 5, 15),
                      child: Text(
                        '选择模型',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: LeafPrototypeTokens.titleSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    for (final name in _models) _buildModelRow(name),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModelRow(String name) {
    final selected = name == _model;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(LeafPrototypeTokens.cardRadius),
        onTap: () => _selectModel(name),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFF6F6F6) : Colors.transparent,
              borderRadius: BorderRadius.circular(
                LeafPrototypeTokens.cardRadius,
              ),
            ),
            child: Row(
              children: <Widget>[
                const Icon(Icons.auto_awesome, size: 20, color: Colors.black),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: LeafPrototypeTokens.captionSize,
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                if (selected)
                  const Icon(Icons.check, size: 20, color: Colors.black),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHud() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 90,
      child: AnimatedOpacity(
        opacity: _hudVisible ? 1 : 0,
        duration: LeafPrototypeTokens.motionFast,
        curve: _motion,
        child: IgnorePointer(
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xD9000000),
                borderRadius: BorderRadius.circular(
                  LeafPrototypeTokens.pillRadius,
                ),
              ),
              child: Text(
                _hud,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: LeafPrototypeTokens.captionSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatStatus {
  const _ChatStatus({
    required this.done,
    required this.thinking,
    required this.calls,
  });

  final bool done;
  final String thinking;
  final String calls;
}

class _ChatSection {
  const _ChatSection({required this.title, required this.bullets});

  final String title;
  final List<String> bullets;
}

class _ChatMessage {
  const _ChatMessage({
    required this.user,
    required this.status,
    this.paragraphs = const <String>[],
    this.sections = const <_ChatSection>[],
    this.closing,
    this.model = '',
    this.timing = '',
    this.collapsed = false,
  });

  final String user;
  final _ChatStatus status;
  final List<String> paragraphs;
  final List<_ChatSection> sections;
  final String? closing;
  final String model;
  final String timing;
  final bool collapsed;

  bool get hasBody =>
      paragraphs.isNotEmpty ||
      sections.isNotEmpty ||
      closing != null ||
      timing.isNotEmpty;
}

class _TextPiece {
  const _TextPiece(this.text, this.code);

  final String text;
  final bool code;
}

class _LegendItem {
  const _LegendItem(this.color, this.label);

  final Color color;
  final String label;
}

class _DialPainter extends CustomPainter {
  const _DialPainter({required this.circumference, required this.offset});

  final double circumference;
  final double offset;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: size.width / 2 - 7.5);
    final track = Paint()
      ..color = const Color(0xFFE0E0E0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    final bar = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-3.141592653589793 / 2);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawArc(rect, 0, 2 * 3.141592653589793, false, track);
    canvas.drawArc(
      rect,
      0,
      ((circumference - offset) / circumference) * 2 * 3.141592653589793,
      false,
      bar,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DialPainter oldDelegate) =>
      oldDelegate.offset != offset ||
      oldDelegate.circumference != circumference;
}
