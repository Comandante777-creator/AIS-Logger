// lib/services/ais_decoder.dart
//
// Декодирует AIS payload (6-bit ASCII armoring) для типов сообщений:
//   1, 2, 3  — Position Report Class A
//   5        — Static and Voyage Related Data
//   18       — Standard Class B CS Position Report
//   21       — Aid-to-Navigation Report
//   24A/B    — Class B CS Static Data Report

class AisDecodeResult {
  final String? mmsi;
  final int? msgType;
  final double? lat;
  final double? lon;
  final double? speedKn;
  final double? course;
  final int? trueHeading;
  final String? navStatus;
  final String? shipName;
  final String? callsign;
  final String? destination;
  final int? shipType;
  final String? error;

  const AisDecodeResult({
    this.mmsi,
    this.msgType,
    this.lat,
    this.lon,
    this.speedKn,
    this.course,
    this.trueHeading,
    this.navStatus,
    this.shipType,
    this.shipName,
    this.callsign,
    this.destination,
    this.error,
  });

  AisDecodeResult copyWith({
    String? mmsi,
    int? msgType,
    double? lat,
    double? lon,
    double? speedKn,
    double? course,
    int? trueHeading,
    String? navStatus,
    String? shipName,
    String? callsign,
    String? destination,
    int? shipType,
    String? error,
  }) =>
      AisDecodeResult(
        mmsi: mmsi ?? this.mmsi,
        msgType: msgType ?? this.msgType,
        lat: lat ?? this.lat,
        lon: lon ?? this.lon,
        speedKn: speedKn ?? this.speedKn,
        course: course ?? this.course,
        trueHeading: trueHeading ?? this.trueHeading,
        navStatus: navStatus ?? this.navStatus,
        shipName: shipName ?? this.shipName,
        callsign: callsign ?? this.callsign,
        destination: destination ?? this.destination,
        shipType: shipType ?? this.shipType,
        error: error ?? this.error,
      );
}

/// Таблица навигационных статусов AIS
const _navStatusNames = {
  0: 'Underway (engine)',
  1: 'At anchor',
  2: 'Not under command',
  3: 'Restricted manoeuvrability',
  4: 'Constrained by draught',
  5: 'Moored',
  6: 'Aground',
  7: 'Engaged in fishing',
  8: 'Underway (sailing)',
  15: 'Undefined',
};

class AisDecoder {
  // ── 6-bit ASCII → биты ─────────────────────────────────────────────────────
  static int _charTo6Bit(int charCode) {
    int v = charCode - 48;
    if (v > 39) v -= 8;
    return v & 0x3F;
  }

  static List<int> _toBits(String payload) {
    final bits = <int>[];
    for (final ch in payload.codeUnits) {
      final v = _charTo6Bit(ch);
      for (int b = 5; b >= 0; b--) {
        bits.add((v >> b) & 1);
      }
    }
    return bits;
  }

  static int _getU(List<int> bits, int start, int len) {
    int r = 0;
    for (int i = 0; i < len; i++) {
      if (start + i >= bits.length) break;
      r = (r << 1) | bits[start + i];
    }
    return r;
  }

  static int _getS(List<int> bits, int start, int len) {
    if (start >= bits.length) return 0;
    final v = _getU(bits, start, len);
    return bits[start] == 1 ? v - (1 << len) : v;
  }

  // 6-bit ASCII текст (имена судов, позывные)
  static const _aisChars =
      '@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_ !"#\$%&\'()*+,-./0123456789:;<=>?';

  static String _getText(List<int> bits, int start, int len) {
    final buf = StringBuffer();
    for (int i = 0; i < len ~/ 6; i++) {
      final idx = _getU(bits, start + i * 6, 6);
      if (idx < _aisChars.length) buf.write(_aisChars[idx]);
    }
    return buf.toString().trimRight().replaceAll('@', '').trim();
  }

  // ── Основной метод декодирования ───────────────────────────────────────────
  static AisDecodeResult decode(String payload) {
    try {
      final bits = _toBits(payload);
      if (bits.length < 6) {
        return const AisDecodeResult(error: 'Payload too short');
      }

      final msgType = _getU(bits, 0, 6);
      final mmsi = _getU(bits, 8, 30).toString();

      switch (msgType) {
        case 1:
        case 2:
        case 3:
          return _decodePos123(bits, mmsi, msgType);
        case 5:
          return _decodeStatic5(bits, mmsi, msgType);
        case 18:
          return _decodePosB18(bits, mmsi, msgType);
        case 21:
          return _decodeAtoN21(bits, mmsi, msgType);
        case 24:
          return _decodeStatic24(bits, mmsi, msgType);
        default:
          return AisDecodeResult(mmsi: mmsi, msgType: msgType);
      }
    } catch (e) {
      return AisDecodeResult(error: e.toString().substring(0, 60));
    }
  }

  // Type 1/2/3 — Position Report Class A
  static AisDecodeResult _decodePos123(List<int> bits, String mmsi, int type) {
    final navStatusCode = _getU(bits, 38, 4);
    final rawSpeed = _getU(bits, 50, 10);
    final rawLon = _getS(bits, 61, 28);
    final rawLat = _getS(bits, 89, 27);
    final rawCourse = _getU(bits, 116, 12);
    final heading = _getU(bits, 128, 9);

    final speed = rawSpeed / 10.0;
    final lon = rawLon / 600000.0;
    final lat = rawLat / 600000.0;
    final course = rawCourse / 10.0;

    return AisDecodeResult(
      mmsi: mmsi,
      msgType: type,
      speedKn: rawSpeed < 1023 ? speed : null,
      lon: rawLon != 0x6791AC0 ? lon : null, // 181° = not available
      lat: rawLat != 0x3412140 ? lat : null, // 91° = not available
      course: rawCourse < 3600 ? course : null,
      trueHeading: heading < 360 ? heading : null,
      navStatus: _navStatusNames[navStatusCode],
    );
  }

  // Type 5 — Static and Voyage Related Data
  static AisDecodeResult _decodeStatic5(List<int> bits, String mmsi, int type) {
    final callsign = _getText(bits, 70, 42);
    final shipName = _getText(bits, 112, 120);
    final shipType = _getU(bits, 232, 8);
    final destination = _getText(bits, 302, 120);

    return AisDecodeResult(
      mmsi: mmsi,
      msgType: type,
      callsign: callsign.isNotEmpty ? callsign : null,
      shipName: shipName.isNotEmpty ? shipName : null,
      shipType: shipType,
      destination: destination.isNotEmpty ? destination : null,
    );
  }

  // Type 18 — Class B Position Report
  static AisDecodeResult _decodePosB18(List<int> bits, String mmsi, int type) {
    final rawSpeed = _getU(bits, 46, 10);
    final rawLon = _getS(bits, 57, 28);
    final rawLat = _getS(bits, 85, 27);
    final rawCourse = _getU(bits, 112, 12);
    final heading = _getU(bits, 124, 9);

    return AisDecodeResult(
      mmsi: mmsi,
      msgType: type,
      speedKn: rawSpeed < 1023 ? rawSpeed / 10.0 : null,
      lon: rawLon != 0x6791AC0 ? rawLon / 600000.0 : null,
      lat: rawLat != 0x3412140 ? rawLat / 600000.0 : null,
      course: rawCourse < 3600 ? rawCourse / 10.0 : null,
      trueHeading: heading < 360 ? heading : null,
    );
  }

  // Type 21 — Aid to Navigation
  static AisDecodeResult _decodeAtoN21(List<int> bits, String mmsi, int type) {
    final name = _getText(bits, 43, 120);
    final rawLon = _getS(bits, 164, 28);
    final rawLat = _getS(bits, 192, 27);

    return AisDecodeResult(
      mmsi: mmsi,
      msgType: type,
      shipName: name.isNotEmpty ? name : null,
      lon: rawLon != 0x6791AC0 ? rawLon / 600000.0 : null,
      lat: rawLat != 0x3412140 ? rawLat / 600000.0 : null,
    );
  }

  // Type 24 — Class B Static (part A = name, part B = callsign/type)
  static AisDecodeResult _decodeStatic24(List<int> bits, String mmsi, int type) {
    final partNum = _getU(bits, 38, 2);
    if (partNum == 0) {
      final name = _getText(bits, 40, 120);
      return AisDecodeResult(
        mmsi: mmsi,
        msgType: type,
        shipName: name.isNotEmpty ? name : null,
      );
    } else {
      final shipType = _getU(bits, 40, 8);
      final callsign = _getText(bits, 90, 42);
      return AisDecodeResult(
        mmsi: mmsi,
        msgType: type,
        shipType: shipType,
        callsign: callsign.isNotEmpty ? callsign : null,
      );
    }
  }
}
