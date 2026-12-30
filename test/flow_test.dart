import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_desk/notebook.dart';

void main() {
  test('names and links', () {
    expect(suffix('https://protectedtext.com/mysecret'), 'mysecret');
    expect(suffix('../secret'), isNull);
  });
  test(
    'one password per session, encrypted persistence and no overwrite',
    () async {
      final dir = Directory.systemTemp.createTempSync('nd-test-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = Notebook(dir);
      expect(store.names, isEmpty);
      final note = await store.unlock(
        'example',
        'test-only',
        create: true,
        listed: true,
      );
      expect(store.exists('example'), isFalse);
      await note.save('some text');
      await note.save('changed text');
      expect(
        store.file('example').readAsStringSync(),
        isNot(contains('changed text')),
      );
      final other = Notebook(dir);
      expect(other.names, ['example']);
      await expectLater(
        other.unlock('example', 'invalid', create: false, listed: true),
        throwsA(anything),
      );
      final reopened = await other.unlock(
        'example',
        'test-only',
        create: false,
        listed: true,
      );
      expect(reopened.saved, 'changed text');
      await reopened.save('a new edit');
      await expectLater(
        note.save('stale'),
        throwsA(isA<FileSystemException>()),
      );
      await reopened.remove();
      expect(other.exists('example'), isFalse);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
