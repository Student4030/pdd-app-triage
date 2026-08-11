import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/triage_assessment.dart';
import '../models/user_model.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AuthResponse {
  const AuthResponse({required this.user, required this.token});
  final UserModel user;
  final String token;
}

class InteractiveTriageResponse {
  const InteractiveTriageResponse({
    required this.isComplete,
    this.question,
    this.options = const [],
    this.questionNumber,
    this.maxQuestions,
    this.assessment,
  });

  final bool isComplete;
  final String? question;
  final List<String> options;
  final int? questionNumber;
  final int? maxQuestions;
  final TriageAssessment? assessment;

  factory InteractiveTriageResponse.fromJson(Map<String, dynamic> json) =>
      InteractiveTriageResponse(
        isComplete: json['is_complete'] as bool? ?? false,
        question: json['question'] as String?,
        options: (json['options'] as List<dynamic>? ?? []).cast<String>(),
        questionNumber: json['question_number'] as int?,
        maxQuestions: json['max_questions'] as int?,
        assessment: json['assessment'] != null
            ? TriageAssessment.fromJson(
                json['assessment'] as Map<String, dynamic>,
              )
            : null,
      );
}

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  String get _baseUrl =>
      kIsWeb || defaultTargetPlatform != TargetPlatform.android
          ? 'http://127.0.0.1:5000'
          : 'http://10.0.2.2:5000';

  Future<AuthResponse> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final data = await _post('/api/auth/register', {
      'full_name': fullName,
      'email': email,
      'password': password,
    });
    return AuthResponse(
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
      token: data['access_token'] as String,
    );
  }

  Future<AuthResponse> login({
    required String email,
    required String password,
  }) async {
    final data = await _post('/api/auth/login', {
      'email': email,
      'password': password,
    });
    return AuthResponse(
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
      token: data['access_token'] as String,
    );
  }

  Future<TriageAssessment> submitTriage({
    required String token,
    required int age,
    required String gender,
    required String medicalHistory,
    required String symptoms,
  }) async {
    final data = await _post('/api/triage', {
      'age': age,
      'biological_sex': gender,
      'medical_history': medicalHistory,
      'symptoms': symptoms,
    }, token: token);
    return TriageAssessment.fromJson(
      data['assessment'] as Map<String, dynamic>,
    );
  }

  Future<InteractiveTriageResponse> submitInteractiveTriage({
    required String token,
    required int age,
    required String gender,
    required String medicalHistory,
    required String symptoms,
    required List<Map<String, String>> conversation,
  }) async {
    final data = await _post('/api/triage/interactive', {
      'age': age,
      'biological_sex': gender,
      'medical_history': medicalHistory,
      'symptoms': symptoms,
      'conversation': conversation,
    }, token: token);
    return InteractiveTriageResponse.fromJson(data);
  }

  Future<List<TriageAssessment>> fetchHistory(String token) async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/api/triage/history'),
      headers: _headers(token),
    );
    final data = _decode(response);
    return (data['assessments'] as List<dynamic>)
        .map((item) => TriageAssessment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final response = await _client.post(
      Uri.parse('$_baseUrl$path'),
      headers: _headers(token),
      body: jsonEncode(body),
    );
    return _decode(response);
  }

  Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Map<String, dynamic> _decode(http.Response response) {
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(data['error'] as String? ?? 'Something went wrong.');
    }
    return data;
  }
}
