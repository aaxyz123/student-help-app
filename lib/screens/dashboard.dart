import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'planner.dart';
import 'notes.dart';
import 'test_page.dart';
import 'chatbot.dart';
import 'login_page.dart';
import '../theme/app_theme_controller.dart';
import '../theme/session_manager.dart';
import '../widgets/anxiety_button.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _isLoadingStats = true;
  int _tasksCompleted = 0;
  int _tasksPending = 0;
  int _upcomingSubmissions = 0;
  String _nextTask = '--';

  @override
  void initState() {
    super.initState();
    SessionManager.markActive();
    _loadDashboardStats();
  }

  Future<String> _getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('current_user') ?? 'guest';
  }

  Future<void> _loadDashboardStats() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await _getCurrentUser();
    final raw = prefs.getString('tasks_$user') ?? '[]';
    final parsed = List<Map<String, dynamic>>.from(jsonDecode(raw));

    final completed = parsed.where((task) => task['completed'] == true).toList();
    final pending = parsed.where((task) => task['completed'] != true).toList();

    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);

    pending.sort((a, b) {
      final aDue = DateTime.tryParse((a['deadline'] ?? '').toString()) ??
          DateTime(9999);
      final bDue = DateTime.tryParse((b['deadline'] ?? '').toString()) ??
          DateTime(9999);
      return aDue.compareTo(bDue);
    });

    final nextTaskTitle = pending.isEmpty
        ? '--'
        : (pending.first['title'] ?? '--').toString();

    final upcomingCount = pending.where((task) {
      final due = DateTime.tryParse((task['deadline'] ?? '').toString());
      if (due == null) return false;
      final normalizedDue = DateTime(due.year, due.month, due.day);
      final daysLeft = normalizedDue.difference(normalizedToday).inDays;
      return daysLeft >= 0 && daysLeft <= 7;
    }).length;

    if (!mounted) return;
    setState(() {
      _tasksCompleted = completed.length;
      _tasksPending = pending.length;
      _upcomingSubmissions = upcomingCount;
      _nextTask = nextTaskTitle;
      _isLoadingStats = false;
    });
  }

  Future<void> _logout(BuildContext context) async {
    await SessionManager.clearSession();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    final user = await _getCurrentUser();
    await AppThemeController.setThemeForUser(user, mode);
  }

  Future<void> _showThemePicker() async {
    final current = AppThemeController.themeMode.value;
    final picked = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.light_mode),
                title: const Text('Light Mode'),
                subtitle: const Text('White and blue UI'),
                trailing: current == ThemeMode.light
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, ThemeMode.light),
              ),
              ListTile(
                leading: const Icon(Icons.dark_mode),
                title: const Text('Dark Mode'),
                subtitle: const Text('Grey UI'),
                trailing: current == ThemeMode.dark
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, ThemeMode.dark),
              ),
            ],
          ),
        );
      },
    );

    if (picked != null) {
      await _setThemeMode(picked);
    }
  }

  Future<void> _openPlanner() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PlannerPage()),
    );
    await _loadDashboardStats();
  }

  Future<void> _openPage(Widget page, {bool refreshAfter = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
    if (refreshAfter) await _loadDashboardStats();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Theme',
            onPressed: _showThemePicker,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh stats',
            onPressed: _loadDashboardStats,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => _logout(context),
          ),
        ],
      ),
      floatingActionButton: const AnxietyButton(),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: theme.colorScheme.primary),
              child: Text(
                'Menu',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontSize: 24,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Planner'),
              onTap: () => _openPage(const PlannerPage(), refreshAfter: true),
            ),
            ListTile(
              leading: const Icon(Icons.note),
              title: const Text('Notes'),
              onTap: () => _openPage(const NotesPage()),
            ),
            ListTile(
              leading: const Icon(Icons.school),
              title: const Text('Test Generator'),
              onTap: () => _openPage(const TestPage()),
            ),
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('Chatbot'),
              onTap: () => _openPage(const ChatbotPage()),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          int crossAxisCount;
          double childAspectRatio;
          if (constraints.maxWidth < 420) {
            crossAxisCount = 1;
            childAspectRatio = 2.4;
          } else if (constraints.maxWidth < 900) {
            crossAxisCount = 2;
            childAspectRatio = 1.1;
          } else if (constraints.maxWidth < 1300) {
            crossAxisCount = 2;
            childAspectRatio = 1.5;
          } else {
            crossAxisCount = 4;
            childAspectRatio = 1.1;
          }

          final stats = [
            ('Tasks Completed', '$_tasksCompleted'),
            ('Tasks Pending', '$_tasksPending'),
            ('Next Task', _nextTask),
            ('Upcoming Submissions', '$_upcomingSubmissions'),
          ];

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: _isLoadingStats
                    ? const Center(child: CircularProgressIndicator())
                    : GridView.count(
                        crossAxisCount: crossAxisCount,
                        childAspectRatio: childAspectRatio,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        children: stats
                            .map(
                              (entry) => _StatCard(
                                title: entry.$1,
                                value: entry.$2,
                                onTap: _openPlanner,
                                isDark: isDark,
                              ),
                            )
                            .toList(),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.onTap,
    required this.isDark,
  });

  final String title;
  final String value;
  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2F3131) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: isDark ? Colors.black26 : Colors.black12,
                blurRadius: 6,
                offset: Offset(2, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: isDark ? Colors.white70 : Colors.black54,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF0D47A1),
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
