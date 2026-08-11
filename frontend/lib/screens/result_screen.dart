import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/triage_assessment.dart';
import '../themes/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/medical_disclaimer.dart';
import '../widgets/section_card.dart';
import '../widgets/urgency_badge.dart';
import 'assessment_screen.dart';
import 'dashboard_screen.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.assessment});
  final TriageAssessment assessment;

  Color get _severityColor => switch (assessment.urgency.toLowerCase()) {
    'emergency' => AppTheme.emergencyRed,
    'urgent' => AppTheme.urgentOrange,
    _ => AppTheme.routineGreen,
  };

  Color get _severityBgColor => switch (assessment.urgency.toLowerCase()) {
    'emergency' => const Color(0xFFFFEBEE),
    'urgent' => const Color(0xFFFFF3E0),
    _ => const Color(0xFFE0F2F1),
  };

  String get _severityTitle => switch (assessment.urgency.toLowerCase()) {
    'emergency' => 'Emergency Care Required',
    'urgent' => 'Urgent Medical Attention Needed',
    _ => 'Routine Medical Assessment',
  };

  void _copyToClipboard(BuildContext context) {
    Clipboard.setData(ClipboardData(text: assessment.toFormattedText()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text('Full assessment copied to clipboard!'),
          ],
        ),
        backgroundColor: AppTheme.primaryTeal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _showReportExportModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Export & Share Assessment',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepNavy,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.copy_rounded, color: AppTheme.primaryTeal),
              ),
              title: const Text('Copy Clinical Report'),
              subtitle: const Text('Copy full formatted report text to clipboard'),
              onTap: () {
                Navigator.pop(ctx);
                _copyToClipboard(context);
              },
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.picture_as_pdf_outlined, color: AppTheme.primaryTeal),
              ),
              title: const Text('Export Printable Report'),
              subtitle: const Text('View and preview formatted printable summary'),
              onTap: () {
                Navigator.pop(ctx);
                _showPrintablePreview(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showPrintablePreview(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Row(
          children: [
            Icon(Icons.picture_as_pdf_outlined, color: AppTheme.primaryTeal),
            SizedBox(width: 8),
            Text('Clinical Report Preview'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              assessment.toFormattedText(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _copyToClipboard(context);
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Text'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final confidenceColor = switch (assessment.confidenceLevel.toLowerCase()) {
      'high' => const Color(0xFF16A34A),
      'low' => AppTheme.urgentOrange,
      _ => const Color(0xFF2563EB),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assessment Result'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Export / Share',
            onPressed: () => _showReportExportModal(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.contentWidth(context),
            ),
            child: ListView(
              padding: Responsive.pagePadding(context),
              children: [
                // Urgency Hero Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _severityBgColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _severityColor.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          UrgencyBadge(urgency: assessment.urgency),
                          Wrap(
                            spacing: 6,
                            children: [
                              // Confidence Badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: confidenceColor.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.bar_chart_rounded,
                                      size: 13,
                                      color: confidenceColor,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${assessment.confidenceLevel} Confidence',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: confidenceColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Source Badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome,
                                      size: 13,
                                      color: AppTheme.primaryTeal,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      assessment.source == 'gemini'
                                          ? 'Gemini AI'
                                          : 'Rule Fallback',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.deepNavy,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _severityTitle,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: _severityColor,
                              letterSpacing: -0.3,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'This is an AI decision-support preliminary risk categorization based on reported symptoms.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF475569),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Reported Symptoms & Summary Section Card
                SectionCard(
                  title: 'Clinical Summary',
                  subtitle: 'Empathetic synthesis of symptoms and clinical context',
                  icon: Icons.assignment_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Reported Patient Symptoms & Q&A:',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              assessment.symptoms,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        assessment.summary,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2-3 Possible Conditions Card (Differential possibilities)
                if (assessment.possibleConditions.isNotEmpty) ...[
                  SectionCard(
                    title: 'Possible Conditions to Discuss',
                    subtitle: 'Plausible causes to explore with your doctor (Not a diagnosis)',
                    icon: Icons.search_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: assessment.possibleConditions
                          .map(
                            (cond) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.medical_information_outlined,
                                      size: 18,
                                      color: AppTheme.primaryTeal,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        cond,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppTheme.deepNavy,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Clinical Reasoning Card
                if (assessment.clinicalReasoning.isNotEmpty) ...[
                  SectionCard(
                    title: 'Clinical Reasoning',
                    subtitle: 'Explanation behind the assigned urgency and risk rating',
                    icon: Icons.psychology_outlined,
                    child: Text(
                      assessment.clinicalReasoning,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Home Care Advice Card
                if (assessment.homeCareAdvice.isNotEmpty) ...[
                  SectionCard(
                    title: 'Home Care & Symptom Management',
                    subtitle: 'Practical comfort measures while monitoring symptoms',
                    icon: Icons.home_repair_service_outlined,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Text(
                        assessment.homeCareAdvice,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Recommended Next Steps Card
                SectionCard(
                  title: 'Recommended Action Steps',
                  subtitle: 'Actionable clinical advice for your category',
                  icon: Icons.medical_services_outlined,
                  child: Text(
                    assessment.nextSteps.isNotEmpty
                        ? assessment.nextSteps
                        : assessment.advice,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // When to Consult Doctor Card
                if (assessment.whenToConsultDoctor.isNotEmpty) ...[
                  SectionCard(
                    title: 'When to Consult a Doctor',
                    subtitle: 'Timeline and triggers for physician consultation',
                    icon: Icons.access_time_outlined,
                    child: Text(
                      assessment.whenToConsultDoctor,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // When Emergency Care Required Card
                if (assessment.whenEmergencyRequired.isNotEmpty || assessment.redFlags.isNotEmpty) ...[
                  SectionCard(
                    title: 'When Emergency Care is Mandatory',
                    subtitle: 'Immediate red-flag warning signs requiring emergency care',
                    icon: Icons.warning_amber_rounded,
                    borderColor: AppTheme.emergencyRed.withValues(alpha: 0.4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (assessment.whenEmergencyRequired.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              assessment.whenEmergencyRequired,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: AppTheme.emergencyRed,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ...assessment.redFlags.map(
                          (flag) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 16,
                                  color: AppTheme.emergencyRed,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    flag,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.emergencyRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Medical Disclaimer Card
                const MedicalDisclaimer(),
                const SizedBox(height: 24),

                // Action Toolbar Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _copyToClipboard(context),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy Report'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showReportExportModal(context),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                        label: const Text('Export PDF'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const DashboardScreen()),
                    (_) => false,
                  ),
                  child: const Text('Back to Dashboard'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AssessmentScreen(),
                    ),
                  ),
                  child: const Text('Start Another Assessment'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
