import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../app.dart';
import '../state/app_providers.dart';
import '../widgets/analysis_feedback.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key, this.onMealLogged});

  final VoidCallback? onMealLogged;

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _EditableScanItem {
  _EditableScanItem({
    required this.foodId,
    required this.nameEn,
    required this.nameBn,
    required this.servingLabel,
    required this.baseGrams,
    required this.grams,
    required this.baseCalories,
    required this.baseProtein,
    required this.baseCarbs,
    required this.baseFat,
    required this.baseFiber,
    required this.nutritionSource,
    required this.confidence,
    this.uncertaintyNote,
  });

  final String? foodId;
  final String nameEn;
  final String? nameBn;
  final String servingLabel;
  final double baseGrams;
  double grams;
  final double baseCalories;
  final double baseProtein;
  final double baseCarbs;
  final double baseFat;
  final double baseFiber;
  final String nutritionSource;
  final double confidence;
  final String? uncertaintyNote;

  double get factor => baseGrams > 0 ? grams / baseGrams : 1.0;
  double get calories => baseCalories * factor;
  double get protein => baseProtein * factor;
  double get carbs => baseCarbs * factor;
  double get fat => baseFat * factor;
  double get fiber => baseFiber * factor;

  Map<String, dynamic> toMealLogItem() => {
        if (foodId != null) 'food_id': foodId,
        'food_name_en': nameEn,
        if (nameBn != null) 'food_name_bn': nameBn,
        'serving_label': servingLabel,
        'grams': double.parse(grams.toStringAsFixed(1)),
        'calories_kcal': double.parse(calories.toStringAsFixed(1)),
        'protein_g': double.parse(protein.toStringAsFixed(1)),
        'carbs_g': double.parse(carbs.toStringAsFixed(1)),
        'fat_g': double.parse(fat.toStringAsFixed(1)),
        'fiber_g': double.parse(fiber.toStringAsFixed(1)),
        'nutrition_source': nutritionSource,
        'confidence': confidence,
      };
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final _picker = ImagePicker();
  Uint8List? _imageBytes;
  String _filename = 'meal.jpg';
  String _mimeType = 'image/jpeg';

  bool _analyzing = false;
  bool _savingMeal = false;
  String? _error;
  Map<String, dynamic>? _rawResult;
  List<_EditableScanItem> _items = [];
  String _mealType = 'lunch';

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _error = null);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final lower = picked.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      setState(() {
        _imageBytes = bytes;
        _filename = picked.name;
        _mimeType = mime;
        _rawResult = null;
        _items = [];
      });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _analyze() async {
    if (_imageBytes == null) return;
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).analyzeMealImage(
            bytes: _imageBytes!,
            filename: _filename,
            mimeType: _mimeType,
          );
      final rawItems = List<Map<String, dynamic>>.from(
        (res['items'] as List? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map)),
      );
      final parsed = rawItems.map((item) {
        final nutrition =
            Map<String, dynamic>.from(item['nutrition'] as Map? ?? {});
        final grams = (item['estimated_grams'] as num? ?? 100).toDouble();
        return _EditableScanItem(
          foodId: item['food_id']?.toString(),
          nameEn: item['name_en']?.toString() ?? 'Food item',
          nameBn: item['name_bn']?.toString(),
          servingLabel: item['serving_label']?.toString() ?? '1 serving',
          baseGrams: grams,
          grams: grams,
          baseCalories: (nutrition['calories_kcal'] as num? ?? 0).toDouble(),
          baseProtein: (nutrition['protein_g'] as num? ?? 0).toDouble(),
          baseCarbs: (nutrition['carbs_g'] as num? ?? 0).toDouble(),
          baseFat: (nutrition['fat_g'] as num? ?? 0).toDouble(),
          baseFiber: (nutrition['fiber_g'] as num? ?? 0).toDouble(),
          nutritionSource:
              item['nutrition_source']?.toString() ?? 'missing_verified_data',
          confidence: (item['confidence'] as num? ?? 0.5).toDouble(),
          uncertaintyNote: item['uncertainty_note']?.toString(),
        );
      }).toList();

      setState(() {
        _rawResult = res;
        _items = parsed;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  Future<void> _logMeal() async {
    if (_items.isEmpty) return;
    setState(() {
      _savingMeal = true;
      _error = null;
    });
    try {
      final date = ref.read(selectedDateProvider);
      await ref.read(apiClientProvider).logMeal(
            scanId: _rawResult?['scan_id']?.toString(),
            mealType: _mealType,
            mealDate: formatDateIso(date),
            items: _items.map((item) => item.toMealLogItem()).toList(),
          );
      ref.invalidate(dailyMealsProvider);
      ref.invalidate(weeklySummaryProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(context.text(
                'Meal logged to diary!', 'খাবারটি ডায়েরিতে সেভ হয়েছে!'))),
      );
      widget.onMealLogged?.call();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _savingMeal = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.isBangla;
    final totalCalories =
        _items.fold<double>(0, (sum, item) => sum + item.calories);
    final totalProtein =
        _items.fold<double>(0, (sum, item) => sum + item.protein);
    final totalCarbs = _items.fold<double>(0, (sum, item) => sum + item.carbs);
    final totalFat = _items.fold<double>(0, (sum, item) => sum + item.fat);
    final warnings = List<Map<String, dynamic>>.from(
      (_rawResult?['allergy_warnings'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map)),
    );

    return Scaffold(
      appBar:
          AppBar(title: Text(context.text('Scan Meal', 'খাবার স্ক্যান করুন'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_imageBytes != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(_imageBytes!,
                          height: 220, fit: BoxFit.cover),
                    )
                  else
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F4F2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.photo_camera_outlined,
                              size: 42, color: Color(0xFF15803D)),
                          const SizedBox(height: 8),
                          Text(
                            context.text(
                              'Take a meal photo or upload from gallery',
                              'খাবারের ছবি তুলুন অথবা গ্যালারি থেকে আপলোড করুন',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (!kIsWeb) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _analyzing
                                ? null
                                : () => _pickImage(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt),
                            label: Text(context.text('Camera', 'ক্যামেরা')),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _analyzing
                              ? null
                              : () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(context.text(
                              'Gallery / Upload', 'গ্যালারি / আপলোড')),
                        ),
                      ),
                    ],
                  ),
                  if (_imageBytes != null) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _analyzing ? null : _analyze,
                      icon: _analyzing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.auto_awesome),
                      label: Text(
                        _analyzing
                            ? context.text(
                                'Analyzing meal...', 'বিশ্লেষণ করা হচ্ছে...')
                            : context.text(
                                'Analyze Nutrition', 'পুষ্টি বিশ্লেষণ করুন'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Card(
              color: const Color(0xFFFEE2E2),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_error!,
                    style: const TextStyle(color: Color(0xFF991B1B))),
              ),
            ),
          ],
          if (_rawResult != null) ...[
            const SizedBox(height: 14),
            if (warnings.isNotEmpty)
              Card(
                color: const Color(0xFFFEF3C7),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFF92400E)),
                          const SizedBox(width: 8),
                          Text(
                            context.text(
                                'Allergy Warning', 'অ্যালার্জি সতর্কতা'),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF92400E)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...warnings.map(
                        (w) => Text(
                          isBangla
                              ? (w['message_bn']?.toString() ?? '')
                              : (w['message_en']?.toString() ?? ''),
                          style: const TextStyle(color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.text(
                              'Detected Nutrition', 'শনাক্তকৃত পুষ্টিমান'),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Chip(
                          label: Text(
                            '${((_rawResult!['overall_confidence'] as num? ?? 0) * 100).round()}% ${context.text('confidence', 'নিশ্চয়তা')}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${totalCalories.round()} kcal · P ${totalProtein.toStringAsFixed(1)}g · C ${totalCarbs.toStringAsFixed(1)}g · F ${totalFat.toStringAsFixed(1)}g',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 12),
                    if (_items.isEmpty)
                      Text(context.text('No food detected in this image.',
                          'ছবিতে কোনো খাবার শনাক্ত হয়নি।'))
                    else
                      ...List.generate(_items.length, (index) {
                        final item = _items[index];
                        final title =
                            isBangla && (item.nameBn?.isNotEmpty ?? false)
                                ? '${item.nameBn} (${item.nameEn})'
                                : item.nameEn;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6F8F7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () =>
                                        setState(() => _items.removeAt(index)),
                                  ),
                                ],
                              ),
                              Text(
                                item.nutritionSource == 'verified_database'
                                    ? '${item.servingLabel} · ${item.calories.round()} kcal · ${context.text('Verified DB', 'যাচাইকৃত')}'
                                    : item.nutritionSource ==
                                            'missing_verified_data'
                                        ? '${item.servingLabel} · ${context.text('Nutrition missing (no verified DB match)', 'পুষ্টিমান অনুপস্থিত (যাচাইকৃত তথ্য নেই)')}'
                                        : '${item.servingLabel} · ${item.calories.round()} kcal · ${context.text('Estimate', 'আনুমানিক')}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (item.uncertaintyNote != null)
                                Text(item.uncertaintyNote!,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Text(context.text(
                                      'Portion (g):', 'পরিমাণ (গ্রাম):')),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon:
                                        const Icon(Icons.remove_circle_outline),
                                    onPressed: item.grams > 20
                                        ? () => setState(() => item.grams =
                                            (item.grams - 25).clamp(10, 5000))
                                        : null,
                                  ),
                                  Text('${item.grams.round()}g',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: () => setState(() => item.grams =
                                        (item.grams + 25).clamp(10, 5000)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    if (_items.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _mealType,
                        decoration: InputDecoration(
                            labelText:
                                context.text('Meal type', 'খাবারের সময়')),
                        items: [
                          DropdownMenuItem(
                              value: 'breakfast',
                              child: Text(
                                  context.text('Breakfast', 'সকালের নাস্তা'))),
                          DropdownMenuItem(
                              value: 'lunch',
                              child:
                                  Text(context.text('Lunch', 'দুপুরের খাবার'))),
                          DropdownMenuItem(
                              value: 'dinner',
                              child:
                                  Text(context.text('Dinner', 'রাতের খাবার'))),
                          DropdownMenuItem(
                              value: 'snack',
                              child:
                                  Text(context.text('Snack', 'হালকা নাস্তা'))),
                        ],
                        onChanged: (v) =>
                            setState(() => _mealType = v ?? 'lunch'),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _savingMeal ? null : _logMeal,
                          child: Text(
                            _savingMeal
                                ? context.text('Saving...', 'সেভ হচ্ছে...')
                                : context.text(
                                    'Log This Meal', 'ডায়েরিতে যোগ করুন'),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      isBangla
                          ? (_rawResult!['disclaimer_bn']?.toString() ?? '')
                          : (_rawResult!['disclaimer_en']?.toString() ?? ''),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.grey[700]),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AnalysisFeedbackWidget(
              originalResult: _rawResult!,
              scanId: _rawResult!['scan_id']?.toString(),
            ),
          ],
        ],
      ),
    );
  }
}
