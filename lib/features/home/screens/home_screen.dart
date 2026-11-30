import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/blood_group_badge.dart';
import '../../auth/auth_provider.dart';
import '../../auth/user_model.dart';
import '../../auth/widgets/auth_header.dart';
import '../../emergency/emergency_feed.dart';
import '../../hospital/hospital_models.dart';
import '../../emergency/screens/emergency_screen.dart';
import '../../emergency/widgets/alerts_panel.dart';
import '../../appointments/screens/appointments_screen.dart';
import '../../profile/screens/profile_screen.dart';
import 'home_tab.dart';

class HomeScreen extends StatefulWidget {
  /// True when opened from the splash: the red splash fades away on top.
  final bool fromSplash;

  const HomeScreen({super.key, this.fromSplash = false});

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

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  int _currentIndex = 0;

  // From the splash: a copy of the red splash sits on top of Home and
  // fades away. It starts only after Home has drawn, because Home's first
  // frames can be slow (debug mode, first map) and would eat a timed fade.
  late final AnimationController _splashCover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: widget.fromSplash ? 1 : 0,
  );

  Future<void> _startSplashFade() async {
    await WidgetsBinding.instance.endOfFrame;
    await Future.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _splashCover.value = 0;
    } else {
      _splashCover.reverse();
    }
  }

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
    if (widget.fromSplash) _startSplashFade();
  }

  void _fadeIn() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    // Not when another screen (e.g. Directions) is on top.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _reopenFade.forward(from: 0);
  }

  @override
  void dispose() {
    _feed?.onNewRequest = null;
    _lifecycle.dispose();
    _reopenFade.dispose();
    _splashCover.dispose();
    super.dispose();
  }

  EmergencyFeed? _feed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final feed = _feedOf(context, listen: false);
    if (!identical(feed, _feed)) {
      _feed?.onNewRequest = null;
      _feed = feed;
      _feed?.onNewRequest = _showAlert;
    }
  }

  static EmergencyFeed? _feedOf(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<EmergencyFeed>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// A new request arrived while the app is open: a banner that jumps to
  /// the Emergency tab.
  void _showAlert(HospitalRequest r) {
    if (!mounted) return;
    final where = r.hospitalName.isNotEmpty ? ' at ${r.hospitalName}' : '';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          backgroundColor: AppColors.primaryDark,
          content: Text('Emergency: ${r.bloodGroup} blood needed$where.'),
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () => _select(HomeScreen.emergencyTab),
          ),
        ),
      );
  }

  /// The bell: shows the alerts as a drop-down. Picking one opens it on the
  /// Emergency tab.
  Future<void> _openAlerts(EmergencyFeed feed) => showAlertsPanel(
    context,
    feed: feed,
    onOpen: (request) {
      if (!mounted) return;
      if (request != null) feed.focus(request.id);
      _select(HomeScreen.emergencyTab);
    },
  );

  void _select(int i) {
    setState(() => _currentIndex = i);
    // Looking at the Emergency tab counts as seeing what is on it.
    _feed?.setViewing(i == HomeScreen.emergencyTab);
  }

  static const _tabs = [
    HomeTab(),
    EmergencyScreen(),
    AppointmentsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return Stack(
      children: [
        ColoredBox(
          color: AppColors.surface,
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: _reopenFade,
              curve: Curves.easeInOut,
            ),
            child: _buildScaffold(user),
          ),
        ),
        AnimatedBuilder(
          animation: _splashCover,
          builder: (context, _) => _splashCover.value == 0
              ? const SizedBox.shrink()
              : IgnorePointer(
                  child: Opacity(
                    opacity: Curves.easeInOut.transform(_splashCover.value),
                    child: AuthHeader(
                      progress: 0,
                      height: MediaQuery.sizeOf(context).height,
                      topPadding: MediaQuery.paddingOf(context).top,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  /// How many new alerts to show on the bell and the Emergency tab. The donor's
  /// Emergency Alerts switch (Profile) turns the count off.
  int _alertCount(EmergencyFeed? feed) {
    if (feed == null) return 0;
    final on = context.watch<AuthProvider>().user?.alertsOn ?? true;
    return on ? feed.unseenCount : 0;
  }

  /// The Emergency icon, with a red count when there is something new.
  Widget _emergencyIcon() {
    final n = _alertCount(_feedOf(context));
    const icon = Icon(Icons.emergency_outlined);
    return n == 0 ? icon : Badge(label: Text('$n'), child: icon);
  }

  Widget _buildScaffold(UserModel? user) {
    return Scaffold(
      appBar: _currentIndex == 0
          ? AppBar(
              backgroundColor: AppColors.surface,
              title: Row(
                children: [
                  Icon(Icons.bloodtype, color: AppColors.primary, size: 24),
                  const SizedBox(width: 8),
                  Text(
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
                // The bell is always there. A red count shows when something
                // is new. Tapping it drops down the alerts list.
                if (_feedOf(context) case final feed?)
                  Tooltip(
                    message: _alertCount(feed) > 0
                        ? 'New emergency requests'
                        : 'Alerts',
                    child: IconButton(
                      onPressed: () => _openAlerts(feed),
                      icon: _alertCount(feed) > 0
                          ? Badge(
                              label: Text('${_alertCount(feed)}'),
                              child: Icon(
                                Icons.notifications_active_outlined,
                                color: AppColors.primary,
                              ),
                            )
                          : Icon(
                              Icons.notifications_none,
                              color: AppColors.textSecondary,
                            ),
                    ),
                  ),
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
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _select,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.errorLight,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: _emergencyIcon(),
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
