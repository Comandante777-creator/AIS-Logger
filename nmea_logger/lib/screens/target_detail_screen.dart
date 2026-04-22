// lib/screens/target_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/target_entry.dart';

class TargetDetailScreen extends StatelessWidget {
  final TargetEntry entry;
  const TargetDetailScreen({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final ts = DateFormat('yyyy-MM-dd  HH:mm:ss').format(entry.timestampUtc.toLocal());
    final isArpa = entry.type == TargetType.arpa;

    return Scaffold(
      backgroundColor: const Color(0xFF0A1628),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1F3C),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            _typeChip(isArpa),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                entry.displayName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _section('Общие', [
              _row('Время (UTC)', ts),
              _row('Тип', isArpa ? 'ARPA / TTM' : 'AIS / AIVDM'),
            ]),
            const SizedBox(height: 16),
            if (isArpa) ...[
              _section('Данные ARPA', [
                _row('Номер цели', entry.targetNum),
                _row('Имя', entry.targetName),
                _row('Дистанция', _fmt(entry.distanceNm, ' NM')),
                _row('Пеленг', _fmt(entry.bearingDeg, '° ${entry.bearingRef ?? ''}')),
                _row('Скорость', _fmt(entry.speedKn, ' уз')),
                _row('Курс', _fmt(entry.courseDeg, '° ${entry.courseRef ?? ''}')),
                _row('CPA', _fmt(entry.cpaNm, ' NM')),
                _row('TCPA', _fmt(entry.tcpaMin, ' мин')),
                _row('Статус', _arpaStatus(entry.arpaStatus)),
              ]),
            ] else ...[
              _section('Идентификация', [
                _row('MMSI', entry.mmsi),
                _row('Название', entry.shipName),
                _row('Позывной', entry.callsign),
                _row('Тип судна', entry.shipType?.toString()),
                _row('Назначение', entry.destination),
                _row('Тип AIS-сообщ.', entry.msgType?.toString()),
              ]),
              const SizedBox(height: 16),
              _section('Позиция и движение', [
                _row('Широта', _latStr(entry.lat)),
                _row('Долгота', _lonStr(entry.lon)),
                _row('Скорость', _fmt(entry.aisSpeedKn, ' уз')),
                _row('Курс', _fmt(entry.aisCourse, '°')),
                _row('Истинный курс', entry.trueHeading != null ? '${entry.trueHeading}°' : null),
                _row('Нав. статус', entry.navStatus),
              ]),
              if (entry.aisError != null) ...[
                const SizedBox(height: 16),
                _section('Диагностика', [
                  _row('Ошибка декод.', entry.aisError, isError: true),
                ]),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _typeChip(bool isArpa) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isArpa ? const Color(0xFFFF6B00) : const Color(0xFF00A8E8),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        isArpa ? 'ARPA' : 'AIS',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> rows) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0D1F3C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Text(
              title,
              style: TextStyle(
                color: Colors.blueAccent.shade100,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const Divider(height: 1, color: Colors.white12),
          ...rows,
        ],
      ),
    );
  }

  Widget _row(String label, String? value, {bool isError = false}) {
    final displayValue = (value == null || value.isEmpty) ? '—' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              displayValue,
              style: TextStyle(
                color: isError ? Colors.redAccent : Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _fmt(double? v, String suffix) =>
      v == null ? null : '${v.toStringAsFixed(2)}$suffix';

  String? _latStr(double? v) {
    if (v == null) return null;
    return '${v.abs().toStringAsFixed(5)}° ${v >= 0 ? 'N' : 'S'}';
  }

  String? _lonStr(double? v) {
    if (v == null) return null;
    return '${v.abs().toStringAsFixed(5)}° ${v >= 0 ? 'E' : 'W'}';
  }

  String? _arpaStatus(String? s) {
    switch (s) {
      case 'T':
        return 'T — Tracking (сопровождение)';
      case 'Q':
        return 'Q — Acquiring (захват)';
      case 'L':
        return 'L — Lost (потеряна)';
      default:
        return s;
    }
  }
}
