import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  final int maxHoursPerDay = 4;

  Future<List<Map<String, dynamic>>> fetchTasks() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final snapshot = await FirebaseFirestore.instance
        .collection('tasks')
        .where('uid', isEqualTo: uid)
        .get();

    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  // 🧠 GENERATE STUDY PLAN
  List<Map<String, dynamic>> generatePlan(List<Map<String, dynamic>> tasks) {
  tasks.sort((a, b) =>
      DateTime.parse(a['deadline'])
          .compareTo(DateTime.parse(b['deadline'])));

  List<Map<String, dynamic>> plan = [];

  Map<String, int> dailyHours = {};

  int sessionLength = 1; // hours
  int breakMinutes = 15;

  DateTime today = DateTime.now();

  for (var task in tasks) {

    int totalHours;

    switch (task['difficulty']) {
      case 'Easy':
        totalHours = 2;
        break;
      case 'Medium':
        totalHours = 4;
        break;
      case 'Hard':
        totalHours = 6;
        break;
      default:
        totalHours = 3;
    }

    DateTime deadline = DateTime.parse(task['deadline']);
    int daysLeft = deadline.difference(today).inDays;
    if (daysLeft < 1) daysLeft = 1;

    int remainingHours = totalHours;

    for (int d = 0; d < daysLeft && remainingHours > 0; d++) {
      DateTime day = today.add(Duration(days: d));
      String dayKey = day.toString().split(" ")[0];

      int used = dailyHours[dayKey] ?? 0;

      while (used < maxHoursPerDay && remainingHours > 0) {

        // 🧠 ADD STUDY SESSION
        plan.add({
          "title": task['title'],
          "type": "study",
          "duration": sessionLength,
          "date": dayKey,
        });

        used += sessionLength;
        remainingHours -= sessionLength;

        // 🧠 ADD BREAK (if still studying more)
        if (remainingHours > 0 && used < maxHoursPerDay) {
          plan.add({
            "title": "Break",
            "type": "break",
            "duration": breakMinutes,
            "date": dayKey,
          });
        }
      }

      dailyHours[dayKey] = used;
    }
  }

  return plan;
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Your Study Plan"),
        backgroundColor: theme.appBarTheme.backgroundColor,
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAnxietyHelp(context),
        child: const Icon(Icons.healing),
        tooltip: 'Anxiety Help',
      ),

      body: FutureBuilder(
        future: fetchTasks(),
        builder: (context, snapshot) {

          // ⏳ Loading
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final tasks = snapshot.data!;
          final plan = generatePlan(tasks);

          // 📭 No tasks
          if (plan.isEmpty) {
            return const Center(
              child: Text(
                "No tasks added yet",
                style: TextStyle(color: Colors.white),
              ),
            );
          }

          return ListView.builder(
            itemCount: plan.length,
            itemBuilder: (context, index) {
              final item = plan[index];

              return Card(
                color: theme.cardColor,
                margin: const EdgeInsets.all(10),
                child: ListTile(
                  title: Text(
                    item['title'],
                    style: theme.textTheme.bodyLarge?.copyWith(color: theme.textTheme.bodyLarge?.color),
                  ),
                  subtitle: Text(
                    "Study ${item['duration']} hrs",
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.textTheme.bodyMedium?.color),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}