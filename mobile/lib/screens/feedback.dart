import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final subject = TextEditingController();
  final description = TextEditingController();
  String category = 'general';
  int? rating;
  bool loading = false;
  String? message;

  Future<void> submit() async {
    if (subject.text.trim().isEmpty || description.text.trim().isEmpty) {
      setState(() => message = 'Please provide a subject and description.');
      return;
    }
    setState(() { loading = true; message = null; });
    try {
      await Supabase.instance.client.from('user_feedback').insert({
        'user_id': Supabase.instance.client.auth.currentUser!.id,
        'category': category,
        'rating': rating,
        'subject': subject.text.trim(),
        'description': description.text.trim(),
      });
      if (mounted) setState(() => message = 'Thank you. Your feedback was submitted.');
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to submit feedback right now.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Feedback')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          DropdownButtonFormField<String>(
            value: category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: const [
              DropdownMenuItem(value: 'general', child: Text('General')),
              DropdownMenuItem(value: 'bug', child: Text('Bug')),
              DropdownMenuItem(value: 'feature_request', child: Text('Feature request')),
              DropdownMenuItem(value: 'ui_ux', child: Text('UI/UX')),
              DropdownMenuItem(value: 'food_recognition', child: Text('Food recognition')),
              DropdownMenuItem(value: 'nutrition', child: Text('Nutrition')),
              DropdownMenuItem(value: 'portion_estimate', child: Text('Portion estimate')),
              DropdownMenuItem(value: 'performance', child: Text('Performance')),
            ],
            onChanged: (value) => setState(() => category = value!),
          ),
          const SizedBox(height: 16),
          Text('Rating (optional)', style: Theme.of(context).textTheme.titleMedium),
          Wrap(children: List.generate(5, (index) => IconButton(
            onPressed: () => setState(() => rating = index + 1),
            icon: Icon(index < (rating ?? 0) ? Icons.star : Icons.star_border),
          ))),
          TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject')),
          const SizedBox(height: 16),
          TextField(controller: description, maxLines: 5, decoration: const InputDecoration(labelText: 'What would you like us to know?')),
          if (message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(message!)),
          const SizedBox(height: 16),
          FilledButton(onPressed: loading ? null : submit, child: Text(loading ? 'Submitting...' : 'Submit feedback')),
          TextButton(onPressed: () => context.push('/feedback/history'), child: const Text('View my feedback')),
        ]),
      );
}

class FeedbackHistoryScreen extends StatelessWidget {
  const FeedbackHistoryScreen({super.key});
  Future<List<Map<String, dynamic>>> load() async {
    final response = await Supabase.instance.client
        .from('user_feedback')
        .select('subject,category,status,admin_response,created_at')
        .eq('user_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My feedback')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: load(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            if (snapshot.data!.isEmpty) return const Center(child: Text('No feedback submitted yet.'));
            return ListView.builder(
              itemCount: snapshot.data!.length,
              itemBuilder: (_, index) {
                final item = snapshot.data![index];
                return ListTile(
                  title: Text(item['subject'] as String),
                  subtitle: Text('${item['category']} · ${item['status']}\n${item['admin_response'] ?? ''}'),
                  isThreeLine: true,
                );
              },
            );
          },
        ),
      );
}
