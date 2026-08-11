"""
Locust Load Testing Suite for PDD AI Symptom Triage System API
Target Scenario: Baseline Load Test
 - Virtual Users: 100
 - Duration: 60 seconds (1 minute)
 - Target RPS & Response Time Performance Monitoring
"""

import time
import random
import string
from locust import HttpUser, task, between, events

def random_string(length=8):
    return ''.join(random.choices(string.ascii_lowercase, k=length))

class TriageSystemUser(HttpUser):
    wait_time = between(0.1, 0.5)  # 100-500ms pacing between requests per virtual user

    def on_start(self):
        """Register and authenticate each virtual user upon spawning."""
        self.user_email = f"loaduser_{random_string(10)}@pddtriage.org"
        self.user_password = "SecureLoadPass123!"
        self.user_name = f"Load User {random_string(4)}"
        self.token = None

        # Register User
        reg_response = self.client.post("/api/auth/register", json={
            "full_name": self.user_name,
            "email": self.user_email,
            "password": self.user_password
        }, name="/api/auth/register")

        if reg_response.status_code == 201:
            data = reg_response.json()
            self.token = data.get("access_token")
        else:
            # Login if user exists
            login_resp = self.client.post("/api/auth/login", json={
                "email": self.user_email,
                "password": self.user_password
            }, name="/api/auth/login")
            if login_resp.status_code == 200:
                self.token = login_resp.json().get("access_token")

        self.headers = {"Authorization": f"Bearer {self.token}"} if self.token else {}

    @task(5)
    def check_health(self):
        """Task 1: System Health Check Endpoint (High Frequency)"""
        self.client.get("/health", name="/health")

    @task(3)
    def fetch_user_profile(self):
        """Task 2: Fetch Current User Profile"""
        if self.token:
            self.client.get("/api/auth/me", headers=self.headers, name="/api/auth/me")

    @task(4)
    def fetch_triage_history(self):
        """Task 3: Fetch Assessment History List"""
        if self.token:
            self.client.get("/api/triage/history", headers=self.headers, name="/api/triage/history")

    @task(2)
    def submit_symptom_triage(self):
        """Task 4: Submit Symptom Triage Assessment"""
        if self.token:
            symptoms_list = [
                "Headache, mild dizziness, and slight fever for 2 days",
                "Sore throat, dry cough, and runny nose since yesterday",
                "Stomach ache after eating, nausea, and mild fatigue",
                "Joint pain in knees and low energy after walking",
                "Skin rash on upper arm, itching, and redness"
            ]
            payload = {
                "symptoms": random.choice(symptoms_list),
                "age": random.randint(18, 75),
                "biological_sex": random.choice(["Male", "Female"]),
                "medical_history": random.choice(["None known", "Asthma", "Allergies", "Hypertension"]),
                "duration": "1-3 days"
            }
            self.client.post("/api/triage", json=payload, headers=self.headers, name="/api/triage")

    @task(1)
    def interactive_triage_step(self):
        """Task 5: Interactive Guided Triage Step"""
        if self.token:
            payload = {
                "symptoms": "Fever and body aches",
                "age": 30,
                "conversation": [
                    {"question": "Where is the pain located?", "answer": "Head and neck"}
                ]
            }
            self.client.post("/api/triage/interactive", json=payload, headers=self.headers, name="/api/triage/interactive")
