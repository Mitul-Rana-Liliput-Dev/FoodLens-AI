import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import 'auth_providers.dart';

final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));

final apiClientProvider = Provider<FoodLensApiClient>((ref) {
  final configured = ref.watch(supabaseConfiguredProvider);
  return FoodLensApiClient(supabaseConfigured: configured);
});

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

String formatDateIso(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

final dailyMealsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final date = ref.watch(selectedDateProvider);
  final client = ref.watch(apiClientProvider);
  return client.getMealsForDate(formatDateIso(date));
});

final weeklySummaryProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final client = ref.watch(apiClientProvider);
  return client.getWeeklySummary(days: 7);
});

final profileProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final client = ref.watch(apiClientProvider);
  return client.getProfile();
});
