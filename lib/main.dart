import 'dart:convert';
import 'dart:typed_data'; // Import Uint8List
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:printing/printing.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

// NEW: Import the PDF and Printing packages
import 'package:pdf/pdf.dart' hide PdfDocument, PdfColor;
import 'package:pdf/widgets.dart' as pw;
import 'gemini_service.dart';

Future<void> main() async {
  await dotenv.load(fileName: ".env");
  runApp(const ResumeBuilderApp());
}

class ResumeBuilderApp extends StatelessWidget {
  const ResumeBuilderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Resume Builder',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        textTheme: const TextTheme(
          displaySmall: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.blueGrey,
          ),
        ),
      ),
      home: const ResumeBuilderPage(),
    );
  }
}

class ResumeBuilderPage extends StatefulWidget {
  const ResumeBuilderPage({super.key});

  @override
  _ResumeBuilderPageState createState() => _ResumeBuilderPageState();
}

class _ResumeBuilderPageState extends State<ResumeBuilderPage> {
  final TextEditingController _jobDescriptionController = TextEditingController();
  String _resumeContent = '';
  String _updatedResume = '';
  String _updatedPrompt = '';
  bool _isLoading = false;
  String? _selectedStyle;
  String? _uploadedFileName; // For better UX

  // final OllamaService _ollamaService = OllamaService();
  final GeminiService _geminiService = GeminiService();

  Future<void> _pickResumeFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null) {
      PlatformFile file = result.files.first;
      setState(() {
        _uploadedFileName = file.name;
      });
      if (file.extension == 'pdf') {
        _extractTextFromPdf(file.bytes!);
      } else {
        _showSnackBar('Please select a PDF file.');
      }
    }
  }

  Future<void> _extractTextFromPdf(Uint8List bytes) async {
    try {
      setState(() {
        _isLoading = true;
      });
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      final String text = PdfTextExtractor(document).extractText();
      document.dispose();
      setState(() {
        _resumeContent = text;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _resumeContent = 'Error reading PDF: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _generateResume() async {
    if (_jobDescriptionController.text.isEmpty ||
        _resumeContent.isEmpty ||
        _selectedStyle == null) {
      _showSnackBar(
          'Please provide a job description, upload a resume, and select a style.');
      return;
    }

    setState(() {
      _isLoading = true;
      _updatedResume = '';
      _updatedPrompt = '';
    });

    // 3. Change the service call
    final [result, prompt] = await _geminiService.getTailoredResume(
      _resumeContent,
      _jobDescriptionController.text,
      _selectedStyle!,
    );

    setState(() {
      _updatedResume = result;
      _updatedPrompt = prompt;
      _isLoading = false;
    });
  }

  // NEW: Method to generate and save the PDF
  Future<void> _generateAndSavePdf() async {
    if (_updatedResume.isEmpty) {
      _showSnackBar('Please generate a resume first.');
      return;
    }
    _showSnackBar('Generating PDF from JSON...');

    Map<String, dynamic> resumeData;
    try {
      var cleanedString = _updatedResume.replaceAll('\u00A0', ' ');
      final codeBlockRegex = RegExp(r"```(?:json)?\s*([\s\S]*?)\s*```");
      final match = codeBlockRegex.firstMatch(cleanedString.trim());
      if (match != null) {
        cleanedString = match.group(1)!;
      }
      resumeData = jsonDecode(cleanedString);
    } catch (e) {
      _showSnackBar('Error: Could not parse JSON from the AI. Please try again.');
      return;
    }

    final pdf = pw.Document();
    final theme = pw.ThemeData.withFont(
      base: await PdfGoogleFonts.openSansRegular(),
      bold: await PdfGoogleFonts.openSansBold(),
      italic: await PdfGoogleFonts.openSansItalic(),
    );

    // Helper to build a section with a left title and right content
    pw.Widget buildSection(String title, List<pw.Widget> content) {
      // Return an empty container if there's no content to prevent empty sections
      if (content.isEmpty) {
        return pw.SizedBox.shrink();
      }
      return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                    title,
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                  ),
                ),
                pw.SizedBox(width: 20),
                pw.Expanded(
                  flex: 8,
                  child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: content),
                ),
              ],
            ),
            pw.SizedBox(height: 15),
          ]);
    }

    // == WIDGET BUILDERS FROM JSON DATA ==

    final personalInfo = resumeData['personalInfo'] ?? {};
    final header = pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(personalInfo['name'] ?? 'Name not found', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold,)),
          pw.SizedBox(height: 10),
          pw.Text(
            '${personalInfo['phone'] ?? ''}  •  ${personalInfo['email'] ?? ''}  •  ${personalInfo['address'] ?? ''}',
            style: const pw.TextStyle(fontSize: 9),
          ),
          pw.Divider(height: 20, thickness: 1.5)
        ]);

    final List<pw.Widget> experienceWidgets = [];
    if (resumeData['workExperience'] is List) {
      for (var job in (resumeData['workExperience'])) {
        experienceWidgets.add(pw.Text(job['title']?.toUpperCase() ?? '', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)));
        experienceWidgets.add(pw.Text(job['company'] ?? '', style: const pw.TextStyle(fontSize: 9)));
        experienceWidgets.add(pw.Text(job['dates'] ?? '', style: pw.TextStyle(fontStyle: pw.FontStyle.italic, fontSize: 9, color: PdfColors.grey600)));
        experienceWidgets.add(pw.SizedBox(height: 5));
        if (job['responsibilities'] is List) {
          for (var resp in (job['responsibilities'])) {
            experienceWidgets.add(pw.Bullet(text: resp, style: const pw.TextStyle(fontSize: 9)));
          }
        }
        // NEW: Add projects to the experience section
        if (job['projects'] is List && (job['projects']).isNotEmpty) {
          experienceWidgets.add(pw.SizedBox(height: 5));
          experienceWidgets.add(pw.Text('Projects:', style: pw.TextStyle(fontStyle: pw.FontStyle.italic, fontSize: 9)));
          for (var proj in (job['projects'])) {
            experienceWidgets.add(pw.Bullet(text: proj, style: const pw.TextStyle(fontSize: 9), bulletMargin: const pw.EdgeInsets.only(left: 10)));
          }
        }
        experienceWidgets.add(pw.SizedBox(height: 10));
      }
    }

    final List<pw.Widget> educationWidgets = [];
    if (resumeData['education'] is List) {
      for (var edu in (resumeData['education'])) {
        educationWidgets.add(pw.Text(edu['degree'] ?? '', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)));
        educationWidgets.add(pw.Text(edu['institution'] ?? '', style: const pw.TextStyle(fontSize: 9)));
        educationWidgets.add(pw.Text(edu['dates'] ?? '', style: pw.TextStyle(fontStyle: pw.FontStyle.italic, fontSize: 9, color: PdfColors.grey600)));
        educationWidgets.add(pw.SizedBox(height: 10));
      }
    }

    // CORRECTED: Skills Section
    final skills = (resumeData['skills'] as List?)?.map((s) => s.toString()).toList() ?? [];
    final skillsWidget = pw.Wrap(
      spacing: 5,
      runSpacing: 5,
      children: skills.map((skill) => pw.Text(skill, style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),).toList(),
    );

    // NEW: Language Skills Section
    final List<pw.Widget> languageWidgets = [];
    final langs = resumeData['languageSkills']?['motherTongues'];
    if (langs is List && langs.isNotEmpty) {
      languageWidgets.add(pw.Text("Mother tongue(s): ${langs.join(', ')}", style: const pw.TextStyle(fontSize: 9)));
    }

    // == PDF PAGE ASSEMBLY ==
    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              header,
              buildSection('WORK EXPERIENCE', experienceWidgets),
              buildSection('EDUCATION AND TRAINING', educationWidgets),
              buildSection('SKILLS', [skillsWidget]), // Wrap the Wrap widget in a list
              buildSection('LANGUAGE SKILLS', languageWidgets),
            ],
          );
        },
      ),
    );

    try {
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'Final-Resume-${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      _showSnackBar('Error saving PDF: $e');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    _jobDescriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Resume Builder'),
        backgroundColor: Theme.of(context).primaryColor,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildSectionTitle('Select Resume Style'),
            // THIS IS THE MISSING DROPDOWN WIDGET
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Select Resume Style',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12.0)),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              value: _selectedStyle,
              items: <String>['Germany/European', 'Middle East (UAE, Qatar)']
                  .map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  _selectedStyle = newValue;
                });
              },
            ),
            const SizedBox(height: 24.0),

            // Job Description Input
            _buildSectionTitle('Paste Job Description'),
            // THIS IS THE MISSING TEXTFORMFIELD WIDGET
            TextFormField(
              controller: _jobDescriptionController,
              maxLines: 10,
              decoration: const InputDecoration(
                hintText: 'Paste the job description here...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(12.0)),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 24.0),
            _buildSectionTitle('Upload Your Resume'),
            ElevatedButton(
              onPressed: _pickResumeFile,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
              child: const Text('Upload Resume (PDF)'),
            ),
            const SizedBox(height: 16.0),

            // Display Uploaded File Name for better UX
            if (_uploadedFileName != null)
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.green),
                  borderRadius: BorderRadius.circular(12.0),
                  color: Colors.green.shade50,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Uploaded: $_uploadedFileName')),
                  ],
                ),
              ),
            const SizedBox(height: 24.0),

            // Generate Button
            ElevatedButton(
              onPressed: _isLoading ? null : _generateResume,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
                backgroundColor: _isLoading ? Colors.grey : Colors.green,
                foregroundColor: Colors.white,
              ),
              child: _isLoading
                  ? const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              )
                  : const Text('Generate Tailored Resume'),
            ),
            const SizedBox(height: 32.0),

            // Updated Resume Output Section
            if (_updatedPrompt.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionTitle('Prompt Output'),
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.blueGrey.shade200),
                      borderRadius: BorderRadius.circular(12.0),
                      color: Colors.white,
                    ),
                    child: SelectableText(
                      _updatedPrompt.trim(),
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),

            // Updated Resume Output Section
            if (_updatedResume.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionTitle('Tailored Resume Output'),
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.blueGrey.shade200),
                      borderRadius: BorderRadius.circular(12.0),
                      color: Colors.white,
                    ),
                    child: SelectableText(
                      _updatedResume.trim(),
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // NEW: Download PDF button
                  ElevatedButton.icon(
                    icon: const Icon(Icons.download),
                    label: const Text('Download as PDF'),
                    onPressed: _isLoading ? null : _generateAndSavePdf,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      backgroundColor: Colors.teal,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        title,
        style: Theme.of(context).textTheme.displaySmall,
      ),
    );
  }
}