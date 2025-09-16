import 'dart:convert';
import 'package:http/http.dart' as http;

class OllamaService {
  final String baseUrl = 'http://localhost:11434'; // The default Ollama server URL

  Future<String> getTailoredResume(String resumeText, String jobDescription, String style) async {
    final url = Uri.parse('$baseUrl/api/generate');

    // This is the core of your AI logic. The prompt is dynamically built.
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
          * **Step B:** Keep the important original responsibilities, especially those mentioning key skills like Flutter, Node.js, and project work.
          * **Step C:** Enhance this list by adding new bullet points that integrate keywords from the 'Job Description'.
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


    final body = jsonEncode({
      "model": "mistral", // Replace with your chosen model
      "prompt": prompt,
      "stream": false,
    });

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return data['response'] ?? 'No response from the model.';
      } else {
        return 'Error: ${response.statusCode}, ${response.reasonPhrase}';
      }
    } catch (e) {
      return 'Failed to connect to Ollama server: $e. Make sure Ollama is running and the model is pulled.';
    }
  }
}