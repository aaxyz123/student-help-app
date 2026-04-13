import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'ai_config.dart';

class AiService {
  /// Sends [prompt] to the configured shared AI proxy and returns the AI text.
  static Future<String> _generate(String prompt) async {
    if (kAiProxyUrl.contains('YOUR_DEPLOYMENT_ID')) {
      throw AiException(
        'The AI backend is not configured yet.\n'
        'Deploy the Google Apps Script proxy and update kAiProxyUrl in lib/services/ai_config.dart.',
      );
    }

    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse(kAiProxyUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'prompt': prompt}),
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw AiException('AI request timed out. Please try again in a moment.');
    } on http.ClientException catch (_) {
      throw AiException('Could not reach the AI service. Verify the proxy URL and try again.');
    } catch (_) {
      throw AiException('Could not reach the AI service. Check your internet and try again.');
    }

    final rawBody = response.body.trim();
    if (rawBody.contains('Script function not found: doPost') ||
        rawBody.contains('Script function not found: doGet')) {
      throw AiException(
        'Your Google Apps Script URL is not deployed with doPost/doGet. '
        'Redeploy apps-script/Code.gs as a Web App (Access: Anyone) and update kAiProxyUrl.',
      );
    }

    final Map<String, dynamic> body;
    try {
      body = jsonDecode(rawBody) as Map<String, dynamic>;
    } catch (_) {
      throw AiException(
        'AI proxy returned non-JSON data. Verify kAiProxyUrl points to your deployed proxy endpoint.',
      );
    }

    if (response.statusCode != 200 || body.containsKey('error')) {
      throw AiException(body['error']?.toString() ?? 'AI service error (${response.statusCode}).');
    }

    final text = body['text']?.toString() ?? '';
    if (text.isEmpty) throw AiException('Empty response from AI. Please try again.');
    return text;
  }

  // ── Chatbot ─────────────────────────────────────────────────────────────────
  static Future<String> chat(String userMessage) => _generate(
        'You are a helpful study tutor for a student. '
        'Give a clear, concise, educational answer to the following question. '
        'Use simple language and examples where helpful. '
        'Keep the answer focused and practical for exam preparation.\n\n'
        'Question: $userMessage',
      );

  // ── Test generator ───────────────────────────────────────────────────────────
  /// Generates [count] exam-style questions from [noteContent] for [subject] / [chapter].
  /// Returns a list of (question, answer) pairs.
  static Future<List<({String question, String answer})>> generateTestQuestions({
    required String subject,
    required String chapter,
    required String noteContent,
    int count = 6,
  }) async {
    final prompt = '''
You are a professional exam paper setter. Based on the student's notes below, create exactly $count exam-style test questions for:
Subject: $subject
Chapter/Topic: $chapter

Rules:
- Write varied question types: definition, short-answer, explain-why, application
- Each question must be directly answerable from the notes
- After each question, write a clear model answer (2-5 sentences)
- Format strictly as:
Q1: <question text>
A1: <model answer>
Q2: <question text>
A2: <model answer>
...and so on up to Q$count/A$count

Student Notes:
$noteContent
''';

    final raw = await _generate(prompt);
    return _parseQA(raw, count);
  }

  static List<({String question, String answer})> _parseQA(String raw, int count) {
    final result = <({String question, String answer})>[];
    for (var i = 1; i <= count; i++) {
      final qMatch = RegExp('Q$i:\\s*(.+?)(?=A$i:)', dotAll: true).firstMatch(raw);
      final aMatch = RegExp('A$i:\\s*(.+?)(?=Q${i + 1}:|\\Z)', dotAll: true).firstMatch(raw);
      if (qMatch == null || aMatch == null) continue;
      final q = qMatch.group(1)?.trim() ?? '';
      final a = aMatch.group(1)?.trim() ?? '';
      if (q.isNotEmpty && a.isNotEmpty) result.add((question: q, answer: a));
    }
    return result;
  }
}

class AiException implements Exception {
  AiException(this.message);

  final String message;

  @override
  String toString() => message;
}
