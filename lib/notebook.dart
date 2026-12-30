import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
part 'pastyx.dart';

enum ActionType { create, add, temporary, open, delete }

String? suffix(String value) {
  final raw = value.trim().replaceFirst(
    RegExp(
      r'^(?:https?://)?(?:www\.)?protectedtext\.com/',
      caseSensitive: false,
    ),
    '',
  );
  if (!RegExp(r'^[\p{L}\p{N}_.-]{1,64}$', unicode: true).hasMatch(raw) ||
      raw == '.' ||
      raw == '..') {
    return null;
  }
  return raw;
}

final _cipher = AesGcm.with256bits();
Future<SecretKey> _derive(String password, List<int> salt) async {
  final bytes = await Isolate.run(() async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 600000,
      bits: 256,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    return key.extractBytes();
  });
  return SecretKey(bytes);
}

class Notebook {
  Notebook(this.folder) {
    refresh();
  }
  final Directory folder;
  final names = <String>[];
  File file(String name) => File(
    '$folderPath/${utf8.encode(name).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}.nd',
  );
  String get folderPath => folder.path;
  Future<bool> check(String name) async => exists(name);
  bool exists(String name) => file(name).existsSync();
  void refresh() {
    names.clear();
    if (!folder.existsSync()) return;
    for (final item in folder.listSync(followLinks: false).whereType<File>()) {
      if (!item.path.endsWith('.nd')) continue;
      try {
        final data = jsonDecode(item.readAsStringSync());
        final String name = data['name'];
        if (data['listed'] == true &&
            suffix(name) == name &&
            file(name).uri == item.uri) {
          names.add(name);
        }
      } on Object {
        continue;
      }
    }
    names.sort();
  }

  Future<Session> unlock(
    String name,
    String password, {
    required bool create,
    required bool listed,
  }) async {
    if (suffix(name) != name || password.trim().isEmpty) {
      throw const FormatException();
    }
    final target = file(name);
    if (create == target.existsSync()) {
      throw const FileSystemException('Note changed');
    }
    final raw = create ? null : await target.readAsString();
    final data = raw == null ? null : jsonDecode(raw);
    if (data != null && (data['v'] != 1 || data['name'] != name)) {
      throw const FormatException();
    }
    final random = Random.secure();
    final salt = data == null
        ? List.generate(16, (_) => random.nextInt(256))
        : base64Decode(data['salt']);
    final key = await _derive(password, salt);
    final text = data == null
        ? null
        : utf8.decode(
            await _cipher.decrypt(
              SecretBox.fromConcatenation(
                base64Decode(data['box']),
                nonceLength: 12,
                macLength: 16,
              ),
              secretKey: key,
              aad: utf8.encode(name),
            ),
          );
    return NoteSession._(
      target,
      name,
      key,
      salt,
      listed || data?['listed'] == true,
      raw,
      text,
    );
  }
}

abstract interface class Session {
  String get name;
  String? get saved;
  Future<void> save(String text);
  Future<void> remove();
}

class NoteSession implements Session {
  NoteSession._(
    this._file,
    this.name,
    this._key,
    this._salt,
    this._listed,
    this._raw,
    this.saved,
  );
  final File _file;
  @override
  final String name;
  final SecretKey _key;
  final List<int> _salt;
  final bool _listed;
  String? _raw;
  @override
  String? saved;
  void _commit(String? next) {
    _file.parent.createSync(recursive: true);
    final lock = File('${_file.path}.lock').openSync(mode: FileMode.append);
    try {
      lock.lockSync();
      final current = _file.existsSync() ? _file.readAsStringSync() : null;
      if (current != _raw) throw const FileSystemException('Note changed');
      if (next == null) {
        _file.deleteSync();
        return;
      }
      final temp = File('${_file.path}.tmp');
      temp.writeAsStringSync(next, flush: true);
      temp.renameSync(_file.path);
      _raw = next;
    } finally {
      lock.closeSync();
    }
  }

  @override
  Future<void> save(String text) async {
    final box = await _cipher.encrypt(
      utf8.encode(text),
      secretKey: _key,
      aad: utf8.encode(name),
    );
    _commit(
      jsonEncode({
        'v': 1,
        'name': name,
        'listed': _listed,
        'salt': base64Encode(_salt),
        'box': base64Encode(box.concatenation()),
      }),
    );
    saved = text;
  }

  @override
  Future<void> remove() async => _commit(null);
}
