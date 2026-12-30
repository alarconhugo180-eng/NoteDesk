import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:note_desk/notebook.dart';

class MemoryApi extends PastyApi {
  Map<String, dynamic>? record;
  @override
  Future<Reply> request(
    String method,
    String id, {
    String? password,
    Map<String, dynamic>? body,
  }) async {
    if (method == 'POST') {
      expect(record, isNull);
      record = {...body!, 'id': body['title']};
      return (status: 200, data: {'id': record!['id']});
    }
    if (record == null) {
      return (status: 404, data: {'error': 'Paste not found'});
    }
    expect(id, record!['id']);
    if (method == 'GET') {
      if (password != record!['password']) {
        return (status: 401, data: {'passwordRequired': true});
      }
      return (status: 200, data: {'id': id, 'content': record!['content']});
    }
    expect(body!['editKey'], record!['editKey']);
    if (method == 'PUT') {
      record!['content'] = body['content'];
    } else {
      expect(method, 'DELETE');
      record = null;
    }
    return (status: 200, data: {'success': true});
  }
}

void main() {
  test('PastyX name validation', () {
    expect(cloudName('https://pastyx.pages.dev/my-note'), 'my-note');
    expect(cloudName('a/b'), isNull);
    expect(cloudName('https://other.com/abc'), isNull);
  });
  test('cloud save, encrypted round trip, conflict and deletion', () async {
    final directory = Directory.systemTemp.createTempSync('nd-cloud-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final api = MemoryApi();
    final book = CloudBook(directory, api: api);
    const id = 'my-note',
        password = 'test-only passphrase',
        text = 'Заметка 🐦\nline 2';
    expect(await book.check(id), isFalse);
    final first = await book.unlock(id, password, create: true, listed: false);
    expect(api.record, isNull);
    await first.save(text);
    expect(await book.check(id), isTrue);
    expect(directory.listSync(), isEmpty);
    expect(api.record!['password'], isNot(api.record!['editKey']));
    expect(jsonEncode(api.record), isNot(contains(password)));
    expect(jsonEncode(api.record), isNot(contains('Заметка')));
    final encrypted = api.record!['content'];
    final changed = base64Decode(encrypted);
    changed.last ^= 1;
    await expectLater(
      first.keys.decode(id, base64Encode(changed)),
      throwsA(isA<NoteError>()),
    );
    await first.save(text);
    expect(api.record!['content'], isNot(encrypted));
    await expectLater(
      book.unlock(id, 'wrong', create: false, listed: true),
      throwsA(isA<NoteError>()),
    );
    expect(directory.listSync(), isEmpty);
    final second = await book.unlock(id, password, create: false, listed: true);
    expect(second.saved, text);
    book.refresh();
    expect(book.names, [id]);
    await second.save('updated');
    await expectLater(first.save('stale'), throwsA(isA<NoteError>()));
    await expectLater(first.remove(), throwsA(isA<NoteError>()));
    await second.remove();
    book.refresh();
    expect(book.names, isEmpty);
    expect(api.record, isNull);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
