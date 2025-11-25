import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:convert';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => TaskProvider()..loadTasks(),
      child: MyApp(),
    ),
  );
}

class Task {
  String title;
  bool isDone;
  String category;
  DateTime? deadline;

  Task({
    required this.title,
    this.isDone = false,
    this.category = "Other",
    this.deadline,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'isDone': isDone,
    'category': category,
    'deadline': deadline?.toIso8601String(),
  };

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      title: json['title'],
      isDone: json['isDone'],
      category: json['category'] ?? "Other",
      deadline: json['deadline'] != null
          ? DateTime.tryParse(json['deadline'])
          : null,
    );
  }
}

class TaskProvider extends ChangeNotifier {
  List<Task> _tasks = [];
  final GlobalKey<AnimatedListState> listKey = GlobalKey();

  List<Task> get tasks => _tasks;

  Future<void> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final taskData = prefs.getString('tasks');
    if (taskData != null) {
      _tasks = (json.decode(taskData) as List)
          .map((e) => Task.fromJson(e))
          .toList();
      notifyListeners();
    }
  }

  void addTask(String title, String category, DateTime? deadline) {
    final newTask = Task(title: title, category: category, deadline: deadline);
    _tasks.add(newTask);
    saveTasks();
    listKey.currentState?.insertItem(_tasks.length - 1);
    notifyListeners();
  }

  void deleteTask(int index) {
    final removedTask = _tasks.removeAt(index);
    saveTasks();
    listKey.currentState?.removeItem(
      index,
      (context, animation) => _buildAnimatedTile(removedTask, index, animation),
      duration: Duration(milliseconds: 300),
    );
    notifyListeners();
  }

  void toggleTask(int index) {
    _tasks[index].isDone = !_tasks[index].isDone;
    saveTasks();
    notifyListeners();
  }

  Future<void> saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(_tasks.map((t) => t.toJson()).toList());
    await prefs.setString('tasks', encoded);
  }

  Widget _buildAnimatedTile(Task task, int index, Animation<double> animation) {
    return SizeTransition(
      sizeFactor: animation,
      child: TaskTile(task: task, index: index),
    );
  }
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Task App with Categories',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        scaffoldBackgroundColor: Color(0xFFE8F6F3),
        appBarTheme: AppBarTheme(
          backgroundColor: Color(0xFFB2DFDB),
          foregroundColor: Colors.black87,
          titleTextStyle: GoogleFonts.poppins(
            fontSize: 26,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF80CBC4),
            textStyle: GoogleFonts.poppins(fontSize: 16),
          ),
        ),
        textTheme: GoogleFonts.poppinsTextTheme().copyWith(
          bodyLarge: GoogleFonts.poppins(fontSize: 18, color: Colors.black87),
          bodyMedium: GoogleFonts.poppins(fontSize: 16, color: Colors.black87),
        ),
      ),
      debugShowCheckedModeBanner: false,
      home: TaskScreen(),
    );
  }
}

class TaskScreen extends StatefulWidget {
  @override
  _TaskScreenState createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  final TextEditingController controller = TextEditingController();
  String selectedCategory = "Other";
  DateTime? selectedDeadline;

  final List<String> categories = [
    "Work",
    "Personal",
    "Shopping",
    "Study",
    "Other",
  ];

  Future<void> pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDeadline ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        selectedDeadline = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TaskProvider>(context);

    return Scaffold(
      appBar: AppBar(title: Center(child: Text("🗂 My Tasks"))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: controller,
                  style: GoogleFonts.poppins(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: "Add new task...",
                    hintStyle: GoogleFonts.poppins(),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedCategory,
                        decoration: InputDecoration(
                          labelText: "Category",
                          border: OutlineInputBorder(),
                        ),
                        items: categories
                            .map(
                              (cat) => DropdownMenuItem(
                                child: Text(cat),
                                value: cat,
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setState(() => selectedCategory = value ?? "Other");
                        },
                      ),
                    ),
                    SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () => pickDate(context),
                      child: Text(
                        selectedDeadline == null
                            ? "Pick Deadline"
                            : "${selectedDeadline!.toLocal()}".split(' ')[0],
                      ),
                    ),
                    SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () {
                        if (controller.text.trim().isNotEmpty) {
                          provider.addTask(
                            controller.text.trim(),
                            selectedCategory,
                            selectedDeadline,
                          );
                          controller.clear();
                          setState(() {
                            selectedCategory = "Other";
                            selectedDeadline = null;
                          });
                        }
                      },
                      child: Text("Add"),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedList(
              key: provider.listKey,
              initialItemCount: provider.tasks.length,
              itemBuilder: (context, index, animation) {
                final task = provider.tasks[index];
                return SizeTransition(
                  sizeFactor: animation,
                  child: TaskTile(task: task, index: index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class TaskTile extends StatelessWidget {
  final Task task;
  final int index;

  const TaskTile({required this.task, required this.index});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TaskProvider>(context, listen: false);

    return Card(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      child: ListTile(
        leading: Checkbox(
          value: task.isDone,
          onChanged: (_) => provider.toggleTask(index),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.title,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                decoration: task.isDone ? TextDecoration.lineThrough : null,
              ),
            ),
            SizedBox(height: 4),
            Text(
              "Category: ${task.category}",
              style: TextStyle(fontSize: 14, color: Colors.teal[700]),
            ),
            if (task.deadline != null)
              Text(
                "Deadline: ${task.deadline!.toLocal()}".split(' ')[0],
                style: TextStyle(fontSize: 14, color: Colors.redAccent),
              ),
          ],
        ),
        trailing: IconButton(
          icon: Icon(Icons.delete, color: Colors.redAccent),
          onPressed: () => provider.deleteTask(index),
        ),
      ),
    );
  }
}
