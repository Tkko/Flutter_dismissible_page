// Joins pictures into an animated WebP:
//
//   dart tool/join_webp.dart <folder of .webp frames> <frames per second> <file>
//
// The encoder of ffmpeg keeps pixels of earlier frames that are only similar,
// which leaves blocks behind where a page has moved. Here every frame is whole,
// and only one that is the same as the last one is left out.
import 'dart:io';
import 'dart:typed_data';

void main(List<String> arguments) {
  final [folder, rate, output] = arguments;
  final framesPerSecond = int.parse(rate);
  final paths = [
    for (final file in Directory(folder).listSync())
      if (file.path.endsWith('.webp')) file.path,
  ]..sort();
  if (paths.isEmpty) throw ArgumentError('No frames in $folder');

  final frames = <({Uint8List picture, int start})>[];
  int timeOf(int frame) => (frame * 1000 / framesPerSecond).round();
  for (final (index, path) in paths.indexed) {
    // Without the header of the file, which leaves the chunk of the picture.
    final picture = Uint8List.sublistView(File(path).readAsBytesSync(), 12);
    if (String.fromCharCodes(picture, 0, 4) != 'VP8 ') {
      throw FormatException('Not a simple lossy WebP', path);
    }
    if (frames.isNotEmpty && _isSame(frames.last.picture, picture)) continue;
    frames.add((picture: picture, start: timeOf(index)));
  }

  final first = ByteData.sublistView(frames.first.picture);
  final width = first.getUint16(14, Endian.little) & 0x3fff;
  final height = first.getUint16(16, Endian.little) & 0x3fff;
  final size = [..._uint24(width - 1), ..._uint24(height - 1)];

  final body = BytesBuilder()
    ..add('WEBP'.codeUnits)
    // 2 stands for an animation.
    ..add(_chunk('VP8X', [2, 0, 0, 0, ...size]))
    // A background color, and to repeat it forever.
    ..add(_chunk('ANIM', [0, 0, 0, 0, 0, 0]));
  for (final (index, frame) in frames.indexed) {
    final end = index + 1 < frames.length
        ? frames[index + 1].start
        : timeOf(paths.length);
    body.add(
      _chunk('ANMF', [
        ...[0, 0, 0, 0, 0, 0],
        ...size,
        ..._uint24(end - frame.start),
        // Replaces the last frame, without blending.
        2,
        ...frame.picture,
      ]),
    );
  }
  File(output).writeAsBytesSync(_chunk('RIFF', body.takeBytes()));
}

bool _isSame(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

List<int> _uint24(int value) =>
    [value & 0xff, value >> 8 & 0xff, value >> 16 & 0xff];

Uint8List _chunk(String name, List<int> data) {
  final length = ByteData(4)..setUint32(0, data.length, Endian.little);
  return Uint8List.fromList([
    ...name.codeUnits,
    ...length.buffer.asUint8List(),
    ...data,
    if (data.length.isOdd) 0,
  ]);
}
