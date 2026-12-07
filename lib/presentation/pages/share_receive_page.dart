import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/share_repository.dart';
import '../../data/services/http_share_service.dart';
import '../../domain/entities/share_payload.dart';
import '../controllers/providers.dart';

class ShareReceivePage extends ConsumerStatefulWidget {
  const ShareReceivePage({super.key, required this.endpoint});

  final ShareEndpoint endpoint;

  @override
  ConsumerState<ShareReceivePage> createState() => _ShareReceivePageState();
}

class _ShareReceivePageState extends ConsumerState<ShareReceivePage> {
  ShareMergePlan? _plan;
  Set<String> _excluded = {};
  String? _error;
  bool _busy = true;
  bool _applied = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payload = await ShareClient(widget.endpoint).fetchPayload();
      final plan = await ref.read(shareRepositoryProvider).prepareMerge(
        payload,
        excludedSlots: _excluded,
      );
      if (!mounted) return;
      setState(() => _plan = plan);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggle(String key, bool include) async {
    final next = {..._excluded};
    if (include) {
      next.remove(key);
    } else {
      next.add(key);
    }
    _excluded = next;
    await _load();
  }

  Future<void> _apply() async {
    final plan = _plan;
    if (plan == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(shareRepositoryProvider).applyMerge(plan);
      ref.read(mealPlanRevisionProvider.notifier).bump();
      ref.invalidate(todayPlanProvider);
      ref.invalidate(allDishesProvider);
      if (!mounted) return;
      setState(() => _applied = true);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = _plan;

    return Scaffold(
      appBar: AppBar(title: const Text('接收分享')),
      body: _busy && plan == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                if (_applied)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        const Text('已导入'),
                      ],
                    ),
                  ),
                if (plan != null) ...[
                  Text(
                    '将导入 ${plan.result.entries.length} 个餐次',
                    style: theme.textTheme.titleSmall,
                  ),
                  if (plan.result.conflicts.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      '以下 ${plan.result.conflicts.length} 个餐次本地已有安排，'
                      '默认覆盖，取消勾选则保留本地：',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    for (final conflict in plan.result.conflicts)
                      CheckboxListTile(
                        value: !_excluded.contains(conflict.key),
                        onChanged: (value) =>
                            _toggle(conflict.key, value ?? false),
                        title: Text(
                          '${conflict.date.month}/${conflict.date.day} '
                          '${conflict.mealType.label}',
                        ),
                        subtitle: Text(
                          '本地：${conflict.localDishName} → '
                          '来源：${conflict.incomingDishName}',
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                      ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy || _applied ? null : _apply,
                    child: const Text('导入'),
                  ),
                ],
              ],
            ),
    );
  }
}
