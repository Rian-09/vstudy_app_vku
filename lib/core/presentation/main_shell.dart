import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../features/documents/presentation/screens/documents_screen.dart';
import '../../../features/documents/presentation/screens/library_screen.dart';
import '../../../features/auth/presentation/providers/auth_providers.dart';
import '../../../features/progress/presentation/screens/stats_menu_screen.dart';
import '../../../features/quiz/presentation/screens/quiz_home_screen.dart';
import '../../../features/schedule/presentation/screens/calendar_screen.dart';
import '../../../features/schedule/presentation/providers/mail_sync_providers.dart';
import '../../../features/schedule/presentation/screens/voice_assistant_screen.dart';
import '../../../features/schedule/presentation/widgets/voice_wake_word_listener.dart';
import '../theme/auth_theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/offline_banner.dart';
import 'screens/home/home_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 2, this.showLibrary = false});

  final int initialIndex;
  final bool showLibrary;

  @override
  State<MainShell> createState() => _MainShellState();
}

class MainShellNavigationArgs {
  const MainShellNavigationArgs({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
}

class _MainShellState extends State<MainShell> {
  final _statsNavigatorKey = GlobalKey<NavigatorState>();

  static const _tabs = <_TabItem>[
    _TabItem('Lịch', 'assets/images/home/tab_calendar.svg'),
    _TabItem('Quiz', 'assets/images/home/tab_quiz.svg'),
    _TabItem('Trang chủ', 'assets/images/home/tab_home.svg'),
    _TabItem('Thống kê', 'assets/images/home/tab_stats.svg'),
    _TabItem('Tài liệu', 'assets/images/home/tab_documents.svg'),
  ];

  late int _selectedIndex;
  late bool _showLibrary;

  void _selectTab(int index) => setState(() {
    _selectedIndex = index;
    _showLibrary = false;
  });

  void _openGoalSettings() {
    _selectTab(3);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _statsNavigatorKey.currentState?.pushNamed<void>('/goals-streak');
      }
    });
  }

  void _openQuiz() => _selectTab(1);

  Future<void> _openVoiceAssistantForWakeWord() async {
    await Navigator.of(context).pushNamed<void>(
      '/voice',
      arguments: const VoiceAssistantRouteArgs(autoListenForQuestion: true),
    );
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _showLibrary = widget.showLibrary;
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              const _ScheduleMailAutoScanner(),
              VoiceWakeWordListener(onWakeWord: _openVoiceAssistantForWakeWord),
              const OfflineBanner(),
              Expanded(
                child: _showLibrary
                    ? const LibraryScreen()
                    : switch (_selectedIndex) {
                        0 => const CalendarScreen(),
                        1 => const QuizNavigationHost(),
                        2 => HomeScreen(
                          onSetGoal: _openGoalSettings,
                          onStartQuiz: _openQuiz,
                        ),
                        3 => StatsNavigationHost(
                          navigatorKey: _statsNavigatorKey,
                        ),
                        4 => const DocumentsScreen(),
                        _ => _PlaceholderTab(
                          title: _tabs[_selectedIndex].label,
                        ),
                      },
              ),
            ],
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton:
            _selectedIndex == 0 ||
                _selectedIndex == 1 ||
                _selectedIndex == 2 ||
                _selectedIndex == 3 ||
                _selectedIndex == 4
            ? SizedBox.square(
                dimension: 65,
                child: FloatingActionButton(
                  tooltip: 'Trợ lý AI',
                  heroTag: 'home-ai-assistant',
                  onPressed: () {
                    Navigator.of(context).pushNamed<void>(
                      '/ai',
                      arguments: MainShellNavigationArgs(
                        selectedIndex: _selectedIndex,
                        onSelected: _selectTab,
                      ),
                    );
                  },
                  backgroundColor: const Color(0xFFC9A227),
                  foregroundColor: Colors.white,
                  elevation: 8,
                  shape: const CircleBorder(),
                  child: SvgPicture.asset(
                    'assets/images/home/ai_badge.svg',
                    width: 65,
                    height: 65,
                  ),
                ),
              )
            : null,
        bottomNavigationBar: MainShellBottomNavigationBar(
          selectedIndex: _selectedIndex,
          onSelected: _selectTab,
        ),
      ),
    );
  }
}

class _ScheduleMailAutoScanner extends ConsumerStatefulWidget {
  const _ScheduleMailAutoScanner();

  @override
  ConsumerState<_ScheduleMailAutoScanner> createState() =>
      _ScheduleMailAutoScannerState();
}

class _ScheduleMailAutoScannerState
    extends ConsumerState<_ScheduleMailAutoScanner>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scanIfDue());
    _timer = Timer.periodic(const Duration(minutes: 15), (_) => _scanIfDue());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scanIfDue();
  }

  Future<void> _scanIfDue() async {
    if (mounted) await maybeAutoScanScheduleMails(ref);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentUserProvider, (previous, next) {
      if (next?.id != null && previous?.id != next?.id) _scanIfDue();
    });
    return const SizedBox.shrink();
  }
}

class MainShellBottomNavigationBar extends StatelessWidget {
  const MainShellBottomNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const _items = <_TabItem>[
    _TabItem('Lịch', 'assets/images/home/tab_calendar.svg'),
    _TabItem('Quiz', 'assets/images/home/tab_quiz.svg'),
    _TabItem('Trang chủ', 'assets/images/home/tab_home.svg'),
    _TabItem('Thống kê', 'assets/images/home/tab_stats.svg'),
    _TabItem('Tài liệu', 'assets/images/home/tab_documents.svg'),
  ];

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 69 + bottomInset,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / _items.length;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 69 + bottomInset,
                child: ColoredBox(
                  color: const Color(0xFFC8CFDF),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(height: 1, color: const Color(0x70000000)),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 8,
                height: 46,
                child: Row(
                  children: [
                    for (var index = 0; index < _items.length; index++)
                      SizedBox(
                        width: itemWidth,
                        child: index == selectedIndex
                            ? const SizedBox.shrink()
                            : _NavigationItem(
                                item: _items[index],
                                selected: selectedIndex == index,
                                onTap: () => onSelected(index),
                              ),
                      ),
                  ],
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeInOutCubic,
                left: itemWidth * selectedIndex + (itemWidth - 78) / 2,
                top: -22,
                width: 78,
                height: 78,
                child: Semantics(
                  button: true,
                  selected: true,
                  label: _items[selectedIndex].label,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelected(selectedIndex),
                      customBorder: const CircleBorder(),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SvgPicture.asset(
                            'assets/images/home/selected_home_outer.svg',
                            width: 78,
                            height: 78,
                          ),
                          SvgPicture.asset(
                            'assets/images/home/selected_home_inner.svg',
                            width: 62,
                            height: 62,
                          ),
                          SvgPicture.asset(
                            _items[selectedIndex].iconAsset,
                            width: 26,
                            height: 30,
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _TabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: IconButton(
        tooltip: item.label,
        onPressed: onTap,
        padding: EdgeInsets.zero,
        icon: SvgPicture.asset(
          item.iconAsset,
          width: 26,
          height: 26,
          colorFilter: item.label == 'Trang chủ'
              ? const ColorFilter.mode(Colors.black, BlendMode.srcIn)
              : selected
              ? const ColorFilter.mode(AuthColors.accent, BlendMode.srcIn)
              : null,
        ),
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: SafeArea(
        child: Center(child: Text(title, style: AuthTextStyles.title)),
      ),
    );
  }
}

class _TabItem {
  const _TabItem(this.label, this.iconAsset);

  final String label;
  final String iconAsset;
}
