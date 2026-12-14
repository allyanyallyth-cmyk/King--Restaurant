import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../screens/role_screens.dart';
import '../screens/daily_reports_screen.dart';
import '../services/auth_service.dart';

class RoleRouter extends StatelessWidget {
  const RoleRouter({super.key, required this.uid});
  final String uid;
  @override
  Widget build(BuildContext context) => FutureBuilder<AppUser>(
    future: AuthService.instance.loadProfile(uid),
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child:CircularProgressIndicator()));
      if (snap.hasError || !snap.hasData) return Scaffold(body: Center(child: Text('تعذر تحميل صلاحيات الحساب: ${snap.error}')));
      final user = snap.data!;
      switch (user.role) {
        case AppRole.cashier: return CashierScreen(user:user);
        case AppRole.kitchen: return KitchenScreen(user:user);
        case AppRole.inventory: return DailyReportsScreen(user:user, initialTab:0);
        case AppRole.supervisor:
        case AppRole.manager: return SupervisorDashboard(user:user);
      }
    },
  );
}
