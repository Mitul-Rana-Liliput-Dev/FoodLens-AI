import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AnalysisFeedbackWidget extends StatefulWidget {
  const AnalysisFeedbackWidget({required this.originalResult, this.scanId, super.key});
  final Map<String, dynamic> originalResult;
  final String? scanId;

  @override
  State<AnalysisFeedbackWidget> createState() => _AnalysisFeedbackWidgetState();
}

class _AnalysisFeedbackWidgetState extends State<AnalysisFeedbackWidget> {
  String? outcome;
  final correction = TextEditingController();
  final problems = <String>{};
  bool submitted = false;
  bool submitting = false;
  String? errorMessage;

  Future<void> submit() async {
    if (outcome == null) return;
    setState(() {
      submitting = true;
      errorMessage = null;
    });
    try {
      await Supabase.instance.client.from('ai_analysis_feedback').insert({
        'user_id': Supabase.instance.client.auth.currentUser!.id,
        'scan_id': widget.scanId,
        'outcome': outcome,
        'problem_types': problems.toList(),
        'correction': correction.text.trim().isEmpty ? null : correction.text.trim(),
        'original_result': jsonDecode(jsonEncode(widget.originalResult)),
      });
      if (mounted) setState(() => submitted = true);
    } catch (_) {
      if (mounted) setState(() => errorMessage = 'Unable to submit feedback right now.');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (submitted) return const Text('Thank you for helping us improve.');
    const options = {
      'accurate': 'Yes, accurate',
      'partially_accurate': 'Partially accurate',
      'incorrect': 'No, incorrect',
    };
    const problemLabels = {
      'wrong_food_detected': 'Wrong food detected',
      'missing_food_item': 'Missing food item',
      'wrong_food_name': 'Wrong food name',
      'incorrect_portion': 'Incorrect portion estimate',
      'incorrect_ingredients': 'Incorrect ingredients',
      'incorrect_nutrition': 'Incorrect nutritional information',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Was this food analysis helpful?'),
          ...options.entries.map((entry) => RadioListTile<String>(
            value: entry.key,
            groupValue: outcome,
            title: Text(entry.value),
            onChanged: (value) => setState(() => outcome = value),
          )),
          if (outcome != 'accurate') ...[
            ...problemLabels.entries.map((entry) => CheckboxListTile(
              value: problems.contains(entry.key),
              title: Text(entry.value),
              onChanged: (value) => setState(() => value == true ? problems.add(entry.key) : problems.remove(entry.key)),
            )),
            TextField(controller: correction, maxLines: 3, decoration: const InputDecoration(labelText: 'Suggest a correction (optional)')),
          ],
          if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          FilledButton(
            onPressed: (submitting || outcome == null) ? null : submit,
            child: Text(submitting ? 'Submitting...' : 'Submit'),
          ),
        ]),
      ),
    );
  }
}
