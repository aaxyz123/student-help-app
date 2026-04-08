import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {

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

    for (var task in tasks) {
      int hours;

      switch (task['difficulty']) {
        case 'Easy':
          hours = 1;
          break;
        case 'Medium':
          hours = 2;
          break;
        case 'Hard':
          hours = 3;
          break;
        default:
          hours = 2;
      }

      // ⏳ Deadline pressure logic
      int daysLeft = DateTime.parse(task['deadline'])
          .difference(DateTime.now())
          .inDays;

      if (daysLeft < 2) {
        hours += 1; // increase urgency
      }

      plan.add({
        "title": task['title'],
        "hours": hours,
        "deadline": task['deadline'],
      });
    }

    return plan;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1F1F1F),

      appBar: AppBar(
        title: const Text("Your Study Plan"),
        backgroundColor: const Color(0xFF2B2B2B),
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
                color: const Color(0xFF2B2B2B),
                margin: const EdgeInsets.all(10),
                child: ListTile(
                  title: Text(
                    item['title'],
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    "Study ${item['hours']} hrs",
                    style: const TextStyle(color: Colors.grey),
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