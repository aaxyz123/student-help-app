import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard.dart';

class LoginPage extends StatefulWidget {
  final ValueChanged<ThemeMode>? onThemeChanged;

  const LoginPage({super.key, this.onThemeChanged});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  bool isLoading = false;
  ThemeMode? userThemeMode;

  @override
  void initState() {
    super.initState();
    _initializeLoginPage();
  }

  Future<void> _initializeLoginPage() async {
    await _loadThemePreference();

    if (_auth.currentUser != null) {
      await _checkAutoLogoutAndNavigate();
    }
  }

  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final storedTheme = prefs.getString('themeMode');

    if (storedTheme != null) {
      setState(() {
        userThemeMode = storedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;
      });

      widget.onThemeChanged?.call(userThemeMode!);
    }
  }

  Future<void> _saveThemePreference(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode == ThemeMode.dark ? 'dark' : 'light');

    if (mounted) {
      setState(() {
        userThemeMode = mode;
      });
    }

    widget.onThemeChanged?.call(mode);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Theme saved: ${mode == ThemeMode.dark ? 'Dark' : 'Light'} mode')),
      );
    }
  }

  Future<void> _persistLastActivity() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = _auth.currentUser?.uid;

    if (uid != null) {
      await prefs.setInt('lastActivity_$uid', DateTime.now().millisecondsSinceEpoch);
    }
  }

  Future<void> _checkAutoLogoutAndNavigate() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      return;
    }

    final lastActivityMillis = prefs.getInt('lastActivity_$uid');

    if (lastActivityMillis != null) {
      final lastActivity = DateTime.fromMillisecondsSinceEpoch(lastActivityMillis);
      final daysInactive = DateTime.now().difference(lastActivity).inDays;

      if (daysInactive >= 5) {
        await _auth.signOut();
        await prefs.remove('lastActivity_$uid');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Session expired after 5 days of inactivity. Please sign in again.',
              ),
            ),
          );
        }

        return;
      }
    }

    await _persistLastActivity();

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => DashboardPage(onThemeChanged: widget.onThemeChanged),
      ),
    );
  }

  Widget _buildThemeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose your theme preference',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _saveThemePreference(ThemeMode.dark),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  backgroundColor: userThemeMode == ThemeMode.dark
                      ? const Color(0xFF4A90E2)
                      : Colors.transparent,
                ),
                child: const Text('Dark Mode'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _saveThemePreference(ThemeMode.light),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  backgroundColor: userThemeMode == ThemeMode.light
                      ? const Color(0xFF4A90E2)
                      : Colors.transparent,
                ),
                child: const Text('Light Mode'),
              ),
            ),
          ],
        ),
        if (userThemeMode != null) ...[
          const SizedBox(height: 10),
          Text(
            'Saved preference: ${userThemeMode == ThemeMode.dark ? 'Dark' : 'Light'} mode',
            style: const TextStyle(color: Colors.grey),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // ---------------- LOGIN ----------------
  Future<void> login() async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      if (userThemeMode == null) {
        await _saveThemePreference(ThemeMode.dark);
      }

      await _persistLastActivity();

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => DashboardPage(onThemeChanged: widget.onThemeChanged),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      String message = "Login failed";

      if (e is FirebaseAuthException) {
        message = e.message ?? message;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  // ---------------- REGISTER ----------------
  Future<void> register() async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created! Now login')),
      );
    } catch (e) {
      if (!mounted) return;

      String message = "Registration failed";

      if (e is FirebaseAuthException) {
        message = e.message ?? message;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark ? const Color(0xFF1F1F1F) : Colors.grey[100]!;
    final cardColor = isDark ? const Color(0xFF2B2B2B) : Colors.white;
    final inputColor = isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF1F3F4);

    return Scaffold(
      backgroundColor: backgroundColor,
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 20,
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Welcome Back',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Login to your planner',
                    style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[700]),
                  ),

                  const SizedBox(height: 24),

                  if (userThemeMode == null) _buildThemeSelector(),

                  // EMAIL
                  TextField(
                    controller: emailController,
                    style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Email',
                      hintStyle: TextStyle(color: isDark ? Colors.grey : Colors.grey[600]),
                      filled: true,
                      fillColor: inputColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // PASSWORD
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Password',
                      hintStyle: TextStyle(color: isDark ? Colors.grey : Colors.grey[600]),
                      filled: true,
                      fillColor: inputColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // LOGIN BUTTON
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () async {
                              setState(() => isLoading = true);
                              await login();
                              setState(() => isLoading = false);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4A90E2),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Login'),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // REGISTER
                  TextButton(
                    onPressed: register,
                    child: Text(
                      'Create Account',
                      style: TextStyle(color: isDark ? Colors.grey[300] : Colors.grey[700]),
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
