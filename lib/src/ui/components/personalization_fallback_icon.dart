import 'package:flutter/widgets.dart';

import '../personalization_icons.dart';

/// Иконки, которые кит рисует сам, когда хост не дал [iconBuilder]: пакет не рисует SVG
/// (это дело хоста), но лупу пустой выдачи и щит попапа видно и без него. Пути взяты из
/// SVG-ассетов пакета как есть: поле 32x32, абсолютные команды M, L, H, V, C, Z.
///
/// Внутренность кита, наружу не экспортируется.
class PersonalizationFallbackIcon extends StatelessWidget {
  const PersonalizationFallbackIcon({
    super.key,
    required this.asset,
    required this.size,
    required this.color,
  });

  final String asset;
  final double size;
  final Color color;

  /// Умеет ли кит нарисовать [asset] сам.
  static bool supports(String asset) => _icons.containsKey(asset);

  @override
  Widget build(BuildContext context) {
    final icon = _icons[asset];
    return SizedBox.square(
      dimension: size,
      child: icon == null
          ? null
          : CustomPaint(painter: _IconPainter(icon, color)),
    );
  }
}

class _IconPath {
  const _IconPath(this.data, {required this.evenOdd});

  final String data;
  final bool evenOdd;
}

class _IconPaths {
  const _IconPaths(this.offset, this.paths);

  /// Сдвиг группы внутри поля 32x32 (transform="translate" ассета).
  final Offset offset;
  final List<_IconPath> paths;
}

const Map<String, _IconPaths> _icons = <String, _IconPaths>{
  PersonalizationIcons.magnifier: _IconPaths(Offset(0, 0), <_IconPath>[
    _IconPath(
      'M14 3 C20.075 3 25 7.9249 25 14 C25 16.6775 24.042 19.1306 22.452 21.0381 L28.707 27.293 C29.098 27.6835 29.098 28.3165 28.707 28.707 C28.317 29.0976 27.683 29.0976 27.293 28.707 L21.038 22.4521 C19.131 24.0422 16.677 25 14 25 C7.925 25 3 20.0751 3 14 C3 7.9249 7.925 3 14 3 Z M14 5 C9.029 5 5 9.0294 5 14 C5 18.9706 9.029 23 14 23 C18.971 23 23 18.9706 23 14 C23 9.0294 18.971 5 14 5 Z',
      evenOdd: true,
    ),
  ]),
  PersonalizationIcons.checkShield: _IconPaths(Offset(4, 2.05805), <_IconPath>[
    _IconPath(
      'M16.793 8.79297C17.1835 8.40244 17.8165 8.40244 18.207 8.79297C18.5976 9.18349 18.5976 9.81651 18.207 10.207L10.707 17.707C10.3165 18.0976 9.68349 18.0976 9.29297 17.707L5.79297 14.207C5.40244 13.8165 5.40244 13.1835 5.79297 12.793C6.18349 12.4024 6.81651 12.4024 7.20703 12.793L10 15.5859L16.793 8.79297Z',
      evenOdd: false,
    ),
    _IconPath(
      'M12 0C17.6146 0 21.3777 1.25214 22.8057 1.8252C23.5667 2.13065 24 2.86474 24 3.61816V15.1436C23.9999 18.5048 22.4809 21.7514 19.6904 23.7275C19.1123 24.1369 18.5377 24.5288 18.0322 24.8467C16.3695 25.8924 13.8836 27.1705 12.8936 27.6709C12.3316 27.9549 11.6684 27.9549 11.1064 27.6709C10.1164 27.1705 7.63049 25.8924 5.96777 24.8467C5.46232 24.5288 4.88769 24.1369 4.30957 23.7275C1.60619 21.8131 0.0966001 18.7062 0.00488281 15.458L0 15.1436V3.61816L0.00488281 3.47754C0.0550873 2.77487 0.480702 2.11162 1.19434 1.8252L1.83789 1.58301C3.59131 0.959394 7.08663 0 12 0ZM12 2C6.76972 2 3.28791 3.1487 2 3.6582V15.1436L2.01465 15.6611C2.16023 18.2376 3.38973 20.6245 5.46582 22.0947C6.02936 22.4938 6.5703 22.8628 7.03223 23.1533C8.60059 24.1397 10.9982 25.3744 12 25.8809C13.0018 25.3744 15.3994 24.1397 16.9678 23.1533C17.4297 22.8628 17.9706 22.4938 18.5342 22.0947C20.7487 20.5265 21.9999 17.9152 22 15.1436V3.6582C20.7121 3.1487 17.2303 2 12 2Z',
      evenOdd: true,
    ),
  ]),
};

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  final _IconPaths icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 32;
    canvas
      ..save()
      ..scale(scale)
      ..translate(icon.offset.dx, icon.offset.dy);
    final paint = Paint()..color = color;
    for (final path in icon.paths) {
      canvas.drawPath(
        parsePersonalizationIconPath(path.data)
          ..fillType = path.evenOdd
              ? PathFillType.evenOdd
              : PathFillType.nonZero,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter oldDelegate) =>
      oldDelegate.icon != icon || oldDelegate.color != color;
}

/// Путь из данных SVG с абсолютными командами M, L, H, V, C, Z.
@visibleForTesting
Path parsePersonalizationIconPath(String data) {
  final path = Path();
  // Любая буква — команда: неподдержанная должна упасть, а не потеряться.
  final tokens = RegExp(
    r'[A-Za-z]|-?\d*\.?\d+(?:e-?\d+)?',
  ).allMatches(data).map((match) => match.group(0)!).toList();
  var i = 0;
  var command = 'M';
  var x = 0.0;
  var y = 0.0;
  double next() {
    if (i >= tokens.length) throw FormatException('Missing a number', data);
    return double.parse(tokens[i++]);
  }

  while (i < tokens.length) {
    final token = tokens[i];
    if (RegExp(r'^[A-Za-z]$').hasMatch(token)) {
      command = token;
      i++;
      if (command == 'Z') {
        path.close();
        continue;
      }
    }
    switch (command) {
      case 'M':
        x = next();
        y = next();
        path.moveTo(x, y);
        // Следующие пары после M — отрезки.
        command = 'L';
      case 'L':
        x = next();
        y = next();
        path.lineTo(x, y);
      case 'H':
        x = next();
        path.lineTo(x, y);
      case 'V':
        y = next();
        path.lineTo(x, y);
      case 'C':
        final x1 = next(), y1 = next(), x2 = next(), y2 = next();
        x = next();
        y = next();
        path.cubicTo(x1, y1, x2, y2, x, y);
      default:
        throw FormatException('Unsupported command $command');
    }
  }
  return path;
}
