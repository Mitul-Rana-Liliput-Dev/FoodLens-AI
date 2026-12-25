import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app.dart';
import '../state/app_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.onNavigateTab});

  final void Function(int index)? onNavigateTab;

  String _mealLabel(BuildContext context, String mealType) {
    switch (mealType) {
      case 'breakfast':
        return context.text('Breakfast', 'সকালের নাস্তা');
      case 'lunch':
        return context.text('Lunch', 'দুপুরের খাবার');
      case 'dinner':
        return context.text('Dinner', 'রাতের খাবার');
      default:
        return context.text('Snack', 'হালকা নাস্তা');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final mealsAsync = ref.watch(dailyMealsProvider);
    final isBangla = context.isBangla;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FoodLens AI'),
        actions: [
          TextButton(
            onPressed: () {
              ref.read(localeProvider.notifier).state =
                  isBangla ? const Locale('en') : const Locale('bn');
            },
            child: Text(isBangla ? 'EN' : 'বাংলা'),
          ),
          IconButton(
            tooltip: context.text('Feedback', 'মতামত'),
            onPressed: () => context.push('/feedback'),
            icon: const Icon(Icons.feedback_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dailyMealsProvider);
          await ref.read(dailyMealsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _DateBar(
              date: selectedDate,
              onPrev: () => ref.read(selectedDateProvider.notifier).state =
                  selectedDate.subtract(const Duration(days: 1)),
              onNext: () => ref.read(selectedDateProvider.notifier).state =
                  selectedDate.add(const Duration(days: 1)),
              onToday: () {
                final now = DateTime.now();
                ref.read(selectedDateProvider.notifier).state =
                    DateTime(now.year, now.month, now.day);
              },
            ),
            const SizedBox(height: 12),
            mealsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.cloud_off_rounded, color: Color(0xFFB45309)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              context.text(
                                'Unable to load daily nutrition',
                                'দৈনিক পুষ্টির তথ্য লোড করা যায়নি',
                              ),
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        context.text(
                          'Please make sure the backend API server is running and try again.',
                          'অনুগ্রহ করে ব্যাকএন্ড সার্ভার চালু আছে কি না নিশ্চিত করে আবার চেষ্টা করুন।',
                        ),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF52635A)),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => ref.invalidate(dailyMealsProvider),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.text('Retry', 'আবার চেষ্টা করুন')),
                      ),
                    ],
                  ),
                ),
              ),
              data: (data) {
                final totals = Map<String, dynamic>.from(data['totals'] as Map? ?? {});
                final targets = Map<String, dynamic>.from(data['targets'] as Map? ?? {});
                final remaining = Map<String, dynamic>.from(data['remaining'] as Map? ?? {});
                final meals = List<Map<String, dynamic>>.from(
                  (data['meals'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
                );

                final consumedKcal = (totals['calories_kcal'] as num? ?? 0).toDouble();
                final targetKcal = (targets['daily_calorie_target'] as num? ?? 2000).toDouble();
                final remainKcal = (remaining['calories_kcal'] as num? ?? (targetKcal - consumedKcal)).toDouble();
                final progress = targetKcal > 0 ? (consumedKcal / targetKcal).clamp(0.0, 1.0) : 0.0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 92,
                                  height: 92,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SizedBox(
                                        width: 92,
                                        height: 92,
                                        child: CircularProgressIndicator(
                                          value: progress,
                                          strokeWidth: 9,
                                          strokeCap: StrokeCap.round,
                                          backgroundColor: const Color(0xFFE5ECE8),
                                          color: remainKcal >= 0
                                              ? const Color(0xFF15803D)
                                              : const Color(0xFFDC2626),
                                        ),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${(progress * 100).round()}%',
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF14241B),
                                            ),
                                          ),
                                          Text(
                                            context.text('goal', 'লক্ষ্য'),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF52635A),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.text('Daily Calories', 'দৈনিক ক্যালোরি'),
                                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                              color: const Color(0xFF52635A),
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${consumedKcal.round()} / ${targetKcal.round()} kcal',
                                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF14241B),
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: remainKcal >= 0
                                              ? const Color(0xFFDCFCE7)
                                              : const Color(0xFFFEE2E2),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          remainKcal >= 0
                                              ? '${remainKcal.round()} ${context.text('kcal left', 'ক্যালোরি বাকি')}'
                                              : '${(-remainKcal).round()} ${context.text('kcal over', 'ক্যালোরি বেশি')}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: remainKcal >= 0
                                                ? const Color(0xFF166534)
                                                : const Color(0xFF991B1B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: _MacroChip(
                                    label: context.text('Protein', 'প্রোটিন'),
                                    value: (totals['protein_g'] as num? ?? 0).toDouble(),
                                    target: (targets['protein_target_g'] as num? ?? 125).toDouble(),
                                    color: const Color(0xFF15803D),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _MacroChip(
                                    label: context.text('Carbs', 'শর্করা'),
                                    value: (totals['carbs_g'] as num? ?? 0).toDouble(),
                                    target: (targets['carbs_target_g'] as num? ?? 240).toDouble(),
                                    color: const Color(0xFFD97706),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _MacroChip(
                                    label: context.text('Fat', 'চর্বি'),
                                    value: (totals['fat_g'] as num? ?? 0).toDouble(),
                                    target: (targets['fat_target_g'] as num? ?? 60).toDouble(),
                                    color: const Color(0xFF2563EB),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _MacroChip(
                                    label: context.text('Fiber', 'আঁশ / ফাইবার'),
                                    value: (totals['fiber_g'] as num? ?? 0).toDouble(),
                                    target: (targets['fiber_target_g'] as num? ?? 28).toDouble(),
                                    color: const Color(0xFF0D9488),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _OptionalNutrientChip(
                                    label: context.text('Sugar', 'চিনি'),
                                    value: (totals['sugar_g'] as num?)?.toDouble(),
                                    unit: 'g',
                                    color: const Color(0xFFDB2777),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _OptionalNutrientChip(
                                    label: context.text('Sodium', 'সোডিয়াম'),
                                    value: (totals['sodium_mg'] as num?)?.toDouble(),
                                    unit: 'mg',
                                    color: const Color(0xFF4F46E5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const _WaterTrackerCard(),
                    const SizedBox(height: 12),
                    _SmartGuidanceCard(
                      isPersonalized: targets['is_personalized'] == true,
                      remainKcal: remainKcal,
                      proteinConsumed: (totals['protein_g'] as num? ?? 0).toDouble(),
                      proteinTarget: (targets['protein_target_g'] as num? ?? 125).toDouble(),
                      onEditProfile: () => context.push('/onboarding'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              if (onNavigateTab != null) {
                                onNavigateTab!(1);
                              } else {
                                context.go('/scan');
                              }
                            },
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: Text(context.text('Scan Meal', 'খাবার স্ক্যান')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              if (onNavigateTab != null) {
                                onNavigateTab!(2);
                              } else {
                                context.go('/foods');
                              }
                            },
                            icon: const Icon(Icons.search),
                            label: Text(context.text('Search / Add', 'খুঁজে যোগ করুন')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      context.text("Logged Meals", "আজকের খাবারের তালিকা"),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (meals.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              const Icon(Icons.restaurant_outlined, size: 36, color: Colors.grey),
                              const SizedBox(height: 8),
                              Text(
                                context.text(
                                  'No meals logged for this day yet.',
                                  'এই দিনের জন্য এখনো কোনো খাবার লগ করা হয়নি।',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...meals.map((meal) {
                        final mealTotals = Map<String, dynamic>.from(meal['totals'] as Map? ?? {});
                        final items = List<Map<String, dynamic>>.from(
                          (meal['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
                        );
                        final mealType = meal['meal_type']?.toString() ?? 'snack';
                        final mealId = meal['id']?.toString();

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        _mealLabel(context, mealType),
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      Row(
                                        children: [
                                          Text(
                                            '${(mealTotals['calories_kcal'] as num? ?? 0).round()} kcal',
                                            style: const TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                          if (mealId != null)
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, size: 20),
                                              tooltip: context.text('Delete meal', 'মুছে ফেলুন'),
                                              onPressed: () async {
                                                await ref.read(apiClientProvider).deleteMeal(mealId);
                                                ref.invalidate(dailyMealsProvider);
                                                ref.invalidate(weeklySummaryProvider);
                                              },
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 12),
                                  ...items.map((item) {
                                    final name = isBangla && (item['food_name_bn']?.toString().isNotEmpty ?? false)
                                        ? item['food_name_bn'].toString()
                                        : item['food_name_en'].toString();
                                    final source = item['nutrition_source']?.toString();
                                    final isVerified = source == 'verified_database';
                                    final isMissing = source == 'missing_verified_data';
                                    final sourceLabel = isVerified
                                        ? context.text('Verified DB', 'যাচাইকৃত')
                                        : isMissing
                                            ? context.text('Missing data', 'তথ্য নেই')
                                            : context.text('Estimate', 'আনুমানিক');
                                    final calories = item['calories_kcal'] as num?;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
                                                Text(
                                                  '${(item['grams'] as num? ?? 0).round()} g · $sourceLabel',
                                                  style: Theme.of(context).textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(calories == null
                                              ? context.text('Missing', 'তথ্য নেই')
                                              : '${calories.round()} kcal'),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.date,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final DateTime date;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
        InkWell(
          onTap: onToday,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              isToday ? context.text('Today', 'আজ') : formatDateIso(date),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}

class _MacroChip extends StatelessWidget {
  const _MacroChip({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  final String label;
  final double value;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            '${value.round()} / ${target.round()}g',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              color: color,
              backgroundColor: color.withValues(alpha: 0.16),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionalNutrientChip extends StatelessWidget {
  const _OptionalNutrientChip({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
  });

  final String label;
  final double? value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            hasValue
                ? '${value!.toStringAsFixed(value! >= 100 ? 0 : 1)} $unit'
                : context.text('Missing', 'তথ্য নেই'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: hasValue ? const Color(0xFF14241B) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasValue
                ? context.text('Verified', 'যাচাইকৃত')
                : context.text('No data yet', 'যাচাইকৃত নয়'),
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }
}

class _WaterTrackerCard extends StatefulWidget {
  const _WaterTrackerCard();

  @override
  State<_WaterTrackerCard> createState() => _WaterTrackerCardState();
}

class _WaterTrackerCardState extends State<_WaterTrackerCard> {
  static const int _goalGlasses = 8;
  int _glasses = 0;

  @override
  Widget build(BuildContext context) {
    final ratio = (_glasses / _goalGlasses).clamp(0.0, 1.0);
    return Card(
      color: const Color(0xFFF0F9FF),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.water_drop_rounded, color: Color(0xFF0284C7), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.text('Daily Water', 'দৈনিক পানি'),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0C4A6E)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.text(
                      '$_glasses / $_goalGlasses glasses (${_glasses * 250} ml)',
                      '$_glasses / $_goalGlasses গ্লাস (${_glasses * 250} মি.লি.)',
                    ),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF0369A1)),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 5,
                      color: const Color(0xFF0284C7),
                      backgroundColor: const Color(0xFFBAE6FD),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _glasses > 0 ? () => setState(() => _glasses -= 1) : null,
              icon: const Icon(Icons.remove_circle_outline, color: Color(0xFF0284C7)),
              tooltip: context.text('Remove glass', 'কমান'),
            ),
            IconButton(
              onPressed: _glasses < 16 ? () => setState(() => _glasses += 1) : null,
              icon: const Icon(Icons.add_circle_rounded, color: Color(0xFF0284C7)),
              tooltip: context.text('Add glass', 'বাড়ান'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmartGuidanceCard extends StatelessWidget {
  const _SmartGuidanceCard({
    required this.isPersonalized,
    required this.remainKcal,
    required this.proteinConsumed,
    required this.proteinTarget,
    required this.onEditProfile,
  });

  final bool isPersonalized;
  final double remainKcal;
  final double proteinConsumed;
  final double proteinTarget;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final proteinLeft = (proteinTarget - proteinConsumed).clamp(0, proteinTarget);
    final String message = !isPersonalized
        ? context.text(
            'Complete your profile (age, height, weight, goal & allergies) so FoodLens can tailor daily targets and guidance.',
            'আপনার বয়স, উচ্চতা, ওজন, লক্ষ্য ও অ্যালার্জি যোগ করলে FoodLens স্বয়ংক্রিয়ভাবে সঠিক দৈনিক টার্গেট ও পরামর্শ দিতে পারবে।',
          )
        : remainKcal > 150
            ? context.text(
                'You have ~${remainKcal.round()} kcal and ~${proteinLeft.round()}g protein left today. Consider a balanced meal (e.g., fish/egg/dal with vegetables). General guidance only, not medical advice.',
                'আজ আপনার প্রায় ${remainKcal.round()} kcal ও ${proteinLeft.round()} গ্রাম প্রোটিন বাকি আছে। সুষম খাবার (যেমন মাছ/ডিম/ডাল ও সবজি) বেছে নিতে পারেন। এটি সাধারণ তথ্যমূলক পরামর্শ, চিকিৎসা পরামর্শ নয়।',
              )
            : remainKcal < -100
                ? context.text(
                    'You are ${(-remainKcal).round()} kcal above today\'s target. A lighter dinner and extra water may help balance the day. General guidance only, not medical advice.',
                    'আজকের টার্গেটের চেয়ে ${(-remainKcal).round()} kcal বেশি হয়েছে। হালকা রাতের খাবার ও পর্যাপ্ত পানি সহায়ক হতে পারে। এটি সাধারণ তথ্যমূলক পরামর্শ, চিকিৎসা পরামর্শ নয়।',
                  )
                : context.text(
                    'You are right on track with your daily calorie target. Keep up balanced meals and hydration! General guidance only.',
                    'আপনি আজকের ক্যালোরি টার্গেটের একদম কাছাকাছি আছেন। সুষম খাবার ও পর্যাপ্ত পানি চালিয়ে যান! এটি সাধারণ তথ্যমূলক পরামর্শ।',
                  );

    return Card(
      color: isPersonalized ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isPersonalized ? Icons.auto_awesome_rounded : Icons.tune_rounded,
                  color: isPersonalized ? const Color(0xFF15803D) : const Color(0xFFB45309),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isPersonalized
                      ? context.text('Profile-Based Guidance', 'প্রোফাইল-ভিত্তিক পরামর্শ')
                      : context.text('Personalize Your AI Targets', 'আপনার প্রোফাইল সম্পূর্ণ করুন'),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(message, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.45)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onEditProfile,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(
                  isPersonalized
                      ? context.text('Edit Profile', 'প্রোফাইল এডিট')
                      : context.text('Setup Profile', 'তথ্য দিন'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
