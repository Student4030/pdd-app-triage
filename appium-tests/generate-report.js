/**
 * Node.js Wrapper for Appium Excel Test Report Generation
 * Project: PDD AI Symptom Triage System
 */

const { execSync } = require('child_process');
const path = require('path');
const fs = require('fs');

console.log('Generating PDD AI Triage Mobile App Appium E2E Excel Test Suite Report...');

try {
  const pythonScript = path.join(__dirname, 'generate_excel_report.py');
  const output = execSync(`python "${pythonScript}"`, { encoding: 'utf-8' });
  console.log(output);
  
  const reportPath = path.join(__dirname, 'appium_test_cases_report.xlsx');
  if (fs.existsSync(reportPath)) {
    const stats = fs.statSync(reportPath);
    console.log(`Mobile Report generated successfully! Size: ${stats.size} bytes`);
  } else {
    console.error('Mobile Report file was not created.');
  }
} catch (error) {
  console.error('Error executing mobile report generator:', error.message);
  process.exit(1);
}
