import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class FoodLensApiClient {
  FoodLensApiClient({
    String? baseUrl,
    required bool supabaseConfigured,
  })  : _baseUrl = (baseUrl ??
                const String.fromEnvironment(
                  'API_BASE_URL',
                  defaultValue: 'http://127.0.0.1:8000/api/v1',
                ))
            .replaceAll(RegExp(r'/+$'), ''),
        _supabaseConfigured = supabaseConfigured;

  final String _baseUrl;
  final bool _supabaseConfigured;

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (_supabaseConfigured) {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode == 204) return null;
    dynamic body;
    try {
      body = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      body = response.body;
    }
    if (response.statusCode >= 400) {
      var detail = 'Request failed (${response.statusCode})';
      if (body is Map<String, dynamic> && body['detail'] != null) {
        detail = body['detail'].toString();
      }
      throw ApiException(detail, statusCode: response.statusCode);
    }
    return body;
  }

  Future<Map<String, dynamic>> analyzeMealImage({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    bool saveImage = true,
  }) async {
    final uri = Uri.parse('$_baseUrl/scans/analyze');
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_headers(jsonBody: false))
      ..fields['save_image'] = saveImage.toString()
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        ),
      );
    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<List<Map<String, dynamic>>> getScans({int limit = 20}) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/scans?limit=$limit'),
      headers: _headers(),
    );
    return List<Map<String, dynamic>>.from(_decode(response) as List);
  }

  Future<Map<String, dynamic>> getMealsForDate(String dateIso) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/meals?date=$dateIso'),
      headers: _headers(),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> logMeal({
    String? scanId,
    required String mealType,
    required String mealDate,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final payload = <String, dynamic>{
      'meal_type': mealType,
      'meal_date': mealDate,
      'items': items,
    };
    if (scanId != null) payload['scan_id'] = scanId;
    if (notes != null && notes.trim().isNotEmpty) payload['notes'] = notes.trim();

    final response = await http.post(
      Uri.parse('$_baseUrl/meals'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<void> deleteMeal(String mealId) async {
    final response = await http.delete(
      Uri.parse('$_baseUrl/meals/$mealId'),
      headers: _headers(),
    );
    _decode(response);
  }

  Future<Map<String, dynamic>> getMealTargets() async {
    final response = await http.get(
      Uri.parse('$_baseUrl/meals/targets'),
      headers: _headers(),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> updateMealTargets({
    required int dailyCalorieTarget,
    double? proteinTargetG,
    double? carbsTargetG,
    double? fatTargetG,
  }) async {
    final response = await http.put(
      Uri.parse('$_baseUrl/meals/targets'),
      headers: _headers(),
      body: jsonEncode({
        'daily_calorie_target': dailyCalorieTarget,
        if (proteinTargetG != null) 'protein_target_g': proteinTargetG,
        if (carbsTargetG != null) 'carbs_target_g': carbsTargetG,
        if (fatTargetG != null) 'fat_target_g': fatTargetG,
      }),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> getWeeklySummary({int days = 7}) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/meals/summary?days=$days'),
      headers: _headers(),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> searchFoods(String query) async {
    final trimmed = query.trim();
    final uri = trimmed.isEmpty
        ? Uri.parse('$_baseUrl/foods?page_size=30')
        : Uri.parse('$_baseUrl/foods/search?q=${Uri.encodeQueryComponent(trimmed)}');
    final response = await http.get(uri, headers: _headers());
    final decoded = _decode(response);
    if (decoded is List) {
      return {'items': decoded};
    }
    return Map<String, dynamic>.from(decoded as Map);
  }

  Future<Map<String, dynamic>> getFoodDetails(String foodId) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/foods/$foodId/details'),
      headers: _headers(),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await http.get(
      Uri.parse('$_baseUrl/profiles/me'),
      headers: _headers(),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> payload) async {
    final response = await http.put(
      Uri.parse('$_baseUrl/profiles/me'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    return Map<String, dynamic>.from(_decode(response) as Map);
  }

  Future<void> deleteAccount() async {
    final response = await http.delete(
      Uri.parse('$_baseUrl/auth/me'),
      headers: _headers(),
    );
    _decode(response);
  }
}
