// lib/gemini_service.dart

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  GenerativeModel? _model;

  GeminiService() {
    final apiKey = dotenv.env['GEMINI_API_KEY'];

    if (apiKey != null && apiKey.isNotEmpty) {
      _model = GenerativeModel(
        // --- THIS IS THE LINE TO CHANGE ---
        model: 'gemini-1.5-flash-latest',
        apiKey: apiKey,
      );
    }
  }

  Future<List<String>> getTailoredResume(
      String resumeText, String jobDescription, String style) async {

    if (_model == null) {
      return ['Error: Gemini API key not found. Please check your .env file.', ""];
    }

    // The prompt remains the same
    final prompt = """
      You are a high-precision resume editing AI. Your task is to follow a strict set of rules to update a resume and return a single, valid JSON object.

      **ZERO-TOLERANCE INSTRUCTIONS (FAILURE TO COMPLY WILL RESULT IN AN ERROR):**
      1.  **COPY VERBATIM:** You are FORBIDDEN from changing any of the following fields. They must be a character-for-character copy from the 'Original Resume':
          * `personalInfo` (all sub-fields)
          * `workExperience` -> `title`, `company`, `dates`
          * `education` (all sub-fields and entries)
          * `languageSkills` (all sub-fields)
      2.  **PRESERVE ALL JOB ENTRIES:** You MUST include ALL work experience entries from the original resume (e.g., "Software Engineer", "Mobile Developer Intern"). Do not omit any.
      3.  **THE ONLY ALLOWED MODIFICATION (RULE FOR 'responsibilities'):**
          * **Step A:** Identify the original responsibilities for each job.
          * **Step B:** Keep the important original responsibilities, especially those mentioning major key skills like Flutter, Node.js, and project work.
          * **Step C:** Enhance this list by adding new bullet points that integrate keywords from the 'Job Description' and removing unrelevant work or experience 
          * The final 'responsibilities' array should be a blend of your proven experience and new, tailored points.
      4.  **CURATE SKILLS:** The 'skills' array should be a new, curated list combining relevant skills from the original resume and the job description.
      5.  **JSON OUTPUT ONLY:** The entire response MUST be a single JSON object. No markdown, no explanations.

      **JSON Schema (Follow This Exactly):**
      ```json
      {
        "personalInfo": { "name": "COPY VERBATIM", "phone": "COPY VERBATIM", "email": "COPY VERBATIM", "address": "COPY VERBATIM" },
        "workExperience": [
          {
            "title": "COPY VERBATIM",
            "company": "COPY VERBATIM",
            "dates": "COPY VERBATIM",
            "responsibilities": [
              "Keep relevant original points...",
              "Add new tailored points..."
            ]
          },
          {
            "title": "COPY VERBATIM (Internship)",
            "company": "COPY VERBATIM",
            "dates": "COPY VERBATIM",
            "responsibilities": [
              "Keep relevant original internship points...",
              "Add new tailored points..."
            ]
          }
        ],
        "education": [ { "degree": "COPY VERBATIM", "institution": "COPY VERBATIM", "dates": "COPY VERBATIM" } ],
        "skills": [ "A new, curated list of relevant skills..." ],
        "languageSkills": { "motherTongues": ["COPY VERBATIM"] }
      }
      ```

      **Job Description:**
      ```
      $jobDescription
      ```

      **Original Resume:**
      ```
      $resumeText
      ```

      **Tailored Resume JSON:**
      """;

    try {
      final content = [Content.text(prompt)];
      final response = await _model!.generateContent(content);

      if (response.text != null) {
        return [response.text!, prompt];
      } else {
        return ['Error: Received no response text from the Gemini API.', ''];
      }
    } catch (e) {
      return ['Error calling Gemini API: $e', ''];
    }
  }
}