/// Generates the app icon sources in tool/app_icon/:
///
/// - `app_icon.png` — 1024×1024, opaque: the app's seed green, a
///   WA five-ring target and a white arrow in the gold. iOS and
///   Android legacy launcher icon.
/// - `app_icon_adaptive_fg.png` — the same target+arrow scaled into
///   the Android adaptive-icon safe zone, transparent background.
/// - `app_icon_monochrome.png` — outline version for Android 13+
///   themed icons, white on transparent.
///
/// The palette is the app's own target-face rendering
/// (lib/ui/target_face_view.dart) over the seed green from
/// lib/main.dart, so the icon matches what users see in-app.
///
/// Run from the repository root:
///
///     dart run tool/app_icon/generate.dart --install .
///
/// `--output <dir>` (default `tool/app_icon`) is where the source
/// PNGs land; `--install <repo root>` additionally writes the iOS
/// AppIcon set (sizes parsed from its Contents.json) and the Android
/// legacy and adaptive launcher icons. If `dart run` fails building
/// the dartcv4 native hooks (the CLT/CMake issue, fixed upstream in
/// https://github.com/rainyl/native_toolchain_cmake/pull/53), run
/// the script from a hooks-free scratch package instead: copy it
/// next to a pubspec that depends on `image`, `dart pub get` there,
/// and pass absolute paths to `--output` and `--install`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart';

const _size = 1024.0;

/// Supersampling factor; the canvas is rendered at _size × _ss and
/// downscaled with area averaging for smooth edges.
const _ss = 2;

// Target-face palette, shared with lib/ui/target_face_view.dart.
final _gold = ColorRgb8(0xFF, 0xD5, 0x4F);
final _red = ColorRgb8(0xF4, 0x43, 0x36);
final _blue = ColorRgb8(0x42, 0xA5, 0xF5);
final _black = ColorRgb8(0x21, 0x21, 0x21);
final _white = ColorRgb8(0xFA, 0xFA, 0xFA);

// App seed color (lib/main.dart).
final _green = ColorRgb8(0x3E, 0x7C, 0x3A);

// WA equal-width zones: five rings from 80 (gold) to 400 (white) in
// design space (a 1024 canvas centered at 512).
const _ringRadii = [400.0, 320.0, 240.0, 160.0, 80.0];
final _ringColors = [_white, _black, _blue, _red, _gold];

void main(List<String> args) {
  var outDir = 'tool/app_icon';
  String? installDir;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--output' && i + 1 < args.length) {
      outDir = args[++i];
    } else if (args[i] == '--install' && i + 1 < args.length) {
      installDir = args[++i];
    }
  }
  final full = _icon(background: _green, scale: 1);
  // Adaptive foreground: whole target inside the 66/108 safe zone.
  final adaptiveFg = _icon(scale: 0.75);
  final monochrome = _monochrome();
  _write(outDir, 'app_icon.png', full);
  _write(outDir, 'app_icon_adaptive_fg.png', adaptiveFg);
  _write(outDir, 'app_icon_monochrome.png', monochrome);
  if (installDir != null) {
    _installIos(installDir, full);
    _installAndroid(installDir, full, adaptiveFg, monochrome);
  }
}

/// iOS: one PNG per entry of the existing AppIcon Contents.json.
void _installIos(String repo, Image full) {
  final set = Directory('$repo/ios/Runner/Assets.xcassets/AppIcon.appiconset');
  final contents = jsonDecode(
    File('${set.path}/Contents.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  for (final image
      in (contents['images'] as List).cast<Map<String, dynamic>>()) {
    final filename = image['filename'] as String?;
    if (filename == null) continue;
    final base = double.parse((image['size'] as String).split('x')[0]);
    final scale = image['scale'] as String;
    final px = (base * double.parse(scale.substring(0, scale.length - 1)))
        .round();
    _writeResized(full, px, '${set.path}/$filename');
  }
}

/// Android: legacy launcher icons plus the adaptive-icon layers
/// (background color resource, foreground, monochrome) and the
/// anydpi-v26 definition that ties them together. Platforms below
/// API 26 keep using the legacy ic_launcher.png.
void _installAndroid(String repo, Image full, Image fg, Image mono) {
  final res = '$repo/android/app/src/main/res';
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  for (final d in densities.entries) {
    final dir = '$res/mipmap-${d.key}';
    Directory(dir).createSync(recursive: true);
    _writeResized(full, (48 * d.value).round(), '$dir/ic_launcher.png');
    _writeResized(
      fg,
      (108 * d.value).round(),
      '$dir/ic_launcher_foreground.png',
    );
    _writeResized(
      mono,
      (108 * d.value).round(),
      '$dir/ic_launcher_monochrome.png',
    );
  }
  final anydpi = Directory('$res/mipmap-anydpi-v26')
    ..createSync(recursive: true);
  File('${anydpi.path}/ic_launcher.xml').writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''');
  File('$res/values/ic_launcher_background.xml').writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#3E7C3A</color>
</resources>
''');
}

void _writeResized(Image src, int size, String path) {
  File(path).writeAsBytesSync(
    encodePng(
      copyResize(
        src,
        width: size,
        height: size,
        interpolation: Interpolation.average,
      ),
    ),
  );
  // ignore: avoid_print — CLI progress output, not app code.
  print('wrote $path ($size x $size)');
}

Image _icon({ColorRgb8? background, required double scale}) {
  // Without a background the adaptive foreground must stay transparent,
  // which needs an alpha channel (the default canvas is opaque RGB).
  final img = _canvas(transparent: background == null);
  if (background != null) {
    fillRect(
      img,
      x1: 0,
      y1: 0,
      x2: img.width - 1,
      y2: img.height - 1,
      color: background,
    );
  }
  for (var i = 0; i < _ringRadii.length; i++) {
    fillCircle(
      img,
      x: img.width ~/ 2,
      y: img.height ~/ 2,
      radius: (_ringRadii[i] * scale * _ss).round(),
      color: _ringColors[i],
      antialias: true,
    );
  }
  _arrow(img, scale, outlined: true);
  return _downscale(img);
}

Image _monochrome() {
  final img = _canvas(transparent: true);
  const scale = 0.75;
  for (final r in _ringRadii) {
    _ring(img, r * scale * _ss, 22 * scale * _ss);
  }
  _arrow(img, scale, outlined: false);
  return _downscale(img);
}

/// The scoring arrow, flying into the gold from the top right: shaft
/// from the bullseye to the black ring, arrowhead chevron in the gold,
/// fletching chevron at the tail. `outlined` adds a dark under-stroke
/// so the white core stays readable on the light rings too.
void _arrow(Image img, double scale, {required bool outlined}) {
  const u = 0.70710678; // unit vector towards the top-right corner
  const length = 220.0; // tail lands in the black ring
  const headArm = 96.0; // arrowhead chevron arms, inside the gold
  const fletchArm = 64.0; // fletching arms, inside the black ring
  const outlineWidth = 80.0, coreWidth = 48.0;

  final c = img.width / 2;
  double map(double v) => c + v * scale * _ss;

  final qx = length * u, qy = -length * u;
  final hx = headArm * u, hy = -headArm * u;
  final segments = <List<double>>[
    [0, 0, qx, qy], // shaft
    [hx - headArm, hy, hx, hy], // arrowhead
    [hx, hy, hx, hy + headArm],
    [qx, qy, qx + fletchArm, qy], // fletching
    [qx, qy, qx, qy - fletchArm],
  ];

  void stroke(List<double> s, Color color, double width) {
    drawLine(
      img,
      x1: map(s[0]).round(),
      y1: map(s[1]).round(),
      x2: map(s[2]).round(),
      y2: map(s[3]).round(),
      color: color,
      thickness: width * scale * _ss,
      antialias: true,
    );
  }

  if (outlined) {
    for (final s in segments) {
      stroke(s, _black, outlineWidth);
    }
  }
  for (final s in segments) {
    stroke(s, _white, outlined ? coreWidth : coreWidth + 8);
  }
}

/// Anti-aliased ring outline (drawCircle has no thickness parameter).
void _ring(Image img, double radius, double thickness) {
  final c = img.width / 2;
  final outer = radius + thickness / 2, inner = radius - thickness / 2;
  for (var y = (c - outer).floor(); y <= (c + outer).ceil(); y++) {
    for (var x = (c - outer).floor(); x <= (c + outer).ceil(); x++) {
      if (x < 0 || y < 0 || x >= img.width || y >= img.height) continue;
      final d = math.sqrt((x - c) * (x - c) + (y - c) * (y - c));
      final coverage = (math.min(d + 0.5, outer) - math.max(d - 0.5, inner))
          .clamp(0.0, 1.0);
      if (coverage > 0) {
        drawPixel(img, x, y, _white, alpha: coverage);
      }
    }
  }
}

Image _canvas({required bool transparent}) => Image(
  width: (_size * _ss).round(),
  height: (_size * _ss).round(),
  numChannels: transparent ? 4 : 3,
);

Image _downscale(Image img) => copyResize(
  img,
  width: _size.round(),
  height: _size.round(),
  interpolation: Interpolation.average,
);

void _write(String outDir, String name, Image img) {
  final file = File('$outDir/$name');
  file.writeAsBytesSync(encodePng(img));
  // ignore: avoid_print — CLI progress output, not app code.
  print('wrote ${file.path} (${file.lengthSync()} bytes)');
}
