import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/blood_group_badge.dart';
import '../../auth/auth_provider.dart';
import '../../emergency/screens/emergency_screen.dart';
import '../../appointments/screens/appointments_screen.dart';
import '../../profile/screens/profile_screen.dart';
import 'home_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  static const _tabs = [
    HomeTab(),
    EmergencyScreen(),
    AppointmentsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return Scaffold(
      appBar: _currentIndex == 0
          ? AppBar(
              backgroundColor: AppColors.surface,
              title: Row(
                children: [
                  const Icon(Icons.bloodtype, color: AppColors.primary, size: 24),
                  const SizedBox(width: 8),
                  const Text(
                    'Blood Connect',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              centerTitle: false,
              actions: [
                if (user != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    // Tap the blood-type circle to open the Profile tab.
                    child: Tooltip(
                      message: 'My profile',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _currentIndex = 3),
                        child: BloodGroupBadge(bloodGroup: user.bloodGroup),
                      ),
                    ),
                  ),
              ],
            )
          : null,
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.errorLight,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.emergency_outlined),
            selectedIcon: Icon(Icons.emergency, color: AppColors.primary),
            label: 'Emergency',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today, color: AppColors.primary),
            label: 'Appointments',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
