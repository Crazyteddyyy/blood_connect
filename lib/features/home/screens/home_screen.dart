import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/blood_group_badge.dart';
import '../../auth/auth_provider.dart';
import '../../auth/user_model.dart';
import '../../emergency/screens/emergency_screen.dart';
import '../../appointments/screens/appointments_screen.dart';
import '../../profile/screens/profile_screen.dart';
import 'home_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const homeTab = 0;
  static const emergencyTab = 1;
  static const appointmentsTab = 2;
  static const profileTab = 3;

  /// Switches the bottom-nav tab from anywhere inside HomeScreen.
  /// Returns false when called outside it (e.g. a pushed screen).
  static bool switchTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_HomeScreenState>();
    if (state == null) return false;
    state._select(index);
    return true;
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;

  // Android keeps the app alive in the background, so reopening it just
  // shows this screen again. Fade it in so it feels refreshed.
  late final AnimationController _reopenFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _fadeIn);
  }

  void _fadeIn() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    // Not when another screen (e.g. Directions) is on top.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _reopenFade.forward(from: 0);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _reopenFade.dispose();
    super.dispose();
  }

  void _select(int i) => setState(() => _currentIndex = i);

  static const _tabs = [
    HomeTab(),
    EmergencyScreen(),
    AppointmentsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return ColoredBox(
      color: AppColors.surface,
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _reopenFade, curve: Curves.easeInOut),
        child: _buildScaffold(user),
      ),
    );
  }

  Widget _buildScaffold(UserModel? user) {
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
                        onTap: () => _select(HomeScreen.profileTab),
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
        onDestinationSelected: _select,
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
