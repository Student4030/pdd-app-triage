"""Gemini-backed symptom triage with a safe local fallback."""

from __future__ import annotations

import json
from typing import Any

from flask import current_app
from pydantic import BaseModel, Field


EMERGENCY_TERMS = (
    "chest pain", "difficulty breathing", "shortness of breath", "cannot breathe",
    "unconscious", "seizure", "stroke", "face drooping", "slurred speech",
    "severe bleeding", "suicidal", "overdose",
)
URGENT_TERMS = ("high fever", "persistent vomiting", "dehydration", "severe pain", "fainting")


class TriageAssessmentSchema(BaseModel):
    urgency: str = Field(
        description=(
            "Urgency rating for the patient: "
            "'emergency' (severe/life-threatening issues needing immediate ER care), "
            "'urgent' (potentially serious issues needing medical care within 24 hours), or "
            "'routine' (mild/stable symptoms suitable for self-care or routine clinical appointment)."
        )
    )
    summary: str = Field(
        description="A clear, empathetic, plain-language clinical summary of reported symptoms."
    )
    possible_conditions: list[str] = Field(
        description=(
            "A list of 2 to 3 plausible medical conditions or health causes to discuss with a provider. "
            "Never phrase as a definitive diagnosis."
        )
    )
    clinical_reasoning: str = Field(
        description="Detailed clinical explanation justifying the assigned urgency level and risk category."
    )
    confidence_level: str = Field(
        description="Assessment confidence level based on details provided: 'High', 'Medium', or 'Low'."
    )
    home_care_advice: str = Field(
        description="Safe, practical self-care instructions and comfort measures."
    )
    next_steps: str = Field(
        description="Clear, actionable next steps for seeking appropriate care."
    )
    advice: str = Field(
        description="Primary summary recommendation."
    )
    red_flags: list[str] = Field(
        default_factory=list,
        description="List of specific critical warning signs or red flag symptoms identified."
    )
    when_to_consult_doctor: str = Field(
        description="Specific timelines or worsening symptom triggers for consulting a primary care doctor."
    )
    when_emergency_required: str = Field(
        description="Explicit red-flag triggers that mandate immediate 911/emergency department care."
    )


class InteractiveQuestionSchema(BaseModel):
    has_enough_info: bool = Field(
        description="True if enough clinical information has been gathered (minimum 3 questions answered), False if another follow-up question is required."
    )
    question: str = Field(
        default="",
        description="The next targeted, relevant clinical follow-up question to ask the user."
    )
    options: list[str] = Field(
        default_factory=list,
        description="3 to 4 short, quick-reply option suggestions for the patient."
    )


def _normalize_urgency(urgency_str: str) -> str:
    """Normalize raw urgency strings into expected urgency levels."""
    val = str(urgency_str).strip().lower()
    if val in ("emergency", "critical"):
        return "emergency"
    if val in ("urgent", "high"):
        return "urgent"
    return "routine"


def _normalize_confidence(confidence_str: str) -> str:
    val = str(confidence_str).strip().capitalize()
    if val in ("High", "Medium", "Low"):
        return val
    return "Medium"


def _fallback_assessment(data: dict[str, Any]) -> dict[str, Any]:
    symptoms = data["symptoms"].lower()
    red_flags = [term for term in EMERGENCY_TERMS if term in symptoms]
    
    if red_flags:
        urgency = "emergency"
        advice = "Seek emergency medical care immediately or call emergency services."
        clinical_reasoning = "High-risk red flag symptoms reported requiring immediate emergency evaluation."
        when_emergency = "Immediate emergency department care is required for red-flag symptoms."
        when_doctor = "Do not wait for a routine appointment; seek immediate emergency care."
        possible_conditions = ["Acute Emergency Condition", "Severe Systemic Illness"]
    elif any(term in symptoms for term in URGENT_TERMS):
        urgency = "urgent"
        advice = "Arrange an in-person medical evaluation today at urgent care or a clinic."
        clinical_reasoning = "Moderate to severe symptoms identified requiring prompt evaluation within 24 hours."
        when_emergency = "Seek emergency care if symptoms rapidly escalate, severe pain develops, or breathing becomes difficult."
        when_doctor = "Schedule an urgent care appointment today if symptoms persist or worsen."
        possible_conditions = ["Acute Infection", "Inflammatory Response", "Acute Dehydration or Pain"]
    else:
        urgency = "routine"
        advice = "Book a routine appointment with your primary doctor and monitor symptoms."
        clinical_reasoning = "Stable, non-emergency symptoms appropriate for routine medical advice and self-monitoring."
        when_emergency = "Go to emergency care if sudden chest pain, breathing difficulty, or confusion occurs."
        when_doctor = "Consult your physician if symptoms do not improve within 3-5 days."
        possible_conditions = ["Mild Viral Upper Respiratory Tract Infection", "Transient Muscle Strain or Fatigue"]

    return {
        "urgency": urgency,
        "summary": f"Preliminary evaluation for symptoms: {data['symptoms']}.",
        "possible_conditions": possible_conditions,
        "clinical_reasoning": clinical_reasoning,
        "confidence_level": "Medium",
        "home_care_advice": "Rest well, stay hydrated, monitor temperature, and keep a log of symptom progression.",
        "next_steps": advice,
        "advice": advice,
        "red_flags": red_flags,
        "when_to_consult_doctor": when_doctor,
        "when_emergency_required": when_emergency,
        "source": "rule_based_fallback",
    }


def _gemini_assessment(data: dict[str, Any]) -> dict[str, Any]:
    from google import genai
    from google.genai import types

    system_instruction = (
        "You are an expert, cautious medical triage AI assistant for a clinical decision support prototype. "
        "Your role is to analyze patient-reported symptoms, age, medical history, and duration to categorize urgency level. "
        "CRITICAL CLINICAL SAFETY RULES:\n"
        "1. NEVER offer a definitive medical diagnosis. Always frame potential causes as 2-3 plausible possibilities to discuss with a healthcare provider.\n"
        "2. Provide detailed, natural, empathetic, and professional medical explanations.\n"
        "3. Prioritize patient safety above all: identify red flags and clearly distinguish between home care, physician consultation, and emergency department triggers.\n"
        "4. Always include clear clinical reasoning for your triage categorization."
    )

    prompt = f"""Assess the following patient symptom report and generate a comprehensive clinical triage output.

Patient Information:
- Primary Symptoms: {data['symptoms']}
- Duration: {data.get('duration') or 'Not provided'}
- Age: {data.get('age') or 'Not provided'}
- Biological Sex: {data.get('biological_sex') or 'Not provided'}
- Medical History / Existing Conditions: {data.get('medical_history') or 'None reported'}

Instructions for Assessment:
- Categorize Urgency: "emergency", "urgent", or "routine".
- Provide 2 to 3 plausible conditions/causes to explore with a doctor.
- Explain the Clinical Reasoning behind your risk level determination.
- Assign a Confidence Level ("High", "Medium", or "Low") based on the detail provided.
- Outline Home Care Advice, Next Steps, When to Consult a Doctor, and When Emergency Care is Mandatory.
- List any specific Red Flag Warning Signs present."""

    client = genai.Client(api_key=current_app.config["GEMINI_API_KEY"])
    config = types.GenerateContentConfig(
        system_instruction=system_instruction,
        response_mime_type="application/json",
        response_schema=TriageAssessmentSchema,
        temperature=0.2,
    )

    response = client.models.generate_content(
        model=current_app.config["GEMINI_MODEL"],
        contents=prompt,
        config=config,
    )

    text = (response.text or "").strip()
    if not text:
        raise ValueError("Gemini returned an empty response")

    result = json.loads(text)

    urgency = _normalize_urgency(result.get("urgency", "routine"))
    confidence = _normalize_confidence(result.get("confidence_level", "Medium"))
    
    red_flags = result.get("red_flags")
    if not isinstance(red_flags, list):
        red_flags = []

    possible_conditions = result.get("possible_conditions")
    if not isinstance(possible_conditions, list):
        possible_conditions = []

    return {
        "urgency": urgency,
        "summary": str(result.get("summary", "")).strip() or "Symptom summary unavailable.",
        "possible_conditions": [str(c).strip() for c in possible_conditions if c],
        "clinical_reasoning": str(result.get("clinical_reasoning", "")).strip() or "Clinical evaluation based on symptom pattern.",
        "confidence_level": confidence,
        "home_care_advice": str(result.get("home_care_advice", "")).strip() or "Rest, stay hydrated, and monitor symptoms.",
        "next_steps": str(result.get("next_steps", "")).strip() or str(result.get("advice", "")).strip(),
        "advice": str(result.get("advice", "")).strip() or str(result.get("next_steps", "")).strip(),
        "red_flags": [str(rf).strip() for rf in red_flags if rf],
        "when_to_consult_doctor": str(result.get("when_to_consult_doctor", "")).strip() or "Consult a doctor if symptoms persist or worsen.",
        "when_emergency_required": str(result.get("when_emergency_required", "")).strip() or "Seek emergency care if sudden severe symptoms develop.",
        "source": "gemini",
    }


def assess_symptoms(data: dict[str, Any]) -> dict[str, Any]:
    """Use Gemini when configured; never block a triage response on AI availability."""
    if current_app.config.get("GEMINI_API_KEY"):
        try:
            return _gemini_assessment(data)
        except Exception:
            current_app.logger.exception("Gemini triage failed; using local fallback")
    return _fallback_assessment(data)


def generate_interactive_triage_step(data: dict[str, Any]) -> dict[str, Any]:
    """
    Handle guided symptom assessment.
    Asks between 3 and 5 relevant follow-up questions.
    When enough info is collected (or step >= 5), generates final triage assessment.
    """
    conversation = data.get("conversation", [])
    if not isinstance(conversation, list):
        conversation = []

    q_count = len(conversation)

    # Hard cap at 5 questions max
    if q_count >= 5:
        return _finalize_interactive_triage(data, conversation)

    # Attempt AI follow-up question generation via Gemini
    if current_app.config.get("GEMINI_API_KEY"):
        try:
            from google import genai
            from google.genai import types

            formatted_qa = ""
            for idx, qa in enumerate(conversation, 1):
                q = qa.get("question", "")
                a = qa.get("answer", "")
                formatted_qa += f"Q{idx}: {q}\nA{idx}: {a}\n"

            system_instruction = (
                "You are an expert AI medical triage assistant guiding a patient through a structured symptom assessment. "
                "Your goal is to ask 3 to 5 targeted, relevant follow-up questions to gather necessary clinical context "
                "(such as location, onset, severity, accompanying symptoms, or medication taken).\n"
                "RULES:\n"
                "1. If fewer than 3 questions have been answered, set has_enough_info to false.\n"
                "2. If 3, 4, or 5 questions have been answered and you have sufficient clinical context, set has_enough_info to true.\n"
                "3. If has_enough_info is false, provide 1 clear, empathetic follow-up question and 3 to 4 quick-reply options.\n"
                "4. Do NOT make a diagnosis. Keep questions focused strictly on triage evaluation."
            )

            prompt = f"""Patient Profile:
- Initial Symptoms: {data.get('symptoms', '')}
- Age: {data.get('age') or 'Not specified'}
- Biological Sex: {data.get('biological_sex') or 'Not specified'}
- Medical History: {data.get('medical_history') or 'None reported'}

Follow-up Questions Asked So Far ({q_count}/5):
{formatted_qa or 'No follow-up questions asked yet.'}

Instructions:
Determine if another follow-up question is needed, or if enough information has been collected."""

            client = genai.Client(api_key=current_app.config["GEMINI_API_KEY"])
            config = types.GenerateContentConfig(
                system_instruction=system_instruction,
                response_mime_type="application/json",
                response_schema=InteractiveQuestionSchema,
                temperature=0.3,
            )

            response = client.models.generate_content(
                model=current_app.config["GEMINI_MODEL"],
                contents=prompt,
                config=config,
            )

            text = (response.text or "").strip()
            if text:
                res_json = json.loads(text)
                has_enough = bool(res_json.get("has_enough_info", False))

                # Enforce minimum 3 questions constraint
                if q_count < 3:
                    has_enough = False

                if has_enough:
                    return _finalize_interactive_triage(data, conversation)

                question_text = str(res_json.get("question", "")).strip()
                raw_options = res_json.get("options", [])
                if not isinstance(raw_options, list):
                    raw_options = []
                options = [str(o).strip() for o in raw_options if str(o).strip()]

                if question_text:
                    return {
                        "is_complete": False,
                        "question": question_text,
                        "options": options or ["Yes", "No", "Unsure", "Not applicable"],
                        "question_number": q_count + 1,
                        "max_questions": 5,
                    }
        except Exception:
            current_app.logger.exception("Interactive Gemini step failed; using fallback question flow")

    # Fallback question flow if Gemini is offline or fails
    fallback_questions = [
        {
            "question": "Where specifically are your symptoms or discomfort located, and how severe is the pain?",
            "options": ["Mild discomfort", "Moderate / localized pain", "Severe / spreading pain", "Not applicable"],
        },
        {
            "question": "When did these symptoms first begin, and have they been getting rapidly worse?",
            "options": ["Started today / worsening", "1 to 3 days ago", "More than a week ago", "Intermittent"],
        },
        {
            "question": "Do you have any accompanying symptoms such as fever, chills, nausea, or dizziness?",
            "options": ["Yes, mild fever/chills", "Yes, nausea/dizziness", "Yes, both fever and nausea", "No accompanying symptoms"],
        },
        {
            "question": "Have you taken any medication or tried home remedies for these symptoms so far?",
            "options": ["Over-the-counter medication", "Prescription medication", "Rest and fluids only", "No medication taken"],
        },
    ]

    if q_count >= 3:
        return _finalize_interactive_triage(data, conversation)

    fallback_item = fallback_questions[min(q_count, len(fallback_questions) - 1)]
    return {
        "is_complete": False,
        "question": fallback_item["question"],
        "options": fallback_item["options"],
        "question_number": q_count + 1,
        "max_questions": 5,
    }


def _finalize_interactive_triage(data: dict[str, Any], conversation: list[dict[str, Any]]) -> dict[str, Any]:
    """Combine initial symptoms and interactive Q&A history to generate final assessment."""
    combined_parts = [data.get("symptoms", "")]
    if conversation:
        combined_parts.append("\n\nFollow-up Details Collected:")
        for idx, qa in enumerate(conversation, 1):
            q = qa.get("question", "")
            a = qa.get("answer", "")
            if q and a:
                combined_parts.append(f"{idx}. {q} -> {a}")

    final_payload = dict(data)
    final_payload["symptoms"] = "\n".join(combined_parts)
    
    assessment_result = assess_symptoms(final_payload)
    return {
        "is_complete": True,
        "assessment_result": assessment_result,
    }
