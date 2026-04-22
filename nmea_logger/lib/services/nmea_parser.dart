// lib/services/nmea_parser.dart
//
// Парсит NMEA 0183 предложения:
//   TTM  — Tracked Target Message (ARPA/радар)
//   AIVDM / AIVDO — AIS сообщения

import '../models/target_entry.dart';
import 'ais_decoder.dart';

class NmeaParser {
  // Буфер для многочастных AIVDM
  final Map<String, Map<int, String>> _aisBuffer = {};

  // ── Проверка контрольной суммы ─────────────────────────────────────────────
  static bool _checksumOk(String sentence) {
    final star = sentence.lastIndexOf('*');
    if (star < 0) return true; // нет CRC — пропускаем
    try {
      final body = sentence.substring(1, star); // между $ и *
      final expected = sentence.substring(star + 1, star + 3).toUpperCase();
      int calc = 0;
      for (final ch in body.codeUnits) {
        calc ^= ch;
      }
      return calc.toRadixString(16).toUpperCase().padLeft(2, '0') == expected;
    } catch (_) {
      return false;
    }
  }

  // ── Главный метод ──────────────────────────────────────────────────────────
  /// Возвращает [TargetEntry] если строка успешно распознана, иначе null.
  TargetEntry? parseLine(String raw) {
    final line = raw.trim();
    if (line.length < 6) return null;

    if (!_checksumOk(line)) return null;

    final upper = line.toUpperCase();
    if (upper.contains('TTM')) return _parseTtm(line);
    if (upper.contains('AIVDM') || upper.contains('AIVDO')) {
      return _parseAivdm(line);
    }
    return null;
  }

  // ── TTM парсер ─────────────────────────────────────────────────────────────
  TargetEntry? _parseTtm(String line) {
    try {
      // Убираем CRC: "...*XX"
      final clean = line.contains('*') ? line.substring(0, line.lastIndexOf('*')) : line;
      final fields = clean.split(',');
      if (fields.length < 13) return null;

      double? d(int i) {
        if (i >= fields.length) return null;
        final s = fields[i].trim();
        return s.isEmpty ? null : double.tryParse(s);
      }

      String? s(int i) {
        if (i >= fields.length) return null;
        final v = fields[i].trim();
        return v.isEmpty ? null : v;
      }

      // fields[15] может содержать CRC — очищаем
      String? lastField(int i) {
        final v = s(i);
        if (v == null) return null;
        final star = v.indexOf('*');
        return star >= 0 ? v.substring(0, star).trim() : v;
      }

      return TargetEntry(
        timestampUtc: DateTime.now().toUtc(),
        type: TargetType.arpa,
        targetNum: s(1),
        distanceNm: d(2),
        bearingDeg: d(3),
        bearingRef: s(4),
        speedKn: d(5),
        courseDeg: d(6),
        courseRef: s(7),
        cpaNm: d(8),
        tcpaMin: d(9),
        targetName: s(11),
        arpaStatus: lastField(12),
      );
    } catch (_) {
      return null;
    }
  }

  // ── AIVDM/AIVDO парсер ─────────────────────────────────────────────────────
  TargetEntry? _parseAivdm(String line) {
    try {
      final clean = line.contains('*') ? line.substring(0, line.lastIndexOf('*')) : line;
      final fields = clean.split(',');
      if (fields.length < 7) return null;

      final total = int.tryParse(fields[1]) ?? 1;
      final part = int.tryParse(fields[2]) ?? 1;
      final seqId = fields[3].trim();
      final payload = fields[5].trim();
      if (payload.isEmpty) return null;

      String fullPayload;

      if (total == 1) {
        fullPayload = payload;
      } else {
        // Многочастное сообщение
        final key = seqId.isEmpty ? '_${fields[0]}_${total}' : seqId;
        _aisBuffer.putIfAbsent(key, () => {});
        _aisBuffer[key]![part] = payload;

        // Чистим зависшие буферы
        if (_aisBuffer.length > 30) {
          _aisBuffer.remove(_aisBuffer.keys.first);
        }

        if (_aisBuffer[key]!.length < total) return null;

        fullPayload = List.generate(total, (i) => _aisBuffer[key]![i + 1] ?? '').join();
        _aisBuffer.remove(key);
      }

      final result = AisDecoder.decode(fullPayload);

      return TargetEntry(
        timestampUtc: DateTime.now().toUtc(),
        type: TargetType.ais,
        mmsi: result.mmsi,
        msgType: result.msgType,
        lat: result.lat,
        lon: result.lon,
        aisSpeedKn: result.speedKn,
        aisCourse: result.course,
        trueHeading: result.trueHeading,
        navStatus: result.navStatus,
        shipName: result.shipName,
        callsign: result.callsign,
        destination: result.destination,
        shipType: result.shipType,
        aisError: result.error,
      );
    } catch (_) {
      return null;
    }
  }
}
