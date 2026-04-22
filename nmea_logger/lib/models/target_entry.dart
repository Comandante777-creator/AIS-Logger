// lib/models/target_entry.dart

enum TargetType { ais, arpa }

class TargetEntry {
  final DateTime timestampUtc;
  final TargetType type;

  // ── ARPA / TTM ──────────────────────────────────────────────────────────────
  final String? targetNum;
  final double? distanceNm;
  final double? bearingDeg;
  final String? bearingRef; // T = true, R = relative
  final double? speedKn;
  final double? courseDeg;
  final String? courseRef;
  final double? cpaNm;
  final double? tcpaMin;
  final String? targetName;
  final String? arpaStatus; // T=tracked, Q=acquiring, L=lost

  // ── AIS / AIVDM ─────────────────────────────────────────────────────────────
  final String? mmsi;
  final int? msgType;
  final double? lat;
  final double? lon;
  final double? aisSpeedKn;
  final double? aisCourse;
  final int? trueHeading;
  final String? navStatus;
  final String? shipName;
  final String? callsign;
  final String? destination;
  final int? shipType;
  final String? aisError;

  const TargetEntry({
    required this.timestampUtc,
    required this.type,
    // ARPA
    this.targetNum,
    this.distanceNm,
    this.bearingDeg,
    this.bearingRef,
    this.speedKn,
    this.courseDeg,
    this.courseRef,
    this.cpaNm,
    this.tcpaMin,
    this.targetName,
    this.arpaStatus,
    // AIS
    this.mmsi,
    this.msgType,
    this.lat,
    this.lon,
    this.aisSpeedKn,
    this.aisCourse,
    this.trueHeading,
    this.navStatus,
    this.shipName,
    this.callsign,
    this.destination,
    this.shipType,
    this.aisError,
  });

  // ── Отображаемое имя цели ───────────────────────────────────────────────────
  String get displayName {
    if (type == TargetType.arpa) {
      return (targetName != null && targetName!.isNotEmpty)
          ? targetName!
          : 'TGT-${targetNum ?? '?'}';
    }
    if (shipName != null && shipName!.isNotEmpty) return shipName!;
    if (mmsi != null && mmsi!.isNotEmpty) return 'MMSI: $mmsi';
    return 'AIS-?';
  }

  // ── Короткая строка состояния ───────────────────────────────────────────────
  String get statusLine {
    if (type == TargetType.arpa) {
      final dist = distanceNm?.toStringAsFixed(1) ?? '?';
      final brg = bearingDeg?.toStringAsFixed(0) ?? '?';
      final spd = speedKn?.toStringAsFixed(1) ?? '?';
      return '$dist nm / $brg°${bearingRef ?? ''} / $spd kn';
    }
    if (lat != null && lon != null) {
      final latStr = '${lat!.abs().toStringAsFixed(4)}°${lat! >= 0 ? 'N' : 'S'}';
      final lonStr = '${lon!.abs().toStringAsFixed(4)}°${lon! >= 0 ? 'E' : 'W'}';
      return '$latStr  $lonStr';
    }
    return msgType != null ? 'AIS Type $msgType' : '—';
  }

  // ── CSV-строка ──────────────────────────────────────────────────────────────
  static String csvHeader() => [
        'timestamp_utc',
        'sentence_type',
        'target_num',
        'distance_nm',
        'bearing_deg',
        'bearing_ref',
        'speed_kn',
        'course_deg',
        'course_ref',
        'cpa_nm',
        'tcpa_min',
        'target_name',
        'arpa_status',
        'mmsi',
        'msg_type',
        'lat',
        'lon',
        'ais_speed_kn',
        'ais_course_deg',
        'true_heading',
        'nav_status',
        'ship_name',
        'callsign',
        'destination',
        'ship_type',
        'ais_error',
      ].join(',');

  String toCsv() {
    String q(dynamic v) {
      if (v == null) return '';
      final s = v.toString();
      if (s.contains(',') || s.contains('"') || s.contains('\n')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    return [
      q(timestampUtc.toIso8601String()),
      q(type == TargetType.arpa ? 'ARPA_TTM' : 'AIS_AIVDM'),
      q(targetNum),
      q(distanceNm?.toStringAsFixed(3)),
      q(bearingDeg?.toStringAsFixed(1)),
      q(bearingRef),
      q(speedKn?.toStringAsFixed(2)),
      q(courseDeg?.toStringAsFixed(1)),
      q(courseRef),
      q(cpaNm?.toStringAsFixed(3)),
      q(tcpaMin?.toStringAsFixed(2)),
      q(targetName),
      q(arpaStatus),
      q(mmsi),
      q(msgType),
      q(lat?.toStringAsFixed(6)),
      q(lon?.toStringAsFixed(6)),
      q(aisSpeedKn?.toStringAsFixed(2)),
      q(aisCourse?.toStringAsFixed(1)),
      q(trueHeading),
      q(navStatus),
      q(shipName),
      q(callsign),
      q(destination),
      q(shipType),
      q(aisError),
    ].join(',');
  }
}
