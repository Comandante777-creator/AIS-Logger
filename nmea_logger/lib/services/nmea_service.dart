// lib/services/nmea_service.dart
//
// Управляет TCP-соединением, парсингом NMEA и записью CSV-лога.

import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';

import '../models/target_entry.dart';
import 'nmea_parser.dart';
import 'settings_service.dart';

enum ConnectionState { disconnected, connecting, connected, error }

class NmeaStats {
  final int aisCount;
  final int arpaCount;
  final int totalLines;
  final int crcErrors;
  final String logPath;

  const NmeaStats({
    this.aisCount = 0,
    this.arpaCount = 0,
    this.totalLines = 0,
    this.crcErrors = 0,
    this.logPath = '',
  });

  NmeaStats copyWith({
    int? aisCount,
    int? arpaCount,
    int? totalLines,
    int? crcErrors,
    String? logPath,
  }) =>
      NmeaStats(
        aisCount: aisCount ?? this.aisCount,
        arpaCount: arpaCount ?? this.arpaCount,
        totalLines: totalLines ?? this.totalLines,
        crcErrors: crcErrors ?? this.crcErrors,
        logPath: logPath ?? this.logPath,
      );
}

class NmeaService {
  NmeaService(this._settings);

  AppSettings _settings;

  // ── Публичные стримы ────────────────────────────────────────────────────────
  final _targetController = StreamController<TargetEntry>.broadcast();
  final _connController = StreamController<ConnectionState>.broadcast();
  final _statsController = StreamController<NmeaStats>.broadcast();
  final _logController = StreamController<String>.broadcast();

  Stream<TargetEntry> get targets => _targetController.stream;
  Stream<ConnectionState> get connectionState => _connController.stream;
  Stream<NmeaStats> get stats => _statsController.stream;
  Stream<String> get logLines => _logController.stream;

  // ── Состояние ───────────────────────────────────────────────────────────────
  ConnectionState _state = ConnectionState.disconnected;
  ConnectionState get state => _state;

  NmeaStats _stats = const NmeaStats();
  NmeaStats get currentStats => _stats;

  bool _running = false;
  Socket? _socket;
  IOSink? _csvSink;
  final _parser = NmeaParser();

  void updateSettings(AppSettings s) => _settings = s;

  // ── Подключение ─────────────────────────────────────────────────────────────
  Future<void> connect() async {
    if (_running) return;
    _running = true;
    _emit(ConnectionState.connecting);
    _log('Подключение к ${_settings.host}:${_settings.port}…');

    await _openCsv();
    _runLoop();
  }

  Future<void> disconnect() async {
    _running = false;
    await _socket?.close();
    _socket = null;
    await _closeCsv();
    _emit(ConnectionState.disconnected);
    _log('Отключено.');
  }

  // ── Основной цикл переподключений ───────────────────────────────────────────
  void _runLoop() async {
    while (_running) {
      try {
        _socket = await Socket.connect(
          _settings.host,
          _settings.port,
          timeout: const Duration(seconds: 10),
        );
        _emit(ConnectionState.connected);
        _log('Соединение установлено ✓');

        final buf = StringBuffer();
        await for (final chunk in _socket!) {
          if (!_running) break;
          final s = String.fromCharCodes(chunk);
          buf.write(s);

          while (true) {
            final str = buf.toString();
            final nl = str.indexOf('\n');
            if (nl < 0) break;
            final line = str.substring(0, nl).trim();
            buf.clear();
            if (nl + 1 < str.length) buf.write(str.substring(nl + 1));
            _processLine(line);
          }
        }

        if (!_running) break;
        _log('Соединение разорвано, переподключение…');
        _emit(ConnectionState.connecting);
      } on SocketException catch (e) {
        if (!_running) break;
        _log('Ошибка: ${e.message}. Повтор через 5 сек…');
        _emit(ConnectionState.error);
        await Future.delayed(const Duration(seconds: 5));
        if (_running) _emit(ConnectionState.connecting);
      } catch (e) {
        if (!_running) break;
        _log('Ошибка: $e. Повтор через 5 сек…');
        _emit(ConnectionState.error);
        await Future.delayed(const Duration(seconds: 5));
      }
    }
  }

  // ── Обработка строки ────────────────────────────────────────────────────────
  void _processLine(String line) {
    if (line.isEmpty) return;
    _stats = _stats.copyWith(totalLines: _stats.totalLines + 1);

    final entry = _parser.parseLine(line);
    if (entry == null) return;

    // Фильтр по типу
    if (entry.type == TargetType.arpa && !_settings.logArpa) return;
    if (entry.type == TargetType.ais && !_settings.logAis) return;

    // Обновляем статистику
    _stats = entry.type == TargetType.ais
        ? _stats.copyWith(aisCount: _stats.aisCount + 1)
        : _stats.copyWith(arpaCount: _stats.arpaCount + 1);
    _statsController.add(_stats);

    // Публикуем цель
    _targetController.add(entry);

    // Пишем в CSV
    _csvSink?.writeln(entry.toCsv());
  }

  // ── CSV ─────────────────────────────────────────────────────────────────────
  Future<void> _openCsv() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final logDir = Directory('${dir.path}/NMEA_Logs');
      await logDir.create(recursive: true);

      final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now().toUtc());
      final file = File('${logDir.path}/targets_${ts}Z.csv');
      _csvSink = file.openWrite();
      _csvSink!.writeln(TargetEntry.csvHeader());
      _stats = _stats.copyWith(logPath: file.path);
      _statsController.add(_stats);
      _log('Лог: ${file.path}');
    } catch (e) {
      _log('Ошибка открытия лога: $e');
    }
  }

  Future<void> _closeCsv() async {
    await _csvSink?.flush();
    await _csvSink?.close();
    _csvSink = null;
  }

  // ── Вспомогательные ────────────────────────────────────────────────────────
  void _emit(ConnectionState s) {
    _state = s;
    _connController.add(s);
  }

  void _log(String msg) {
    final ts = DateFormat('HH:mm:ss').format(DateTime.now());
    _logController.add('[$ts] $msg');
  }

  void dispose() {
    _running = false;
    _socket?.close();
    _closeCsv();
    _targetController.close();
    _connController.close();
    _statsController.close();
    _logController.close();
  }
}
