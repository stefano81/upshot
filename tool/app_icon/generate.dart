/// Generates the app icon set from the brand mark's raster master,
/// `tool/app_icon/logo_2.png` — itself an export of the vector
/// source of truth, `assets/icons/logo.svg`, by
/// `tool/app_icon/export_logo.swift` (rerun that when the SVG
/// changes; this script only reads the PNG). The mark is the
/// Millennium Archers coin the app theme is derived from
/// (lib/ui/app_theme.dart: obsidian black, brushed gold, off-white):
/// a full-bleed white disc carrying the Upshot monogram — the
/// black U whose right stem is an arrow under a gold chevron head,
/// the gold S, a small black chevron at the rim — so every platform
/// renders the same composition: the medallion on obsidian black
/// (`brandBlack`, which replaces the pre-rebrand green the
/// launcher icon still carried).
///
/// - `app_icon.png` — 1024×1024, the coin at 96% over opaque black:
///   the iOS AppIcon set and the Android legacy launcher icon. RGB
///   only — iOS rejects an alpha channel in the marketing icon.
/// - `app_icon_store.png` — 512×512, the same composition for the
///   Google Play store listing, which asks for a 512 px PNG or JPEG
///   up to 1 MB (kept opaque and full-bleed, as there too).
/// - `app_feature_graphic.png` — 1024×500, the Play Console's
///   feature graphic: the coin centered in its own ring language,
///   faint gold target rings radiating across obsidian.
/// - `app_icon_adaptive_fg.png` — the coin scaled into the Android
///   adaptive-icon safe zone (66/108 of the canvas), on
///   transparency; the obsidian background layer is the
///   `ic_launcher_background` color resource.
/// - `app_icon_monochrome.png` — the Android 13+ themed-icon layer:
///   the logo's bright plate as a white silhouette (luminance ≥ 64
///   keeps the plate solid and knocks out the dark figure), in the
///   same safe-zone layout.
///
/// `--install <repo root>` additionally writes the iOS AppIcon set
/// (sizes parsed from its Contents.json), the Android legacy and
/// adaptive launcher icons, and the in-app logo asset
/// (`assets/icons/logo.png` — the raw mark, shown by the startup
/// splash in lib/ui/splash_screen.dart).
///
/// Run from the repository root:
///
///     dart run tool/app_icon/generate.dart --install .
///
/// `--output <dir>` (default `tool/app_icon`) is where the source
/// PNGs land and where `logo_2.png` is read from. If `dart run`
/// fails building the dartcv4 native hooks (the CLT/CMake issue,
/// fixed upstream in
/// https://github.com/rainyl/native_toolchain_cmake/pull/53), run
/// the script from a hooks-free scratch package instead: copy it
/// next to a pubspec that depends on `image`, `dart pub get` there,
/// and pass absolute paths to `--output` and `--install`.
library;

import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart';

const _size = 1024;

/// The Play Console's store-listing icon size, downscaled from the
/// same master as the platform icons.
const _storeIconSize = 512;

/// The Play Console's feature graphic: a 1024×500 banner.
const _featureWidth = 1024;
const _featureHeight = 500;

/// Brushed gold — the theme's `brandGold` (lib/ui/app_theme.dart),
/// the color of the feature graphic's radiating rings. The mark's
/// own gold is a hair apart (`#B2925D` in the SVG) and stays that
/// way: fidelity to the shipped coin beats repainting it to the
/// theme swatch.
final _gold = ColorRgb8(0xAB, 0x90, 0x5E);

/// The coin's share of the full icon (iOS, Android legacy): a hair
/// of black breathing room, so the white rim never touches the
/// platform's mask edge.
const _fullIconCoin = 0.96;

/// The Android adaptive-icon safe zone — the visible-diameter
/// guarantee across launcher masks (66 dp of the 108 dp canvas).
const _adaptiveSafeZone = 66 / 108;

/// The themed-icon silhouette threshold. Measured on the logo: the
/// plate is solid down to luminance 64 everywhere outside the dark
/// figure, and the figure sits below it — so this cut keeps the
/// plate whole and knocks the figure out.
const _monoLuminanceFloor = 64;

/// Obsidian black — the theme's `brandBlack` (lib/ui/app_theme.dart).
final _black = ColorRgb8(0x0E, 0x0E, 0x0E);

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
  final logo = decodePng(File('$outDir/logo_2.png').readAsBytesSync());
  if (logo == null) {
    stderr.writeln('cannot decode $outDir/logo_2.png');
    exit(1);
  }
  final full = _fullIcon(logo);
  final adaptiveFg = _adaptiveLayer(logo, monochrome: false);
  final monochrome = _adaptiveLayer(logo, monochrome: true);
  _write(outDir, 'app_icon.png', full);
  _writeResized(full, _storeIconSize, '$outDir/app_icon_store.png');
  _write(outDir, 'app_feature_graphic.png', _featureGraphic(logo));
  _write(outDir, 'app_icon_adaptive_fg.png', adaptiveFg);
  _write(outDir, 'app_icon_monochrome.png', monochrome);
  if (installDir != null) {
    _installIos(installDir, full);
    _installAndroid(installDir, full, adaptiveFg, monochrome);
    _installLogoAsset(installDir, outDir);
  }
}

/// The full-square icon: the coin centered over obsidian black,
/// flattened to RGB (iOS rejects alpha in the marketing icon).
Image _fullIcon(Image logo) {
  final coin = _coin(logo, (_size * _fullIconCoin).round());
  final canvas = Image(width: _size, height: _size, numChannels: 4);
  fillRect(canvas, x1: 0, y1: 0, x2: _size - 1, y2: _size - 1, color: _black);
  compositeImage(
    canvas,
    coin,
    dstX: (_size - coin.width) ~/ 2,
    dstY: (_size - coin.height) ~/ 2,
  );
  return canvas.convert(numChannels: 3);
}

/// The feature graphic: the coin at the center of its own ring
/// language — faint brushed-gold target rings stepping outward
/// across obsidian, clipping past the banner's edges. The
/// composition is centered and carries no text: Play crops and
/// overlays the edges of feature graphics, and text would not
/// localize across the thirteen locales.
Image _featureGraphic(Image logo) {
  final coinDiameter = (_featureHeight * 0.66).round();
  final coin = _coin(logo, coinDiameter);
  final canvas = Image(
    width: _featureWidth,
    height: _featureHeight,
    numChannels: 4,
  );
  fillRect(
    canvas,
    x1: 0,
    y1: 0,
    x2: _featureWidth - 1,
    y2: _featureHeight - 1,
    color: _black,
  );
  const cx = _featureWidth ~/ 2;
  const cy = _featureHeight ~/ 2;
  const coinRadius = _featureHeight * 0.33;
  // Rings from just past the coin's rim to beyond the banner's
  // corners, fading as they go; each drawn twice for a ~2 px stroke
  // that survives being scaled down.
  for (var radius = coinRadius + 45; radius < 640; radius += 55) {
    final fade = (0x4A - ((radius - coinRadius) * 0.12).round()).clamp(
      0x1E,
      0x4A,
    );
    final color = ColorRgba8(
      _gold.r.toInt(),
      _gold.g.toInt(),
      _gold.b.toInt(),
      fade,
    );
    for (final r in [radius, radius + 1]) {
      drawCircle(
        canvas,
        x: cx,
        y: cy,
        radius: r.round(),
        color: color,
        antialias: true,
      );
    }
  }
  compositeImage(
    canvas,
    coin,
    dstX: cx - coin.width ~/ 2,
    dstY: cy - coin.height ~/ 2,
  );
  return canvas.convert(numChannels: 3);
}

/// One adaptive-icon layer: the coin scaled into the safe zone on
/// transparency — the full-color foreground, or the white silhouette
/// the Android 13+ themed icon tints.
Image _adaptiveLayer(Image logo, {required bool monochrome}) {
  final coin = _coin(logo, (_size * _adaptiveSafeZone).round());
  final canvas = Image(width: _size, height: _size, numChannels: 4);
  compositeImage(
    canvas,
    coin,
    dstX: (_size - coin.width) ~/ 2,
    dstY: (_size - coin.height) ~/ 2,
  );
  if (!monochrome) return canvas;
  final silhouette = Image(width: _size, height: _size, numChannels: 4);
  for (final p in canvas) {
    // Plate pixels pass the floor and keep their (anti-aliased)
    // alpha; the dark figure and the transparent corners drop out.
    final luminance = 0.2126 * p.r + 0.7152 * p.g + 0.0722 * p.b;
    silhouette.setPixelRgba(
      p.x,
      p.y,
      255,
      255,
      255,
      luminance >= _monoLuminanceFloor ? p.a : 0,
    );
  }
  return silhouette;
}

/// The logo circle rescaled to [diameter] px, area-averaged.
Image _coin(Image logo, int diameter) => copyResize(
  logo,
  width: diameter,
  height: diameter,
  interpolation: Interpolation.average,
);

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
    <color name="ic_launcher_background">#0E0E0E</color>
</resources>
''');
}

/// The in-app logo asset: the raw mark, byte-for-byte — what the
/// startup splash shows.
void _installLogoAsset(String repo, String outDir) {
  final dst = File('$repo/assets/icons/logo.png');
  dst.writeAsBytesSync(File('$outDir/logo_2.png').readAsBytesSync());
  // ignore: avoid_print — CLI progress output, not app code.
  print('wrote ${dst.path} (${dst.lengthSync()} bytes)');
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

void _write(String outDir, String name, Image img) {
  final file = File('$outDir/$name');
  file.writeAsBytesSync(encodePng(img));
  // ignore: avoid_print — CLI progress output, not app code.
  print('wrote ${file.path} (${file.lengthSync()} bytes)');
}
