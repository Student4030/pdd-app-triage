class TriageAssessment {
  const TriageAssessment({
    required this.id,
    required this.symptoms,
    required this.urgency,
    required this.summary,
    required this.advice,
    required this.redFlags,
    required this.createdAt,
    this.duration,
    this.age,
    this.biologicalSex,
    this.medicalHistory,
    this.source,
    this.possibleConditions = const [],
    this.clinicalReasoning = '',
    this.confidenceLevel = 'Medium',
    this.homeCareAdvice = '',
    this.nextSteps = '',
    this.whenToConsultDoctor = '',
    this.whenEmergencyRequired = '',
    this.disclaimer = '',
  });

  final int id;
  final String symptoms;
  final String urgency;
  final String summary;
  final String advice;
  final List<String> redFlags;
  final String createdAt;
  final String? duration;
  final int? age;
  final String? biologicalSex;
  final String? medicalHistory;
  final String? source;

  final List<String> possibleConditions;
  final String clinicalReasoning;
  final String confidenceLevel;
  final String homeCareAdvice;
  final String nextSteps;
  final String whenToConsultDoctor;
  final String whenEmergencyRequired;
  final String disclaimer;

  factory TriageAssessment.fromJson(Map<String, dynamic> json) =>
      TriageAssessment(
        id: json['id'] as int,
        symptoms: json['symptoms'] as String? ?? '',
        urgency: json['urgency'] as String? ?? 'routine',
        summary: json['summary'] as String? ?? '',
        advice: json['advice'] as String? ?? '',
        redFlags: (json['red_flags'] as List<dynamic>? ?? []).cast<String>(),
        createdAt: json['created_at'] as String? ?? '',
        duration: json['duration'] as String?,
        age: json['age'] as int?,
        biologicalSex: json['biological_sex'] as String?,
        medicalHistory: json['medical_history'] as String?,
        source: json['source'] as String?,
        possibleConditions:
            (json['possible_conditions'] as List<dynamic>? ?? []).cast<String>(),
        clinicalReasoning: json['clinical_reasoning'] as String? ?? '',
        confidenceLevel: json['confidence_level'] as String? ?? 'Medium',
        homeCareAdvice: json['home_care_advice'] as String? ?? '',
        nextSteps: json['next_steps'] as String? ?? '',
        whenToConsultDoctor: json['when_to_consult_doctor'] as String? ?? '',
        whenEmergencyRequired: json['when_emergency_required'] as String? ?? '',
        disclaimer: json['disclaimer'] as String? ?? '',
      );

  String toFormattedText() {
    final buffer = StringBuffer();
    buffer.writeln('========================================');
    buffer.writeln('AI CLINICAL SYMPTOM TRIAGE ASSESSMENT');
    buffer.writeln('========================================\n');
    buffer.writeln('Date: $createdAt');
    buffer.writeln('Urgency Category: ${urgency.toUpperCase()}');
    buffer.writeln('Assessment Confidence: $confidenceLevel');
    buffer.writeln('Source: ${source == "gemini" ? "Google Gemini AI" : "Rule Fallback"}\n');
    buffer.writeln('--- PATIENT SYMPTOMS ---');
    buffer.writeln(symptoms);
    if (age != null) buffer.writeln('Age: $age');
    if (biologicalSex != null) buffer.writeln('Biological Sex: $biologicalSex');
    if (medicalHistory != null) buffer.writeln('Medical History: $medicalHistory');
    buffer.writeln('\n--- CLINICAL SUMMARY ---');
    buffer.writeln(summary);
    if (possibleConditions.isNotEmpty) {
      buffer.writeln('\n--- POSSIBLE CONDITIONS TO DISCUSS WITH DOCTOR ---');
      for (final cond in possibleConditions) {
        buffer.writeln('• $cond');
      }
    }
    if (clinicalReasoning.isNotEmpty) {
      buffer.writeln('\n--- CLINICAL REASONING ---');
      buffer.writeln(clinicalReasoning);
    }
    if (homeCareAdvice.isNotEmpty) {
      buffer.writeln('\n--- HOME CARE & COMFORT ADVICE ---');
      buffer.writeln(homeCareAdvice);
    }
    if (nextSteps.isNotEmpty || advice.isNotEmpty) {
      buffer.writeln('\n--- RECOMMENDED CARE ACTION ---');
      buffer.writeln(nextSteps.isNotEmpty ? nextSteps : advice);
    }
    if (redFlags.isNotEmpty) {
      buffer.writeln('\n--- WARNING FLAGS IDENTIFIED ---');
      for (final flag in redFlags) {
        buffer.writeln('⚠ $flag');
      }
    }
    if (whenToConsultDoctor.isNotEmpty) {
      buffer.writeln('\n--- WHEN TO CONSULT A DOCTOR ---');
      buffer.writeln(whenToConsultDoctor);
    }
    if (whenEmergencyRequired.isNotEmpty) {
      buffer.writeln('\n--- WHEN EMERGENCY CARE IS MANDATORY ---');
      buffer.writeln(whenEmergencyRequired);
    }
    buffer.writeln('\n----------------------------------------');
    buffer.writeln('DISCLAIMER: This document is for informational triage routing only and is not a medical diagnosis.');
    return buffer.toString();
  }
}
