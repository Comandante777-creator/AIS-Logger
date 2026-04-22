// lib/screens/home_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/target_entry.dart';
import '../services/nmea_service.dart';
import '../services/settings_service.dart';
import 'settings_screen.dart';
import 'target_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final _settingsService = SettingsService();
  late NmeaService _nmea;
  late AppSettings _settings;

  late TabController _tabController;

  // Кэш целей: key = идентификатор (MMSI или "ARPA-N")
  final Map<String, TargetEntry> _targets = {};
  final List<String> _logLines = [];
  NmeaStats _stats = const NmeaStats();

  bool _connected = false;
  bool _loading = true;

  final List<StreamSubscription> _subs = [];

  // ── Инициализация ──────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _init();
  }

  Future<void> _init() async {
    _settings = await _settingsService.load();
    _nmea = NmeaService(_settings);
    _subscribe();
    setState(() => _loading = false);
  }

  void _subscribe() {
    _subs.add(_nmea.targets.listen(_onTarget));
    _subs.add(_nmea.connectionState.listen(_onConnState));
    _subs.add(_nmea.stats.listen(_onStats));
    _subs.add(_nmea.logLines.listen(_onLog));
  }

  void _onTarget(TargetEntry e) {
    final key = e.type == TargetType.ais
        ? 'AIS-${e.mmsi ?? e.hashCode}'
        : 'ARPA-${e.targetNum ?? e.hashCode}';
    setState(() => _targets[key] = e);
  }

  void _onConnState(ConnectionState s) {
    setState(() => _connected = s == ConnectionState.connected);
  }

  void _onStats(NmeaStats s) => setState(() => _stats = s);

  void _onLog(String line) {
    setState(() {
      _logLines.add(line);
      if (_logLines.length > 200) _logLines.removeAt(0);
    });
  }

  // ── Подключение / отключение ───────────────────────────────────────────────
  void _toggleConnect() {
    if (_connected || _nmea.state == ConnectionState.connecting) {
      _nmea.disconnect();
    } else {
      _nmea.connect();
    }
  }

  // ── Настройки ──────────────────────────────────────────────────────────────
  Future<void> _openSettings() async {
    final result = await Navigator.push<AppSettings>(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(initial: _settings)),
    );
    if (result != null) {
      _settings = result;
      await _settingsService.save(result);
      _nmea.updateSettings(result);
    }
  }

  // ── Очистка таблицы ────────────────────────────────────────────────────────
  void _clearTargets() {
    setState(() => _targets.clear());
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _nmea.dispose();
    _tabController.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0A1628),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final allTargets = _targets.values.toList().reversed.toList();
    final aisTargets = allTargets.where((e) => e.type == TargetType.ais).toList();
    final arpaTargets = allTargets.where((e) => e.type == TargetType.arpa).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0A1628),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D1F3C),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            _connDot(),
            const SizedBox(width: 8),
            const Text('NMEA Logger', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Очистить таблицу',
            onPressed: _clearTargets,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Настройки',
            onPressed: _openSettings,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blueAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          tabs: [
            Tab(text: 'Все (${allTargets.length})'),
            Tab(text: 'AIS (${aisTargets.length})'),
            Tab(text: 'ARPA (${arpaTargets.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          _statusBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTargetList(allTargets),
                _buildTargetList(aisTargets),
                _buildTargetList(arpaTargets),
              ],
            ),
          ),
          _statsBar(),
          _logConsole(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _toggleConnect,
        backgroundColor: _connected
            ? Colors.red.shade700
            : const Color(0xFF0D5C2E),
        icon: Icon(_connected ? Icons.stop : Icons.play_arrow),
        label: Text(
          _connected
              ? 'Остановить'
              : _nmea.state == ConnectionState.connecting
                  ? 'Подключение…'
                  : 'Запустить',
        ),
      ),
    );
  }

  // ── Индикатор соединения ────────────────────────────────────────────────────
  Widget _connDot() {
    Color color;
    switch (_nmea.state) {
      case ConnectionState.connected:
        color = Colors.greenAccent;
      case ConnectionState.connecting:
        color = Colors.orange;
      case ConnectionState.error:
        color = Colors.red;
      case ConnectionState.disconnected:
        color = Colors.white30;
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  // ── Строка состояния ────────────────────────────────────────────────────────
  Widget _statusBar() {
    final state = _nmea.state;
    String label;
    Color bg;
    switch (state) {
      case ConnectionState.connected:
        label = 'Подключено: ${_settings.host}:${_settings.port}';
        bg = const Color(0xFF0D3D1A);
      case ConnectionState.connecting:
        label = 'Подключение к ${_settings.host}:${_settings.port}…';
        bg = const Color(0xFF3D2A00);
      case ConnectionState.error:
        label = 'Ошибка соединения — повтор…';
        bg = const Color(0xFF3D0000);
      case ConnectionState.disconnected:
        label = 'Нажмите «Запустить» для подключения';
        bg = const Color(0xFF1A1A2E);
    }
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.lan, size: 13, color: Colors.white54),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  // ── Список целей ────────────────────────────────────────────────────────────
  Widget _buildTargetList(List<TargetEntry> entries) {
    if (entries.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.radar, size: 60, color: Colors.white12),
            SizedBox(height: 12),
            Text('Цели не получены',
                style: TextStyle(color: Colors.white30, fontSize: 16)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        color: Colors.white10,
        indent: 56,
      ),
      itemBuilder: (ctx, i) => _targetTile(ctx, entries[i]),
    );
  }

  Widget _targetTile(BuildContext ctx, TargetEntry e) {
    final isArpa = e.type == TargetType.arpa;
    final ts = DateFormat('HH:mm:ss').format(e.timestampUtc.toLocal());

    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: isArpa
              ? const Color(0xFFFF6B00).withOpacity(0.2)
              : const Color(0xFF00A8E8).withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(
          isArpa ? Icons.radar : Icons.directions_boat,
          color: isArpa ? const Color(0xFFFF6B00) : const Color(0xFF00A8E8),
          size: 20,
        ),
      ),
      title: Text(
        e.displayName,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        e.statusLine,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 12,
          fontFamily: 'monospace',
        ),
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(ts,
              style: const TextStyle(color: Colors.white30, fontSize: 11)),
          const SizedBox(height: 4),
          _typeLabel(e.type),
        ],
      ),
      onTap: () => Navigator.push(
        ctx,
        MaterialPageRoute(builder: (_) => TargetDetailScreen(entry: e)),
      ),
    );
  }

  Widget _typeLabel(TargetType t) {
    final isArpa = t == TargetType.arpa;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isArpa
            ? const Color(0xFFFF6B00).withOpacity(0.25)
            : const Color(0xFF00A8E8).withOpacity(0.25),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        isArpa ? 'ARPA' : 'AIS',
        style: TextStyle(
          color: isArpa ? const Color(0xFFFF6B00) : const Color(0xFF00A8E8),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // ── Статистика ──────────────────────────────────────────────────────────────
  Widget _statsBar() {
    return Container(
      color: const Color(0xFF0D1F3C),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          _statCell('AIS', _stats.aisCount, const Color(0xFF00A8E8)),
          _divider(),
          _statCell('ARPA', _stats.arpaCount, const Color(0xFFFF6B00)),
          _divider(),
          _statCell('Строк', _stats.totalLines, Colors.white54),
          const Spacer(),
          if (_stats.logPath.isNotEmpty)
            const Icon(Icons.save_alt, size: 14, color: Colors.white30),
        ],
      ),
    );
  }

  Widget _statCell(String label, int value, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ',
              style: const TextStyle(color: Colors.white38, fontSize: 11)),
          Text('$value',
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      );

  Widget _divider() => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Text('|', style: TextStyle(color: Colors.white12)),
      );

  // ── Консоль лога ────────────────────────────────────────────────────────────
  Widget _logConsole() {
    return Container(
      color: Colors.black,
      height: 90,
      child: _logLines.isEmpty
          ? const Center(
              child: Text('Лог пуст',
                  style: TextStyle(color: Colors.white24, fontSize: 11)))
          : ListView.builder(
              reverse: true,
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemCount: _logLines.length,
              itemBuilder: (_, i) {
                final line = _logLines[_logLines.length - 1 - i];
                return Text(
                  line,
                  style: TextStyle(
                    color: line.contains('Ошибка') || line.contains('ERR')
                        ? Colors.redAccent
                        : Colors.green.shade300,
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                );
              },
            ),
    );
  }
}
