// lib/services/settings_service.dart

import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  final String host;
  final int port;
  final bool logArpa;
  final bool logAis;
  final bool printTerminal;

  const AppSettings({
    required this.host,
    required this.port,
    required this.logArpa,
    required this.logAis,
    required this.printTerminal,
  });

  AppSettings copyWith({
    String? host,
    int? port,
    bool? logArpa,
    bool? logAis,
    bool? printTerminal,
  }) =>
      AppSettings(
        host: host ?? this.host,
        port: port ?? this.port,
        logArpa: logArpa ?? this.logArpa,
        logAis: logAis ?? this.logAis,
        printTerminal: printTerminal ?? this.printTerminal,
      );

  static const AppSettings defaults = AppSettings(
    host: '192.168.1.100',
    port: 10110,
    logArpa: true,
    logAis: true,
    printTerminal: true,
  );
}

class SettingsService {
  static const _kHost = 'host';
  static const _kPort = 'port';
  static const _kLogArpa = 'log_arpa';
  static const _kLogAis = 'log_ais';
  static const _kPrint = 'print_terminal';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      host: prefs.getString(_kHost) ?? AppSettings.defaults.host,
      port: prefs.getInt(_kPort) ?? AppSettings.defaults.port,
      logArpa: prefs.getBool(_kLogArpa) ?? AppSettings.defaults.logArpa,
      logAis: prefs.getBool(_kLogAis) ?? AppSettings.defaults.logAis,
      printTerminal: prefs.getBool(_kPrint) ?? AppSettings.defaults.printTerminal,
    );
  }

  Future<void> save(AppSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kHost, s.host);
    await prefs.setInt(_kPort, s.port);
    await prefs.setBool(_kLogArpa, s.logArpa);
    await prefs.setBool(_kLogAis, s.logAis);
    await prefs.setBool(_kPrint, s.printTerminal);
  }
}
