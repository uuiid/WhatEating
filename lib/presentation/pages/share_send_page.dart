import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/repositories/share_repository.dart';
import '../../data/services/http_share_service.dart';
import '../../data/services/lan_address.dart';
import '../../domain/entities/share_payload.dart';
import '../controllers/providers.dart';
import '../controllers/selected_date.dart';
import '../controllers/week_start.dart';

enum _SharePreset { thisWeek, thisMonth, lastWeek, nextWeek, custom }

class ShareSendPage extends ConsumerStatefulWidget {
  const ShareSendPage({super.key});

  @override
  ConsumerState<ShareSendPage> createState() => _ShareSendPageState();
}

class _ShareSendPageState extends ConsumerState<ShareSendPage> {
  _SharePreset _preset = _SharePreset.thisWeek;
  DateTimeRange? _customRange;
  ShareServer? _server;
  ShareEndpoint? _endpoint;
  SharePayload? _payload;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  DateTime get _weekStart => ref.read(weekStartProvider);

  ShareRangeDates _rangeDates() {
    final selected = ref.read(selectedDateProvider);
    switch (_preset) {
      case _SharePreset.thisMonth:
        return ShareRangeDates.month(selected);
      case _SharePreset.lastWeek:
        return ShareRangeDates.week(_shift(_weekStart, -7));
      case _SharePreset.nextWeek:
        return ShareRangeDates.week(_shift(_weekStart, 7));
      case _SharePreset.custom:
        final range = _customRange;
        if (range == null) {
          return ShareRangeDates.week(_weekStart);
        }
        return ShareRangeDates.custom(range.start, range.end);
      case _SharePreset.thisWeek:
        return ShareRangeDates.week(_weekStart);
    }
  }

  static DateTime _shift(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final dates = _rangeDates();
    final initial =
        _customRange ??
        DateTimeRange(start: dates.start, end: dates.end);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 3),
      initialDateRange: initial,
      helpText: '选择分享的日期范围',
      saveText: '确定',
    );
    if (picked == null) return;
    setState(() {
      _customRange = picked;
      _preset = _SharePreset.custom;
      _endpoint = null;
      _payload = null;
    });
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _server?.close();
      final dates = _rangeDates();
      final payload = await ref
          .read(shareRepositoryProvider)
          .buildPayload(dates);
      final host = await detectLanAddress();
      if (host == null) {
        throw StateError('未找到局域网地址，请连接 Wi-Fi');
      }
      final server = await startShareServer(payload);
      if (!mounted) {
        await server.close();
        return;
      }
      setState(() {
        _server = server;
        _payload = payload;
        _endpoint = server.endpointFor(host);
      });
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _rangeLabel() {
    final dates = _rangeDates();
    final start = dates.start;
    final end = dates.end;
    if (_preset == _SharePreset.custom) {
      return '${start.year}/${start.month}/${start.day}'
          ' - ${end.year}/${end.month}/${end.day}';
    }
    return '${start.month}月${start.day}日 - ${end.month}月${end.day}日';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final endpoint = _endpoint;
    final payload = _payload;

    return Scaffold(
      appBar: AppBar(title: const Text('分享')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_SharePreset>(
            segments: const [
              ButtonSegment(value: _SharePreset.thisWeek, label: Text('本周')),
              ButtonSegment(value: _SharePreset.thisMonth, label: Text('本月')),
              ButtonSegment(value: _SharePreset.lastWeek, label: Text('上周')),
              ButtonSegment(value: _SharePreset.nextWeek, label: Text('下周')),
            ],
            selected: {_preset},
            showSelectedIcon: false,
            onSelectionChanged: (value) {
              setState(() {
                _preset = value.first;
                _endpoint = null;
                _payload = null;
              });
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickRange,
            icon: const Icon(Icons.date_range),
            label: Text(
              _preset == _SharePreset.custom
                  ? '自定义：${_rangeLabel()}'
                  : '选择日期范围…',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '将分享：${_rangeLabel()}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _start,
            icon: const Icon(Icons.qr_code),
            label: Text(_busy ? '正在准备…' : '生成二维码'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (endpoint != null && payload != null) ...[
            const SizedBox(height: 24),
            Center(
              child: QrImageView(
                data: buildShareUri(endpoint.host, endpoint.port),
                size: 240,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                endpoint.baseUrl,
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '共 ${payload.entries.length} 餐、${payload.dishes.length} 道菜',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '让对方在「接收分享」中扫码',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
