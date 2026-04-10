import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login_page.dart';
import 'planner.dart';
import 'notes.dart';
import 'test_page.dart';
import 'chatbot.dart';

class DashboardPage extends StatefulWidget {
  final ValueChanged<ThemeMode>? onThemeChanged;

  const DashboardPage({super.key, this.onThemeChanged});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int taskCount = 0;
  int completedCount = 0;
  int pendingCount = 0;
  String nextTask = 'None';
  int upcomingSubmissions = 0;
  int notesCount = 0;

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    // Fetch tasks
    final taskSnapshot = await FirebaseFirestore.instance
        .collection('tasks')
        .where('uid', isEqualTo: uid)
        .get();
    final tasks = taskSnapshot.docs.map((doc) => doc.data()).toList();

    setState(() {
      taskCount = tasks.length;
      pendingCount = tasks.length; // assume all pending
      completedCount = 0;
      if (tasks.isNotEmpty) {
        tasks.sort((a, b) => DateTime.parse(a['deadline']).compareTo(DateTime.parse(b['deadline'])));
        nextTask = tasks.first['title'];
        upcomingSubmissions = tasks.where((t) {
          final deadline = DateTime.parse(t['deadline']);
          final daysLeft = deadline.difference(DateTime.now()).inDays;
          return daysLeft <= 7 && daysLeft >= 0;
        }).length;
      } else {
        nextTask = 'None';
        upcomingSubmissions = 0;
      }
    });

    // Fetch notes count
    final notesSnapshot = await FirebaseFirestore.instance
        .collection('notes')
        .where('uid', isEqualTo: uid)
        .get();
    setState(() {
      notesCount = notesSnapshot.docs.length;
    });
  }

  void _toggleTheme(BuildContext context) {
    final current = Theme.of(context).brightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    widget.onThemeChanged?.call(current);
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF2F3131) : theme.cardColor;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: theme.appBarTheme.backgroundColor,
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: theme.colorScheme.primary),
              child: Text(
                'Menu',
                style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontSize: 24),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Planner'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const PlannerPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.note),
              title: const Text('Notes'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const NotesPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.school),
              title: const Text('Test Generator'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const TestPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.chat),
              title: const Text('Chatbot'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChatbotPage()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_6),
              title: const Text('Toggle Theme'),
              onTap: () {
                _toggleTheme(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Logout'),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (context) => LoginPage(onThemeChanged: widget.onThemeChanged)),
                  );
                }
              },
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAnxietyHelp(context),
        child: const Icon(Icons.healing),
        tooltip: 'Anxiety Help',
      ),
      body: LayoutBuilder(
  builder: (context, constraints) {
    int crossAxisCount;

    if (constraints.maxWidth < 600) {
      crossAxisCount = 2; // mobile
    } else if (constraints.maxWidth < 1000) {
      crossAxisCount = 2; // tablet
    } else {
      crossAxisCount = 4; // desktop/laptop
    }

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: GridView.count(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        children: [
          // Card 1
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(2, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Tasks Completed\n$completedCount',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

          // Card 2
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(2, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Tasks Pending\n$pendingCount',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

          // Card 3
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(2, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Next Task\n$nextTask',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

          // Card 4
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(2, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                'Total Notes\n$notesCount',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  },
     )
    );
  }
}