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

class ShareSendPage extends ConsumerStatefulWidget {
  const ShareSendPage({super.key});

  @override
  ConsumerState<ShareSendPage> createState() => _ShareSendPageState();
}

class _ShareSendPageState extends ConsumerState<ShareSendPage> {
  ShareRange _range = ShareRange.week;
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

  ShareRangeDates _rangeDates() {
    final selected = ref.read(selectedDateProvider);
    if (_range == ShareRange.month) {
      return ShareRangeDates.month(selected);
    }
    return ShareRangeDates.week(ref.read(weekStartProvider));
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
          SegmentedButton<ShareRange>(
            segments: const [
              ButtonSegment(value: ShareRange.week, label: Text('本周')),
              ButtonSegment(value: ShareRange.month, label: Text('本月')),
            ],
            selected: {_range},
            onSelectionChanged: (value) {
              setState(() {
                _range = value.first;
                _endpoint = null;
                _payload = null;
              });
            },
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
