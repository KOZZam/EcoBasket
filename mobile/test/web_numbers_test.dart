import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app runs in a web browser, where `<<` works on 32 bits: `1 << 32` is 0
/// there, although it is 2^32 in these tests. A device id once failed that way
/// in the browser only, so no app code may shift by 32 or more.
void main() {
  test('no app code shifts by 32 bits or more', () {
    final wide = RegExp(r'<<\s*(3[2-9]|[4-9]\d|\d{3,})\b');
    final found = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.contains(
                '${Platform.pathSeparator}data${Platform.pathSeparator}'))
          for (final (i, line) in file.readAsLinesSync().indexed)
            if (!line.trimLeft().startsWith('//') && wide.hasMatch(line))
              '${file.path}:${i + 1}: ${line.trim()}',
    ];
    expect(found, isEmpty);
  });
}
