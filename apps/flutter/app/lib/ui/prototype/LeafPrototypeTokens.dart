import 'dart:ui' show FontFeature, PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum LeafPopup { usage, models }

abstract final class LeafPrototypeTokens {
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
  static const terminalPrompt = Color(0xFF777777);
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
  static const title = 20.0;
  static const body = 15.0;
  static const meta = 12.0;
  static const tap = 50.0;
  static const tapSmall = 35.0;
  static const drawerWidthMax = 335.0;
  static const drawerWidthVwRatio = 0.88;
  static const drawerPadding = 15.0;
  static const scrimOpacity = 0.32;
  static const cardRadius = rl;
  static const badgeSize = 45.0;
  static const cardHeight = 70.0;
  static const pad = 15.0;
  static const composerBottom = 125.0;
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
    this.hover = LeafPrototypeTokens.hover,
    this.radius = LeafPrototypeTokens.rf,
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
        ? LeafPrototypeTokens.press
        : highlighted
        ? widget.hover
        : widget.background;
    final shape = BorderRadius.circular(widget.radius);
    final content = AnimatedContainer(
      duration: widget.card
          ? const Duration(milliseconds: 125)
          : LeafPrototypeTokens.motion200,
      curve: LeafPrototypeTokens.motionCurve,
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
                ? LeafPrototypeTokens.motionCurve
                : LeafPrototypeTokens.emphasisCurve,
            child: widget.card
                ? AnimatedContainer(
                    duration: LeafPrototypeTokens.motion250,
                    curve: LeafPrototypeTokens.emphasisCurve,
                    decoration: BoxDecoration(
                      borderRadius: shape,
                      boxShadow: raised ? LeafPrototypeTokens.shadow : null,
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
    this.offset = 5,
  });

  final bool visible;
  final Widget child;
  final bool page;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(
        excluding: !visible,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: visible ? 1.0 : 0.0),
          duration: page
              ? LeafPrototypeTokens.motion250
              : LeafPrototypeTokens.motion200,
          curve: LeafPrototypeTokens.motionCurve,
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
            duration: LeafPrototypeTokens.motion200,
            curve: LeafPrototypeTokens.motionCurve,
            child: child,
          ),
        ),
      ),
    );
  }
}

Widget leafIcon(String name, {double size = 25, Color? color}) {
  final (viewBox, path) = _glyphs[name]!;
  return SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox"><path fill="currentColor" d="$path"/></svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(
      color ?? LeafPrototypeTokens.on,
      BlendMode.srcIn,
    ),
    excludeFromSemantics: true,
  );
}

const _glyphs = <String, (String, String)>{
  'expand': (
    '0 0 24 24',
    'M7 17h3q.425 0 .713.288T11 18t-.288.713T10 19H6q-.425 0-.712-.288T5 18v-4q0-.425.288-.712T6 13t.713.288T7 14zM17 7h-3q-.425 0-.712-.288T13 6t.288-.712T14 5h4q.425 0 .713.288T19 6v4q0 .425-.288.713T18 11t-.712-.288T17 10z',
  ),
  'send': (
    '0 -960 960 960',
    'M162-178q-15 6-28.5-2.5T120-205v-200l302-75-302-77v-198q0-16 13.5-24.5T162-782l652 274q18 8 18 28t-18 28L162-178Z',
  ),
  'more': (
    '0 0 24 24',
    'M6 14q-.825 0-1.412-.587T4 12t.588-1.412T6 10t1.413.588T8 12t-.587 1.413T6 14m6 0q-.825 0-1.412-.587T10 12t.588-1.412T12 10t1.413.588T14 12t-.587 1.413T12 14m6 0q-.825 0-1.412-.587T16 12t.588-1.412T18 10t1.413.588T20 12t-.587 1.413T18 14',
  ),
  'package': (
    '0 -960 960 960',
    'M450-85v-378L120-654v344q0 16 8 30t22 22L450-85Zm60 0 300-173q14-8 22-22t8-30v-345L510-463v378Zm164-542 133-77-297-171q-14-8-30-8t-30 8l-104 60 328 188ZM480-514l133-78-328-188-132 77 327 189Z',
  ),
  'chip': (
    '0 -960 960 960',
    'M280.18-370q12.82 0 21.32-8.63 8.5-8.62 8.5-21.37v-160q0-12.75-8.68-21.38-8.67-8.62-21.5-8.62-12.82 0-21.32 8.62-8.5 8.63-8.5 21.38v160q0 12.75 8.68 21.37 8.67 8.63 21.5 8.63Zm200 0q12.82 0 21.32-8.63 8.5-8.62 8.5-21.37v-160q0-12.75-8.68-21.38-8.67-8.62-21.5-8.62-12.82 0-21.32 8.62-8.5 8.63-8.5 21.38v160q0 12.75 8.68 21.37 8.67 8.63 21.5 8.63Zm200 0q12.82 0 21.32-8.63 8.5-8.62 8.5-21.37v-160q0-12.75-8.68-21.38-8.67-8.62-21.5-8.62-12.82 0-21.32 8.62-8.5 8.63-8.5 21.38v160q0 12.75 8.68 21.37 8.67 8.63 21.5 8.63ZM140-200q-24 0-42-18t-18-42v-440q0-24 18-42t42-18h70v-50q0-12.75 8.68-21.38 8.67-8.62 21.5-8.62 12.82 0 21.32 8.62 8.5 8.63 8.5 21.38v50h180v-50q0-12.75 8.68-21.38 8.67-8.62 21.5-8.62 12.82 0 21.32 8.62 8.5 8.63 8.5 21.38v50h180v-50q0-12.75 8.68-21.38 8.67-8.62 21.5-8.62 12.82 0 21.32 8.62 8.5 8.63 8.5 21.38v50h70q24 0 42 18t18 42v440q0 24-18 42t-42 18h-70v50q0 12.75-8.68 21.37-8.67 8.63-21.5 8.63-12.82 0-21.32-8.63-8.5-8.62-8.5-21.37v-50H510v50q0 12.75-8.68 21.37-8.67 8.63-21.5 8.63-12.82 0-21.32-8.63-8.5-8.62-8.5-21.37v-50H270v50q0 12.75-8.68 21.37-8.67 8.63-21.5 8.63-12.82 0-21.32-8.63-8.5-8.62-8.5-21.37v-50h-70Z',
  ),
  'spark': (
    '0 -960 960 960',
    'm654-454-91 147q-8 13-22.5 10T522-314l-33-133-306 305q-9 9-21 9t-21-9q-9-9-9-21t9-21l305-305-133-33q-14-4-17-18.5t10-22.5l147-92-12-172q-1-15 12.5-22t24.5 3l132 111 160-64q14-5 24 5t5 24l-65 160 111 132q10 11 3.5 24.5T827-441l-173-13ZM131-721q-5-5-5-11t5-11l46-46q5-5 11-5t11 5l45 45q5 5 5 11t-5 11l-46 46q-5 5-11 5t-11-5l-45-45Zm591 590-46-46q-5-5-4.5-11t5.5-11l45-45q5-5 11-5t11 5l46 46q5 5 4.5 11t-5.5 11l-45 45q-5 5-11 5t-11-5Z',
  ),
  'token': (
    '0 -960 960 960',
    'M366-578q23-23 52.5-37.5T480-630q32 0 61.5 14.5T594-578l213-125-298-162q-14-8-29-8t-29 8L153-703l213 125Zm84 481v-236q-52-14-86-54.5T330-480q0-10 1-21t6-24L120-654v333q0 17 8 30.5t22 21.5L450-97Zm30-293q38 0 64-26.5t26-63.5q0-38-26-64t-64-26q-37 0-63.5 26T390-480q0 37 26.5 63.5T480-390Zm30 293 300-172q14-8 22-21.5t8-30.5v-333L623-525q5 14 6 24.5t1 20.5q0 52-34 92.5T510-333v236Z',
  ),
  'chevron': (
    '0 -960 960 960',
    'M464-376 306-533q-2-2-3.5-4.76-1.5-2.77-1.5-5.92 0-6.32 4.13-10.82 4.12-4.5 10.87-4.5h328q6.75 0 10.88 4.64 4.12 4.63 4.12 10.81 0 1.55-5 10.55L496-376q-3 3-7.06 5t-8.94 2q-4.87 0-8.94-2-4.06-2-7.06-5Z',
  ),
  'cloud': (
    '0 -960 960 960',
    'M251-160q-88 0-149.5-61.5T40-371q0-78 50-137t127-71q20-97 94-158.5T482-799q112 0 189 81.5T748-522v24q72-2 122 46.5T920-329q0 69-50 119t-119 50H251Z',
  ),
  'folder': (
    '0 -960 960 960',
    'M140-160q-24 0-42-18.5T80-220v-520q0-23 18-41.5t42-18.5h256q12 0 23.5 5t19.5 13l42 42h339q23 0 41.5 18.5T880-680v460q0 23-18.5 41.5T820-160H140Z',
  ),
  'plus': (
    '0 0 24 24',
    'M11 13H6q-.425 0-.712-.288T5 12t.288-.712T6 11h5V6q0-.425.288-.712T12 5t.713.288T13 6v5h5q.425 0 .713.288T19 12t-.288.713T18 13h-5v5q0 .425-.288.713T12 19t-.712-.288T11 18z',
  ),
  'sliders': (
    '0 0 24 24',
    'M11.288 20.713Q11 20.425 11 20v-4q0-.425.288-.712T12 15t.713.288T13 16v1h7q.425 0 .713.288T21 18t-.288.713T20 19h-7v1q0 .425-.288.713T12 21t-.712-.288M4 19q-.425 0-.712-.288T3 18t.288-.712T4 17h4q.425 0 .713.288T9 18t-.288.713T8 19zm3.288-4.288Q7 14.425 7 14v-1H4q-.425 0-.712-.288T3 12t.288-.712T4 11h3v-1q0-.425.288-.712T8 9t.713.288T9 10v4q0 .425-.288.713T8 15t-.712-.288M12 13q-.425 0-.712-.288T11 12t.288-.712T12 11h8q.425 0 .713.288T21 12t-.288.713T20 13zm3.288-4.288Q15 8.425 15 8V4q0-.425.288-.712T16 3t.713.288T17 4v1h3q.425 0 .713.288T21 6t-.288.713T20 7h-3v1q0 .425-.288.713T16 9t-.712-.288M4 7q-.425 0-.712-.288T3 6t.288-.712T4 5h8q.425 0 .713.288T13 6t-.288.713T12 7z',
  ),
  'check': (
    '0 0 24 24',
    'M9.55 18q-.425 0-.712-.288L4.7 13.575q-.3-.3-.3-.712t.3-.713q.3-.3.712-.3t.713.3L9.55 15.3l9.525-9.525q.3-.3.713-.3t.712.3q.3.3.3.713t-.3.712L10.263 17.713Q9.975 18 9.55 18',
  ),
  'shield': (
    '0 -960 960 960',
    'M480-84q-5 0-9.5-1t-9.5-3q-139-47-220-168.5T160-523v-196q0-19 11-34.5t28-22.5l260-97q11-4 21-4t21 4l260 97q17 7 28 22.5t11 34.5v196q0 145-81 266.5T499-88q-5 2-9.5 3t-9.5 1Z',
  ),
  'info': (
    '0 -960 960 960',
    'M483.18-280q12.82 0 21.32-8.63 8.5-8.62 8.5-21.37v-180q0-12.75-8.68-21.38-8.67-8.62-21.5-8.62-12.82 0-21.32 8.62-8.5 8.63-8.5 21.38v180q0 12.75 8.68 21.37 8.67 8.63 21.5 8.63Zm-3.2-314q14.02 0 23.52-9.2T513-626q0-14.45-9.48-24.22-9.48-9.78-23.5-9.78t-23.52 9.78Q447-640.45 447-626q0 13.6 9.48 22.8 9.48 9.2 23.5 9.2Zm.29 514q-82.74 0-155.5-31.5Q252-143 197.5-197.5t-86-127.34Q80-397.68 80-480.5t31.5-155.66Q143-709 197.5-763t127.34-85.5Q397.68-880 480.5-880t155.66 31.5Q709-817 763-763t85.5 127Q880-563 880-480.27q0 82.74-31.5 155.5Q817-252 763-197.68q-54 54.31-127 86Q563-80 480.27-80Z',
  ),
  'settings': (
    '0 0 24 24',
    'M10.825 22q-.675 0-1.162-.45t-.588-1.1L8.85 18.8q-.325-.125-.612-.3t-.563-.375l-1.55.65q-.625.275-1.25.05t-.975-.8l-1.175-2.05q-.35-.575-.2-1.225t.675-1.075l1.325-1Q4.5 12.5 4.5 12.337v-.675q0-.162.025-.337l-1.325-1Q2.675 9.9 2.525 9.25t.2-1.225L3.9 5.975q.35-.575.975-.8t1.25.05l1.55.65q.275-.2.575-.375t.6-.3l.225-1.65q.1-.65.588-1.1T10.825 2h2.35q.675 0 1.163.45t.587 1.1l.225 1.65q.325.125.613.3t.562.375l1.55-.65q.625-.275 1.25-.05t.975.8l1.175 2.05q.35.575.2 1.225t-.675 1.075l-1.325 1q.025.175.025.338v.674q0 .163-.05.338l1.325 1q.525.425.675 1.075t-.2 1.225l-1.2 2.05q-.35.575-.975.8t-1.25-.05l-1.5-.65q-.275.2-.575.375t-.6.3l-.225 1.65q-.1.65-.587 1.1t-1.163.45zm1.225-6.5q1.45 0 2.475-1.025T15.55 12t-1.025-2.475T12.05 8.5q-1.475 0-2.488 1.025T8.55 12t1.013 2.475T12.05 15.5',
  ),
  'palette': (
    '0 0 24 24',
    'M12 3q-4.125 0-7.05 2.937T2 13q0 3.875 2.45 6.75T10.55 22q.725 0 1.213-.5t.487-1.2q0-.35-.05-.7t-.15-.7q-.1-.35-.05-.7t.275-.6q.175-.15.425-.225t.5-.075H15q3.775 0 6.388-2.45T24 10.275q0-4.125-2.95-5.7T12 3m-5.25 8.5q-.725 0-1.238-.513T5 9.75t.512-1.238T6.75 8t1.238.512T8.5 9.75t-.512 1.237T6.75 11.5m3-3.75q-.725 0-1.238-.513T8 6.25t.512-1.238T9.75 4.5t1.238.512T11.5 6.25t-.512 1.237T9.75 7.75m4.5 0q-.725 0-1.238-.513T12.5 6.25t.512-1.238T14.25 4.5t1.238.512T16 6.25t-.512 1.237T14.25 7.75m3 3.75q-.725 0-1.238-.513T15.5 9.75t.512-1.238T17.25 8t1.238.512T19 9.75t-.512 1.237T17.25 11.5',
  ),
  'arrow-back': (
    '0 0 24 24',
    'm7.825 13l4.9 4.9q.3.3.288.7t-.313.7q-.3.275-.7.288t-.7-.288l-6.6-6.6q-.15-.15-.213-.325T4.426 12t.063-.375t.212-.325l6.6-6.6q.275-.275.688-.275t.712.275q.3.3.3.713t-.3.712L7.825 11H19q.425 0 .713.288T20 12t-.288.713T19 13z',
  ),
  'refresh': (
    '0 0 24 24',
    'M12 20q-3.35 0-5.675-2.325T4 12t2.325-5.675T12 4q1.725 0 3.3.712T18 6.75V5q0-.425.288-.712T19 4t.713.288T20 5v5q0 .425-.288.713T19 11h-5q-.425 0-.712-.288T13 10t.288-.712T14 9h3.2q-.8-1.4-2.187-2.2T12 6Q9.5 6 7.75 7.75T6 12t1.75 4.25T12 18q1.7 0 3.113-.862t2.187-2.313q.2-.35.563-.487t.737-.013q.4.125.575.525t-.025.75q-1.025 2-2.925 3.2T12 20',
  ),
  'star': (
    '0 0 24 24',
    'm12 17.275l-4.15 2.5q-.275.175-.575.15t-.525-.2t-.35-.437t-.05-.588l1.1-4.725L3.775 10.8q-.25-.225-.312-.513t.037-.562t.3-.45t.55-.225l4.85-.425l1.875-4.45q.125-.3.388-.45t.537-.15t.537.15t.388.45l1.875 4.45l4.85.425q.35.05.55.225t.3.45t.038.563t-.313.512l-3.675 3.175l1.1 4.725q.075.325-.05.588t-.35.437t-.525.2t-.575-.15z',
  ),
  'expand-more': (
    '0 0 24 24',
    'M12 14.95q-.2 0-.375-.062t-.325-.213l-4.6-4.6q-.275-.275-.275-.7t.275-.7t.7-.275t.7.275l3.9 3.9l3.9-3.9q.275-.275.7-.275t.7.275t.275.7t-.275.7l-4.6 4.6q-.15.15-.325.213T12 14.95',
  ),
  'note-add': (
    '0 0 24 24',
    'M6 22q-.825 0-1.412-.587T4 20V4q0-.825.588-1.412T6 2h7.175q.4 0 .763.15t.637.425l4.85 4.85q.275.275.425.638t.15.762V20q0 .825-.587 1.413T18 22zm7-14q0 .425.288.713T14 9h4l-5-5zm-2 7v2q0 .425.288.713T12 18t.713-.288T13 17v-2h2q.425 0 .713-.288T16 14t-.288-.712T15 13h-2v-2q0-.425-.288-.712T12 10t-.712.288T11 11v2H9q-.425 0-.712.288T8 14t.288.713T9 15z',
  ),
  'new-folder': (
    '0 0 24 24',
    'M4 20q-.825 0-1.412-.587T2 18V6q0-.825.588-1.412T4 4h5.175q.4 0 .763.15t.637.425L12 6h8q.825 0 1.413.588T22 8v10q0 .825-.587 1.413T20 20zm10-6v1q0 .425.288.713T15 16t.713-.288T16 15v-1h1q.425 0 .713-.288T18 13t-.288-.712T17 12h-1v-1q0-.425-.288-.712T15 10t-.712.288T14 11v1h-1q-.425 0-.712.288T12 13t.288.713T13 14z',
  ),
  'arrow_back_2-fill': (
    '0 -960 960 960',
    'M240-452q-7-5-10.5-11t-3.5-14q0-8 3.5-14t10.5-11l354-226q3.78-2 7.95-3 4.16-1 7.94-1 12.11 0 21.11 8t9 22v450q0 14-9.07 22-9.06 8-21.15 8-3.78 0-7.9-1-4.13-1-7.88-3L240-452Z',
  ),
};
