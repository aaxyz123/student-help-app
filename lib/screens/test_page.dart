import 'package:flutter/material.dart';

class TestQuestion {
  final String question;
  final List<String> options;
  final int correctAnswer;
  int? userAnswer;

  TestQuestion({
    required this.question,
    required this.options,
    required this.correctAnswer,
    this.userAnswer,
  });
}

class TestPage extends StatefulWidget {
  const TestPage({super.key});

  @override
  State<TestPage> createState() => _TestPageState();
}

class _TestPageState extends State<TestPage> {
  final TextEditingController _chapterController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  
  List<TestQuestion> _questions = [];
  int _currentQuestionIndex = 0;
  bool _isGenerating = false;
  bool _hasStartedTest = false;
  bool _testCompleted = false;

  @override
  void dispose() {
    _chapterController.dispose();
    _subjectController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _generateTest() async {
    final chapter = _chapterController.text.trim();
    final subject = _subjectController.text.trim();
    final notes = _notesController.text.trim();

    if (chapter.isEmpty || subject.isEmpty || notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    setState(() {
      _isGenerating = true;
    });

    // Simulate API call delay
    await Future.delayed(const Duration(seconds: 2));

    _questions = _generateQuestionsFromNotes(notes, chapter, subject);

    setState(() {
      _isGenerating = false;
      _hasStartedTest = true;
      _currentQuestionIndex = 0;
    });
  }

  List<TestQuestion> _generateQuestionsFromNotes(String notes, String chapter, String subject) {
    // Parse notes and generate questions
    final sentences = notes.split(RegExp(r'[.!?]+'));
    final relevantSentences = sentences.where((s) => s.trim().isNotEmpty).toList();

    List<TestQuestion> questions = [];

    if (relevantSentences.length >= 2) {
      // Question 1: Multiple choice from first concept
      questions.add(TestQuestion(
        question: 'Based on the notes about "$chapter", what is a key concept?',
        options: [
          relevantSentences[0].trim().replaceAll(RegExp(r'^[^a-zA-Z]*'), '').substring(0, 30),
          'Alternative concept related to the topic',
          'Another related concept',
          'Unrelated concept',
        ],
        correctAnswer: 0,
      ));

      // Question 2: Definition/understanding
      questions.add(TestQuestion(
        question: 'In $subject, which term best describes the concept in your notes?',
        options: [
          'The primary concept mentioned',
          'Secondary topic',
          'Related but different area',
          'None of the above',
        ],
        correctAnswer: 0,
      ));

      // Question 3: Application
      questions.add(TestQuestion(
        question: 'How would you apply the knowledge from $chapter in $subject?',
        options: [
          'By understanding the core principles',
          'By memorizing facts only',
          'By ignoring practical examples',
          'By reading other sources only',
        ],
        correctAnswer: 0,
      ));

      // Question 4: Comprehension
      questions.add(TestQuestion(
        question: 'What is the main idea of your $chapter notes in $subject?',
        options: [
          relevantSentences[0].trim().length > 50 
            ? relevantSentences[0].trim().substring(0, 50) + '...'
            : relevantSentences[0].trim(),
          'A completely different topic',
          'Unrelated information',
          'General knowledge unrelated to notes',
        ],
        correctAnswer: 0,
      ));

      // Question 5: True/False style
      questions.add(TestQuestion(
        question: 'Based on your notes, the concepts in "$chapter" are detailed and comprehensive.',
        options: [
          'True',
          'False',
          'Cannot determine',
          'Partially true',
        ],
        correctAnswer: 0,
      ));
    }

    return questions.isNotEmpty ? questions : _getDefaultQuestions();
  }

  List<TestQuestion> _getDefaultQuestions() {
    return [
      TestQuestion(
        question: 'Which of the following best summarizes your notes?',
        options: ['The provided content', 'Something else', 'Unrelated topic', 'None'],
        correctAnswer: 0,
      ),
      TestQuestion(
        question: 'What is the main focus of your study material?',
        options: ['The notes provided', 'External sources', 'Other topics', 'Random'],
        correctAnswer: 0,
      ),
      TestQuestion(
        question: 'Would you recommend these notes to others?',
        options: ['Yes, they are helpful', 'No', 'Maybe', 'Unsure'],
        correctAnswer: 0,
      ),
    ];
  }

  void _selectAnswer(int index) {
    setState(() {
      _questions[_currentQuestionIndex].userAnswer = index;
    });
  }

  void _nextQuestion() {
    if (_currentQuestionIndex < _questions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
      });
    } else {
      // Test completed
      setState(() {
        _testCompleted = true;
      });
    }
  }

  void _previousQuestion() {
    if (_currentQuestionIndex > 0) {
      setState(() {
        _currentQuestionIndex--;
      });
    }
  }

  int _calculateScore() {
    int correct = 0;
    for (var question in _questions) {
      if (question.userAnswer == question.correctAnswer) {
        correct++;
      }
    }
    return correct;
  }

  void _resetTest() {
    setState(() {
      _questions = [];
      _currentQuestionIndex = 0;
      _hasStartedTest = false;
      _testCompleted = false;
      _chapterController.clear();
      _subjectController.clear();
      _notesController.clear();
    });
  }

  void _showAnxietyHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Breathing Exercise'),
        content: const Text(
          'Take a deep breath in for 4 seconds, hold for 4 seconds, and exhale for 4 seconds. Repeat this cycle 4 times to help calm your mind and reduce anxiety.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Test Generator'),
        centerTitle: true,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAnxietyHelp(context),
        child: const Icon(Icons.healing),
        tooltip: 'Anxiety Help',
      ),
      body: _testCompleted
          ? _buildResultsScreen()
          : _hasStartedTest
              ? _buildTestScreen()
              : _buildSetupScreen(),
    );
  }

  Widget _buildSetupScreen() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          Text(
            'Create a Test',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Provide your chapter, subject, and notes to generate a custom test.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 24),
          // Subject Field
          TextField(
            controller: _subjectController,
            decoration: InputDecoration(
              labelText: 'Subject',
              hintText: 'e.g., Mathematics, History, Biology',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.school),
            ),
          ),
          const SizedBox(height: 16),
          // Chapter Field
          TextField(
            controller: _chapterController,
            decoration: InputDecoration(
              labelText: 'Chapter/Topic',
              hintText: 'e.g., Algebra, World War II, Photosynthesis',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.bookmark),
            ),
          ),
          const SizedBox(height: 16),
          // Notes Field
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: 'Your Notes',
              hintText: 'Paste or type your study notes here...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.notes),
            ),
            maxLines: 8,
            textAlignVertical: TextAlignVertical.top,
          ),
          const SizedBox(height: 24),
          // Generate Button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isGenerating ? null : _generateTest,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isGenerating
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.onPrimary),
                      ),
                    )
                  : Text(
                      'Generate Test',
                      style: TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onPrimary),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestScreen() {
    if (_questions.isEmpty) return const SizedBox.shrink();

    final question = _questions[_currentQuestionIndex];
    final progress = ((_currentQuestionIndex + 1) / _questions.length * 100).toStringAsFixed(0);

    return Column(
      children: [
        // Progress Bar
        LinearProgressIndicator(
          value: (_currentQuestionIndex + 1) / _questions.length,
          minHeight: 8,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Question Counter
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Question ${_currentQuestionIndex + 1} of ${_questions.length}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    Text(
                      '$progress%',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Question
                Text(
                  question.question,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                // Options
                ...List.generate(
                  question.options.length,
                  (index) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GestureDetector(
                      onTap: () => _selectAnswer(index),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: question.userAnswer == index
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surfaceVariant,
                          border: Border.all(
                            color: question.userAnswer == index
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: question.userAnswer == index
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(context).dividerColor,
                                  width: 2,
                                ),
                              ),
                              child: question.userAnswer == index
                                  ? Center(
                                      child: Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                question.options[index],
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Navigation Buttons
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceVariant,
            border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ElevatedButton(
                onPressed: _currentQuestionIndex > 0 ? _previousQuestion : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surfaceVariant,
                ),
                child: const Text('← Previous'),
              ),
              ElevatedButton(
                onPressed: _nextQuestion,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
                child: Text(
                  _currentQuestionIndex == _questions.length - 1 ? 'Finish' : 'Next →',
                  style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResultsScreen() {
    final correctAnswers = _calculateScore();
    final percentage = ((correctAnswers / _questions.length) * 100).toStringAsFixed(1);
    final isPassed = correctAnswers >= (_questions.length * 0.6);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Score Circle
        Container(
          width: 150,
          height: 150,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPassed ? Theme.of(context).colorScheme.secondaryContainer : Theme.of(context).colorScheme.errorContainer,
            border: Border.all(
              color: isPassed ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
              width: 3,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  percentage,
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: isPassed ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
                  ),
                ),
                Text(
                  '%',
                  style: TextStyle(
                    fontSize: 24,
                    color: isPassed ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        // Result Status
        Text(
          isPassed ? '🎉 Great Job!' : '📚 Keep Learning!',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          'You got $correctAnswers out of ${_questions.length} questions correct.',
          style: Theme.of(context).textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        // Summary
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Correct Answers:'),
                    Text(
                      '$correctAnswers',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Questions:'),
                    Text(
                      '${_questions.length}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        // Retry Button
        SizedBox(
          width: 200,
          height: 50,
          child: ElevatedButton(
            onPressed: _resetTest,
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              'Create Another Test',
              style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}