// ignore_for_file: avoid_print
// Preview tool: renders the notification + no-wifi screens with the
// jester pill buttons overlaid at the same coordinates the Flutter UI
// uses, then writes PNGs so we can visually verify button placement.
//
// Run:  dart run tool/preview_screens.dart
import 'dart:io';
import 'package:image/image.dart' as img;

img.Image _loadWebp(String path) {
  final bytes = File(path).readAsBytesSync();
  final decoded = img.decodeWebP(bytes);
  if (decoded == null) throw StateError('Failed to decode $path');
  return decoded;
}

img.Image _resizeCover(img.Image src, int w, int h) {
  final srcAspect = src.width / src.height;
  final dstAspect = w / h;
  int cropW, cropH, cropX, cropY;
  if (srcAspect > dstAspect) {
    cropH = src.height;
    cropW = (src.height * dstAspect).round();
    cropX = ((src.width - cropW) / 2).round();
    cropY = 0;
  } else {
    cropW = src.width;
    cropH = (src.width / dstAspect).round();
    cropX = 0;
    cropY = ((src.height - cropH) / 2).round();
  }
  final cropped =
      img.copyCrop(src, x: cropX, y: cropY, width: cropW, height: cropH);
  return img.copyResize(cropped, width: w, height: h);
}

void _fillRoundedRect(
  img.Image dst, {
  required int x,
  required int y,
  required int w,
  required int h,
  required img.Color color,
  int radius = 18,
}) {
  img.fillRect(
    dst,
    x1: x,
    y1: y,
    x2: x + w - 1,
    y2: y + h - 1,
    color: color,
    radius: radius,
  );
}

void _drawGradientPill(
  img.Image dst, {
  required int x,
  required int y,
  required int w,
  required int h,
  required img.Color top,
  required img.Color bottom,
  int radius = 18,
}) {
  // Base fill (average color) — cheap approximation.
  final avg = img.ColorRgba8(
    ((top.r + bottom.r) ~/ 2).toInt(),
    ((top.g + bottom.g) ~/ 2).toInt(),
    ((top.b + bottom.b) ~/ 2).toInt(),
    255,
  );
  _fillRoundedRect(dst,
      x: x, y: y, w: w, h: h, color: avg, radius: radius);
  img.drawRect(dst,
      x1: x,
      y1: y,
      x2: x + w - 1,
      y2: y + h - 1,
      color: img.ColorRgba8(255, 255, 255, 220),
      radius: radius,
      thickness: 3);
}

void _drawLabel(img.Image dst, String text,
    {required int x, required int y, required int w, required int h}) {
  final font = img.arial24;
  final tw = text.length * 12;
  img.drawString(dst, text,
      font: font,
      x: x + ((w - tw) ~/ 2),
      y: y + ((h - 22) ~/ 2),
      color: img.ColorRgba8(0, 0, 0, 255));
}

void _renderScreen({
  required String bgWebp,
  required String outPng,
  required int width,
  required int height,
  required bool landscape,
  required bool withSkip,
}) {
  final bg = _loadWebp(bgWebp);
  final canvas = _resizeCover(bg, width, height);

  final size = <String, double>{'w': width.toDouble(), 'h': height.toDouble()};

  final acceptWidth = landscape
      ? (size['w']! * 0.35).clamp(220.0, 420.0)
      : (size['w']! * 0.72).clamp(220.0, 380.0);
  final skipWidth = landscape
      ? (size['w']! * 0.28).clamp(180.0, 340.0)
      : (size['w']! * 0.58).clamp(180.0, 320.0);
  final acceptH = landscape ? 46.0 : 54.0;
  final skipH = landscape ? 46.0 : 54.0;

  final bottomOff = landscape ? size['h']! * 0.02 : size['h']! * 0.02;
  final gap = landscape ? 10.0 : 14.0;

  final totalH = withSkip ? acceptH + gap + skipH : acceptH;
  final acceptY = (size['h']! - bottomOff - totalH).round();
  final acceptX = ((size['w']! - acceptWidth) / 2).round();

  _drawGradientPill(canvas,
      x: acceptX,
      y: acceptY,
      w: acceptWidth.round(),
      h: acceptH.round(),
      top: img.ColorRgba8(255, 213, 79, 255),
      bottom: img.ColorRgba8(255, 111, 0, 255));
  _drawLabel(canvas, withSkip ? 'Accept' : 'Retry',
      x: acceptX, y: acceptY, w: acceptWidth.round(), h: acceptH.round());

  if (withSkip) {
    final skipY = acceptY + acceptH.round() + gap.round();
    final skipX = ((size['w']! - skipWidth) / 2).round();
    _drawGradientPill(canvas,
        x: skipX,
        y: skipY,
        w: skipWidth.round(),
        h: skipH.round(),
        top: img.ColorRgba8(109, 72, 183, 255),
        bottom: img.ColorRgba8(63, 29, 130, 255));
    _drawLabel(canvas, 'Skip',
        x: skipX, y: skipY, w: skipWidth.round(), h: skipH.round());
  }

  File(outPng).writeAsBytesSync(img.encodePng(canvas));
  print('wrote $outPng');
}

void main() {
  const int portraitW = 720;
  const int portraitH = 1560;
  const int landscapeW = 1560;
  const int landscapeH = 720;

  _renderScreen(
    bgWebp: 'assets/Vertical_Notifications_Screen.webp',
    outPng: 'build/preview_notifications_portrait.png',
    width: portraitW,
    height: portraitH,
    landscape: false,
    withSkip: true,
  );
  _renderScreen(
    bgWebp: 'assets/notification_horizontal_new.webp',
    outPng: 'build/preview_notifications_landscape.png',
    width: landscapeW,
    height: landscapeH,
    landscape: true,
    withSkip: true,
  );
  _renderScreen(
    bgWebp: 'assets/Vertical_Nowifi_Screen.webp',
    outPng: 'build/preview_nosignal_portrait.png',
    width: portraitW,
    height: portraitH,
    landscape: false,
    withSkip: false,
  );
  _renderScreen(
    bgWebp: 'assets/no_wifi_horizontal.webp',
    outPng: 'build/preview_nosignal_landscape.png',
    width: landscapeW,
    height: landscapeH,
    landscape: true,
    withSkip: false,
  );
}
