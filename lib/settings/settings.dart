import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Settings {
  const Settings({
    this.key = '',
    this.url = 'https://api.deepseek.com',
    this.model = 'deepseek-flash',
  });
  final String key, url, model;
  static const _store = FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true),
  );
  static Future<Settings> load() async {
    final raw = await _store.read(key: 'provider');
    if (raw == null) return const Settings();
    final data = jsonDecode(raw);
    return Settings(key: data['key'], url: data['url'], model: data['model']);
  }

  Future<void> save() => _store.write(
    key: 'provider',
    value: jsonEncode({'key': key, 'url': url, 'model': model}),
  );
}
