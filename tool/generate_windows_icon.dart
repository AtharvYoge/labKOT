/// Builds the Windows Counter .ico from the official LabKOT logo.
///
/// Run: `dart run tool/generate_windows_icon.dart`
///
/// Source: `windows/runner/resources/labkot_logo.png` (the uploaded brand mark).
/// Writes:
/// - windows/runner/resources/app_icon.ico  (16/24/32/48/64/128/256)
/// - build/labkot_icon_preview.png          (untracked 256px preview)
///
/// Runner.rc and Inno SetupIconFile both use app_icon.ico.
library;

import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  const sizes = [256, 128, 64, 48, 32, 24, 16];
  final sourceFile = File('windows/runner/resources/labkot_logo.png');
  if (!sourceFile.existsSync()) {
    stderr.writeln('Missing ${sourceFile.path}');
    exit(1);
  }

  final sourceBytes = sourceFile.readAsBytesSync();
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    stderr.writeln('Could not decode ${sourceFile.path}');
    exit(1);
  }

  final isJpeg = sourceBytes.length >= 2 &&
      sourceBytes[0] == 0xFF &&
      sourceBytes[1] == 0xD8;
  if (isJpeg) {
    sourceFile.writeAsBytesSync(img.encodePng(decoded));
  }

  img.Image frameAt(int size) {
    return img.copyResize(
      decoded,
      width: size,
      height: size,
      interpolation: img.Interpolation.cubic,
    );
  }

  // encodeIco writes every frame of a multi-frame image as one ICO entry.
  final container = frameAt(sizes.first);
  for (final size in sizes.skip(1)) {
    container.addFrame(frameAt(size));
  }

  final ico = img.encodeIco(container);
  final icoFile = File('windows/runner/resources/app_icon.ico');
  icoFile.writeAsBytesSync(ico);

  final preview = File('build/labkot_icon_preview.png');
  preview.createSync(recursive: true);
  preview.writeAsBytesSync(img.encodePng(frameAt(256)));

  stdout
    ..writeln(
      'Wrote ${icoFile.path} (${ico.length} bytes, ${sizes.length} sizes)',
    )
    ..writeln('Wrote ${preview.path} from ${sourceFile.path}');
}
