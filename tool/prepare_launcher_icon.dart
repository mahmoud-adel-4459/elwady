import 'dart:io';
import 'package:image/image.dart' as image;

// App icon: the white sheep on a red tile (no wordmark).
// Writes launcher_icon.png (full-bleed red tile, used for iOS and legacy
// Android) and launcher_foreground.png (white sheep on transparent, used for
// the adaptive icon).
const red = [0xB5, 0x13, 0x1B];

void main() {
  final logo = image.decodePng(
      File('assets/images/logo_alwadi_burgundy.png').readAsBytesSync())!;

  // The sheep sits above the first empty row that follows the legs; the
  // wordmark below it is dropped.
  var bottom = logo.height;
  for (var y = logo.height ~/ 3; y < logo.height; y++) {
    var empty = true;
    for (var x = 0; x < logo.width && empty; x++) {
      if (logo.getPixel(x, y).a > 40) empty = false;
    }
    if (empty) {
      bottom = y;
      break;
    }
  }
  final sheep = image.copyCrop(logo,
      x: 0, y: 0, width: logo.width, height: bottom);

  // Coverage 1 where the logo is red, 0 where it is transparent or white.
  double coverage(image.Pixel p) => (p.a / 255) * (1 - p.g / 255);

  void draw(image.Image canvas, int width, {required bool onRed}) {
    final scaled = image.copyResize(sheep,
        width: width, interpolation: image.Interpolation.cubic);
    final dx = (canvas.width - scaled.width) ~/ 2;
    final dy = (canvas.height - scaled.height) ~/ 2;
    for (var y = 0; y < scaled.height; y++) {
      for (var x = 0; x < scaled.width; x++) {
        final c = coverage(scaled.getPixel(x, y));
        if (onRed) {
          canvas.setPixelRgba(
              dx + x,
              dy + y,
              (red[0] + (255 - red[0]) * c).round(),
              (red[1] + (255 - red[1]) * c).round(),
              (red[2] + (255 - red[2]) * c).round(),
              255);
        } else {
          canvas.setPixelRgba(dx + x, dy + y, 255, 255, 255, (c * 255).round());
        }
      }
    }
  }

  final tile = image.Image(width: 1024, height: 1024, numChannels: 4);
  image.fill(tile, color: image.ColorRgba8(red[0], red[1], red[2], 255));
  draw(tile, 700, onRed: true);
  File('assets/images/launcher_icon.png').writeAsBytesSync(image.encodePng(tile));

  final foreground = image.Image(width: 1024, height: 1024, numChannels: 4);
  draw(foreground, 1024, onRed: false);
  File('assets/images/launcher_foreground.png')
      .writeAsBytesSync(image.encodePng(foreground));
}
