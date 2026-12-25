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

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _search(allowEmpty: true));
  }

  Future<void> _search({bool allowEmpty = false}) async {
    final q = _queryController.text.trim();
    if (q.isEmpty && !allowEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).searchFoods(q);
      if (!mounted) return;
      setState(() {
        _foods = List<Map<String, dynamic>>.from(
          (res['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
      });
    } catch (e) {
      if (!mounted) return;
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
    final fiberCtrl = TextEditingController(text: '0');
    var mealType = 'lunch';
    var saving = false;
    String? dialogError;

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
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.text('Grams', 'পরিমাণ (গ্রাম)')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: kcalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Calories (kcal)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: proteinCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: context.text('Protein (g)', 'প্রোটিন')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: carbsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: context.text('Carbs (g)', 'শর্করা')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: context.text('Fat (g)', 'চর্বি')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fiberCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.text('Fiber (g, optional)', 'ফাইবার (গ্রাম, ঐচ্ছিক)')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: mealType,
                  decoration: InputDecoration(labelText: context.text('Meal', 'সময়')),
                  items: [
                    DropdownMenuItem(value: 'breakfast', child: Text(context.text('Breakfast', 'সকালের নাস্তা'))),
                    DropdownMenuItem(value: 'lunch', child: Text(context.text('Lunch', 'দুপুরের খাবার'))),
                    DropdownMenuItem(value: 'dinner', child: Text(context.text('Dinner', 'রাতের খাবার'))),
                    DropdownMenuItem(value: 'snack', child: Text(context.text('Snack', 'হালকা নাস্তা'))),
                  ],
                  onChanged: (v) => setDialogState(() => mealType = v ?? 'lunch'),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    dialogError!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: Text(context.text('Cancel', 'বাতিল')),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final foodName = nameCtrl.text.trim();
                      final grams = double.tryParse(gramsCtrl.text.trim()) ?? 0;
                      if (foodName.isEmpty) {
                        setDialogState(() => dialogError = context.text('Enter a food name.', 'খাবারের নাম লিখুন।'));
                        return;
                      }
                      if (grams <= 0) {
                        setDialogState(() => dialogError = context.text('Grams must be greater than 0.', 'গ্রাম ০-এর বেশি হতে হবে।'));
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        final date = ref.read(selectedDateProvider);
                        await ref.read(apiClientProvider).logMeal(
                          mealType: mealType,
                          mealDate: formatDateIso(date),
                          items: [
                            {
                              'food_name_en': foodName,
                              'grams': grams,
                              'calories_kcal': double.tryParse(kcalCtrl.text.trim()) ?? 0,
                              'protein_g': double.tryParse(proteinCtrl.text.trim()) ?? 0,
                              'carbs_g': double.tryParse(carbsCtrl.text.trim()) ?? 0,
                              'fat_g': double.tryParse(fatCtrl.text.trim()) ?? 0,
                              'fiber_g': double.tryParse(fiberCtrl.text.trim()) ?? 0,
                              'nutrition_source': 'manual',
                            }
                          ],
                        );
                        ref.invalidate(dailyMealsProvider);
                        ref.invalidate(weeklySummaryProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(context.text('Meal added!', 'খাবার যোগ করা হয়েছে!'))),
                          );
                        }
                        widget.onMealLogged?.call();
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          dialogError = e.toString();
                        });
                      }
                    },
              child: Text(saving ? context.text('Saving...', 'সেভ হচ্ছে...') : context.text('Save', 'সেভ করুন')),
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
          FilledButton.tonalIcon(
            onPressed: _openManualLogDialog,
            icon: const Icon(Icons.add, size: 18),
            label: Text(context.text('Add Custom', 'নিজে যোগ করুন')),
          ),
          const SizedBox(width: 8),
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
                    onSubmitted: (_) => _search(allowEmpty: true),
                    decoration: InputDecoration(
                      hintText: context.text('Search rice, dal, মাছ, রুটি...', 'ভাত, ডাল, মাছ, রুটি খুঁজুন...'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : () => _search(allowEmpty: true),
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
                              'যাচাইকৃত খাবার খুঁজুন অথবা নিজে কাস্টম খাবার যোগ করুন।',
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
  String? _sheetError;

  double? _per100g(String code) {
    final list = widget.food['nutrients'] as List? ?? [];
    for (final entry in list) {
      final map = entry as Map;
      final meta = map['nutrients'] as Map?;
      if (meta?['nutrient_code'] == code && map['value_per_100g'] != null) {
        return (map['value_per_100g'] as num).toDouble();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final grams = double.tryParse(_gramsController.text) ?? 100.0;
    final factor = grams / 100.0;
    final kcal = (_per100g('ENERC_KCAL') ?? 0) * factor;
    final protein = (_per100g('PROCNT') ?? 0) * factor;
    final carbs = (_per100g('CHOCDF') ?? 0) * factor;
    final fat = (_per100g('FAT') ?? 0) * factor;
    final fiber = (_per100g('FIBTG') ?? 0) * factor;
    final sugar = _per100g('SUGAR');
    final sodium = _per100g('NA');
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
            '${kcal.round()} kcal · P ${protein.toStringAsFixed(1)}g · C ${carbs.toStringAsFixed(1)}g · F ${fat.toStringAsFixed(1)}g · Fiber ${fiber.toStringAsFixed(1)}g',
            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Sugar: ${sugar == null ? 'Missing' : '${(sugar * factor).toStringAsFixed(1)}g'} · Sodium: ${sodium == null ? 'Missing' : '${(sodium * factor).round()}mg'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (servings.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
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
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: context.text('Grams', 'গ্রাম')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _mealType,
                  decoration: InputDecoration(labelText: context.text('Meal', 'সময়')),
                  items: [
                    DropdownMenuItem(value: 'breakfast', child: Text(context.text('Breakfast', 'সকালের নাস্তা'))),
                    DropdownMenuItem(value: 'lunch', child: Text(context.text('Lunch', 'দুপুরের খাবার'))),
                    DropdownMenuItem(value: 'dinner', child: Text(context.text('Dinner', 'রাতের খাবার'))),
                    DropdownMenuItem(value: 'snack', child: Text(context.text('Snack', 'হালকা নাস্তা'))),
                  ],
                  onChanged: (v) => setState(() => _mealType = v ?? 'lunch'),
                ),
              ),
            ],
          ),
          if (_sheetError != null) ...[
            const SizedBox(height: 10),
            Text(_sheetError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      if (grams <= 0) {
                        setState(() => _sheetError = context.text('Grams must be greater than 0.', 'গ্রাম ০-এর বেশি হতে হবে।'));
                        return;
                      }
                      setState(() {
                        _saving = true;
                        _sheetError = null;
                      });
                      try {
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
                      } catch (e) {
                        if (mounted) {
                          setState(() {
                            _saving = false;
                            _sheetError = e.toString();
                          });
                        }
                      }
                    },
              child: Text(_saving ? context.text('Logging...', 'সেভ হচ্ছে...') : context.text('Add to Meal', 'যোগ করুন')),
            ),
          ),
        ],
      ),
    );
  }
}
