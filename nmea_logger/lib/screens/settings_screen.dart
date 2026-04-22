// lib/screens/settings_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings initial;
  const SettingsScreen({super.key, required this.initial});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portCtrl;
  late bool _logArpa;
  late bool _logAis;

  @override
  void initState() {
    super.initState();
    _hostCtrl = TextEditingController(text: widget.initial.host);
    _portCtrl = TextEditingController(text: widget.initial.port.toString());
    _logArpa = widget.initial.logArpa;
    _logAis = widget.initial.logAis;
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final port = int.tryParse(_portCtrl.text.trim()) ?? widget.initial.port;
    final host = _hostCtrl.text.trim();
    if (host.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите IP-адрес')),
      );
      return;
    }
    Navigator.of(context).pop(
      AppSettings(
        host: host,
        port: port,
        logArpa: _logArpa,
        logAis: _logAis,
        printTerminal: widget.initial.printTerminal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFF0A1628);
    const card = Color(0xFF0D1F3C);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        foregroundColor: Colors.white,
        title: const Text('Настройки'),
        actions: [
          TextButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check, color: Colors.greenAccent),
            label: const Text('Сохранить', style: TextStyle(color: Colors.greenAccent)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Подключение ──────────────────────────────────────────────────────
          _sectionHeader('Подключение TCP/IP'),
          _card([
            _textField(
              label: 'IP-адрес CTR / мультиплексора',
              hint: '192.168.1.100',
              ctrl: _hostCtrl,
              keyboard: TextInputType.number,
              icon: Icons.router,
            ),
            const Divider(color: Colors.white12, height: 1),
            _textField(
              label: 'TCP-порт',
              hint: '10110',
              ctrl: _portCtrl,
              keyboard: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              icon: Icons.lan,
            ),
          ]),
          const SizedBox(height: 8),
          _infoBox(
            '💡 Стандартные порты NMEA: 10110\n'
            'Также часто используются: 2000, 4001, 4002\n'
            'Уточните в документации на CTR / Kontek KSN55-C',
          ),

          const SizedBox(height: 20),

          // ── Что логировать ───────────────────────────────────────────────────
          _sectionHeader('Что логировать'),
          _card([
            _switchTile(
              icon: Icons.radar,
              iconColor: const Color(0xFFFF6B00),
              title: 'ARPA цели (TTM)',
              subtitle: 'Цели радара: пеленг, дистанция, CPA/TCPA',
              value: _logArpa,
              onChanged: (v) => setState(() => _logArpa = v),
            ),
            const Divider(color: Colors.white12, height: 1),
            _switchTile(
              icon: Icons.directions_boat,
              iconColor: const Color(0xFF00A8E8),
              title: 'AIS цели (AIVDM/AIVDO)',
              subtitle: 'Суда AIS: MMSI, позиция, скорость, курс',
              value: _logAis,
              onChanged: (v) => setState(() => _logAis = v),
            ),
          ]),

          const SizedBox(height: 20),

          // ── О логе ──────────────────────────────────────────────────────────
          _sectionHeader('Формат лога'),
          _infoBox(
            '📂 Лог-файл (CSV) сохраняется в:\n'
            '/Android/data/com.example.nmea_target_logger/files/NMEA_Logs/\n\n'
            'Файл можно открыть через «Файлы» → передать на ПК или\n'
            'открыть в Google Таблицах / Excel.',
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: Colors.blueAccent.shade100,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
      );

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0D1F3C),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(children: children),
      );

  Widget _textField({
    required String label,
    required String hint,
    required TextEditingController ctrl,
    required IconData icon,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white38, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  const SizedBox(height: 4),
                  TextField(
                    controller: ctrl,
                    keyboardType: keyboard,
                    inputFormatters: inputFormatters,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: const TextStyle(color: Colors.white24),
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _switchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      SwitchListTile(
        secondary: Icon(icon, color: iconColor),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        value: value,
        activeColor: Colors.greenAccent,
        onChanged: onChanged,
      );

  Widget _infoBox(String text) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.blueGrey.shade900,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.blueGrey.shade700),
        ),
        child: Text(text,
            style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.6)),
      );
}
