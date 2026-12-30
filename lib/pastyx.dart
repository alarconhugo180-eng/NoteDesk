part of 'notebook.dart';

class NoteError implements Exception {
  const NoteError(this.message);
  final String message;
  @override
  String toString() => message;
}

String? cloudName(String input) {
  final name = input.trim().replaceFirst(
    RegExp(r'^https://pastyx\.pages\.dev/', caseSensitive: false),
    '',
  );
  return RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(name) &&
          name.length <= 60
      ? name
      : null;
}

typedef Reply = ({int status, Map<String, dynamic> data});

class PastyApi {
  Future<Reply> request(
    String method,
    String id, {
    String? password,
    Map<String, dynamic>? body,
  }) async {
    if (id.isNotEmpty && cloudName(id) != id) {
      throw const NoteError('Invalid PastyX ID.');
    }
    final uri = Uri.https(
      'pastyx.pages.dev',
      id.isEmpty ? '/api/paste' : '/api/paste/$id',
      password == null ? null : {'password': password},
    );
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    Future<Reply> send() async {
      final req = await client.openUrl(method, uri);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close();
      final bytes = <int>[];
      await for (final part in res) {
        if (bytes.length + part.length > 2000000) {
          throw const NoteError('The server response is too large.');
        }
        bytes.addAll(part);
      }
      if (res.statusCode == 429) {
        throw const NoteError('Too many requests. Try again later.');
      }
      if (res.statusCode >= 500) {
        throw const NoteError(
          'PastyX is unavailable. Check the note before retrying.',
        );
      }
      if (res.headers.contentType?.mimeType != 'application/json') {
        throw const NoteError('PastyX did not return a valid API response.');
      }
      return (
        status: res.statusCode,
        data: jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
    }

    try {
      return await send().timeout(const Duration(seconds: 25));
    } on NoteError {
      rethrow;
    } catch (_) {
      throw const NoteError(
        'Unable to confirm the PastyX response. Check your connection and reopen the note.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> exists(String id) async {
    final r = await request('GET', id);
    if (r.status == 404 && r.data['error'] == 'Paste not found') return false;
    if (r.status == 401 || r.status == 200 && r.data['id'] == id) return true;
    throw const NoteError('Could not check this address on PastyX.');
  }
}

class CloudKeys {
  CloudKeys._(this.aes, this.view, this.edit);
  final SecretKey aes;
  final String view, edit;
  static Future<CloudKeys> derive(String id, String password) async {
    final root = await Isolate.run(() async {
      final digest = await Sha512().hash(utf8.encode(password));
      final material =
          await Pbkdf2(
            macAlgorithm: Hmac.sha512(),
            iterations: 220000,
            bits: 512,
          ).deriveKey(
            secretKey: SecretKey(digest.bytes),
            nonce: utf8.encode('NoteDesk/pastyx/v1/$id'),
          );
      return material.extractBytes();
    });
    Future<List<int>> subkey(String role) async =>
        (await Hmac.sha256().calculateMac(
          utf8.encode('NoteDesk/v1/$role'),
          secretKey: SecretKey(root),
        )).bytes;
    Future<String> token(String role) async =>
        base64Url.encode(await subkey(role)).replaceAll('=', '');
    return CloudKeys._(
      SecretKey(await subkey('aes')),
      await token('view'),
      await token('edit'),
    );
  }

  Future<String> encode(String id, String text) async {
    final sealed = await _cipher.encrypt(
      utf8.encode(text),
      secretKey: aes,
      aad: utf8.encode('ND1:$id'),
    );
    return base64Encode([78, 68, 1, ...sealed.concatenation()]);
  }

  Future<String> decode(String id, String payload) async {
    try {
      final bytes = base64Decode(payload);
      if (bytes.length < 31 ||
          bytes[0] != 78 ||
          bytes[1] != 68 ||
          bytes[2] != 1) {
        throw const FormatException();
      }
      final box = SecretBox.fromConcatenation(
        bytes.sublist(3),
        nonceLength: 12,
        macLength: 16,
      );
      return utf8.decode(
        await _cipher.decrypt(box, secretKey: aes, aad: utf8.encode('ND1:$id')),
      );
    } catch (_) {
      throw const NoteError(
        'Wrong password, damaged text or incompatible note.',
      );
    }
  }
}

class CloudBook extends Notebook {
  CloudBook(super.folder, {PastyApi? api}) : api = api ?? PastyApi();
  final PastyApi api;
  @override
  void refresh() {
    names.clear();
    if (!folder.existsSync()) return;
    for (final f in folder.listSync(followLinks: false).whereType<File>()) {
      final fileName = f.uri.pathSegments.last;
      if (fileName.startsWith('nd-') && fileName.endsWith('.bookmark')) {
        final name = cloudName(fileName.substring(3, fileName.length - 9));
        if (name != null) names.add(name);
      }
    }
    names.sort();
  }

  File link(String id) => File('$folderPath/nd-$id.bookmark');
  @override
  Future<bool> check(String name) => api.exists(name);
  @override
  Future<CloudSession> unlock(
    String name,
    String password, {
    required bool create,
    required bool listed,
  }) async {
    if (cloudName(name) != name || password.trim().isEmpty) {
      throw const NoteError('Invalid name or password.');
    }
    final keys = await CloudKeys.derive(name, password);
    final session = CloudSession(this, name, keys, listed);
    if (!create) {
      final payload = await session.fetch();
      session.saved = await keys.decode(name, payload);
      session.previous = payload;
      if (listed) session.bookmark();
    }
    return session;
  }
}

class CloudSession implements Session {
  CloudSession(this.book, this.name, this.keys, this.listed);
  final CloudBook book;
  final bool listed;
  @override
  String name;
  CloudKeys keys;
  String? previous;
  @override
  String? saved;
  void bookmark() {
    try {
      book.folder.createSync(recursive: true);
      book.link(name).createSync();
    } on FileSystemException {
      throw NoteError(
        'Note exists online as "$name". Bookmark failed. Keep the ID.',
      );
    }
  }

  Future<String> fetch() async {
    final r = await book.api.request('GET', name, password: keys.view);
    if (r.status == 401) {
      throw const NoteError('Incorrect password or incompatible PastyX note.');
    }
    if (r.status == 404) throw const NoteError('Note not found on PastyX.');
    if (r.status != 200 ||
        r.data['id'] != name ||
        r.data['content'] is! String) {
      throw const NoteError('PastyX could not open this note.');
    }
    return r.data['content'] as String;
  }

  Future<void> unchanged() async {
    if (previous == null || await fetch() != previous) {
      throw const NoteError(
        'This note has changed. Copy your edits and reopen it.',
      );
    }
  }

  @override
  Future<void> save(String text) async {
    final payload = await keys.encode(name, text);
    if (payload.length > 1000000) {
      throw const NoteError('Encrypted note exceeds the PastyX size limit.');
    }
    if (previous == null) {
      if (await book.check(name)) {
        throw const NoteError(
          'This name is now taken. Copy your text and choose a new name.',
        );
      }
      final r = await book.api.request(
        'POST',
        '',
        body: {
          'title': name,
          'content': payload,
          'password': keys.view,
          'editKey': keys.edit,
          'expiry': 'never',
          'burnAfterRead': false,
        },
      );
      if (![200, 201].contains(r.status) || r.data['id'] != name) {
        throw const NoteError(
          'PastyX did not confirm the requested ID. Keep a copy of your text.',
        );
      }
    } else {
      await unchanged();
      final r = await book.api.request(
        'PUT',
        name,
        body: {'content': payload, 'editKey': keys.edit},
      );
      if (r.status != 200 || r.data['success'] != true) {
        throw const NoteError('Update not confirmed by PastyX.');
      }
    }
    if (await fetch() != payload) {
      throw const NoteError(
        'Unable to verify saved content. Keep a copy of your text.',
      );
    }
    previous = payload;
    saved = text;
    if (listed) bookmark();
  }

  @override
  Future<void> remove() async {
    await unchanged();
    final r = await book.api.request(
      'DELETE',
      name,
      body: {'editKey': keys.edit},
    );
    if (r.status != 200 || r.data['success'] != true) {
      throw const NoteError('PastyX did not confirm deletion.');
    }
    final link = book.link(name);
    if (link.existsSync()) link.deleteSync();
  }
}
