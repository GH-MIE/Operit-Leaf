import 'dart:math' as math;

import 'package:flutter/material.dart';

class LeafPrototypeTokens {
  static const Color surface = Color(0xFFFFFFFF);
  static const Color on = Color(0xFF000000);
  static const Color on2 = Color(0xFF5C5C5C);
  static const Color on3 = Color(0xFF767676);
  static const Color s1 = Color(0xFFF6F6F6);
  static const Color s2 = Color(0xFFECECEC);
  static const Color s3 = Color(0xFFE0E0E0);

  static const double rl = 15;
  static const double rx = 25;
  static const double rf = 995;

  static const Curve motionCurve = Cubic(0.2, 0, 0, 1);
  static const Duration motion200 = Duration(milliseconds: 200);
  static const Duration motion250 = Duration(milliseconds: 250);

  static const double title = 20;
  static const double body = 15;
  static const double meta = 12;

  static const String iconViewBox = '0 0 24 24';
  static const String iconFill = 'currentColor';

  static const double drawerWidthMax = 335;
  static const double drawerWidthVwRatio = 0.88;
  static const double drawerRadius = rx;
  static const double drawerPadding = 15;
  static const double scrimOpacity = 0.32;
  static const double cardRadius = rl;
  static const double pillRadius = rf;
  static const Duration motionFast = motion200;
  static const Duration motionSlow = motion250;
  static const double badgeSize = 45;
  static const double cardHeight = 70;
  static const double captionSize = body;
  static const double titleSize = title;
}

Widget leafIcon(String name, {double size = 25, Color? color}) {
  final effectiveColor = color ?? LeafPrototypeTokens.on;
  final key = name.toLowerCase().replaceAll('-', '_');
  final canonical = _leafIconAliases[key] ?? key;
  final data = _leafIconPaths[canonical];
  if (data == null) {
    return Icon(Icons.help_outline_rounded, size: size, color: effectiveColor);
  }
  final path = _leafIconPathCache.putIfAbsent(
    canonical,
    () => _parseLeafSvgPath(data),
  );
  return SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _LeafIconPainter(path, effectiveColor)),
  );
}

class _LeafIconPainter extends CustomPainter {
  const _LeafIconPainter(this.path, this.color);

  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      path,
      Paint()..color = color..style = PaintingStyle.fill,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LeafIconPainter oldDelegate) =>
      oldDelegate.path != path || oldDelegate.color != color;
}

final Map<String, Path> _leafIconPathCache = <String, Path>{};

Path _parseLeafSvgPath(String data) {
  final tokens = RegExp(r'[MLHVQCZ]|-?\d*\.?\d+(?:[eE][+-]?\d+)?')
      .allMatches(data)
      .map((match) => match.group(0)!)
      .toList();
  final path = Path();
  var index = 0;
  var current = Offset.zero;
  var start = Offset.zero;
  double next() => double.parse(tokens[index++]);

  while (index < tokens.length) {
    switch (tokens[index++]) {
      case 'M':
        current = Offset(next(), next());
        path.moveTo(current.dx, current.dy);
        start = current;
      case 'L':
        current = Offset(next(), next());
        path.lineTo(current.dx, current.dy);
      case 'H':
        current = Offset(next(), current.dy);
        path.lineTo(current.dx, current.dy);
      case 'V':
        current = Offset(current.dx, next());
        path.lineTo(current.dx, current.dy);
      case 'C':
        final c1 = Offset(next(), next());
        final c2 = Offset(next(), next());
        current = Offset(next(), next());
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, current.dx, current.dy);
      case 'Q':
        final c = Offset(next(), next());
        current = Offset(next(), next());
        path.quadraticBezierTo(c.dx, c.dy, current.dx, current.dy);
      case 'Z':
        path.close();
        current = start;
    }
  }
  return path;
}

String _f(double v) => v.toStringAsFixed(2);

String _circle(double cx, double cy, double r, {bool reverse = false}) {
  final k = r * 0.5522847498;
  if (reverse) {
    return 'M${_f(cx - r)} ${_f(cy)} '
        'C${_f(cx - r)} ${_f(cy + k)} ${_f(cx - k)} ${_f(cy + r)} ${_f(cx)} ${_f(cy + r)} '
        'C${_f(cx + k)} ${_f(cy + r)} ${_f(cx + r)} ${_f(cy + k)} ${_f(cx + r)} ${_f(cy)} '
        'C${_f(cx + r)} ${_f(cy - k)} ${_f(cx + k)} ${_f(cy - r)} ${_f(cx)} ${_f(cy - r)} '
        'C${_f(cx - k)} ${_f(cy - r)} ${_f(cx - r)} ${_f(cy - k)} ${_f(cx - r)} ${_f(cy)} Z';
  }
  return 'M${_f(cx - r)} ${_f(cy)} '
      'C${_f(cx - r)} ${_f(cy - k)} ${_f(cx - k)} ${_f(cy - r)} ${_f(cx)} ${_f(cy - r)} '
      'C${_f(cx + k)} ${_f(cy - r)} ${_f(cx + r)} ${_f(cy - k)} ${_f(cx + r)} ${_f(cy)} '
      'C${_f(cx + r)} ${_f(cy + k)} ${_f(cx + k)} ${_f(cy + r)} ${_f(cx)} ${_f(cy + r)} '
      'C${_f(cx - k)} ${_f(cy + r)} ${_f(cx - r)} ${_f(cy + k)} ${_f(cx - r)} ${_f(cy)} Z';
}

String _stroke(double x1, double y1, double x2, double y2, [double width = 2.4]) {
  final dx = x2 - x1;
  final dy = y2 - y1;
  final length = dx == 0 && dy == 0 ? 1.0 : math.sqrt(dx * dx + dy * dy);
  final ux = dx / length;
  final uy = dy / length;
  final px = -uy;
  final py = ux;
  final r = width / 2;
  final k = r * 1.3333;
  return 'M${_f(x1 + px * r)} ${_f(y1 + py * r)} '
      'L${_f(x2 + px * r)} ${_f(y2 + py * r)} '
      'C${_f(x2 + px * r + ux * k)} ${_f(y2 + py * r + uy * k)} '
      '${_f(x2 - px * r + ux * k)} ${_f(y2 - py * r + uy * k)} '
      '${_f(x2 - px * r)} ${_f(y2 - py * r)} '
      'L${_f(x1 - px * r)} ${_f(y1 - py * r)} '
      'C${_f(x1 - px * r - ux * k)} ${_f(y1 - py * r - uy * k)} '
      '${_f(x1 + px * r - ux * k)} ${_f(y1 + py * r - uy * k)} '
      '${_f(x1 + px * r)} ${_f(y1 + py * r)} Z';
}

String _gear() {
  final parts = <String>[_circle(12, 12, 7.1), _circle(12, 12, 3.4, reverse: true)];
  for (var i = 0; i < 8; i++) {
    final angle = i * math.pi / 4;
    parts.add(_circle(12 + 7.7 * math.cos(angle), 12 + 7.7 * math.sin(angle), 1.9));
  }
  return parts.join(' ');
}

final Map<String, String> _leafIconPaths = <String, String>{
  'check': _stroke(5, 12.5, 9.5, 17) + _stroke(9.5, 17, 19, 7.5),
  'chevron': _stroke(9, 5, 15, 12) + _stroke(15, 12, 9, 19),
  'chevron_left': _stroke(15, 5, 9, 12) + _stroke(9, 12, 15, 19),
  'send': 'M3.6 20.6 C3.1 20.6 2.8 20.15 2.95 19.7 '
      'L4.7 14.6 C4.78 14.35 4.98 14.15 5.23 14.07 L16.4 12 '
      'L5.23 9.93 C4.98 9.85 4.78 9.65 4.7 9.4 L2.95 4.3 '
      'C2.8 3.85 3.1 3.4 3.6 3.4 C3.8 3.4 4.0 3.48 4.16 3.64 '
      'L20.7 11.14 C21.3 11.42 21.3 12.58 20.7 12.86 '
      'L4.16 20.36 C4.0 20.52 3.8 20.6 3.6 20.6 Z',
  'expand': [
    _stroke(4, 9, 4, 4),
    _stroke(4, 4, 9, 4),
    _stroke(15, 4, 20, 4),
    _stroke(20, 4, 20, 9),
    _stroke(20, 15, 20, 20),
    _stroke(20, 20, 15, 20),
    _stroke(9, 20, 4, 20),
    _stroke(4, 20, 4, 15),
  ].join(' '),
  'sliders': [
    _stroke(3.5, 6, 20.5, 6, 1.8),
    _stroke(3.5, 12, 20.5, 12, 1.8),
    _stroke(3.5, 18, 20.5, 18, 1.8),
    _stroke(8, 3.5, 8, 8.5, 2.4),
    _stroke(16, 9.5, 16, 14.5, 2.4),
    _stroke(10, 15.5, 10, 20.5, 2.4),
  ].join(' '),
  'plus': _stroke(12, 4, 12, 20, 2.6) + _stroke(4, 12, 20, 12, 2.6),
  'settings': _gear(),
  'folder': 'M3 6.5 C3 5.12 4.12 4 5.5 4 L9.38 4 '
      'C10.03 4 10.65 4.26 11.09 4.71 L12.7 6.32 '
      'C12.95 6.57 13.29 6.71 13.65 6.71 L18.5 6.71 '
      'C19.88 6.71 21 7.83 21 9.21 L21 17.5 '
      'C21 18.88 19.88 20 18.5 20 L5.5 20 '
      'C4.12 20 3 18.88 3 17.5 Z',
  'package': [
    _stroke(12, 3, 20, 7.5, 2),
    _stroke(20, 7.5, 20, 16.5, 2),
    _stroke(20, 16.5, 12, 21, 2),
    _stroke(12, 21, 4, 16.5, 2),
    _stroke(4, 16.5, 4, 7.5, 2),
    _stroke(4, 7.5, 12, 3, 2),
    _stroke(4, 7.5, 12, 12, 2),
    _stroke(12, 12, 20, 7.5, 2),
    _stroke(12, 12, 12, 21, 2),
    _stroke(8.5, 5.2, 15.5, 9.2, 1.8),
  ].join(' '),
  'more': _circle(5, 12, 2) + _circle(12, 12, 2) + _circle(19, 12, 2),
  'more_vert': _circle(12, 5, 2) + _circle(12, 12, 2) + _circle(12, 19, 2),
  'arrow_back': _stroke(11, 5, 4, 12) + _stroke(4, 12, 11, 19) + _stroke(4, 12, 20, 12),
  'arrow_forward': _stroke(13, 5, 20, 12) + _stroke(20, 12, 13, 19) + _stroke(4, 12, 20, 12),
  'refresh': [
    _stroke(19, 12, 17.5, 7.5, 2.2),
    _stroke(17.5, 7.5, 13.5, 5, 2.2),
    _stroke(13.5, 5, 8.5, 5, 2.2),
    _stroke(8.5, 5, 4.5, 8.5, 2.2),
    _stroke(4.5, 8.5, 4, 11, 2.2),
    _stroke(4, 11, 2.5, 7.5, 2.2),
    _stroke(4, 11, 7.5, 9.5, 2.2),
    _stroke(5, 12, 6.5, 16.5, 2.2),
    _stroke(6.5, 16.5, 10.5, 19, 2.2),
    _stroke(10.5, 19, 15.5, 19, 2.2),
    _stroke(15.5, 19, 19.5, 15.5, 2.2),
    _stroke(19.5, 15.5, 20, 13, 2.2),
    _stroke(20, 13, 21.5, 16.5, 2.2),
    _stroke(20, 13, 16.5, 14.5, 2.2),
  ].join(' '),
  'star': 'M12 2.8 C12.35 2.8 12.68 3.0 12.84 3.32 '
      'L15.1 8 L20.3 8.76 C20.66 8.81 20.95 9.06 21.05 9.41 '
      'C21.15 9.76 21.04 10.13 20.78 10.38 L16.95 14.1 '
      'L17.85 19.26 C17.91 19.62 17.77 19.99 17.48 20.2 '
      'C17.19 20.41 16.8 20.44 16.48 20.27 L12 17.95 '
      'L7.52 20.27 C7.2 20.44 6.81 20.41 6.52 20.2 '
      'C6.23 19.99 6.09 19.62 6.15 19.26 L7.05 14.1 '
      'L3.22 10.38 C2.96 10.13 2.85 9.76 2.95 9.41 '
      'C3.05 9.06 3.34 8.81 3.7 8.76 L8.9 8 '
      'L11.16 3.32 C11.32 3.0 11.65 2.8 12 2.8 Z',
  'expand_more': _stroke(6, 9, 12, 15) + _stroke(12, 15, 18, 9),
  'note_add': [
    _stroke(5, 3.5, 14, 3.5, 2),
    _stroke(14, 3.5, 19, 8.5, 2),
    _stroke(19, 8.5, 19, 20, 2),
    _stroke(19, 20, 5, 20, 2),
    _stroke(5, 20, 5, 3.5, 2),
    _stroke(14, 3.5, 14, 8.5, 2),
    _stroke(14, 8.5, 19, 8.5, 2),
    _stroke(8.5, 14, 13.5, 14, 2),
    _stroke(11, 11.5, 11, 16.5, 2),
  ].join(' '),
  'new_folder': 'M3 6.5 C3 5.12 4.12 4 5.5 4 L9.38 4 '
      'C10.03 4 10.65 4.26 11.09 4.71 L12.7 6.32 '
      'C12.95 6.57 13.29 6.71 13.65 6.71 L18.5 6.71 '
      'C19.88 6.71 21 7.83 21 9.21 L21 17.5 '
      'C21 18.88 19.88 20 18.5 20 L5.5 20 '
      'C4.12 20 3 18.88 3 17.5 Z ' +
      _stroke(12.5, 10.5, 12.5, 16.5, 2) +
      _stroke(9.5, 13.5, 15.5, 13.5, 2),
  'terminal': [
    _stroke(5, 4, 19, 4, 2),
    _stroke(5, 4, 5, 20, 2),
    _stroke(5, 20, 19, 20, 2),
    _stroke(19, 20, 19, 4, 2),
    _stroke(8.5, 9, 11.5, 12, 2),
    _stroke(11.5, 12, 8.5, 15, 2),
    _stroke(13, 15, 17, 15, 2),
  ].join(' '),
  'public': [
    _circle(12, 12, 8.5),
    _circle(12, 12, 6.9, reverse: true),
    _stroke(12, 3.5, 8.2, 12, 1.4),
    _stroke(8.2, 12, 12, 20.5, 1.4),
    _stroke(12, 3.5, 15.8, 12, 1.4),
    _stroke(15.8, 12, 12, 20.5, 1.4),
    _stroke(4, 10.5, 20, 10.5, 1.4),
    _stroke(4, 13.5, 20, 13.5, 1.4),
  ].join(' '),
  'menu': _stroke(4, 6.5, 20, 6.5) + _stroke(4, 12, 20, 12) + _stroke(4, 17.5, 20, 17.5),
  'spark': 'M12 2 C12.6 6.4 14.6 9.4 19 10 '
      'C14.6 10.6 12.6 13.6 12 18 '
      'C11.4 13.6 9.4 10.6 5 10 '
      'C9.4 9.4 11.4 6.4 12 2 Z '
      'M18.5 14.5 C18.8 16.5 19.5 17.2 21.5 17.5 '
      'C19.5 17.8 18.8 18.5 18.5 20.5 '
      'C18.2 18.5 17.5 17.8 15.5 17.5 '
      'C17.5 17.2 18.2 16.5 18.5 14.5 Z',
  'close': _stroke(6, 6, 18, 18) + _stroke(18, 6, 6, 18),
  'search': _circle(10.5, 10.5, 6.2) + _circle(10.5, 10.5, 4.5, reverse: true) + _stroke(15, 15, 20, 20),
};

const Map<String, String> _leafIconAliases = <String, String>{
  'chevron_right': 'chevron',
  'add': 'plus',
  'more_horiz': 'more',
  'keyboard_arrow_down': 'expand_more',
  'keyboard_arrow_right': 'chevron',
  'arrow_back_ios': 'arrow_back',
  'arrow_forward_ios': 'arrow_forward',
  'auto_awesome': 'spark',
  'create_new_folder': 'new_folder',
  'folder_add': 'new_folder',
  'tune': 'sliders',
  'fullscreen': 'expand',
};
