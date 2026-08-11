import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../themes/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/medical_disclaimer.dart';
import '../widgets/section_card.dart';
import 'result_screen.dart';

class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({super.key});

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageController = TextEditingController();
  final _conditionsController = TextEditingController();
  final _symptomsController = TextEditingController();
  final _customAnswerController = TextEditingController();
  final _api = ApiService();

  int _setupStep = 0; // 0: Demographics, 1: History, 2: Symptoms
  bool _isInteractiveMode = false;
  bool _submitting = false;

  String? _gender;
  String? _duration;

  // Interactive Conversation State
  final List<Map<String, String>> _conversation = [];
  String? _currentQuestion;
  List<String> _currentOptions = [];
  int _questionNumber = 1;
  int _maxQuestions = 5;

  final List<String> _quickConditions = [
    'None known',
    'Asthma',
    'Diabetes',
    'Hypertension',
    'Heart Disease',
    'Allergies',
  ];

  final List<String> _symptomSuggestions = [
    'Headache & dizziness',
    'High fever & chills',
    'Chest tightness',
    'Abdominal pain',
    'Dry cough & sore throat',
    'Shortness of breath',
  ];

  @override
  void dispose() {
    _ageController.dispose();
    _conditionsController.dispose();
    _symptomsController.dispose();
    _customAnswerController.dispose();
    super.dispose();
  }

  void _nextSetupStep() {
    if (_setupStep == 0) {
      if (_ageController.text.isEmpty || _gender == null) {
        _showSnackBar('Please enter your age and select your gender.');
        return;
      }
      final age = int.tryParse(_ageController.text);
      if (age == null || age < 1 || age > 129) {
        _showSnackBar('Please enter a valid age between 1 and 129.');
        return;
      }
    } else if (_setupStep == 1) {
      if (_conditionsController.text.trim().isEmpty) {
        _showSnackBar('Please specify medical history or select "None known".');
        return;
      }
    }

    if (_setupStep < 2) {
      setState(() => _setupStep++);
    } else {
      _startGuidedAssessment();
    }
  }

  void _previousSetupStep() {
    if (_setupStep > 0) {
      setState(() => _setupStep--);
    }
  }

  void _addConditionTag(String condition) {
    final current = _conditionsController.text.trim();
    if (condition == 'None known') {
      _conditionsController.text = 'None known';
    } else if (current.isEmpty || current == 'None known') {
      _conditionsController.text = condition;
    } else if (!current.contains(condition)) {
      _conditionsController.text = '$current, $condition';
    }
    setState(() {});
  }

  void _addSymptomSuggestion(String suggestion) {
    final current = _symptomsController.text.trim();
    if (current.isEmpty) {
      _symptomsController.text = suggestion;
    } else if (!current.contains(suggestion)) {
      _symptomsController.text = '$current, $suggestion';
    }
    setState(() {});
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.emergencyRed : null,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  Future<void> _startGuidedAssessment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_symptomsController.text.trim().length < 3) {
      _showSnackBar('Please describe your symptoms in at least 3 characters.');
      return;
    }

    setState(() {
      _submitting = true;
      _isInteractiveMode = true;
    });

    await _fetchNextInteractiveQuestion();
  }

  Future<void> _submitAnswer(String answerText) async {
    final trimmedAnswer = answerText.trim();
    if (trimmedAnswer.isEmpty) {
      _showSnackBar('Please select an option or enter an answer.');
      return;
    }

    if (_currentQuestion != null) {
      _conversation.add({
        'question': _currentQuestion!,
        'answer': trimmedAnswer,
      });
    }

    _customAnswerController.clear();
    setState(() => _submitting = true);

    await _fetchNextInteractiveQuestion();
  }

  Future<void> _fetchNextInteractiveQuestion() async {
    try {
      final token = context.read<AuthProvider>().token!;
      final fullSymptoms = _duration != null && _duration!.isNotEmpty
          ? '${_symptomsController.text.trim()} (Duration: $_duration)'
          : _symptomsController.text.trim();

      final response = await _api.submitInteractiveTriage(
        token: token,
        age: int.parse(_ageController.text),
        gender: _gender!,
        medicalHistory: _conditionsController.text.trim(),
        symptoms: fullSymptoms,
        conversation: _conversation,
      );

      if (!mounted) return;

      if (response.isComplete && response.assessment != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ResultScreen(assessment: response.assessment!),
          ),
        );
      } else {
        setState(() {
          _currentQuestion = response.question ??
              'Are you experiencing any other significant symptoms?';
          _currentOptions = response.options;
          _questionNumber = response.questionNumber ?? (_conversation.length + 1);
          _maxQuestions = response.maxQuestions ?? 5;
          _submitting = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        _showSnackBar(error.message, isError: true);
        setState(() => _submitting = false);
      }
    } catch (_) {
      if (mounted) {
        _showSnackBar(
          'Connection error. Please try submitting again.',
          isError: true,
        );
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isInteractiveMode
              ? 'AI Guided Assessment'
              : 'Symptom Assessment',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.contentWidth(context),
            ),
            child: _isInteractiveMode
                ? _buildInteractiveView()
                : _buildSetupView(),
          ),
        ),
      ),
    );
  }

  Widget _buildSetupView() {
    final stepTitles = ['Patient Profile', 'Medical History', 'Symptom Details'];
    final stepIcons = [
      Icons.person_outline_rounded,
      Icons.medical_information_outlined,
      Icons.sick_outlined,
    ];

    return Form(
      key: _formKey,
      child: Column(
        children: [
          // Progress Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          stepIcons[_setupStep],
                          size: 18,
                          color: AppTheme.primaryTeal,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          stepTitles[_setupStep],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Step ${_setupStep + 1} of 3',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_setupStep + 1) / 3,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    color: AppTheme.primaryTeal,
                  ),
                ),
              ],
            ),
          ),

          // Setup Form Steps
          Expanded(
            child: ListView(
              padding: Responsive.pagePadding(context),
              children: [
                if (_setupStep == 0) _buildStepOne(),
                if (_setupStep == 1) _buildStepTwo(),
                if (_setupStep == 2) _buildStepThree(),
                const SizedBox(height: 20),
                const MedicalDisclaimer(),
              ],
            ),
          ),

          // Bottom Navigation Buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppTheme.cardBorderColor),
              ),
            ),
            child: Row(
              children: [
                if (_setupStep > 0)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : _previousSetupStep,
                      child: const Text('Back'),
                    ),
                  ),
                if (_setupStep > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _nextSetupStep,
                    child: _submitting
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _setupStep == 2
                                ? 'Start Guided Assessment'
                                : 'Continue',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepOne() {
    return SectionCard(
      title: 'Demographic Information',
      subtitle: 'Used for age-appropriate triage analysis',
      icon: Icons.person_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Age in years',
              hintText: 'e.g. 28',
              prefixIcon: Icon(Icons.cake_outlined),
            ),
            validator: (value) {
              final age = int.tryParse(value ?? '');
              return age == null || age < 1 || age > 129
                  ? 'Enter an age between 1 and 129.'
                  : null;
            },
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            decoration: const InputDecoration(
              labelText: 'Gender / Biological Sex',
              prefixIcon: Icon(Icons.person_search_outlined),
            ),
            items: const [
              DropdownMenuItem(value: 'female', child: Text('Female')),
              DropdownMenuItem(value: 'male', child: Text('Male')),
              DropdownMenuItem(value: 'intersex', child: Text('Intersex')),
              DropdownMenuItem(
                value: 'prefer_not_to_say',
                child: Text('Prefer not to say'),
              ),
            ],
            onChanged: (value) => setState(() => _gender = value),
            validator: (value) =>
                value == null ? 'Please select an option.' : null,
          ),
        ],
      ),
    );
  }

  Widget _buildStepTwo() {
    return SectionCard(
      title: 'Medical Background',
      subtitle: 'Existing conditions or medical history',
      icon: Icons.medical_information_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _conditionsController,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Existing Conditions or Medical History',
              hintText: 'e.g. Asthma, Diabetes, or None known',
              prefixIcon: Icon(Icons.description_outlined),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter "None known" if not applicable.'
                : null,
          ),
          const SizedBox(height: 14),
          const Text(
            'Quick select conditions:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickConditions.map((condition) {
              return ActionChip(
                label: Text(condition),
                avatar: const Icon(Icons.add, size: 14),
                onPressed: () => _addConditionTag(condition),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStepThree() {
    return SectionCard(
      title: 'Current Symptoms',
      subtitle: 'Describe how you feel to begin guided AI assessment',
      icon: Icons.sick_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: _symptomsController,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Primary Symptoms Description',
              hintText: 'Describe your primary symptoms (e.g. severe headache, fever)...',
              alignLabelWithHint: true,
            ),
            validator: (value) => value == null || value.trim().length < 3
                ? 'Please describe your symptoms.'
                : null,
          ),
          const SizedBox(height: 14),
          const Text(
            'Tap common symptom suggestions:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _symptomSuggestions.map((suggestion) {
              return ActionChip(
                label: Text(suggestion),
                avatar: const Icon(Icons.medical_services_outlined, size: 14),
                onPressed: () => _addSymptomSuggestion(suggestion),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _duration,
            decoration: const InputDecoration(
              labelText: 'Symptom Duration (Optional)',
              prefixIcon: Icon(Icons.access_time_outlined),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Less than 24 hours',
                child: Text('Less than 24 hours'),
              ),
              DropdownMenuItem(
                value: '1 - 3 days',
                child: Text('1 - 3 days'),
              ),
              DropdownMenuItem(
                value: '4 - 7 days',
                child: Text('4 - 7 days'),
              ),
              DropdownMenuItem(
                value: 'More than 1 week',
                child: Text('More than 1 week'),
              ),
            ],
            onChanged: (value) => setState(() => _duration = value),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveView() {
    if (_submitting && _currentQuestion == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 48,
                  color: AppTheme.primaryTeal,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'AI Engine Analyzing Symptoms...',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.deepNavy,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Formulating targeted follow-up triage questions',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 32),
              const CircularProgressIndicator(strokeWidth: 3),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // AI Question Progress Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 18,
                        color: AppTheme.primaryTeal,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'AI Follow-up Question $_questionNumber of $_maxQuestions',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'AI Guided',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _questionNumber / _maxQuestions,
                  minHeight: 6,
                  backgroundColor: const Color(0xFFE2E8F0),
                  color: AppTheme.primaryTeal,
                ),
              ),
            ],
          ),
        ),

        // Interactive Q&A Area
        Expanded(
          child: ListView(
            padding: Responsive.pagePadding(context),
            children: [
              // Current Question Card
              SectionCard(
                title: 'Clinical Follow-up Question',
                subtitle: 'Helps narrow down risk level and clinical advice',
                icon: Icons.psychology_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.question_answer_rounded,
                            color: Color(0xFF16A34A),
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _currentQuestion ?? '',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                height: 1.4,
                                color: Color(0xFF14532D),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Tap a quick response chip:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      children: _currentOptions.map((opt) {
                        return ActionChip(
                          elevation: 1,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppTheme.cardBorderColor),
                          label: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              opt,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                          ),
                          onPressed: _submitting ? null : () => _submitAnswer(opt),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Custom Answer Input Box
              SectionCard(
                title: 'Or type custom response',
                icon: Icons.edit_note_rounded,
                child: Column(
                  children: [
                    TextField(
                      controller: _customAnswerController,
                      enabled: !_submitting,
                      decoration: const InputDecoration(
                        hintText: 'Type your response here...',
                        prefixIcon: Icon(Icons.chat_bubble_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _submitAnswer(_customAnswerController.text),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: const Text('Submit Answer'),
                    ),
                  ],
                ),
              ),

              // Conversation Turns Summary Preview
              if (_conversation.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionCard(
                  title: 'Answers Provided So Far',
                  icon: Icons.history_edu_rounded,
                  child: Column(
                    children: _conversation.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final qa = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: AppTheme.primaryTeal.withValues(alpha: 0.15),
                              child: Text(
                                '$idx',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    qa['question'] ?? '',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  Text(
                                    qa['answer'] ?? '',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.deepNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        ),
      ],
    );
  }
}
