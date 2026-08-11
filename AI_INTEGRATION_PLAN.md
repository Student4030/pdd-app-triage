# AI Integration Plan: Gemini API for Symptom Triage System

## Executive Summary
This document details the analysis of the Flask backend and Flutter frontend for the AI Symptom Triage System. It outlines how symptom analysis is currently handled, identifies necessary code and configuration updates to enable full Gemini API integration, details frontend data consumption, and presents a minimal implementation plan that guarantees 100% backward compatibility with existing API endpoints and models.

---

## 1. Current Symptom Analysis Logic Implementation

The symptom analysis logic is structured across three primary backend components:

1. **HTTP Endpoint Controller** ([`backend/routes.py`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/routes.py#L65-L83)):
   - Endpoint: `POST /api/triage` (requires JWT authentication via `@require_auth`).
   - Validates user input (verifies symptoms >= 3 characters, age bounds 1–129).
   - Invokes `assess_symptoms(body)` in `ai_service.py`.
   - Passes assessment result to `create_assessment(user_id, body, result)` in `models.py` to persist data in SQLite database `ai_triage.db`.
   - Returns serialized `assessment` JSON object to the client with `201 Created` status.

2. **Core Triage Service** ([`backend/ai_service.py`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/ai_service.py)):
   - `assess_symptoms(data)`: Serves as the main decision router. Checks `current_app.config["GEMINI_API_KEY"]`.
     - If key is present: attempts calling `_gemini_assessment(data)`.
     - If key is absent or an exception occurs during the Gemini call: catches the exception, logs error, and calls `_fallback_assessment(data)`.
   - `_gemini_assessment(data)`: Invokes the Google GenAI SDK (`google-genai`).
     - Constructs prompt with user symptoms, age, sex, duration, and medical history.
     - Calls `client.models.generate_content(model=..., contents=prompt)`.
     - Parses JSON response, validates `urgency` (`routine`, `urgent`, `emergency`), sets `source: "gemini"`.
   - `_fallback_assessment(data)`: Deterministic keyword rule engine (`EMERGENCY_TERMS`, `URGENT_TERMS`).
     - Returns `urgency`, `summary`, `advice`, `red_flags`, and `source: "rule_based_fallback"`.

3. **Persistence Layer** ([`backend/models.py`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/models.py#L38-L62)):
   - Table: `triage_assessments` in `ai_triage.db`.
   - Stores `symptoms`, `duration`, `age`, `biological_sex`, `medical_history`, `urgency`, `summary`, `advice`, JSON-encoded `red_flags`, `source`, and `created_at`.

---

## 2. Files Required to Change for Gemini API Integration

To fully integrate and optimize Gemini API usage without disrupting current application behavior, the following files need updates:

| File | Purpose of Change |
| :--- | :--- |
| [`backend/.env`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/.env) (and [`backend/.env.example`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/.env.example)) | Add valid `GEMINI_API_KEY` and set `GEMINI_MODEL=gemini-2.5-flash` (or updated model name). |
| [`backend/config.py`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/config.py#L18-L19) | Confirm loading of `GEMINI_API_KEY` & `GEMINI_MODEL` from environment (already defined, ensure default fallback handling). |
| [`backend/ai_service.py`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/ai_service.py#L40-L69) | Upgrade `_gemini_assessment` to use structured outputs (`response_mime_type="application/json"`, `response_schema`) via `google-genai` SDK, refine medical prompt, add API timeout/retry guards. |
| [`backend/requirements.txt`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/backend/requirements.txt#L4) | Ensure `google-genai>=1.0,<2.0` dependency is specified and installed. |

*Note: `routes.py`, `models.py`, `database.py`, and all frontend Flutter files require zero code modifications.*

---

## 3. How Frontend Receives & Displays Assessment Results

1. **API Invocation** ([`frontend/lib/services/api_service.dart`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/frontend/lib/services/api_service.dart#L61-L77)):
   - The Flutter client calls `ApiService.submitTriage(...)` which sends a `POST` request to `/api/triage`.
   - Headers: `Authorization: Bearer <token>`, `Content-Type: application/json`.
   - Body:
     ```json
     {
       "symptoms": "string",
       "age": 30,
       "biological_sex": "string",
       "medical_history": "string"
     }
     ```

2. **JSON Response Structure**:
   ```json
   {
     "assessment": {
       "id": 1,
       "user_id": 1,
       "symptoms": "Chest pain and dizziness",
       "duration": null,
       "age": 45,
       "biological_sex": "male",
       "medical_history": "hypertension",
       "urgency": "emergency",
       "summary": "Reported symptoms require prompt medical evaluation.",
       "advice": "Seek emergency medical care now or call your local emergency number.",
       "red_flags": ["chest pain"],
       "source": "gemini",
       "created_at": "2026-07-28 21:26:42"
     }
   }
   ```

3. **Frontend Deserialization & View**:
   - `TriageAssessment.fromJson(...)` ([`frontend/lib/models/triage_assessment.dart`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/frontend/lib/models/triage_assessment.dart#L28-L41)) maps JSON fields to Flutter model fields.
   - `ResultScreen` ([`frontend/lib/screens/result_screen.dart`](file:///c:/Users/admin/Documents/pdd%20ai%20triage%20system/frontend/lib/screens/result_screen.dart)) renders:
     - Urgency level badge (`routine` / `urgent` / `emergency`) with color coding.
     - Summary text & recommended advice.
     - Red flags list.
     - Medical disclaimer banner.

---

## 4. Minimal Implementation Plan (Zero Endpoint Changes)

```mermaid
flowchart TD
    A[Client POST /api/triage] --> B[routes.py: triage()]
    B --> C[ai_service.py: assess_symptoms()]
    C -->|GEMINI_API_KEY configured| D[Google GenAI API]
    C -->|API Key missing OR Exception| E[Rule-based Fallback]
    D --> F[Structured JSON Output]
    E --> F
    F --> G[models.py: create_assessment()]
    G --> H[Save to SQLite ai_triage.db]
    H --> I[Return 201 JSON to Client]
```

### Phase 1: Environment & Config Preparation
1. Create/update `backend/.env` file with `GEMINI_API_KEY=<your_api_key>` and `GEMINI_MODEL=gemini-2.5-flash`.
2. Verify package dependencies in `requirements.txt` (`google-genai>=1.0`).

### Phase 2: Enhance Gemini Service Layer (`ai_service.py`)
1. Maintain existing function signatures: `assess_symptoms(data: dict) -> dict`.
2. Update `_gemini_assessment` to utilize structured output schema options provided by `google-genai` SDK:
   - Enforce schema for `urgency` (`routine` | `urgent` | `emergency`), `summary`, `advice`, and `red_flags` string array.
3. Keep complete fallback protection:
   ```python
   try:
       return _gemini_assessment(data)
   except Exception:
       current_app.logger.exception("Gemini triage failed; using local fallback")
       return _fallback_assessment(data)
   ```

### Phase 3: Verification & Quality Assurance
1. **Verification with Active Gemini Key**: Submit triage request via API, confirm `source` in returned object is `"gemini"`.
2. **Verification with Fallback (No Key / Invalid Key)**: Temporarily remove key, confirm `source` in returned object is `"rule_based_fallback"` without 500 error.
3. **Frontend Integration Test**: Verify Flutter app smoothly renders responses from both sources without schema errors.
