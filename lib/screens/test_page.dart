import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard.dart';
import 'planner.dart';
import 'notes.dart';
import 'chatbot.dart';
import 'login_page.dart';
import '../services/ai_service.dart';
import '../theme/session_manager.dart';
import '../widgets/anxiety_button.dart';

class TestPage extends StatefulWidget {
  const TestPage({super.key});

  @override
  State<TestPage> createState() => _TestPageState();
}

class _TestPageState extends State<TestPage> {
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _chapterController = TextEditingController();

  bool _isGenerating = false;
  List<_GeneratedQuestion> _questions = [];
  int _matchedNotes = 0;

  @override
  void initState() {
    super.initState();
    SessionManager.markActive();
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _chapterController.dispose();
    super.dispose();
  }

  Future<String> _getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('current_user') ?? 'guest';
  }

  Future<List<_StoredNote>> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    final raw = prefs.getString('notes_$user') ?? '[]';
    final decoded = List<Map<String, dynamic>>.from(jsonDecode(raw));
    return decoded.map(_StoredNote.fromJson).toList();
  }

  List<String> _keywordParts(String text) {
    return text
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((part) => part.trim().length >= 3)
        .toSet()
        .toList();
  }

  bool _matchesTopic(_StoredNote note, List<String> terms) {
    if (terms.isEmpty) return true;
    final haystack = '${note.title} ${note.content}'.toLowerCase();
    return terms.any(haystack.contains);
  }

  Future<void> _generateTest() async {
    final subject = _subjectController.text.trim();
    final chapter = _chapterController.text.trim();

    if (subject.isEmpty || chapter.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter both subject and chapter first.')),
      );
      return;
    }

    setState(() {
      _isGenerating = true;
      _questions = [];
      _matchedNotes = 0;
    });

    final notes = await _loadNotes();
    final searchTerms = [..._keywordParts(subject), ..._keywordParts(chapter)];
    final matchingNotes = notes.where((n) => _matchesTopic(n, searchTerms)).toList();
    final usableNotes = matchingNotes.isNotEmpty ? matchingNotes : notes;

    if (usableNotes.isEmpty) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No notes found. Add notes first.')),
      );
      return;
    }

    final noteContent = usableNotes
        .map((n) => '${n.title.isNotEmpty ? n.title : "Untitled"}:\n${n.content}')
        .join('\n\n');

    List<_GeneratedQuestion> questions = [];
    try {
      final pairs = await AiService.generateTestQuestions(
        subject: subject,
        chapter: chapter,
        noteContent: noteContent,
      );
      questions = pairs
          .map((p) => _GeneratedQuestion(question: p.question, answer: p.answer))
          .toList();
    } on AiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not generate questions. Check your internet.')),
      );
    }

    if (!mounted) return;
    setState(() {
      _matchedNotes = usableNotes.length;
      _questions = questions;
      _isGenerating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF171717) : const Color(0xFFF5F9FF);
    final surface = isDark ? const Color(0xFF242424) : Colors.white;
    final inputFill = isDark ? const Color(0xFF303030) : const Color(0xFFEFF4FF);
    final primaryText = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final secondaryText = isDark ? Colors.white70 : Colors.black54;

    return Scaffold(
      backgroundColor: scaffoldBg,
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
              child: Text(
                'Menu',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard),
              title: const Text('Dashboard'),
              onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Planner'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const PlannerPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.notes),
              title: const Text('Notes'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const NotesPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('Chatbot'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ChatbotPage()),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () async {
                await SessionManager.clearSession();
                if (context.mounted) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                }
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(
        title: const Text('Test Generator'),
        backgroundColor: surface,
      ),
      floatingActionButton: const AnxietyButton(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create a test from your notes',
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Enter the subject and chapter. The app will search your saved notes and generate test questions from them.',
                    style: TextStyle(color: secondaryText, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _subjectController,
                    style: TextStyle(color: primaryText),
                    decoration: InputDecoration(
                      labelText: 'Subject',
                      labelStyle: TextStyle(color: secondaryText),
                      filled: true,
                      fillColor: inputFill,
                      border: const OutlineInputBorder(borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _chapterController,
                    style: TextStyle(color: primaryText),
                    decoration: InputDecoration(
                      labelText: 'Chapter',
                      labelStyle: TextStyle(color: secondaryText),
                      filled: true,
                      fillColor: inputFill,
                      border: const OutlineInputBorder(borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isGenerating ? null : _generateTest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2D6CDF),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(_isGenerating ? 'Generating...' : 'Generate Test'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_questions.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1F2D3E) : const Color(0xFFE7F0FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Generated ${_questions.length} questions from $_matchedNotes matching note(s).',
                  style: TextStyle(color: primaryText, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 10),
            if (_questions.isEmpty && !_isGenerating)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'No test yet. Add notes, enter the subject and chapter, then generate a test from your notes.',
                  style: TextStyle(color: secondaryText, height: 1.4),
                  textAlign: TextAlign.center,
                ),
              ),
                  for (var i = 0; i < _questions.length; i++)
                    _QuestionCard(
                      number: i + 1,
                      question: _questions[i],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatefulWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
  });

  final int number;
  final _GeneratedQuestion question;

  @override
  State<_QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<_QuestionCard> {
  bool _showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF242424) : Colors.white;
    final primaryText = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final secondaryText = isDark ? Colors.white70 : Colors.black54;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Question ${widget.number}',
            style: TextStyle(
              color: secondaryText,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.question.question,
            style: TextStyle(
              color: primaryText,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              setState(() => _showAnswer = !_showAnswer);
            },
            child: Text(_showAnswer ? 'Hide Answer Guide' : 'Show Answer Guide'),
          ),
          if (_showAnswer)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1C314A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                widget.question.answer,
                style: TextStyle(color: primaryText, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

class _StoredNote {
  const _StoredNote({
    required this.title,
    required this.content,
  });

  final String title;
  final String content;

  static _StoredNote fromJson(Map<String, dynamic> json) {
    return _StoredNote(
      title: (json['title'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
    );
  }
}

class _GeneratedQuestion {
  const _GeneratedQuestion({required this.question, required this.answer});
  final String question;
  final String answer;
}