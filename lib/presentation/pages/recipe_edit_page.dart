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

class _RecipeEditPageState extends ConsumerState<RecipeEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _ingredients;
  late final TextEditingController _recipe;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.dish.name);
    _ingredients = TextEditingController(text: widget.dish.ingredients);
    _recipe = TextEditingController(text: widget.dish.recipe);
  }

  @override
  void dispose() {
    _name.dispose();
    _ingredients.dispose();
    _recipe.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = widget.dish.copyWith(
        name: _name.text.trim().isEmpty ? widget.dish.name : _name.text.trim(),
        ingredients: _ingredients.text,
        recipe: _recipe.text,
      );
      await ref.read(dishRepositoryProvider).save(updated);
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
          const SizedBox(height: 16),
          Text('材料', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          TextField(
            controller: _ingredients,
            minLines: 4,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              hintText: '每行一样材料，例如：\n鸡蛋 2 个\n番茄 1 个',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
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
