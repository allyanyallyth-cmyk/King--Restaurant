import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'widgets/role_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    runApp(const RestaurantApp());
  } catch (error) {
    runApp(FirebaseSetupError(error: error));
  }
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'King Restaurant',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff7B1E3A), brightness: Brightness.dark),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xff151114),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xff64182F), foregroundColor: Colors.white),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xff64182F), indicatorColor: Color(0xffA64D68),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w600)),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xff21191E), elevation: 2,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xff241B21),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xff573044))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xffC16A87), width: 1.6)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    ),
    home: StreamBuilder(
      stream: AuthService.instance.authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const _Loading();
        if (!snapshot.hasData || snapshot.data == null) return const LoginScreen();
        return RoleRouter(uid: snapshot.data!.uid);
      },
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class FirebaseSetupError extends StatelessWidget {
  const FirebaseSetupError({super.key, required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 56, color: Colors.orange),
            const SizedBox(height: 16),
            const Text('لم يتم إعداد اتصال Firebase لهذا التطبيق', style: TextStyle(fontSize: 20), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text('أضف ملفات إعداد Android وiOS من مشروع Firebase ثم أعد تشغيل التطبيق.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            SelectableText(error.toString(), textAlign: TextAlign.center),
          ]),
        ),
      ),
    ),
  );
}
