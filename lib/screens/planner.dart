 import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard.dart';
import 'notes.dart';
import 'test_page.dart';
import 'chatbot.dart';
import 'login_page.dart';
import '../theme/session_manager.dart';
import '../widgets/anxiety_button.dart';

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  final titleController = TextEditingController();
  String difficulty = 'Medium';
  String importance = 'Core';
  DateTime? deadline;
  List<Map<String, dynamic>> tasks = [];
  bool isLoading = true;
  int todayExtraBreakMinutes = 0;
  double dailyAvailableHours = 3.0;
  Map<String, Map<String, dynamic>> studyBlocksStatus = {}; // blockId -> {completed, actualMinutes}

  int _effectiveMinutesFromStatus(Map<String, dynamic> status) {
    final actual = status['actualMinutes'];
    if (actual is int && actual > 0) return actual;
    final planned = status['plannedMinutes'];
    if (planned is int && planned > 0) return planned;
    return 0;
  }

  @override
  void initState() {
    super.initState();
    SessionManager.markActive();
    _initialize();
  }

  Future<void> _initialize() async {
    await _loadTasks();
    await _loadTodayBreakMinutes();
    await _loadDailyAvailableHours();
    await _loadStudyBlocksStatus();
  }

  Future<(SharedPreferences, String)> _prefsAndUser() async {
    final p = await SharedPreferences.getInstance();
    return (p, p.getString('current_user') ?? 'guest');
  }

  Future<void> _loadTasks() async {
    final (prefs, user) = await _prefsAndUser();
    final tasksJson = prefs.getString('tasks_$user') ?? '[]';
    final parsed = List<Map<String, dynamic>>.from(jsonDecode(tasksJson));

    var changed = false;
    for (var i = 0; i < parsed.length; i++) {
      final task = parsed[i];
      task['importance'] = (task['importance'] ?? 'Core').toString();
      task['completed'] = task['completed'] == true;
      task['completedLate'] = task['completedLate'] == true;
      task['minutesCompleted'] = (task['minutesCompleted'] as num?)?.toInt() ?? 0;
      if ((task['taskId'] ?? '').toString().isEmpty) {
        task['taskId'] = 'task_${DateTime.now().microsecondsSinceEpoch}_$i';
        changed = true;
      }
    }

    if (changed) {
      await prefs.setString('tasks_$user', jsonEncode(parsed));
    }

    setState(() {
      tasks = parsed;
      isLoading = false;
    });
  }

  Future<void> _loadTodayBreakMinutes() async {
    final (prefs, user) = await _prefsAndUser();
    setState(() => todayExtraBreakMinutes = prefs.getInt(_todayBreakKey(user)) ?? 0);
  }

  Future<void> _saveTasks() async {
    final (prefs, user) = await _prefsAndUser();
    await prefs.setString('tasks_$user', jsonEncode(tasks));
  }

  Future<void> _saveTodayBreakMinutes() async {
    final (prefs, user) = await _prefsAndUser();
    await prefs.setInt(_todayBreakKey(user), todayExtraBreakMinutes);
  }

  Future<void> _loadDailyAvailableHours() async {
    final (prefs, user) = await _prefsAndUser();
    setState(() => dailyAvailableHours = prefs.getDouble(_dailyHoursKey(user)) ?? 3.0);
  }

  Future<void> _saveDailyAvailableHours() async {
    final (prefs, user) = await _prefsAndUser();
    await prefs.setDouble(_dailyHoursKey(user), dailyAvailableHours);
  }

  String get _today => DateTime.now().toIso8601String().split('T').first;
  String _todayBreakKey(String user) => 'break_${user}_$_today';
  String _dailyHoursKey(String user) => 'daily_hours_$user';
  String _studyBlocksKey(String user) => 'study_blocks_${user}_$_today';

  Future<void> _loadStudyBlocksStatus() async {
    final (prefs, user) = await _prefsAndUser();
    final raw = prefs.getString(_studyBlocksKey(user)) ?? '{}';
    setState(() {
      studyBlocksStatus = Map<String, Map<String, dynamic>>.from(
        jsonDecode(raw).map((k, v) => MapEntry(k, Map<String, dynamic>.from(v))),
      );
    });
  }

  Future<void> _saveStudyBlocksStatus() async {
    final (prefs, user) = await _prefsAndUser();
    await prefs.setString(_studyBlocksKey(user), jsonEncode(studyBlocksStatus));
  }

  Future<void> _applyTaskProgress(String taskId, int deltaMinutes) async {
    if (deltaMinutes == 0) return;

    final index = tasks.indexWhere((t) => t['taskId']?.toString() == taskId);
    if (index < 0) return;

    final current = (tasks[index]['minutesCompleted'] as num?)?.toInt() ?? 0;
    final next = (current + deltaMinutes).clamp(0, 1000000);

    setState(() {
      tasks[index]['minutesCompleted'] = next;
    });
    await _saveTasks();
  }

  Future<int?> _askActualMinutes(int suggestedMinutes) async {
    final controller = TextEditingController(text: suggestedMinutes.toString());
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2B2B2B),
        title: const Text('How many minutes did it take?', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Minutes',
            hintStyle: TextStyle(color: Colors.grey),
            filled: true,
            fillColor: Color(0xFF3A3A3A),
            border: OutlineInputBorder(borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              final value = int.tryParse(controller.text) ?? suggestedMinutes;
              Navigator.pop(ctx, value.clamp(1, 360));
            },
            child: const Text('Save', style: TextStyle(color: Colors.blue)),
          ),
        ],
      ),
    );
  }

  void _toggleBlockCompletion(_TimelineItem item, bool? value) async {
    if (value == null) return;

    final existing = studyBlocksStatus[item.id];
    final wasCompleted = existing?['completed'] == true;

    if (value) {
      final actualMinutes = await _askActualMinutes(item.minutes);
      if (actualMinutes == null) return;

      setState(() {
        studyBlocksStatus[item.id] = {
          'completed': true,
          'actualMinutes': actualMinutes,
          'plannedMinutes': item.minutes,
          'taskId': item.taskId,
        };
      });

      if (!wasCompleted && item.taskId != null) {
        await _applyTaskProgress(item.taskId!, actualMinutes);
      }
    } else {
      final previouslyUsed = existing == null ? item.minutes : _effectiveMinutesFromStatus(existing);
      setState(() {
        studyBlocksStatus.remove(item.id);
      });

      if (wasCompleted && item.taskId != null) {
        await _applyTaskProgress(item.taskId!, -previouslyUsed);
      }
    }

    await _saveStudyBlocksStatus();
  }

  void _addTask() async {
    if (titleController.text.trim().isEmpty || deadline == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill title and pick a deadline')),
      );
      return;
    }

    setState(() {
      tasks.add({
        'taskId': 'task_${DateTime.now().microsecondsSinceEpoch}',
        'title': titleController.text.trim(),
        'difficulty': difficulty,
        'importance': importance,
        'deadline': deadline!.toIso8601String().split('T')[0],
        'completed': false,
        'completedLate': false,
        'minutesCompleted': 0,
      });
    });

    await _saveTasks();
    titleController.clear();
    setState(() {
      deadline = null;
      importance = 'Core';
      difficulty = 'Medium';
    });
  }

  int _requiredHoursForDifficulty(String level) => const {'Easy': 2, 'Hard': 6}[level] ?? 4;

  int _daysUntil(DateTime day, DateTime from) {
    return DateTime(day.year, day.month, day.day)
        .difference(DateTime(from.year, from.month, from.day))
        .inDays;
  }

  bool _isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  double _availableHoursForDay(DateTime day) {
    final baseHours = dailyAvailableHours;
    if (_isSameDay(day, DateTime.now())) {
      final adjusted = baseHours - (todayExtraBreakMinutes / 30.0);
      return adjusted.clamp(1.0, 10.0);
    }
    return baseHours;
  }

  Future<void> _toggleTaskCompletion(int index, bool? value) async {
    if (value == null) return;
    final due = DateTime.parse(tasks[index]['deadline'].toString());
    final isLate = value && _daysUntil(DateTime.now(), due) > 0;

    setState(() {
      tasks[index]['completed'] = value;
      tasks[index]['completedLate'] = value ? isLate : false;
    });
    await _saveTasks();
  }

  String _formatClock(DateTime time) {
    final hour12 = time.hour == 0
        ? 12
        : time.hour > 12
            ? time.hour - 12
            : time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    final suffix = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $suffix';
  }

  String _timeRangeLabel(DateTime start, int minutes) {
    final end = start.add(Duration(minutes: minutes));
    return '${_formatClock(start)} - ${_formatClock(end)}';
  }

  String _focusLabelFromMinutes(int minutes) {
    if (minutes % 60 == 0) {
      final hrs = minutes ~/ 60;
      return hrs == 1 ? '1h focus' : '${hrs}h focus';
    }
    return '${minutes}m focus';
  }

  DateTime _autoStartTimeForToday(DateTime normalizedToday) {
    final now = DateTime.now();
    var start = now.add(const Duration(minutes: 5));

    // Round to next 10-minute boundary for cleaner schedule blocks.
    final roundedMinute = ((start.minute + 9) ~/ 10) * 10;
    start = DateTime(
      start.year,
      start.month,
      start.day,
      start.hour,
      roundedMinute == 60 ? 0 : roundedMinute,
    );
    if (roundedMinute == 60) {
      start = start.add(const Duration(hours: 1));
    }

    final earliest = DateTime(
      normalizedToday.year,
      normalizedToday.month,
      normalizedToday.day,
      6,
      0,
    );
    final latest = DateTime(
      normalizedToday.year,
      normalizedToday.month,
      normalizedToday.day,
      22,
      0,
    );

    if (start.isBefore(earliest)) return earliest;
    if (start.isAfter(latest)) return latest;
    return start;
  }

  _PlanData _buildDynamicPlan() {
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final activeTasks = tasks.where((task) => task['completed'] != true).toList();
    final activeTaskIds = activeTasks
        .map((t) => t['taskId']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    final completedMinutesToday = studyBlocksStatus.values
        .where((status) =>
            status['completed'] == true &&
            activeTaskIds.contains((status['taskId'] ?? '').toString()))
        .fold<int>(0, (sum, status) => sum + _effectiveMinutesFromStatus(status));

    if (activeTasks.isEmpty) {
      return _PlanData(
        timeline: const [],
        droppedOptional: const [],
        warnings: const [],
        studyHoursToday: 0,
        availableHoursToday: _availableHoursForDay(normalizedToday),
        completedHoursToday: completedMinutesToday / 60.0,
      );
    }

    final preparedTasks = activeTasks.map((task) {
      final due = DateTime.parse(task['deadline'].toString());
      final normalizedDue = DateTime(due.year, due.month, due.day);
      final daysLeft = normalizedDue.difference(normalizedToday).inDays;
      final isOptional = (task['importance'] ?? 'Core') == 'Optional';
      final isExam = task['title'].toString().toLowerCase().contains('exam');
      final taskId = task['taskId']?.toString() ?? '';
      final completedMinutes = (task['minutesCompleted'] as num?)?.toInt() ?? 0;
      final completedHours = completedMinutes / 60.0;

      var needed = _requiredHoursForDifficulty(task['difficulty'].toString());
      
      // Add 50% bonus time for exam prep
      if (isExam) {
        needed = (needed * 1.5).ceil();
      }

      var remainingNeeded = (needed - completedHours).clamp(0.0, needed.toDouble());
      
      var trimmed = false;

      // If deadline is too close, trim less important depth first.
      if (daysLeft <= 1 && isOptional) {
        remainingNeeded = (remainingNeeded * 0.5).clamp(0.0, remainingNeeded);
        trimmed = true;
      } else if (daysLeft <= 1) {
        remainingNeeded = (remainingNeeded * 0.75).clamp(0.0, remainingNeeded);
        trimmed = true;
      }

      final daysWindow = (daysLeft + 1).clamp(1, 365);
      var todayShare = remainingNeeded / daysWindow;

      // For far deadlines (10+ days), reduce today's load significantly
      if (daysLeft >= 10) {
        todayShare = isOptional ? 0 : 0.5;
      } else if (daysLeft >= 7) {
        todayShare = isOptional ? 0 : todayShare.clamp(0.5, 1.0);
      }

      // For near deadlines, enforce urgency.
      if (daysLeft <= 2) {
        todayShare = todayShare.clamp(1.0, 3.0);
      }

      if (daysLeft < 0) {
        todayShare = 2.0;
      }

      return _TaskDraft(
        taskId: taskId,
        title: task['title'].toString(),
        difficulty: task['difficulty'].toString(),
        importance: (task['importance'] ?? 'Core').toString(),
        dueDate: normalizedDue,
        remainingHours: remainingNeeded,
        trimmed: trimmed,
        todayTargetHours: todayShare,
        isExam: isExam,
        daysLeft: daysLeft,
      );
    }).toList();

    preparedTasks.sort((a, b) {
      if (a.dueDate != b.dueDate) {
        return a.dueDate.compareTo(b.dueDate);
      }
      if (a.importance == b.importance) return 0;
      return a.importance == 'Core' ? -1 : 1;
    });

    final todayBlocks = <_StudyBlock>[];
    final droppedOptional = <String>[];
    final warnings = <String>[];
    var remainingToday = (_availableHoursForDay(normalizedToday) -
        (completedMinutesToday / 60.0))
      .clamp(0.0, 24.0);

    for (final task in preparedTasks) {
      final daysLeft = _daysUntil(task.dueDate, normalizedToday);

      if (daysLeft >= 7 && task.importance == 'Optional') {
        droppedOptional.add('${task.title} (deferred)');
        continue;
      }

      if (remainingToday <= 0) break;

      final allocation = task.todayTargetHours.clamp(0.0, remainingToday);
      if (allocation <= 0) continue;

      remainingToday -= allocation;
      task.remainingHours -= allocation;

      todayBlocks.add(
        _StudyBlock(
          taskId: task.taskId,
          title: task.title,
          hours: allocation,
          difficulty: task.difficulty,
          importance: task.importance,
          trimmed: task.trimmed,
        ),
      );

      if (daysLeft <= 1 && task.trimmed) {
        warnings.add(
          '${task.title} is urgent, so the plan trimmed lower-value depth and prioritized key sections.',
        );
      }
    }

    final timeline = <_TimelineItem>[];
    var timelineCursor = _autoStartTimeForToday(normalizedToday);
    var blockCounter = 0;

    if (todayExtraBreakMinutes > 0) {
      final range = _timeRangeLabel(timelineCursor, todayExtraBreakMinutes);
      timeline.add(
        _TimelineItem(
          id: 'break_0',
          text: '$range • Mini reset break ($todayExtraBreakMinutes min)',
          isBreak: true,
          minutes: todayExtraBreakMinutes,
          isCompleted: false,
          taskId: null,
        ),
      );
      timelineCursor = timelineCursor.add(
        Duration(minutes: todayExtraBreakMinutes),
      );
    }

    final chunkPlans = <_ChunkPlan>[];
    for (final block in todayBlocks) {
      final studyMinutes = (block.hours * 60).round();
      final chunks = _splitStudyBlock(studyMinutes);
      for (var chunkIdx = 0; chunkIdx < chunks.length; chunkIdx++) {
        chunkPlans.add(
          _ChunkPlan(
            block: block,
            chunkIndex: chunkIdx,
            minutes: chunks[chunkIdx],
          ),
        );
      }
    }

    for (var idx = 0; idx < chunkPlans.length; idx++) {
      final chunkPlan = chunkPlans[idx];
      final block = chunkPlan.block;
      blockCounter++;
      final blockId = _buildBlockId(block.taskId, chunkPlan.chunkIndex);
      final status = studyBlocksStatus[blockId];
      final isCompleted = status?['completed'] == true;

      if (isCompleted) {
        final usedMinutes = _effectiveMinutesFromStatus(status!);
        timelineCursor = timelineCursor.add(Duration(minutes: usedMinutes));
        continue;
      }

      final studyRange = _timeRangeLabel(timelineCursor, chunkPlan.minutes);
      final focusLabel = _focusLabelFromMinutes(chunkPlan.minutes);

      timeline.add(
        _TimelineItem(
          id: blockId,
          text: '$studyRange • ${block.title} (${block.importance}, ${block.difficulty}) - $focusLabel',
          isBreak: false,
          minutes: chunkPlan.minutes,
          isCompleted: false,
          taskId: block.taskId,
        ),
      );
      timelineCursor = timelineCursor.add(Duration(minutes: chunkPlan.minutes));

      final hasFutureVisible = chunkPlans.skip(idx + 1).any((nextPlan) {
        final nextId = _buildBlockId(nextPlan.block.taskId, nextPlan.chunkIndex);
        return studyBlocksStatus[nextId]?['completed'] != true;
      });

      if (hasFutureVisible) {
        blockCounter++;
        final breakId = 'break_$blockCounter';
        final breakRange = _timeRangeLabel(timelineCursor, 10);
        timeline.add(
          _TimelineItem(
            id: breakId,
            text: '$breakRange • 10 min breathing/water break',
            isBreak: true,
            minutes: 10,
            isCompleted: false,
            taskId: null,
          ),
        );
        timelineCursor = timelineCursor.add(const Duration(minutes: 10));
      }
    }

    final studyHoursToday = todayBlocks.fold<double>(0, (sum, b) => sum + b.hours);

    return _PlanData(
      timeline: timeline,
      droppedOptional: droppedOptional,
      warnings: warnings,
      studyHoursToday: studyHoursToday,
      availableHoursToday: _availableHoursForDay(normalizedToday),
      completedHoursToday: completedMinutesToday / 60.0,
    );
  }

  String _buildBlockId(String taskId, int chunkIndex) {
    return '${taskId}_chunk_$chunkIndex';
  }

  List<int> _splitStudyBlock(int totalMinutes) {
    if (totalMinutes <= 90) return [totalMinutes];
    final chunks = <int>[];
    for (var r = totalMinutes; r > 0; r -= 90) { chunks.add(r > 90 ? 90 : r); }
    return chunks;
  }

  Future<void> _handleAnxietyBreak(int breakMinutes) async {
    setState(() {
      todayExtraBreakMinutes += breakMinutes;
    });
    await _saveTodayBreakMinutes();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Break logged. Planner updated for $todayExtraBreakMinutes extra break minutes today.',
        ),
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => deadline = picked);
  }

  @override
  void dispose() {
    titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? const Color(0xFF1F1F1F) : const Color(0xFFF5F9FF);
    final surface = isDark ? const Color(0xFF2B2B2B) : Colors.white;
    final inputFill = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFEFF4FF);
    final primaryText = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final secondaryText = isDark ? Colors.white70 : Colors.black54;

    final plan = _buildDynamicPlan();
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final autoStartLabel = _formatClock(_autoStartTimeForToday(normalizedToday));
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
              leading: const Icon(Icons.notes),
              title: const Text('Notes'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const NotesPage()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.school),
              title: const Text('Test Generator'),
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const TestPage()),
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
        title: const Text('Study Planner'),
        backgroundColor: surface,
      ),
      floatingActionButton: AnxietyButton(onBreakDone: _handleAnxietyBreak),
      body: SafeArea(
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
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
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: titleController,
                          style: TextStyle(color: primaryText),
                          decoration: InputDecoration(
                            hintText: 'Task title',
                            hintStyle: TextStyle(color: secondaryText),
                            filled: true,
                            fillColor: inputFill,
                            border: const OutlineInputBorder(borderSide: BorderSide.none),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Difficulty:',
                              style: TextStyle(),
                            ),
                            DropdownButton<String>(
                              value: difficulty,
                              dropdownColor: surface,
                              style: TextStyle(color: primaryText),
                              items: ['Easy', 'Medium', 'Hard']
                                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                                  .toList(),
                              onChanged: (v) => setState(() => difficulty = v!),
                            ),
                            DropdownButton<String>(
                              value: importance,
                              dropdownColor: surface,
                              style: TextStyle(color: primaryText),
                              items: ['Core', 'Optional']
                                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                                  .toList(),
                              onChanged: (v) => setState(() => importance = v!),
                            ),
                            TextButton(
                              onPressed: _pickDeadline,
                              child: Text(
                                deadline == null ? 'Pick deadline' : deadline!.toIso8601String().split('T')[0],
                                style: TextStyle(color: theme.colorScheme.primary),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _addTask,
                            child: const Text('Add Task'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF232F3D) : const Color(0xFFE7F0FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Doable today: ${plan.availableHoursToday.toStringAsFixed(1)}h max study. Completed: ${plan.completedHoursToday.toStringAsFixed(1)}h. Planned next: ${plan.studyHoursToday.toStringAsFixed(1)}h. Auto-start: $autoStartLabel.',
                          style: TextStyle(color: primaryText),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your available hours today: ${dailyAvailableHours.toStringAsFixed(1)}h',
                          style: TextStyle(color: secondaryText),
                        ),
                        Slider(
                          value: dailyAvailableHours,
                          min: 1,
                          max: 10,
                          divisions: 18,
                          label: '${dailyAvailableHours.toStringAsFixed(1)}h',
                          onChanged: (value) {
                            setState(() => dailyAvailableHours = value);
                          },
                          onChangeEnd: (_) => _saveDailyAvailableHours(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (tasks.isNotEmpty)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Theme(
                        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          iconColor: secondaryText,
                          collapsedIconColor: secondaryText,
                          title: Text(
                            'Tasks Checklist (${tasks.where((t) => t['completed'] == true).length}/${tasks.length})',
                            style: TextStyle(color: primaryText, fontWeight: FontWeight.w600),
                          ),
                          children: [
                            SizedBox(
                              height: 180,
                              child: ListView.builder(
                                itemCount: tasks.length,
                                itemBuilder: (context, index) {
                                  final task = tasks[index];
                                  final lateLabel = task['completedLate'] == true ? ' (completed late)' : '';
                                  return CheckboxListTile(
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                                    value: task['completed'] == true,
                                    onChanged: (value) => _toggleTaskCompletion(index, value),
                                    title: Text(
                                      '${task['title']}$lateLabel',
                                      style: TextStyle(color: primaryText),
                                    ),
                                    subtitle: Text(
                                      'Due ${task['deadline']} • ${task['importance']}',
                                      style: TextStyle(color: secondaryText),
                                    ),
                                    controlAffinity: ListTileControlAffinity.leading,
                                    activeColor: Colors.green,
                                    checkColor: Colors.black,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (plan.droppedOptional.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A2D21),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Trimmed optional work due to tight deadlines: ${plan.droppedOptional.join(', ')}',
                        style: TextStyle(color: primaryText),
                      ),
                    ),
                  if (plan.warnings.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A2121),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        plan.warnings.first,
                        style: TextStyle(color: primaryText),
                      ),
                    ),
                  if (plan.timeline.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'No study blocks right now.\nTasks are spread across upcoming days.',
                        style: TextStyle(),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    ListView.builder(
                      itemCount: plan.timeline.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemBuilder: (context, index) {
                        final item = plan.timeline[index];
                        return Card(
                          color: item.isBreak
                              ? (isDark ? const Color(0xFF1D3B3E) : const Color(0xFFDDF3F6))
                              : surface,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            leading: item.isBreak
                                ? Icon(
                                    Icons.spa,
                                    color: Colors.tealAccent,
                                  )
                                : Checkbox(
                                    value: item.isCompleted,
                                    onChanged: (val) => _toggleBlockCompletion(item, val),
                                    activeColor: theme.colorScheme.primary,
                                    checkColor: theme.colorScheme.onPrimary,
                                  ),
                            title: Text(
                              item.text,
                              style: TextStyle(
                                color: primaryText,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: tasks.isEmpty
                                ? null
                                : () async {
                                    setState(() => tasks.clear());
                                    await _saveTasks();
                                  },
                            icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                            label: Text('Clear All Tasks', style: TextStyle(color: secondaryText)),
                          ),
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

class _TaskDraft {
  _TaskDraft({
    required this.taskId,
    required this.title,
    required this.difficulty,
    required this.importance,
    required this.dueDate,
    required this.remainingHours,
    required this.trimmed,
    required this.todayTargetHours,
    required this.isExam,
    required this.daysLeft,
  });

  final String taskId;
  final String title;
  final String difficulty;
  final String importance;
  final DateTime dueDate;
  double remainingHours;
  final bool trimmed;
  final double todayTargetHours;
  final bool isExam;
  final int daysLeft;
}

class _StudyBlock {
  _StudyBlock({
    required this.taskId,
    required this.title,
    required this.hours,
    required this.difficulty,
    required this.importance,
    required this.trimmed,
  });

  final String taskId;
  final String title;
  final double hours;
  final String difficulty;
  final String importance;
  final bool trimmed;
}

class _TimelineItem {
  const _TimelineItem({
    required this.id,
    required this.text,
    required this.isBreak,
    required this.minutes,
    required this.isCompleted,
    required this.taskId,
  });

  final String id;
  final String text;
  final bool isBreak;
  final int minutes;
  final bool isCompleted;
  final String? taskId;
}

class _PlanData {
  _PlanData({
    required this.timeline,
    required this.droppedOptional,
    required this.warnings,
    required this.studyHoursToday,
    required this.availableHoursToday,
    required this.completedHoursToday,
  });

  final List<_TimelineItem> timeline;
  final List<String> droppedOptional;
  final List<String> warnings;
  final double studyHoursToday;
  final double availableHoursToday;
  final double completedHoursToday;

}

class _ChunkPlan {
  _ChunkPlan({
    required this.block,
    required this.chunkIndex,
    required this.minutes,
  });

  final _StudyBlock block;
  final int chunkIndex;
  final int minutes;
}
