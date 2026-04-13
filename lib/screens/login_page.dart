import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dashboard.dart';
import '../theme/app_theme_controller.dart';
import '../theme/session_manager.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isLoading = false;
  ThemeMode _selectedThemeForSignup = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _checkAutoLogin();
  }

  Future<void> _checkAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final hasSession = await SessionManager.hasValidSession();
    if (!hasSession) return;

    final currentUser = prefs.getString('current_user');
    if (currentUser != null && currentUser.isNotEmpty && mounted) {
      await AppThemeController.applyUserTheme(currentUser);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DashboardPage()),
        );
      });
    }
  }

  bool isValidEmail(String email) {
    return RegExp(r"^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,4}$").hasMatch(email);
  }

  Future<void> login() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage("Please fill all fields");
      return;
    }
    if (!isValidEmail(email)) {
      showMessage("Enter a valid email");
      return;
    }

    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final storedPassword = prefs.getString('user_$email');

      if (storedPassword == null) {
        showMessage("No account found. Please register first.");
      } else if (storedPassword != password) {
        showMessage("Incorrect password");
      } else {
        await SessionManager.onLogin(email);
        await AppThemeController.applyUserTheme(email);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DashboardPage()),
        );
      }
    } catch (_) {
      showMessage("Something went wrong. Try again.");
    }

    if (mounted) setState(() => isLoading = false);
  }

  Future<void> register() async {
    final email = emailController.text.trim().toLowerCase();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage("Please fill all fields");
      return;
    }
    if (!isValidEmail(email)) {
      showMessage("Enter a valid email");
      return;
    }
    if (password.length < 6) {
      showMessage("Password must be at least 6 characters");
      return;
    }

    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final existingPassword = prefs.getString('user_$email');

      if (existingPassword != null) {
        showMessage("Account already exists. Please login.");
      } else {
        await prefs.setString('user_$email', password);
        await SessionManager.onLogin(email);
        await AppThemeController.setThemeForUser(
          email,
          _selectedThemeForSignup,
        );
        showMessage("Account created!");
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DashboardPage()),
        );
      }
    } catch (_) {
      showMessage("Something went wrong. Try again.");
    }

    if (mounted) setState(() => isLoading = false);
  }

  void showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2B2B2B) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF3E3E3E)
                      : const Color(0xFFE3EBF5),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Luminote',
                    style: TextStyle(
                      fontSize: 28,
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: emailController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    decoration: inputDecoration("Email"),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    decoration: inputDecoration("Password"),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Theme for new account',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Light'),
                          selected: _selectedThemeForSignup == ThemeMode.light,
                          onSelected: (_) {
                            setState(() {
                              _selectedThemeForSignup = ThemeMode.light;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Dark'),
                          selected: _selectedThemeForSignup == ThemeMode.dark,
                          onSelected: (_) {
                            setState(() {
                              _selectedThemeForSignup = ThemeMode.dark;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : login,
                      child: isLoading
                          ? const CircularProgressIndicator(
                              color: Colors.white)
                          : const Text("Login"),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: isLoading ? null : register,
                    child: Text(
                      "Create Account",
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ),
                ],
              ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration inputDecoration(String hint) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
      ),
      filled: true,
      fillColor: isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF4F8FF),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }
}