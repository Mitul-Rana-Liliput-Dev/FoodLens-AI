import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../state/app_providers.dart';

class FoodSearchScreen extends ConsumerStatefulWidget {
  const FoodSearchScreen({super.key, this.onMealLogged});

  final VoidCallback? onMealLogged;

  @override
  ConsumerState<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends ConsumerState<FoodSearchScreen> {
  final _queryController = TextEditingController();
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _foods = [];

  Future<void> _search() async {
    final q = _queryController.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).searchFoods(q);
      setState(() {
        _foods = List<Map<String, dynamic>>.from(
          (res['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFoodDetail(Map<String, dynamic> food) async {
    try {
      final details = await ref.read(apiClientProvider).getFoodDetails(food['id'].toString());
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => _FoodDetailLogSheet(
          food: details,
          onLogged: () {
            ref.invalidate(dailyMealsProvider);
            ref.invalidate(weeklySummaryProvider);
            widget.onMealLogged?.call();
          },
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _openManualLogDialog() async {
    final nameCtrl = TextEditingController();
    final gramsCtrl = TextEditingController(text: '150');
    final kcalCtrl = TextEditingController(text: '200');
    final proteinCtrl = TextEditingController(text: '6');
    final carbsCtrl = TextEditingController(text: '30');
    final fatCtrl = TextEditingController(text: '5');
    var mealType = 'lunch';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(context.text('Add Custom Food', 'কাস্টম খাবার যোগ করুন')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: context.text('Food name', 'খাবারের নাম')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: gramsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: context.text('Grams', 'পরিমাণ (গ্রাম)')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: kcalCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Calories (kcal)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: proteinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Protein (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: carbsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Carbs (g)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Fat (g)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: mealType,
                  decoration: InputDecoration(labelText: context.text('Meal', 'সময়')),
                  items: const [
                    DropdownMenuItem(value: 'breakfast', child: Text('Breakfast')),
                    DropdownMenuItem(value: 'lunch', child: Text('Lunch')),
                    DropdownMenuItem(value: 'dinner', child: Text('Dinner')),
                    DropdownMenuItem(value: 'snack', child: Text('Snack')),
                  ],
                  onChanged: (v) => setDialogState(() => mealType = v ?? 'lunch'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.text('Cancel', 'বাতিল'))),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final date = ref.read(selectedDateProvider);
                await ref.read(apiClientProvider).logMeal(
                  mealType: mealType,
                  mealDate: formatDateIso(date),
                  items: [
                    {
                      'food_name_en': nameCtrl.text.trim(),
                      'grams': double.tryParse(gramsCtrl.text) ?? 100,
                      'calories_kcal': double.tryParse(kcalCtrl.text) ?? 0,
                      'protein_g': double.tryParse(proteinCtrl.text) ?? 0,
                      'carbs_g': double.tryParse(carbsCtrl.text) ?? 0,
                      'fat_g': double.tryParse(fatCtrl.text) ?? 0,
                      'nutrition_source': 'manual',
                    }
                  ],
                );
                ref.invalidate(dailyMealsProvider);
                ref.invalidate(weeklySummaryProvider);
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onMealLogged?.call();
              },
              child: Text(context.text('Save', 'সেভ করুন')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.isBangla;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.text('Food Database', 'খাবারের তালিকা')),
        actions: [
          TextButton.icon(
            onPressed: _openManualLogDialog,
            icon: const Icon(Icons.add),
            label: Text(context.text('Custom', 'কাস্টম')),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    decoration: InputDecoration(
                      hintText: context.text('Search rice, dal, মাছ, রুটি...', 'ভাত, ডাল, মাছ, রুটি খুঁজুন...'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _search,
                  child: Text(context.text('Search', 'খুঁজুন')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            Expanded(
              child: _foods.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.text(
                              'Search verified foods or add a custom meal.',
                              'যাচাইকৃত খাবার খুঁজুন অথবা কাস্টম খাবার যোগ করুন।',
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _openManualLogDialog,
                            icon: const Icon(Icons.edit_note),
                            label: Text(context.text('Manual Entry', 'নিজে লিখে যোগ করুন')),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: _foods.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final food = _foods[index];
                        final primary = isBangla ? food['name_bn'] : food['name_en'];
                        final secondary = isBangla ? food['name_en'] : food['name_bn'];
                        return Card(
                          child: ListTile(
                            title: Text(primary?.toString() ?? ''),
                            subtitle: Text('${secondary ?? ''} · ${food['food_state'] ?? ''}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _openFoodDetail(food),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodDetailLogSheet extends ConsumerStatefulWidget {
  const _FoodDetailLogSheet({required this.food, required this.onLogged});

  final Map<String, dynamic> food;
  final VoidCallback onLogged;

  @override
  ConsumerState<_FoodDetailLogSheet> createState() => _FoodDetailLogSheetState();
}

class _FoodDetailLogSheetState extends ConsumerState<_FoodDetailLogSheet> {
  final _gramsController = TextEditingController(text: '100');
  String _mealType = 'lunch';
  bool _saving = false;

  double _per100g(String code) {
    final list = widget.food['nutrients'] as List? ?? [];
    for (final entry in list) {
      final map = entry as Map;
      final meta = map['nutrients'] as Map?;
      if (meta?['nutrient_code'] == code && map['value_per_100g'] != null) {
        return (map['value_per_100g'] as num).toDouble();
      }
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final grams = double.tryParse(_gramsController.text) ?? 100.0;
    final factor = grams / 100.0;
    final kcal = _per100g('ENERC_KCAL') * factor;
    final protein = _per100g('PROCNT') * factor;
    final carbs = _per100g('CHOCDF') * factor;
    final fat = _per100g('FAT') * factor;
    final fiber = _per100g('FIBTG') * factor;
    final servings = List<Map<String, dynamic>>.from(
      (widget.food['servings'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.food['name_en']} (${widget.food['name_bn']})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            '${kcal.round()} kcal · P ${protein.toStringAsFixed(1)}g · C ${carbs.toStringAsFixed(1)}g · F ${fat.toStringAsFixed(1)}g',
            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
          ),
          if (servings.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: servings
                  .where((s) => s['grams_equivalent'] != null)
                  .map(
                    (s) => ActionChip(
                      label: Text('${s['label_en']} (${s['grams_equivalent']}g)'),
                      onPressed: () {
                        setState(() {
                          _gramsController.text = (s['grams_equivalent'] as num).toString();
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _gramsController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: context.text('Grams', 'গ্রাম')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _mealType,
                  decoration: InputDecoration(labelText: context.text('Meal', 'সময়')),
                  items: const [
                    DropdownMenuItem(value: 'breakfast', child: Text('Breakfast')),
                    DropdownMenuItem(value: 'lunch', child: Text('Lunch')),
                    DropdownMenuItem(value: 'dinner', child: Text('Dinner')),
                    DropdownMenuItem(value: 'snack', child: Text('Snack')),
                  ],
                  onChanged: (v) => setState(() => _mealType = v ?? 'lunch'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      final date = ref.read(selectedDateProvider);
                      await ref.read(apiClientProvider).logMeal(
                        mealType: _mealType,
                        mealDate: formatDateIso(date),
                        items: [
                          {
                            'food_id': widget.food['id'].toString(),
                            'food_name_en': widget.food['name_en'].toString(),
                            'food_name_bn': widget.food['name_bn']?.toString(),
                            'grams': grams,
                            'calories_kcal': double.parse(kcal.toStringAsFixed(1)),
                            'protein_g': double.parse(protein.toStringAsFixed(1)),
                            'carbs_g': double.parse(carbs.toStringAsFixed(1)),
                            'fat_g': double.parse(fat.toStringAsFixed(1)),
                            'fiber_g': double.parse(fiber.toStringAsFixed(1)),
                            'nutrition_source': 'verified_database',
                          }
                        ],
                      );
                      if (context.mounted) Navigator.pop(context);
                      widget.onLogged();
                    },
              child: Text(_saving ? context.text('Logging...', 'সেভ হচ্ছে...') : context.text('Add to Meal', 'যোগ করুন')),
            ),
          ),
        ],
      ),
    );
  }
}
