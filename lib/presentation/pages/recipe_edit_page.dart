import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../controllers/providers.dart';

class RecipeEditPage extends ConsumerStatefulWidget {
  const RecipeEditPage({super.key, required this.dish});

  final Dish dish;

  @override
  ConsumerState<RecipeEditPage> createState() => _RecipeEditPageState();
}

class _IngredientRow {
  _IngredientRow({
    required this.nameController,
    required this.amountController,
    this.ingredient,
  });

  final TextEditingController nameController;
  final TextEditingController amountController;
  Ingredient? ingredient;
}

class _RecipeEditPageState extends ConsumerState<RecipeEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _recipe;
  late final List<_IngredientRow> _rows;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.dish.name);
    _recipe = TextEditingController(text: widget.dish.recipe);
    _rows = [
      for (final item in widget.dish.ingredients)
        _IngredientRow(
          nameController: TextEditingController(text: item.ingredient.name),
          amountController: TextEditingController(text: item.amount),
          ingredient: item.ingredient,
        ),
    ];
    if (_rows.isEmpty) _addRow();
  }

  void _addRow() {
    _rows.add(
      _IngredientRow(
        nameController: TextEditingController(),
        amountController: TextEditingController(),
      ),
    );
  }

  void _removeRow(int index) {
    final row = _rows.removeAt(index);
    row.nameController.dispose();
    row.amountController.dispose();
    if (_rows.isEmpty) _addRow();
    setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _recipe.dispose();
    for (final row in _rows) {
      row.nameController.dispose();
      row.amountController.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(dishRepositoryProvider);
      final items = <DishIngredient>[];
      for (final row in _rows) {
        final name = row.nameController.text.trim();
        if (name.isEmpty) continue;
        final ingredient =
            row.ingredient ??
            await repo.ensureIngredient(name);
        items.add(
          DishIngredient(
            ingredient: ingredient,
            amount: row.amountController.text.trim(),
          ),
        );
      }
      final updated = widget.dish.copyWith(
        name: _name.text.trim().isEmpty ? widget.dish.name : _name.text.trim(),
        ingredients: items,
        recipe: _recipe.text,
      );
      await repo.save(updated);
      ref.invalidate(allDishesProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存失败：$error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dish.name),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '保存中…' : '保存'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: '菜名',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text('材料', style: theme.textTheme.titleSmall),
              ),
              TextButton.icon(
                onPressed: () => setState(_addRow),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('添加'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < _rows.length; i++)
            _IngredientRowEditor(
              key: ObjectKey(_rows[i]),
              row: _rows[i],
              onChanged: () => setState(() {}),
              onRemove: () => _removeRow(i),
            ),
          const SizedBox(height: 20),
          Text('制作方法', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          TextField(
            controller: _recipe,
            minLines: 6,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              hintText: '记录做法步骤',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }
}

class _IngredientRowEditor extends ConsumerWidget {
  const _IngredientRowEditor({
    super.key,
    required this.row,
    required this.onChanged,
    required this.onRemove,
  });

  final _IngredientRow row;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = row.nameController.text;
    final suggestions = query.trim().isEmpty
        ? const <Ingredient>[]
        : (ref.watch(ingredientSuggestionsProvider(query)).value ??
              const <Ingredient>[]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: row.nameController,
                  decoration: const InputDecoration(
                    labelText: '材料',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    row.ingredient = null;
                    for (final item in suggestions) {
                      if (item.name == value) row.ingredient = item;
                    }
                    onChanged();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: row.amountController,
                  decoration: const InputDecoration(
                    labelText: '用量',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: '删除',
                onPressed: onRemove,
              ),
            ],
          ),
          if (row.ingredient == null && suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 4),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final item in suggestions)
                    ActionChip(
                      label: Text(item.name),
                      onPressed: () {
                        row.nameController.text = item.name;
                        row.ingredient = item;
                        onChanged();
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
