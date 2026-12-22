// ignore_for_file: file_names

import 'package:flutter/material.dart';

class OperitLogoMark extends StatelessWidget {
  const OperitLogoMark({
    super.key,
    this.size = 32,
    this.contentScale = 0.88,
    this.color = const Color(0xFF111111),
  });

  final double size;
  final double contentScale;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _OperitLogoPainter(contentScale: contentScale, color: color),
      ),
    );
  }
}

class _OperitLogoPainter extends CustomPainter {
  const _OperitLogoPainter({required this.contentScale, required this.color});

  final double contentScale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _parsePathData(_pathData);
    final bounds = path.getBounds();
    final scale = size.shortestSide * contentScale / bounds.longestSide;
    canvas.save();
    canvas.translate(
      (size.width - bounds.width * scale) / 2 - bounds.left * scale,
      (size.height - bounds.height * scale) / 2 - bounds.top * scale,
    );
    canvas.scale(scale);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OperitLogoPainter oldDelegate) {
    return oldDelegate.contentScale != contentScale ||
        oldDelegate.color != color;
  }
}

Path _parsePathData(String data) {
  final path = Path()..fillType = PathFillType.evenOdd;
  final tokens = RegExp(
    r'[MLCZ]|-?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?',
  ).allMatches(data).map((match) => match.group(0)!).toList();
  var index = 0;
  var command = '';
  while (index < tokens.length) {
    final token = tokens[index++];
    if (_isCommand(token)) {
      command = token;
    } else {
      index--;
    }
    switch (command) {
      case 'M':
        path.moveTo(_number(tokens[index++]), _number(tokens[index++]));
      case 'L':
        path.lineTo(_number(tokens[index++]), _number(tokens[index++]));
      case 'C':
        path.cubicTo(
          _number(tokens[index++]),
          _number(tokens[index++]),
          _number(tokens[index++]),
          _number(tokens[index++]),
          _number(tokens[index++]),
          _number(tokens[index++]),
        );
      case 'Z':
        path.close();
      default:
        throw FormatException('Unsupported logo path command: $command');
    }
  }
  return path;
}

bool _isCommand(String token) => token.length == 1 && 'MLCZ'.contains(token);

double _number(String token) => double.parse(token);

const String _pathData =
    'M 835.00 139.00 L 745.00 167.00 C 722.62 172.53 699.10 176.30 677.00 178.00 C 654.90 179.70 607.27 179.71 589.00 179.00 C 570.73 178.29 560.18 174.28 548.00 173.00 C 535.82 171.72 518.30 170.00 503.00 170.00 C 487.70 170.00 458.70 170.45 440.00 173.00 C 421.30 175.55 389.13 182.76 371.00 188.00 C 352.87 193.24 326.45 203.34 312.00 210.00 C 297.55 216.66 280.33 227.07 269.00 235.00 C 257.67 242.93 241.63 255.94 232.00 266.00 C 222.37 276.06 207.94 295.94 201.00 306.00 C 194.06 316.06 187.39 327.93 183.00 337.00 C 178.61 346.07 172.97 360.51 170.00 370.00 C 167.03 379.49 163.70 393.66 162.00 404.00 C 160.30 414.34 158.57 430.82 158.00 443.00 C 157.43 455.18 157.15 477.82 158.00 490.00 C 158.85 502.18 161.45 517.95 164.00 529.00 L 176.00 568.00 L 213.00 499.00 C 222.63 483.27 233.66 468.76 244.00 457.00 C 254.34 445.24 274.95 425.49 286.00 416.00 C 297.05 406.51 310.81 397.08 322.00 390.00 C 333.19 382.92 351.12 372.23 365.00 366.00 C 378.88 359.77 407.25 350.11 420.00 346.00 C 432.75 341.89 443.10 339.27 455.00 337.00 C 466.90 334.73 492.38 330.85 504.00 330.00 L 537.00 331.00 L 530.00 336.00 C 525.04 337.42 514.18 337.46 502.00 341.00 C 489.82 344.54 458.45 355.05 444.00 361.00 C 429.55 366.95 410.34 377.33 400.00 383.00 C 389.66 388.67 379.78 394.91 371.00 401.00 C 362.22 407.09 347.21 417.93 338.00 426.00 C 328.79 434.07 314.36 448.37 306.00 458.00 C 297.64 467.63 286.79 481.96 279.00 494.00 C 271.21 506.04 257.52 529.97 251.00 543.00 C 244.48 556.03 238.24 571.12 233.00 586.00 C 227.76 600.88 219.53 623.63 214.00 648.00 C 208.47 672.37 197.68 732.36 194.00 758.00 C 190.32 783.64 188.71 814.55 188.00 829.00 L 189.00 860.00 L 260.00 859.00 L 267.00 778.00 C 269.69 756.75 276.88 719.62 279.00 709.00 L 282.00 703.00 L 316.00 719.00 C 328.04 723.53 354.82 731.88 367.00 735.00 C 379.18 738.12 387.55 740.01 402.00 741.00 C 416.45 741.99 452.14 742.71 469.00 742.00 C 485.86 741.29 505.84 738.98 521.00 736.00 C 536.16 733.02 560.98 726.24 576.00 721.00 C 591.02 715.76 612.98 706.51 627.00 699.00 C 641.02 691.49 661.97 678.06 675.00 668.00 C 688.03 657.94 706.67 641.88 719.00 628.00 C 731.33 614.12 752.37 584.73 762.00 570.00 C 771.63 555.27 781.33 535.90 787.00 524.00 C 792.67 512.10 796.90 501.30 802.00 486.00 C 807.10 470.70 818.33 435.55 823.00 416.00 C 827.67 396.45 832.45 367.27 835.00 348.00 C 837.55 328.73 840.15 302.38 841.00 280.00 C 841.85 257.62 841.85 209.97 841.00 190.00 L 835.00 139.00 Z';
