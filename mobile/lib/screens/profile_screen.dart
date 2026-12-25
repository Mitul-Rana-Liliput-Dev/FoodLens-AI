import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app.dart';
import '../state/app_providers.dart';
import '../state/auth_providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editCalorieTarget(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: '2000');
    String? dialogError;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(context.text('Daily Calorie Target', 'দৈনিক ক্যালোরি টার্গেট')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Calories (800 - 10000 kcal)'),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(dialogError!, style: TextStyle(color: Theme.of(ctx).colorScheme.error, fontSize: 12)),
              ],
            ],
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
                      final kcal = int.tryParse(ctrl.text.trim());
                      if (kcal == null || kcal < 800 || kcal > 10000) {
                        setDialogState(() => dialogError = context.text(
                          'Enter a number between 800 and 10000.',
                          '৮০০ থেকে ১০০০০-এর মধ্যে সংখ্যা লিখুন।',
                        ));
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        await ref.read(apiClientProvider).updateMealTargets(dailyCalorieTarget: kcal);
                        ref.invalidate(dailyMealsProvider);
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          dialogError = e.toString();
                        });
                      }
                    },
              child: Text(saving ? context.text('Saving...', 'সেভ হচ্ছে...') : context.text('Save', 'সেভ')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.text('Delete account?', 'অ্যাকাউন্ট মুছে ফেলবেন?')),
        content: Text(
          context.text(
            'This permanently deletes your profile, meal logs, and scan history. This action cannot be undone.',
            'এটি আপনার প্রোফাইল, মিল লগ এবং স্ক্যান হিস্ট্রি স্থায়ীভাবে মুছে ফেলবে। এটি ফিরিয়ে আনা যাবে না।',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.text('Cancel', 'বাতিল'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.text('Delete permanently', 'স্থায়ীভাবে মুছুন')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiClientProvider).deleteAccount();
      await ref.read(authServiceProvider).logout();
      if (context.mounted) context.go('/welcome');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(weeklySummaryProvider);
    final profileAsync = ref.watch(profileProvider);
    final isBangla = context.isBangla;

    return Scaffold(
      appBar: AppBar(title: Text(context.text('Progress & Profile', 'অগ্রগতি ও প্রোফাইল'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bar_chart_rounded, color: Color(0xFF15803D)),
                      const SizedBox(width: 8),
                      Text(
                        context.text('Last 7 Days Summary', 'গত ৭ দিনের সারসংক্ষেপ'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  summaryAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (err, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.text(
                            'Could not connect to the nutrition API right now.',
                            'এই মুহূর্তে পুষ্টি API-এর সাথে সংযোগ করা যায়নি।',
                          ),
                          style: const TextStyle(color: Color(0xFF52635A)),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: () => ref.invalidate(weeklySummaryProvider),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(context.text('Retry', 'আবার চেষ্টা করুন')),
                        ),
                      ],
                    ),
                    data: (summary) {
                      final days = List<Map<String, dynamic>>.from(
                        (summary['daily'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
                      );
                      if (days.isEmpty) {
                        return Text(
                          context.text('Log meals to see your 7-day trend.', 'সাপ্তাহিক ট্রেন্ড দেখতে খাবার লগ করুন।'),
                        );
                      }
                      final maxKcal = days.fold<double>(
                        2000,
                        (best, d) => ((d['calories_kcal'] as num? ?? 0).toDouble() > best)
                            ? (d['calories_kcal'] as num).toDouble()
                            : best,
                      );
                      return Column(
                        children: days.map((day) {
                          final kcal = (day['calories_kcal'] as num? ?? 0).toDouble();
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                SizedBox(width: 86, child: Text(day['date'].toString(), style: const TextStyle(fontSize: 12))),
                                Expanded(child: LinearProgressIndicator(value: (kcal / maxKcal).clamp(0.0, 1.0), minHeight: 8)),
                                const SizedBox(width: 8),
                                SizedBox(width: 68, child: Text('${kcal.round()} kcal', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                profileAsync.when(
                  loading: () => const ListTile(title: Text('Loading profile...')),
                  error: (_, __) => ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFDCFCE7),
                      child: Icon(Icons.person_outline, color: Color(0xFF15803D)),
                    ),
                    title: Text(context.text('Complete your profile', 'আপনার প্রোফাইল সম্পূর্ণ করুন')),
                    subtitle: Text(
                      context.text(
                        'Add height, weight, goal & allergies for personalized advice',
                        'ব্যক্তিগত পরামর্শ পেতে উচ্চতা, ওজন, লক্ষ্য ও অ্যালার্জি যোগ করুন',
                      ),
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => context.push('/onboarding'),
                      child: Text(context.text('Edit', 'এডিট')),
                    ),
                    onTap: () => context.push('/onboarding'),
                  ),
                  data: (profile) => ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFDCFCE7),
                      child: Icon(Icons.person, color: Color(0xFF15803D)),
                    ),
                    title: Text(profile['full_name']?.toString() ?? 'FoodLens User'),
                    subtitle: Text(context.text('Personalize goals & measurements', 'লক্ষ্য ও তথ্য হালনাগাদ করুন')),
                    trailing: FilledButton.tonal(
                      onPressed: () => context.push('/onboarding'),
                      child: Text(context.text('Edit', 'এডিট')),
                    ),
                    onTap: () => context.push('/onboarding'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(context.text('Daily Calorie Target', 'দৈনিক ক্যালোরি টার্গেট')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editCalorieTarget(context, ref),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.translate),
                  title: Text(context.text('Bangla Language (বাংলা)', 'বাংলা ভাষা')),
                  value: isBangla,
                  onChanged: (bn) {
                    ref.read(localeProvider.notifier).state = bn ? const Locale('bn') : const Locale('en');
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined),
                  title: Text(context.text('Send Feedback', 'মতামত পাঠান')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/feedback'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(context.text('Nutrition Disclaimer & Privacy', 'ডিসক্লেমার ও প্রাইভেসি')),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'FoodLens AI',
                    applicationVersion: '1.0.0',
                    children: [
                      Text(
                        context.text(
                          'AI recognition and portion estimates are informational only and are never presented as laboratory measurements or medical advice.',
                          'AI শনাক্তকরণ ও পরিমাণের হিসাব কেবল তথ্যের জন্য; এটি কোনো ল্যাবরেটরি পরিমাপ বা চিকিৎসা পরামর্শ নয়।',
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.text('Log out', 'লগ আউট')),
                  onTap: () async {
                    await ref.read(authServiceProvider).logout();
                    if (context.mounted) context.go('/welcome');
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                  title: Text(
                    context.text('Delete Account', 'অ্যাকাউন্ট মুছুন'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  onTap: () => _confirmDeleteAccount(context, ref),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
