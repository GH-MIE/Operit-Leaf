import 'dart:convert';
import 'package:archive/archive.dart';
import 'dart:ui' show FontFeature, PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum LeafPopup { usage, models }

abstract final class LeafStyle {
  static const surface = Color(0xFFFFFFFF);
  static const on = Color(0xFF000000);
  static const on2 = Color(0xFF5C5C5C);
  static const on3 = Color(0xFF767676);
  static const s1 = Color(0xFFF6F6F6);
  static const s2 = Color(0xFFECECEC);
  static const s3 = Color(0xFFE0E0E0);
  static const hover = Color(0x14000000);
  static const press = Color(0x1F000000);
  static const error = Color(0xFFB3261E);
  static const systemPrompt = Color(0xFF6750A4);
  static const toolResult = Color(0xFFF57C00);
  static const conversation = Color(0xFF3949AB);
  static const tool = Color(0xFF1A73E8);
  static const file = Color(0xFF188038);
  static const terminalTabIdle = Color(0xFF9E9E9E);
  static const terminalTabHover = Color(0xFF1A1A1A);
  static const terminalTabOn = Color(0xFF262626);
  static const folderGlyph = Color(0xFFE0A44B);
  static const fileGlyph = Color(0xFFE04B2B);
  static const shadow = [
    BoxShadow(color: Color(0x1A000000), offset: Offset(0, 4), blurRadius: 8),
    BoxShadow(color: Color(0x29000000), offset: Offset(0, 8), blurRadius: 24),
  ];
  static const motionCurve = Cubic(0.2, 0, 0, 1);
  static const emphasisCurve = Cubic(0.05, 0.7, 0.1, 1);
  static const motion200 = Duration(milliseconds: 200);
  static const motion250 = Duration(milliseconds: 250);
  static const rl = 15.0;
  static const rx = 25.0;
  static const rf = 995.0;
  static const body = 15.0;
  static const drawerWidthMax = 335.0;
  static const scrimOpacity = 0.32;
  static const failure = TextStyle(color: error);
  static const bold = TextStyle(fontWeight: FontWeight.w700);
  static const muted = TextStyle(color: on2);
  static const text = TextStyle(
    color: on,
    fontWeight: FontWeight.w400,
    fontSize: body,
    height: 1.4,
    letterSpacing: 0.3,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class LeafSwipeLock extends Notification {
  const LeafSwipeLock(this.pointer);

  final int pointer;
}

class LeafTap extends StatefulWidget {
  const LeafTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.label,
    this.background = Colors.transparent,
    this.hover = LeafStyle.hover,
    this.radius = LeafStyle.rf,
    this.scale = false,
    this.selected = false,
    this.card = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? label;
  final Color background;
  final Color hover;
  final double radius;
  final bool scale;
  final bool selected;
  final bool card;

  @override
  State<LeafTap> createState() => _LeafTapState();
}

class _LeafTapState extends State<LeafTap> {
  bool _down = false;
  bool _hover = false;
  bool _focus = false;

  void _press(bool value) {
    if (value != _down) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final highlighted = _hover || _focus;
    final raised = widget.card && highlighted;
    final color = _down && widget.scale
        ? LeafStyle.press
        : highlighted
        ? widget.hover
        : widget.background;
    final shape = BorderRadius.circular(widget.radius);
    final content = AnimatedContainer(
      duration: widget.card
          ? const Duration(milliseconds: 125)
          : LeafStyle.motion200,
      curve: LeafStyle.motionCurve,
      decoration: BoxDecoration(color: color, borderRadius: shape),
      child: widget.child,
    );
    return Semantics(
      button: true,
      label: widget.label,
      selected: widget.selected ? true : null,
      child: Listener(
        onPointerDown: (event) {
          if (event.kind == PointerDeviceKind.mouse) {
            LeafSwipeLock(event.pointer).dispatch(context);
          }
          if (widget.card || widget.scale) _press(true);
        },
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: InkWell(
          onTap: widget.onTap ?? () {},
          onLongPress: widget.onLongPress,
          onTapCancel: () => _press(false),
          onHover: (value) => setState(() => _hover = value),
          onFocusChange: (value) => setState(() => _focus = value),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          borderRadius: shape,
          child: AnimatedScale(
            scale: _down
                ? (widget.card ? 0.98 : 0.9)
                : raised
                ? 1.02
                : 1,
            duration: Duration(
              milliseconds: widget.card
                  ? 225
                  : _down
                  ? 90
                  : 275,
            ),
            curve: _down && widget.scale
                ? LeafStyle.motionCurve
                : LeafStyle.emphasisCurve,
            child: widget.card
                ? AnimatedContainer(
                    duration: LeafStyle.motion250,
                    curve: LeafStyle.emphasisCurve,
                    decoration: BoxDecoration(
                      borderRadius: shape,
                      boxShadow: raised ? LeafStyle.shadow : null,
                    ),
                    child: content,
                  )
                : content,
          ),
        ),
      ),
    );
  }
}

class LeafReveal extends StatelessWidget {
  const LeafReveal({
    super.key,
    required this.visible,
    required this.child,
    this.page = false,
  });

  final bool visible;
  final Widget child;
  final bool page;

  @override
  Widget build(BuildContext context) {
    return (TweenAnimationBuilder<double>(
      tween: Tween(end: visible ? 1.0 : 0.0),
      duration: page ? LeafStyle.motion250 : LeafStyle.motion200,
      curve: LeafStyle.motionCurve,
      builder: (_, value, content) => Offstage(
        offstage: value == 0,
        child: Transform.translate(
          offset: page
              ? Offset(15 * (1 - value), 0)
              : Offset(0, 5 * (1 - value)),
          child: content,
        ),
      ),
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: LeafStyle.motion200,
        curve: LeafStyle.motionCurve,
        child: child,
      ),
    )).inactive(!visible);
  }
}

Widget leafIcon(String name, {double size = 25, Color? color}) {
  final (viewBox, path) = _glyphs[name]!;
  return SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox"><path fill="currentColor" d="$path"/></svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color ?? LeafStyle.on, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}

final _glyphs =
    (jsonDecode(
              utf8.decode(ZLibDecoder().decodeBytes(base64Decode(_glyphData))),
            )
            as Map<String, dynamic>)
        .map(
          (name, value) =>
              MapEntry(name, (value[0] as String, value[1] as String)),
        );

const _glyphData =
    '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';

class LeafIconButton extends StatelessWidget {
  const LeafIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 20,
    this.padding = 7.5,
    this.color,
  });
  final String icon, label;
  final VoidCallback? onTap;
  final double size, padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => LeafTap(
    label: label,
    scale: true,
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.all(padding),
      child: leafIcon(icon, size: size, color: color),
    ),
  );
}

class LeafHeader extends StatelessWidget {
  const LeafHeader({super.key, required this.title, this.onBack});
  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => leafBox(
    leafRow([
      if (onBack != null)
        LeafIconButton(
          icon: 'arrow_back_2-fill',
          label: '返回',
          size: 15,
          padding: 17.5,
          onTap: onBack,
        ),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ]),
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
    minHeight: 45,
  );
}

Future<String?> leafPrompt(
  BuildContext context,
  String title, {
  String initial = '',
  bool multiline = false,
}) async {
  final controller = TextEditingController(text: initial);
  final value = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      scrollable: true,
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 1,
        maxLines: multiline ? null : 1,
        onSubmitted: multiline ? null : (text) => Navigator.pop(context, text),
      ),
      actions: [
        leafAction('取消', () => Navigator.pop(context)),
        leafAction('确定', () => Navigator.pop(context, controller.text)),
      ],
    ),
  );
  controller.dispose();
  return value;
}

Future<String?> leafChoices(
  BuildContext context,
  String title,
  List<String> choices,
) => showModalBottomSheet<String>(
  context: context,
  backgroundColor: LeafStyle.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
  ),
  builder: (context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(15),
      child: leafColumn(
        [
          Padding(
            padding: const EdgeInsets.fromLTRB(5, 0, 5, 15),
            child: Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          for (final label in choices)
            ListTile(
              title: Text(label),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              onTap: () => Navigator.pop(context, label),
            ),
        ],
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 0,
      ),
    ),
  ),
);

extension LeafLayout on Widget {
  Widget inactive(bool inactive) => IgnorePointer(
    ignoring: inactive,
    child: ExcludeSemantics(excluding: inactive, child: this),
  );
  Widget padded(EdgeInsetsGeometry padding) =>
      Padding(padding: padding, child: this);
  Widget expanded() => Expanded(child: this);
  Widget aligned(AlignmentGeometry alignment) =>
      Align(alignment: alignment, child: this);
  Widget centered() => Center(child: this);
  Widget constrained(BoxConstraints constraints) =>
      ConstrainedBox(constraints: constraints, child: this);
  Widget decorated(Decoration decoration) =>
      DecoratedBox(decoration: decoration, child: this);
  Widget styled(TextStyle style) =>
      DefaultTextStyle.merge(style: style, child: this);
  Widget scrolled({
    EdgeInsetsGeometry? padding,
    ScrollController? controller,
    bool reverse = false,
    bool? primary,
  }) => SingleChildScrollView(
    padding: padding,
    controller: controller,
    reverse: reverse,
    primary: primary,
    child: this,
  );
  Widget safe({bool top = true, bool bottom = true}) =>
      SafeArea(top: top, bottom: bottom, child: this);
}

Widget leafAction(String label, VoidCallback? action, {bool filled = false}) =>
    filled
    ? FilledButton(onPressed: action, child: Text(label))
    : TextButton(onPressed: action, child: Text(label));

Widget leafRow(
  List<Widget> children, {
  Key? key,
  double spacing = 5,
  MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
  CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
  MainAxisSize mainAxisSize = MainAxisSize.max,
}) => Row(
  key: key,
  spacing: spacing,
  mainAxisAlignment: mainAxisAlignment,
  crossAxisAlignment: crossAxisAlignment,
  mainAxisSize: mainAxisSize,
  children: children,
);

Widget leafColumn(
  List<Widget> children, {
  Key? key,
  double spacing = 5,
  MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
  CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
  MainAxisSize mainAxisSize = MainAxisSize.max,
}) => Column(
  key: key,
  spacing: spacing,
  mainAxisAlignment: mainAxisAlignment,
  crossAxisAlignment: crossAxisAlignment,
  mainAxisSize: mainAxisSize,
  children: children,
);

Widget leafBox(
  Widget child, {
  Key? key,
  double? minHeight,
  Color? color,
  double radius = 0,
  EdgeInsetsGeometry? padding,
  AlignmentGeometry? alignment,
}) => Container(
  key: key,
  constraints: minHeight == null ? null : BoxConstraints(minHeight: minHeight),
  padding: padding,
  alignment: alignment,
  decoration: color == null && radius == 0
      ? null
      : BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
  child: child,
);

Widget leafStack(
  List<Widget> children, {
  Key? key,
  StackFit fit = StackFit.expand,
  AlignmentGeometry alignment = AlignmentDirectional.topStart,
  Clip clipBehavior = Clip.hardEdge,
}) => Stack(
  key: key,
  fit: fit,
  alignment: alignment,
  clipBehavior: clipBehavior,
  children: children,
);
