import 'package:flutter/material.dart';
import 'package:characters/characters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/dish.dart';
import '../controllers/providers.dart';
import 'recipe_edit_page.dart';

class RecipeListPage extends ConsumerStatefulWidget {
  const RecipeListPage({super.key});

  @override
  ConsumerState<RecipeListPage> createState() => _RecipeListPageState();
}

class _RecipeListPageState extends ConsumerState<RecipeListPage> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _search.removeListener(_onChanged);
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dishesAsync = ref.watch(allDishesProvider);
    final query = _search.text.trim().toLowerCase();

    return dishesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('加载失败：$error')),
      data: (dishes) {
        final filtered = [
          for (final dish in dishes)
            if (query.isEmpty ||
                dish.name.toLowerCase().contains(query) ||
                dish.ingredients.any(
                  (item) => item.ingredient.name.toLowerCase().contains(query),
                ))
              dish,
        ]..sort((a, b) => a.name.compareTo(b.name));

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: '搜索菜名或材料',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: _search.clear,
                        ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        dishes.isEmpty ? '还没有菜谱' : '没有匹配的菜谱',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final dish = filtered[index];
                        return _DishTile(dish: dish);
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _DishTile extends StatelessWidget {
  const _DishTile({required this.dish});

  final Dish dish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = dish.ingredients.isNotEmpty
        ? dish.ingredients.map((e) => e.ingredient.name).join('、')
        : (dish.recipe.trim().isNotEmpty
              ? dish.recipe.trim().split('\n').first
              : '暂无材料与做法');

    return ListTile(
      leading: CircleAvatar(
        child: Text(dish.name.isEmpty ? '?' : dish.name.characters.first),
      ),
      title: Text(dish.name),
      subtitle: Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RecipeEditPage(dish: dish),
          ),
        );
      },
    );
  }
}
