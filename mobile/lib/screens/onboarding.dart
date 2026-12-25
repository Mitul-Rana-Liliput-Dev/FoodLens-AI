import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../state/app_providers.dart';

class ProfileOnboardingScreen extends ConsumerStatefulWidget {
  const ProfileOnboardingScreen({super.key});
  @override
  ConsumerState<ProfileOnboardingScreen> createState() => _ProfileOnboardingState();
}

class _ProfileOnboardingState extends ConsumerState<ProfileOnboardingScreen> {
  int step = 0;
  final name = TextEditingController(),
      dob = TextEditingController(),
      height = TextEditingController(),
      currentWeight = TextEditingController(),
      goalWeight = TextEditingController(),
      allergies = TextEditingController();
  String language = 'en',
      goal = 'healthy_eating',
      preference = 'non_vegetarian',
      activity = 'moderately_active',
      gender = 'male';
  bool consent = false, loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_prefillExisting);
  }

  Future<void> _prefillExisting() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final client = Supabase.instance.client;
      final p = await client.from('profiles').select().eq('id', user.id).maybeSingle();
      final g = await client.from('user_goals').select().eq('user_id', user.id).maybeSingle();
      final pref = await client.from('user_preferences').select().eq('user_id', user.id).maybeSingle();
      final alg = await client.from('user_allergies').select().eq('user_id', user.id).maybeSingle();
      final con = await client
          .from('user_consents')
          .select()
          .eq('user_id', user.id)
          .eq('consent_type', 'health_data')
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        if (p != null) {
          if ((p['full_name']?.toString() ?? '').isNotEmpty) name.text = p['full_name'].toString();
          if ((p['date_of_birth']?.toString() ?? '').isNotEmpty) dob.text = p['date_of_birth'].toString();
          if (p['height_cm'] != null) height.text = p['height_cm'].toString();
          if (p['current_weight_kg'] != null) currentWeight.text = p['current_weight_kg'].toString();
          if (p['goal_weight_kg'] != null) goalWeight.text = p['goal_weight_kg'].toString();
          if (p['preferred_language'] != null) language = p['preferred_language'].toString();
          if (p['gender'] != null) gender = p['gender'].toString();
        }
        if (g != null) {
          if (g['dietary_goal'] != null) goal = g['dietary_goal'].toString();
          if (g['activity_level'] != null) activity = g['activity_level'].toString();
        }
        if (pref != null && pref['dietary_preference'] != null) {
          preference = pref['dietary_preference'].toString();
        }
        if (alg != null && alg['allergies'] is List) {
          allergies.text = (alg['allergies'] as List).join(', ');
        }
        if (con != null && con['granted'] == true) {
          consent = true;
        }
      });
    } catch (_) {
      // Non-fatal: user can still enter fields manually.
    }
  }

  Future<void> save() async {
    if (!consent) {
      setState(() => error = context.text(
        'Consent is required before storing health-related goals.',
        'স্বাস্থ্য-সংক্রান্ত লক্ষ্য সংরক্ষণের আগে সম্মতি দেওয়া আবশ্যক।',
      ));
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) {
        throw StateError('Your session has expired. Please log in again.');
      }
      final profile = <String, dynamic>{
        'id': user.id,
        'full_name': name.text.trim().isEmpty ? (user.email ?? 'FoodLens User') : name.text.trim(),
        'preferred_language': language,
        'gender': gender,
        'onboarding_completed': true,
      };
      if (dob.text.trim().isNotEmpty) profile['date_of_birth'] = dob.text.trim();
      if (height.text.trim().isNotEmpty) profile['height_cm'] = double.parse(height.text.trim());
      if (currentWeight.text.trim().isNotEmpty) {
        profile['current_weight_kg'] = double.parse(currentWeight.text.trim());
      }
      if (goalWeight.text.trim().isNotEmpty) {
        profile['goal_weight_kg'] = double.parse(goalWeight.text.trim());
      }

      await Supabase.instance.client.from('profiles').upsert(profile, onConflict: 'id');
      await Supabase.instance.client.from('user_goals').upsert(
        {'user_id': user.id, 'activity_level': activity, 'dietary_goal': goal},
        onConflict: 'user_id',
      );
      await Supabase.instance.client.from('user_preferences').upsert(
        {'user_id': user.id, 'dietary_preference': preference},
        onConflict: 'user_id',
      );
      await Supabase.instance.client.from('user_allergies').upsert(
        {
          'user_id': user.id,
          'allergies': allergies.text.split(',').map((item) => item.trim()).where((item) => item.isNotEmpty).toList(),
        },
        onConflict: 'user_id',
      );
      await Supabase.instance.client.from('user_consents').upsert(
        {'user_id': user.id, 'consent_type': 'health_data', 'granted': true},
        onConflict: 'user_id,consent_type',
      );

      ref.read(localeProvider.notifier).state = Locale(language);
      ref.invalidate(profileProvider);
      ref.invalidate(dailyMealsProvider);
      ref.invalidate(weeklySummaryProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.text('Profile saved!', 'প্রোফাইল সেভ হয়েছে!'))),
        );
        context.go('/home');
      }
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.text('Profile setup', 'প্রোফাইল সেটআপ'))),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (step == 0) ...[
                  TextField(
                    controller: name,
                    decoration: InputDecoration(labelText: context.text('Full name', 'পূর্ণ নাম')),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: dob,
                    decoration: InputDecoration(labelText: context.text('Date of birth (YYYY-MM-DD)', 'জন্ম তারিখ (YYYY-MM-DD)')),
                    keyboardType: TextInputType.datetime,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: InputDecoration(labelText: context.text('Gender', 'লিঙ্গ')),
                    items: [
                      DropdownMenuItem(value: 'male', child: Text(context.text('Male', 'পুরুষ'))),
                      DropdownMenuItem(value: 'female', child: Text(context.text('Female', 'নারী'))),
                      DropdownMenuItem(value: 'other', child: Text(context.text('Other', 'অন্যান্য'))),
                    ],
                    onChanged: (v) => setState(() => gender = v!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: height,
                    decoration: InputDecoration(labelText: context.text('Height (cm, optional)', 'উচ্চতা (সে.মি., ঐচ্ছিক)')),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: currentWeight,
                    decoration: InputDecoration(labelText: context.text('Current weight (kg, optional)', 'বর্তমান ওজন (কেজি, ঐচ্ছিক)')),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: goalWeight,
                    decoration: InputDecoration(labelText: context.text('Goal weight (kg, optional)', 'লক্ষ্য ওজন (কেজি, ঐচ্ছিক)')),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: language,
                    decoration: InputDecoration(labelText: context.text('Language', 'ভাষা')),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
                    ],
                    onChanged: (v) => setState(() => language = v!),
                  ),
                ] else if (step == 1) ...[
                  DropdownButtonFormField<String>(
                    value: goal,
                    decoration: InputDecoration(labelText: context.text('Dietary goal', 'খাদ্য লক্ষ্য')),
                    items: [
                      DropdownMenuItem(value: 'maintain', child: Text(context.text('Maintain weight', 'ওজন ধরে রাখা'))),
                      DropdownMenuItem(value: 'lose_gradually', child: Text(context.text('Gradual weight loss', 'ধীরে ওজন কমানো'))),
                      DropdownMenuItem(value: 'gain_gradually', child: Text(context.text('Gradual weight gain', 'ধীরে ওজন বাড়ানো'))),
                      DropdownMenuItem(value: 'healthy_eating', child: Text(context.text('General healthy eating', 'সুস্থ খাদ্যাভ্যাস'))),
                    ],
                    onChanged: (v) => setState(() => goal = v!),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: activity,
                    decoration: InputDecoration(labelText: context.text('Activity level', 'শারীরিক পরিশ্রমের মাত্রা')),
                    items: [
                      DropdownMenuItem(value: 'sedentary', child: Text(context.text('Sedentary', 'কম পরিশ্রম'))),
                      DropdownMenuItem(value: 'lightly_active', child: Text(context.text('Lightly active', 'হালকা সক্রিয়'))),
                      DropdownMenuItem(value: 'moderately_active', child: Text(context.text('Moderately active', 'মাঝারি সক্রিয়'))),
                      DropdownMenuItem(value: 'very_active', child: Text(context.text('Very active', 'বেশি সক্রিয়'))),
                      DropdownMenuItem(value: 'extra_active', child: Text(context.text('Extra active', 'অত্যধিক সক্রিয়'))),
                    ],
                    onChanged: (v) => setState(() => activity = v!),
                  ),
                ] else ...[
                  DropdownButtonFormField<String>(
                    value: preference,
                    decoration: InputDecoration(labelText: context.text('Dietary preference', 'খাদ্য পছন্দ')),
                    items: [
                      DropdownMenuItem(value: 'vegetarian', child: Text(context.text('Vegetarian', 'নিরামিষ'))),
                      DropdownMenuItem(value: 'non_vegetarian', child: Text(context.text('Non-vegetarian', 'আমিষ'))),
                      DropdownMenuItem(value: 'vegan', child: Text(context.text('Vegan', 'ভিগান'))),
                      DropdownMenuItem(value: 'other', child: Text(context.text('Other', 'অন্যান্য'))),
                    ],
                    onChanged: (v) => setState(() => preference = v!),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: allergies,
                    decoration: InputDecoration(
                      labelText: context.text('Food allergies (comma separated, optional)', 'খাবার অ্যালার্জি (কমা দিয়ে, ঐচ্ছিক)'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: consent,
                    onChanged: (v) => setState(() => consent = v ?? false),
                    title: Text(context.text(
                      'I consent to storing health-related profile information.',
                      'আমি স্বাস্থ্য-সংক্রান্ত প্রোফাইল তথ্য সংরক্ষণে সম্মতি দিচ্ছি।',
                    )),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (step > 0) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: loading ? null : () => setState(() => step--),
                          child: Text(context.text('Back', 'পেছনে')),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: loading ? null : (step < 2 ? () => setState(() => step++) : save),
                        child: Text(
                          loading
                              ? context.text('Saving...', 'সেভ হচ্ছে...')
                              : (step < 2 ? context.text('Next', 'পরবর্তী') : context.text('Finish setup', 'সেটআপ শেষ করুন')),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}
