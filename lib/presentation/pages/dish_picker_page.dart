import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/text_similarity.dart';
import '../../domain/entities/dish.dart';
import '../controllers/providers.dart';

class DishPickerPage extends ConsumerStatefulWidget {
  const DishPickerPage({super.key});

  @override
  ConsumerState<DishPickerPage> createState() => _DishPickerPageState();
}

class _DishPickerPageState extends ConsumerState<DishPickerPage> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _controller.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _createAndReturn() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) return;
    final normalized = normalizeDishName(raw);
    final nav = Navigator.of(context);
    final repo = ref.read(dishRepositoryProvider);
    final existing = await repo.findByNormalizedName(normalized);
    final dish =
        existing ??
        await repo.save(
          Dish(
            id: normalized,
            name: raw,
            normalizedName: normalized,
            createdAt: DateTime.now(),
          ),
        );
    ref.invalidate(allDishesProvider);
    nav.pop(dish);
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text;
    debugPrint('PICKER build query="$query"');
    final matches =
        ref.watch(similarDishesProvider(query)).value ?? const <Dish>[];

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入菜名，可从历史中智能匹配',
            border: InputBorder.none,
          ),
          onSubmitted: (_) => _createAndReturn(),
        ),
        actions: [
          TextButton(onPressed: _createAndReturn, child: const Text('确定')),
        ],
      ),
      body: ListView(
        children: [
          for (final dish in matches)
            ListTile(
              title: Text(dish.name),
              subtitle: dish.recipe.isEmpty
                  ? null
                  : Text(dish.recipe, maxLines: 1),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).pop(dish),
            ),
        ],
      ),
    );
  }
}
