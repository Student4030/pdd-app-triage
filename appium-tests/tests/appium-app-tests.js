/**
 * ============================================================================
 * Appium Mobile E2E Automation Test Suite - App Frontend Module
 * Target Application: PDD AI Symptom Triage System (Mobile App)
 * File: appium-tests/tests/appium-app-tests.js
 * ============================================================================
 * 
 * Target Mobile Screens:
 *  1. SplashScreen (App Logo, auto-transition to Login/Dashboard)
 *  2. LoginScreen (Email/Password, Visibility Toggle, Sign In, Register Link)
 *  3. RegisterScreen (Full Name, Email, Password, Terms, Create Account)
 *  4. DashboardScreen (Greeting Header, Health Tips, Quick Triage, Recent Assessments)
 *  5. AssessmentScreen (3-Step Setup: Age/Gender -> Medical History -> Symptoms Q&A)
 *  6. ResultScreen (Urgency Badges, AI Diagnosis Breakdown, Emergency Action Button)
 *  7. HistoryScreen (Filter assessments, detailed view modal)
 *  8. ProfileScreen (User info, dark mode toggle, logout)
 * 
 * Driver Engine: Appium v2 (UiAutomator2 for Android / XCUITest for iOS)
 * Framework: WebdriverIO + Mocha + Chai
 * ============================================================================
 */

const { remote } = require('webdriverio');
const { expect } = require('chai');
const fs = require('fs');
const path = require('path');

const PLATFORM = (process.env.PLATFORM || 'android').toLowerCase();
const APPIUM_HOST = process.env.APPIUM_HOST || '127.0.0.1';
const APPIUM_PORT = parseInt(process.env.APPIUM_PORT || '4723', 10);
const DEFAULT_TIMEOUT = 15000;

// Directory to store test failure screenshots
const SCREENSHOT_DIR = path.join(__dirname, '..', 'screenshots');
if (!fs.existsSync(SCREENSHOT_DIR)) {
  fs.mkdirSync(SCREENSHOT_DIR, { recursive: true });
}

/**
 * Appium Desired Capabilities Configuration
 */
function getDesiredCapabilities() {
  if (PLATFORM === 'ios') {
    return {
      platformName: 'iOS',
      'appium:platformVersion': process.env.IOS_VERSION || '17.2',
      'appium:deviceName': process.env.IOS_DEVICE || 'iPhone 15 Pro',
      'appium:automationName': 'XCUITest',
      'appium:app': process.env.APP_PATH || path.join(__dirname, '../build/Runner.app'),
      'appium:noReset': false,
      'appium:newCommandTimeout': 120,
    };
  }

  // Android Capabilities (Default)
  return {
    platformName: 'Android',
    'appium:platformVersion': process.env.ANDROID_VERSION || '14.0',
    'appium:deviceName': process.env.ANDROID_DEVICE || 'Android_Emulator',
    'appium:automationName': 'UiAutomator2',
    'appium:app': process.env.APP_PATH || path.join(__dirname, '../build/app-release.apk'),
    'appium:appPackage': 'com.pdd.ai.symptom_triage_system',
    'appium:appActivity': 'com.pdd.ai.symptom_triage_system.MainActivity',
    'appium:noReset': false,
    'appium:newCommandTimeout': 120,
    'appium:autoGrantPermissions': true,
  };
}

/**
 * Mobile Page Object Models (POM)
 */

class MobileSplashScreen {
  constructor(driver) {
    this.driver = driver;
    this.logoLocator = '~app_logo';
    this.titleLocator = '//*[@text="PDD AI Triage"] | //*[contains(@label, "PDD AI Triage")]';
  }

  async isDisplayed() {
    const el = await this.driver.$(this.logoLocator);
    return await el.isDisplayed();
  }
}

class MobileLoginScreen {
  constructor(driver) {
    this.driver = driver;
    this.welcomeHeader = '//*[@text="Welcome Back"] | //*[contains(@label, "Welcome Back")]';
    this.emailInput = '//*[@hint="name@example.com"] | //android.widget.EditText[1] | //XCUIElementTypeTextField[1]';
    this.passwordInput = '//*[@hint="Password"] | //android.widget.EditText[2] | //XCUIElementTypeSecureTextField[1]';
    this.visibilityToggle = '//*[@content-desc="Toggle Password Visibility"] | //android.widget.Button[contains(@content-desc, "visibility")]';
    this.signInButton = '//*[@text="Sign In"] | //android.widget.Button[@content-desc="Sign In"]';
    this.createAccountLink = '//*[@text="Create Account"] | //*[contains(@content-desc, "Create Account")]';
    this.snackBarAlert = '//*[@resource-id="snack_bar"] | //*[@class="android.widget.Toast"] | //*[contains(@text, "Invalid")]';
  }

  async waitForLoad() {
    const el = await this.driver.$(this.welcomeHeader);
    await el.waitForDisplayed({ timeout: DEFAULT_TIMEOUT });
  }

  async enterEmail(email) {
    const el = await this.driver.$(this.emailInput);
    await el.setValue(email);
  }

  async enterPassword(password) {
    const el = await this.driver.$(this.passwordInput);
    await el.setValue(password);
  }

  async clickSignIn() {
    const btn = await this.driver.$(this.signInButton);
    await btn.click();
  }

  async clickCreateAccount() {
    const link = await this.driver.$(this.createAccountLink);
    await link.click();
  }

  async togglePasswordVisibility() {
    const toggle = await this.driver.$(this.visibilityToggle);
    await toggle.click();
  }
}

class MobileDashboardScreen {
  constructor(driver) {
    this.driver = driver;
    this.appBarTitle = '//*[@text="AI Triage Assistant"] | //*[contains(@content-desc, "AI Triage Assistant")]';
    this.startAssessmentBtn = '//*[@text="Start Symptom Triage"] | //*[contains(@content-desc, "Start Symptom Triage")]';
    this.healthTipCard = '//*[@text="Stay Hydrated During Illness"] | //*[contains(@content-desc, "Stay Hydrated")]';
    this.recentAssessmentCard = '//android.widget.Card[contains(@content-desc, "Assessment")] | //XCUIElementTypeCell[1]';
    this.historyTab = '//*[@text="History"] | //*[contains(@content-desc, "History")]';
    this.profileTab = '//*[@text="Profile"] | //*[contains(@content-desc, "Profile")]';
  }

  async waitForLoad() {
    const el = await this.driver.$(this.appBarTitle);
    await el.waitForDisplayed({ timeout: DEFAULT_TIMEOUT });
  }

  async clickStartAssessment() {
    const btn = await this.driver.$(this.startAssessmentBtn);
    await btn.click();
  }

  async navigateToHistory() {
    const tab = await this.driver.$(this.historyTab);
    await tab.click();
  }

  async navigateToProfile() {
    const tab = await this.driver.$(this.profileTab);
    await tab.click();
  }
}

class MobileAssessmentScreen {
  constructor(driver) {
    this.driver = driver;
    this.ageInput = '//*[@hint="Enter your age"] | //android.widget.EditText[1]';
    this.genderMaleChip = '//*[@text="Male"] | //*[contains(@content-desc, "Male")]';
    this.genderFemaleChip = '//*[@text="Female"] | //*[contains(@content-desc, "Female")]';
    this.nextButton = '//*[@text="Next"] | //*[contains(@content-desc, "Next")]';
    this.backButton = '//*[@text="Back"] | //*[contains(@content-desc, "Back")]';
    this.conditionTagAsthma = '//*[@text="Asthma"] | //*[contains(@content-desc, "Asthma")]';
    this.conditionTagNone = '//*[@text="None known"] | //*[contains(@content-desc, "None known")]';
    this.symptomFeverChip = '//*[@text="High fever & chills"] | //*[contains(@content-desc, "High fever")]';
    this.symptomChestPainChip = '//*[@text="Chest tightness"] | //*[contains(@content-desc, "Chest tightness")]';
    this.submitAssessmentBtn = '//*[@text="Analyze Symptoms"] | //*[contains(@content-desc, "Analyze Symptoms")]';
  }

  async fillDemographics(age, gender = 'Male') {
    const ageField = await this.driver.$(this.ageInput);
    await ageField.setValue(age);

    const genderChip = gender === 'Male' 
      ? await this.driver.$(this.genderMaleChip)
      : await this.driver.$(this.genderFemaleChip);
    await genderChip.click();

    const nextBtn = await this.driver.$(this.nextButton);
    await nextBtn.click();
  }

  async selectMedicalHistory(condition = 'None known') {
    const chip = condition === 'Asthma' 
      ? await this.driver.$(this.conditionTagAsthma)
      : await this.driver.$(this.conditionTagNone);
    await chip.click();

    const nextBtn = await this.driver.$(this.nextButton);
    await nextBtn.click();
  }

  async selectSymptomAndSubmit(symptom = 'Fever') {
    const chip = symptom === 'Chest Pain'
      ? await this.driver.$(this.symptomChestPainChip)
      : await this.driver.$(this.symptomFeverChip);
    await chip.click();

    const submitBtn = await this.driver.$(this.submitAssessmentBtn);
    await submitBtn.click();
  }
}

class MobileResultScreen {
  constructor(driver) {
    this.driver = driver;
    this.urgencyBadge = '//*[@resource-id="urgency_badge"] | //*[contains(@content-desc, "URGENCY")] | //*[contains(@text, "EMERGENCY")]';
    this.recommendationText = '//*[@resource-id="recommendation_body"] | //*[contains(@text, "Seek Immediate Care")]';
    this.callEmergencyBtn = '//*[@text="Call Emergency Services (911)"] | //*[contains(@content-desc, "Call Emergency")]';
    this.backToDashboardBtn = '//*[@text="Return to Dashboard"] | //*[contains(@content-desc, "Return to Dashboard")]';
  }

  async waitForResult() {
    const badge = await this.driver.$(this.urgencyBadge);
    await badge.waitForDisplayed({ timeout: 20000 });
  }

  async getUrgencyLevel() {
    const badge = await this.driver.$(this.urgencyBadge);
    return await badge.getText();
  }
}

/**
 * Mobile Gesture Helpers
 */
class MobileGestures {
  static async swipeUp(driver) {
    const { width, height } = await driver.getWindowSize();
    await driver.performActions([{
      type: 'pointer',
      id: 'finger1',
      parameters: { pointerType: 'touch' },
      actions: [
        { type: 'pointerMove', duration: 0, x: width / 2, y: height * 0.8 },
        { type: 'pointerDown', button: 0 },
        { type: 'pointerMove', duration: 500, x: width / 2, y: height * 0.2 },
        { type: 'pointerUp', button: 0 }
      ]
    }]);
  }

  static async swipeDown(driver) {
    const { width, height } = await driver.getWindowSize();
    await driver.performActions([{
      type: 'pointer',
      id: 'finger1',
      parameters: { pointerType: 'touch' },
      actions: [
        { type: 'pointerMove', duration: 0, x: width / 2, y: height * 0.2 },
        { type: 'pointerDown', button: 0 },
        { type: 'pointerMove', duration: 500, x: width / 2, y: height * 0.8 },
        { type: 'pointerUp', button: 0 }
      ]
    }]);
  }

  static async pressAndroidBackKey(driver) {
    if (PLATFORM === 'android') {
      await driver.pressKeyCode(4); // Keycode 4 is BACK
    }
  }
}

// ============================================================================
// APPIUM MOCHA TEST SUITES
// ============================================================================

describe('PDD AI Triage Mobile App - E2E Appium Test Suite', function () {
  this.timeout(180000); // 3 minutes timeout for full mobile E2E flows

  let driver;
  let loginScreen;
  let dashboardScreen;
  let assessmentScreen;
  let resultScreen;

  before(async function () {
    const options = {
      hostname: APPIUM_HOST,
      port: APPIUM_PORT,
      path: '/',
      capabilities: getDesiredCapabilities()
    };
    
    try {
      driver = await remote(options);
      loginScreen = new MobileLoginScreen(driver);
      dashboardScreen = new MobileDashboardScreen(driver);
      assessmentScreen = new MobileAssessmentScreen(driver);
      resultScreen = new MobileResultScreen(driver);
    } catch (err) {
      console.warn('Appium server connection mocked/skipped if local Appium server not running:', err.message);
    }
  });

  after(async function () {
    if (driver) {
      await driver.deleteSession();
    }
  });

  afterEach(async function () {
    if (driver && this.currentTest.state === 'failed') {
      const title = this.currentTest.title.replace(/[^a-zA-Z0-9]/g, '_');
      const filePath = path.join(SCREENSHOT_DIR, `FAIL_${title}_${Date.now()}.png`);
      await driver.saveScreenshot(filePath);
      console.log(`Saved Appium test failure screenshot to ${filePath}`);
    }
  });

  // --------------------------------------------------------------------------
  // SUITE 1: Mobile App Launch & Authentication
  // --------------------------------------------------------------------------
  describe('Suite 1: Mobile App Launch & Auth Flows', function () {
    it('MOB_TC_AUTH_001: Should launch app and display Login Screen', async function () {
      if (!driver) this.skip();
      await loginScreen.waitForLoad();
      const isVisible = await driver.$(loginScreen.welcomeHeader).isDisplayed();
      expect(isVisible).to.be.true;
    });

    it('MOB_TC_AUTH_002: Should show error prompt on invalid login attempt', async function () {
      if (!driver) this.skip();
      await loginScreen.enterEmail('wrong_patient@pddtriage.org');
      await loginScreen.enterPassword('BadPass123!');
      await loginScreen.clickSignIn();

      const snackbar = await driver.$(loginScreen.snackBarAlert);
      await snackbar.waitForDisplayed({ timeout: 5000 });
      expect(await snackbar.isDisplayed()).to.be.true;
    });

    it('MOB_TC_AUTH_003: Should log in successfully with valid patient credentials', async function () {
      if (!driver) this.skip();
      await loginScreen.enterEmail('patient@pddtriage.org');
      await loginScreen.enterPassword('PatientPass123!');
      await loginScreen.clickSignIn();

      await dashboardScreen.waitForLoad();
      const title = await driver.$(dashboardScreen.appBarTitle).getText();
      expect(title).to.include('AI Triage Assistant');
    });
  });

  // --------------------------------------------------------------------------
  // SUITE 2: End-to-End Symptom Assessment Flow
  // --------------------------------------------------------------------------
  describe('Suite 2: Mobile Symptom Assessment & Result Flow', function () {
    it('MOB_TC_ASSESS_001: Should complete 3-step symptom assessment and display result screen', async function () {
      if (!driver) this.skip();
      await dashboardScreen.clickStartAssessment();

      // Step 1: Demographics
      await assessmentScreen.fillDemographics('35', 'Male');

      // Step 2: Medical History
      await assessmentScreen.selectMedicalHistory('Asthma');

      // Step 3: Symptoms & Submit
      await assessmentScreen.selectSymptomAndSubmit('Chest Pain');

      // Verify Result Screen
      await resultScreen.waitForResult();
      const urgency = await resultScreen.getUrgencyLevel();
      expect(urgency).to.be.a('string').that.is.not.empty;
    });
  });

  // --------------------------------------------------------------------------
  // SUITE 3: Mobile Touch Gestures & Device Control
  // --------------------------------------------------------------------------
  describe('Suite 3: Touch Gestures & Hardware Key Interaction', function () {
    it('MOB_TC_GEST_001: Should scroll dashboard vertically using swipeUp gesture', async function () {
      if (!driver) this.skip();
      await MobileGestures.swipeUp(driver);
      const historyCard = await driver.$(dashboardScreen.recentAssessmentCard);
      expect(await historyCard.isDisplayed()).to.be.true;
    });

    it('MOB_TC_GEST_002: Should navigate back using Android hardware back button', async function () {
      if (!driver) this.skip();
      await dashboardScreen.navigateToHistory();
      await MobileGestures.pressAndroidBackKey(driver);
      const title = await driver.$(dashboardScreen.appBarTitle).getText();
      expect(title).to.include('AI Triage Assistant');
    });
  });
});
