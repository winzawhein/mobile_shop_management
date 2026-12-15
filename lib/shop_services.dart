import 'package:image/image.dart' as img;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pointycastle/export.dart';
import 'package:sqflite/sqflite.dart';

const _limit = 48 * 1024 * 1024;
const _storage = FlutterSecureStorage();
const _upgrade = MethodChannel('fast_fix/upgrade');
const _key = 'fast_fix_settings';
final _photoId = RegExp(r'^[a-z0-9-]{10,80}$');
final _pinPattern = RegExp(r'^[0-9]{6,10}$');

class ShopFailure implements Exception {
  const ShopFailure(this.code);
  final String code;
}

Uint8List _derivePin((String, Uint8List) secret) {
  final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(secret.$2, 150000, 32));
  return derivator.process(Uint8List.fromList(utf8.encode(secret.$1)));
}

String compress(String data) {
  final original = img.decodeImage(base64Decode(data));
  if (original == null) throw const ShopFailure('photo');
  final source = img.bakeOrientation(original);
  for (final side in [1280, 960, 720, 480]) {
    final wide = source.width >= source.height;
    final scaled = source.width <= side && source.height <= side
        ? source
        : img.copyResize(
            source,
            width: wide ? side : null,
            height: wide ? null : side,
          );
    final bytes = img.encodeJpg(scaled, quality: 78);
    if (bytes.length <= 314900) {
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    }
  }
  throw const ShopFailure('photo');
}

class ShopServices {
  ShopServices(this.database, this._settings)
    : _unlocked = !_settings.containsKey('pin_hash');

  final Database database;
  final Map<String, dynamic> _settings;
  bool _unlocked;
  bool get _hasPin => _settings.containsKey('pin_hash');
  bool get _hasLocal => _settings['local_store'] == true;

  static Future<ShopServices> open() async {
    final data = await _storage.read(key: _key);
    final Map<String, dynamic> settings;
    if (data != null) {
      settings = Map<String, dynamic>.from(jsonDecode(data) as Map);
    } else {
      settings = await _upgrade.invokeMapMethod<String, dynamic>('read') ?? {};
      await _storage.write(key: _key, value: jsonEncode(settings));
    }
    final path = '${await getDatabasesPath()}/shop-data.sqlite';
    final database = await openDatabase(path);
    // Use the same tables as the Java release so upgrading keeps the ledger.
    await database.execute(
      'CREATE TABLE IF NOT EXISTS state_chunks (id INTEGER PRIMARY KEY, value TEXT NOT NULL)',
    );
    await database.execute(
      'CREATE TABLE IF NOT EXISTS photos (id TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    return ShopServices(database, settings);
  }

  Future<void> _persist(Map<String, dynamic> updated) async {
    await _storage.write(key: _key, value: jsonEncode(updated));
    _settings
      ..clear()
      ..addAll(updated);
  }

  void _requireUnlocked() {
    if (!_unlocked) throw const ShopFailure('locked');
  }

  void _requireLocal() {
    _requireUnlocked();
    if (!_hasLocal) throw const ShopFailure('locked');
  }

  Future<bool> _unlock(String pin) async {
    if (!_hasPin) return _unlocked = true;
    if (!_pinPattern.hasMatch(pin) ||
        DateTime.now().millisecondsSinceEpoch <
            (_settings['retry_after'] as int? ?? 0)) {
      return false;
    }
    final actual = await compute(_derivePin, (
      pin,
      base64Decode(_settings['pin_salt']),
    ));
    final expected = base64Decode(_settings['pin_hash']);
    var difference = actual.length ^ expected.length;
    for (var index = 0; index < min(actual.length, expected.length); index++) {
      difference |= actual[index] ^ expected[index];
    }
    if (difference != 0) {
      final failures = (_settings['pin_errors'] as int? ?? 0) + 1;
      await _persist({
        ..._settings,
        'pin_errors': failures,
        'retry_after': failures >= 5
            ? DateTime.now().millisecondsSinceEpoch + 30000
            : 0,
      });
      return false;
    }
    await _persist(
      Map.of(_settings)
        ..remove('pin_errors')
        ..remove('retry_after'),
    );
    return _unlocked = true;
  }

  Future<bool> _setPin(Map<String, dynamic> input) async {
    final pin = input['pin'] as String;
    if (!_pinPattern.hasMatch(pin) ||
        (_hasPin && !await _unlock(input['old'] as String? ?? ''))) {
      throw const ShopFailure('invalid');
    }
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(24, (_) => random.nextInt(256)),
    );
    final hash = await compute(_derivePin, (pin, salt));
    await _persist({
      ..._settings,
      'pin_salt': base64Encode(salt),
      'pin_hash': base64Encode(hash),
      if (input['create'] == true) ...{'local_store': true, 'mode': 'local'},
    });
    _unlocked = true;
    return true;
  }

  Future<Object?> _load(DatabaseExecutor data) async {
    final rows = await data.query(
      'state_chunks',
      columns: ['value'],
      orderBy: 'id',
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.map((row) => row['value'] as String).join());
  }

  Future<bool> _save(Map<String, dynamic> input) async {
    final payload = jsonEncode(input['state'] as Map);
    if (utf8.encode(payload).length > _limit) {
      throw const ShopFailure('invalid');
    }
    await database.transaction((transaction) async {
      await transaction.delete('state_chunks');
      if (input['restore'] == true) await transaction.delete('photos');
      final batch = transaction.batch();
      var offset = 0;
      var index = 0;
      while (offset < payload.length) {
        var end = min(offset + 100000, payload.length);
        if (end < payload.length &&
            (payload.codeUnitAt(end - 1) & 0xfc00) == 0xd800) {
          end--;
        }
        batch.insert('state_chunks', {
          'id': index++,
          'value': payload.substring(offset, end),
        });
        offset = end;
      }
      final photos = input['photos'] as Map? ?? {};
      for (final entry in photos.entries) {
        final id = entry.key as String;
        final value = entry.value as String;
        if (!_photoId.hasMatch(id) ||
            !value.startsWith('data:image/jpeg;base64,') ||
            value.length > 420000) {
          throw const ShopFailure('photo');
        }
        batch.insert('photos', {'id': id, 'value': value});
      }
      await batch.commit(noResult: true);
    });
    return true;
  }

  Future<Object?> _photo(String id) async {
    final rows = await database.query(
      'photos',
      columns: ['value'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'];
  }

  Future<Map<String, dynamic>> _backup() async =>
      database.transaction((transaction) async {
        final photos = <String, String>{};
        var total = 0;
        var offset = 0;
        while (true) {
          final rows = await transaction.query(
            'photos',
            columns: ['id', 'value'],
            orderBy: 'id',
            limit: 16,
            offset: offset,
          );
          for (final row in rows) {
            final value = row['value'] as String;
            total += value.length;
            if (total > _limit) throw const ShopFailure('backup_size');
            photos[row['id'] as String] = value;
          }
          if (rows.length < 16) break;
          offset += rows.length;
        }
        return {
          'format': 'phone-shop-v1',
          'state': await _load(transaction),
          'photos': photos,
        };
      });

  Future<Map<String, dynamic>> fetchAppearance(
    String base,
    String key,
    int version,
  ) async {
    final r = await _network({
      'base': base,
      'key': key,
      'path': '/rest/v1/rpc/ff_appearance',
      'body': {'known': version},
    }) as Map;
    if (r['status'] != 200) throw const ShopFailure('network');
    return r['body'];
  }

  Future<Object?> _network(Map<String, dynamic> input) async {
    if (input['base'] == '' || !input['key'].startsWith('sb_publishable_')) {
      throw const ShopFailure('config');
    }
    final base = Uri.parse(input['base'] as String);
    final route = input['path'] as String;
    if (base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasFragment ||
        base.hasQuery ||
        route != '/rest/v1/rpc/ff_appearance' &&
            !RegExp(r'^/(auth/v1/|functions/v1/fast-fix/)[a-zA-Z0-9_?&=./-]+$')
                .hasMatch(route) ||
        route.contains('..')) {
      throw const ShopFailure('invalid');
    }
    final endpoint = Uri.parse(
      base.toString().replaceFirst(RegExp(r'/+$'), '') + route,
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 9);
    try {
      final post = input.containsKey('body');
      final request = await client.openUrl(post ? 'POST' : 'GET', endpoint);
      request.followRedirects = false;
      request.headers.set('apikey', input['key']);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final token = input['token'] as String?;
      if (token != null && token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (post) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(input['body'] as Map)));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 15))) {
        if (bytes.length + chunk.length > _limit) {
          throw const ShopFailure('operation');
        }
        bytes.add(chunk);
      }
      return {
        'status': response.statusCode,
        'body': bytes.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(utf8.decode(bytes.takeBytes())),
      };
    } finally {
      client.close(force: true);
    }
  }

  Future<bool?> _export(Map<String, dynamic> input) async {
    final name = input['name'] as String;
    if (!RegExp(r'^[a-zA-Z0-9_.-]{1,90}$').hasMatch(name)) {
      throw const ShopFailure('invalid');
    }
    final content = input['content'] as String;
    final bytes = input['format'] == 'png'
        ? base64Decode(content)
        : Uint8List.fromList(utf8.encode(content));
    if (bytes.length > _limit) throw const ShopFailure('backup_size');
    final saved = await FilePicker.platform.saveFile(
      fileName: name,
      bytes: bytes,
    );
    return saved == null ? null : true;
  }

  Future<String?> _import() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null) return null;
    final selected = result.files.single;
    if (selected.size > _limit || selected.path == null) {
      throw const ShopFailure('file');
    }
    return File(selected.path!).readAsString();
  }

  Future<String?> _pickPhoto(bool camera) async {
    final selected = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (selected == null) return null;
    if (await selected.length() > 12 * 1024 * 1024) {
      throw const ShopFailure('photo');
    }
    return base64Encode(await selected.readAsBytes());
  }

  Future<Object?> run(String operation, Map<String, dynamic> input) async {
    switch (operation) {
      case 'boot':
        return {
          'pin': _hasPin,
          'local': _hasLocal,
          'mode': _settings['mode'] ?? '',
        };
      case 'unlock':
        return _unlock(input['pin'] as String);
      case 'lock':
        _unlocked = !_hasPin;
        return true;
    }
    _requireUnlocked();
    switch (operation) {
      case 'setPin':
        return _setPin(input);
      case 'load':
        _requireLocal();
        return _load(database);
      case 'save':
        _requireLocal();
        return _save(input);
      case 'photo':
        _requireLocal();
        return _photo(input['id'] as String);
      case 'backup':
        _requireLocal();
        return _backup();
      case 'network':
        return _network(input);
      case 'storeSession':
        await _persist({
          ..._settings,
          'remote_session': jsonEncode(input['session'] as Map),
          'mode': 'cloud',
        });
        return true;
      case 'session':
        final session = _settings['remote_session'] as String?;
        return session == null ? null : jsonDecode(session);
      case 'setMode':
        final mode = input['mode'] as String;
        if (mode != 'cloud') _requireLocal();
        await _persist({..._settings, 'mode': mode});
        return true;
      case 'signout':
        await _persist(
          Map.of(_settings)
            ..remove('mode')
            ..remove('remote_session'),
        );
        return true;
      case 'export':
        return _export(input);
      case 'import':
        _requireLocal();
        return _import();
      case 'transferPhoto':
        final raw = await _pickPhoto(false);
        return raw == null ? null : await compute(compress, raw);
      case 'pickPhoto':
        return _pickPhoto(input['camera'] == true);
      default:
        throw const ShopFailure('request');
    }
  }
}
