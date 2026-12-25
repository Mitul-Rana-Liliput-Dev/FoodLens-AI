import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';

class ProfileOnboardingScreen extends StatefulWidget {
  const ProfileOnboardingScreen({super.key});
  @override
  State<ProfileOnboardingScreen> createState() => _ProfileOnboardingState();
}

class _ProfileOnboardingState extends State<ProfileOnboardingScreen> {
  int step = 0;
  final name = TextEditingController(), dob = TextEditingController(), height = TextEditingController(), currentWeight = TextEditingController(), goalWeight = TextEditingController(), allergies = TextEditingController();
  String language = 'en', goal = 'healthy_eating', preference = 'non_vegetarian', activity = 'moderately_active', gender = 'male';
  bool consent = false, loading = false;
  String? error;

  Future<void> save() async {
    if (!consent) { setState(() => error = 'Consent is required before storing health-related goals.'); return; }
    setState(() { loading = true; error = null; });
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) throw StateError('Your session has expired. Please log in again.');
      final profile = {'full_name': name.text.trim(), 'preferred_language': language, 'gender': gender};
      if (dob.text.trim().isNotEmpty) profile['date_of_birth'] = dob.text.trim();
      if (height.text.trim().isNotEmpty) profile['height_cm'] = double.parse(height.text.trim()).toString();
      if (currentWeight.text.trim().isNotEmpty) profile['current_weight_kg'] = double.parse(currentWeight.text.trim()).toString();
      if (goalWeight.text.trim().isNotEmpty) profile['goal_weight_kg'] = double.parse(goalWeight.text.trim()).toString();
      await Supabase.instance.client.from('profiles').update(profile).eq('id', user.id);
      await Supabase.instance.client.from('user_goals').upsert({'user_id': user.id, 'activity_level': activity, 'dietary_goal': goal}, onConflict: 'user_id');
      await Supabase.instance.client.from('user_preferences').upsert({'user_id': user.id, 'dietary_preference': preference}, onConflict: 'user_id');
      await Supabase.instance.client.from('user_allergies').upsert({'user_id': user.id, 'allergies': allergies.text.split(',').map((item) => item.trim()).where((item) => item.isNotEmpty).toList()}, onConflict: 'user_id');
      await Supabase.instance.client.from('user_consents').upsert({'user_id': user.id, 'consent_type': 'health_data', 'granted': true}, onConflict: 'user_id,consent_type');
      if (mounted) context.go('/home');
    } catch (e) { setState(() => error = e.toString()); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.text('Profile setup', 'প্রোফাইল সেটআপ'))),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          if (step == 0) ...[
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 16),
            TextField(controller: dob, decoration: const InputDecoration(labelText: 'Date of birth (YYYY-MM-DD)'), keyboardType: TextInputType.datetime),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(value: gender, decoration: const InputDecoration(labelText: 'Gender'), items: const [DropdownMenuItem(value: 'male', child: Text('Male')), DropdownMenuItem(value: 'female', child: Text('Female')), DropdownMenuItem(value: 'other', child: Text('Other'))], onChanged: (v) => setState(() => gender = v!)),
            const SizedBox(height: 16),
            TextField(controller: height, decoration: const InputDecoration(labelText: 'Height (cm, optional)'), keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            TextField(controller: currentWeight, decoration: const InputDecoration(labelText: 'Current weight (kg, optional)'), keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            TextField(controller: goalWeight, decoration: const InputDecoration(labelText: 'Goal weight (kg, optional)'), keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(value: language, decoration: const InputDecoration(labelText: 'Language'), items: const [DropdownMenuItem(value: 'en', child: Text('English')), DropdownMenuItem(value: 'bn', child: Text('বাংলা'))], onChanged: (v) => setState(() => language = v!)),
          ] else if (step == 1) ...[
            DropdownButtonFormField<String>(value: goal, decoration: const InputDecoration(labelText: 'Dietary goal'), items: const [DropdownMenuItem(value: 'maintain', child: Text('Maintain weight')), DropdownMenuItem(value: 'lose_gradually', child: Text('Gradual weight loss')), DropdownMenuItem(value: 'gain_gradually', child: Text('Gradual weight gain')), DropdownMenuItem(value: 'healthy_eating', child: Text('General healthy eating'))], onChanged: (v) => setState(() => goal = v!)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(value: activity, decoration: const InputDecoration(labelText: 'Activity level'), items: const [DropdownMenuItem(value: 'sedentary', child: Text('Sedentary')), DropdownMenuItem(value: 'lightly_active', child: Text('Lightly active')), DropdownMenuItem(value: 'moderately_active', child: Text('Moderately active')), DropdownMenuItem(value: 'very_active', child: Text('Very active')), DropdownMenuItem(value: 'extra_active', child: Text('Extra active'))], onChanged: (v) => setState(() => activity = v!)),
          ] else ...[
            DropdownButtonFormField<String>(value: preference, decoration: const InputDecoration(labelText: 'Dietary preference'), items: const [DropdownMenuItem(value: 'vegetarian', child: Text('Vegetarian')), DropdownMenuItem(value: 'non_vegetarian', child: Text('Non-vegetarian')), DropdownMenuItem(value: 'vegan', child: Text('Vegan')), DropdownMenuItem(value: 'other', child: Text('Other'))], onChanged: (v) => setState(() => preference = v!)),
            const SizedBox(height: 16),
            TextField(controller: allergies, decoration: const InputDecoration(labelText: 'Food allergies (comma separated, optional)')),
            CheckboxListTile(value: consent, onChanged: (v) => setState(() => consent = v ?? false), title: const Text('I consent to storing health-related profile information.')),
          ],
          if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 16),
          Row(children: [
            if (step > 0) ...[
              Expanded(child: OutlinedButton(onPressed: loading ? null : () => setState(() => step--), child: Text(context.text('Back', 'পেছনে')))),
              const SizedBox(width: 12),
            ],
            Expanded(child: FilledButton(onPressed: loading ? null : (step < 2 ? () => setState(() => step++) : save), child: Text(step < 2 ? context.text('Next', 'পরবর্তী') : context.text('Finish setup', 'সেটআপ শেষ করুন')))),
          ]),
        ]),
      );
}
