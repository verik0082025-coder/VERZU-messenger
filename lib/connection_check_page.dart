import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';

const _background = Color(0xFF09090D);
const _panel = Color(0xFF14141C);
const _violet = Color(0xFF9B75FF);
const _muted = Color(0xFF9693A5);
const _green = Color(0xFF69D7A0);
const _red = Color(0xFFFF7777);
const _orange = Color(0xFFFFC46B);

class ConnectionCheckPage extends StatefulWidget {
  const ConnectionCheckPage({super.key});

  @override
  State<ConnectionCheckPage> createState() => _ConnectionCheckPageState();
}

class _ConnectionCheckPageState extends State<ConnectionCheckPage> {
  final List<_ProbeResult> _results = [];
  bool _running = false;
  DateTime? _lastChecked;

  Future<void> _runChecks() async {
    if (_running) return;
    setState(() {
      _running = true;
      _results.clear();
      _lastChecked = null;
    });

    final host = Uri.parse(supabaseUrl).host;
    await _checkDns(host);
    await _checkTcp(host);
    await _checkSupabaseHealth();

    if (!mounted) return;
    setState(() {
      _running = false;
      _lastChecked = DateTime.now();
    });
  }

  Future<void> _checkDns(String host) async {
    final timer = Stopwatch()..start();
    try {
      final addresses = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 10));
      timer.stop();
      final uniqueAddresses = addresses.map((address) => address.address).toSet();
      _append(_ProbeResult(
        title: 'DNS — поиск адреса',
        details: uniqueAddresses.isEmpty
            ? 'Домен не вернул IP-адрес.'
            : uniqueAddresses.join(', '),
        duration: timer.elapsed,
        status: _ProbeStatus.success,
      ));
    } catch (error) {
      timer.stop();
      _append(_ProbeResult(
        title: 'DNS — поиск адреса',
        details: _safeError(error),
        duration: timer.elapsed,
        status: _ProbeStatus.failure,
      ));
    }
  }

  Future<void> _checkTcp(String host) async {
    final timer = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(
        host,
        443,
        timeout: const Duration(seconds: 10),
      );
      timer.stop();
      _append(_ProbeResult(
        title: 'TCP — соединение с портом 443',
        details: 'Соединение установлено.',
        duration: timer.elapsed,
        status: _ProbeStatus.success,
      ));
    } catch (error) {
      timer.stop();
      _append(_ProbeResult(
        title: 'TCP — соединение с портом 443',
        details: _safeError(error),
        duration: timer.elapsed,
        status: _ProbeStatus.failure,
      ));
    } finally {
      socket?.destroy();
    }
  }

  Future<void> _checkSupabaseHealth() async {
    final timer = Stopwatch()..start();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client
          .getUrl(Uri.parse('$supabaseUrl/auth/v1/health'))
          .timeout(const Duration(seconds: 12));
      request.headers.set('apikey', supabasePublishableKey);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response =
          await request.close().timeout(const Duration(seconds: 15));
      await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 5));
      timer.stop();

      final status = response.statusCode;
      final isHealthy = status == HttpStatus.ok;
      final details = switch (status) {
        HttpStatus.ok => 'Supabase Auth отвечает. HTTP 200.',
        HttpStatus.unauthorized =>
          'Сервер доступен, но отклонил ключ приложения (HTTP 401).',
        HttpStatus.forbidden =>
          'Сервер доступен, но запретил запрос (HTTP 403).',
        >= 500 =>
          'Сервер доступен, но вернул ошибку HTTP $status.',
        _ => 'Сервер доступен. Ответ HTTP $status.',
      };
      _append(_ProbeResult(
        title: 'HTTPS — проверка Supabase',
        details: details,
        duration: timer.elapsed,
        status: isHealthy ? _ProbeStatus.success : _ProbeStatus.warning,
      ));
    } catch (error) {
      timer.stop();
      _append(_ProbeResult(
        title: 'HTTPS — проверка Supabase',
        details: _safeError(error),
        duration: timer.elapsed,
        status: _ProbeStatus.failure,
      ));
    } finally {
      client.close(force: true);
    }
  }

  void _append(_ProbeResult result) {
    if (!mounted) return;
    setState(() => _results.add(result));
  }

  String _safeError(Object error) {
    if (error is TimeoutException) return 'Превышено время ожидания.';
    if (error is SocketException) {
      return error.osError?.message ?? 'Сеть не установила соединение.';
    }
    if (error is HandshakeException) {
      return 'Не удалось установить защищённое HTTPS-соединение.';
    }
    return error.runtimeType.toString();
  }

  String _formatDuration(Duration duration) {
    if (duration.inMilliseconds < 1000) {
      return '${duration.inMilliseconds} мс';
    }
    return '${(duration.inMilliseconds / 1000).toStringAsFixed(1)} с';
  }

  String _buildReport() {
    final checkedAt = _lastChecked?.toIso8601String() ?? 'проверка не завершена';
    final lines = <String>[
      'VERZU — диагностика подключения',
      'Время: $checkedAt',
      'Адрес сервиса: ${Uri.parse(supabaseUrl).host}',
      'Режим: проверять при выключенном VPN',
      '',
    ];
    for (final result in _results) {
      final status = switch (result.status) {
        _ProbeStatus.success => 'OK',
        _ProbeStatus.warning => 'ПРЕДУПРЕЖДЕНИЕ',
        _ProbeStatus.failure => 'ОШИБКА',
      };
      lines.add('${result.title}: $status, ${_formatDuration(result.duration)}');
      lines.add(result.details);
    }
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final allPassed = _results.length == 3 &&
        _results.every((result) => result.status == _ProbeStatus.success);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Проверка соединения'),
        backgroundColor: _panel,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _violet.withValues(alpha: .2)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Проверяем VERZU без VPN',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                SizedBox(height: 8),
                Text(
                  'Отключи VPN и запусти тест на мобильном интернете или Wi-Fi. '
                  'Попроси друга в ЕАО сделать то же самое. Отчёт не содержит '
                  'пароль или ключ приложения.',
                  style: TextStyle(color: _muted, height: 1.4, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final result in _results) ...[
            _ProbeCard(result: result, duration: _formatDuration(result.duration)),
            const SizedBox(height: 9),
          ],
          if (_running) ...[
            const SizedBox(height: 6),
            const Center(child: CircularProgressIndicator(color: _violet)),
            const SizedBox(height: 8),
            const Center(
              child: Text('Проверяем сеть…',
                  style: TextStyle(color: _muted, fontSize: 12)),
            ),
          ],
          if (!_running && _lastChecked != null) ...[
            const SizedBox(height: 8),
            Text(
              allPassed
                  ? 'Все проверки прошли. Supabase доступен из этой сети.'
                  : 'Проверка завершена. Скопируй отчёт — по нему будет видно, где сбой.',
              style: TextStyle(
                color: allPassed ? _green : _orange,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Clipboard.setData(
                ClipboardData(text: _buildReport()),
              ),
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Скопировать отчёт'),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _running ? null : _runChecks,
            style: FilledButton.styleFrom(
              backgroundColor: _violet,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            icon: const Icon(Icons.network_check_rounded),
            label: Text(_running ? 'Проверка…' : 'Запустить проверку'),
          ),
        ],
      ),
    );
  }
}

enum _ProbeStatus { success, warning, failure }

class _ProbeResult {
  const _ProbeResult({
    required this.title,
    required this.details,
    required this.duration,
    required this.status,
  });

  final String title;
  final String details;
  final Duration duration;
  final _ProbeStatus status;
}

class _ProbeCard extends StatelessWidget {
  const _ProbeCard({required this.result, required this.duration});

  final _ProbeResult result;
  final String duration;

  @override
  Widget build(BuildContext context) {
    final color = switch (result.status) {
      _ProbeStatus.success => _green,
      _ProbeStatus.warning => _orange,
      _ProbeStatus.failure => _red,
    };
    final icon = switch (result.status) {
      _ProbeStatus.success => Icons.check_circle_rounded,
      _ProbeStatus.warning => Icons.warning_rounded,
      _ProbeStatus.failure => Icons.error_rounded,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(result.details,
                    style: const TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(duration, style: TextStyle(color: color, fontSize: 11)),
        ],
      ),
    );
  }
}
