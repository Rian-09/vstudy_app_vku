import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import 'core/presentation/app_route_observer.dart';
import 'core/presentation/main_shell.dart';
import 'core/presentation/screens/splash/splash_screen.dart';
import 'features/ai_planner/data/models/ai_models.dart';
import 'features/ai_planner/presentation/screens/ai_home_screen.dart';
import 'features/ai_planner/presentation/screens/ai_summary_screen.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/profile/edit_profile_screen.dart';
import 'features/auth/presentation/screens/profile/profile_screen.dart';
import 'features/auth/presentation/screens/register_screen.dart';
import 'features/documents/presentation/screens/document_viewer_screen.dart';
import 'features/progress/presentation/screens/activity_duration_detail_screen.dart';
import 'features/quiz/data/models/quiz_models.dart';
import 'features/quiz/presentation/screens/quiz_chart_screen.dart';
import 'features/quiz/presentation/screens/quiz_play_screen.dart';
import 'features/quiz/presentation/screens/quiz_result_screen.dart';
import 'features/quiz/presentation/screens/quiz_review_screen.dart';
import 'features/quiz/presentation/screens/user_quiz_library_screen.dart';
import 'features/schedule/data/datasources/reminder_service.dart';
import 'features/schedule/data/models/calendar_event.dart';
import 'features/schedule/presentation/screens/event_detail_screen.dart';
import 'features/schedule/presentation/screens/event_form_screen.dart';
import 'features/schedule/presentation/screens/schedule_changes_screen.dart';
import 'features/schedule/presentation/screens/voice_assistant_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
void widgetBackgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    await HomeWidget.updateWidget(androidName: 'VStudyWidgetProvider');
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (url.isNotEmpty && anonKey.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: anonKey);
  }
  await ReminderService.instance.initialize();
  await Workmanager().initialize(widgetBackgroundDispatcher);
  await Workmanager().registerPeriodicTask(
    'vstudy-widget-refresh',
    'vstudyWidgetRefresh',
    frequency: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
  runApp(const MyApp());
  HomeWidget.widgetClicked.listen((uri) {
    if (uri?.host == 'voice') appNavigatorKey.currentState?.pushNamed('/voice');
  });
  HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
    if (uri?.host == 'voice') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appNavigatorKey.currentState?.pushNamed('/voice');
      });
    }
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Flutter Demo',
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('vi'), Locale('en')],
        navigatorObservers: [appRouteObserver],
        theme: ThemeData(
          // This is the theme of your application.
          //
          // TRY THIS: Try running your application with "flutter run". You'll see
          // the application has a purple toolbar. Then, without quitting the app,
          // try changing the seedColor in the colorScheme below to Colors.green
          // and then invoke "hot reload" (save your changes or press the "hot
          // reload" button in a Flutter-supported IDE, or press "r" if you used
          // the command line to start the app).
          //
          // Notice that the counter didn't reset back to zero; the application
          // state is not lost during the reload. To reset the state, use hot
          // restart instead.
          //
          // This works for code too, not just values: Most code changes can be
          // tested with just a hot reload.
          colorScheme: .fromSeed(seedColor: Colors.deepPurple),
        ),
        home: const SplashScreen(),
        routes: {
          '/login': (context) {
            final initialEmail =
                ModalRoute.of(context)?.settings.arguments as String?;
            return LoginScreen(initialEmail: initialEmail);
          },
          '/register': (context) => const RegisterScreen(),
          '/home': (context) => const MainShell(),
          '/ai': (context) => AiNavigationHost(
            shellArgs:
                ModalRoute.of(context)?.settings.arguments
                    as MainShellNavigationArgs?,
          ),
          '/ai/summary': (context) => AiSummaryScreen(
            request:
                ModalRoute.of(context)!.settings.arguments as AiSummaryRequest,
          ),
          '/profile': (context) => const ProfileScreen(),
          '/activity-duration': (context) => ActivityDurationDetailScreen(
            date:
                ModalRoute.of(context)?.settings.arguments as DateTime? ??
                DateTime.now(),
          ),
          '/edit-profile': (context) => const EditProfileScreen(),
          '/calendar': (context) => const MainShell(initialIndex: 0),
          '/calendar/event-form': (context) => EventFormScreen(
            event: ModalRoute.of(context)?.settings.arguments as CalendarEvent?,
          ),
          '/calendar/changes': (context) => const ScheduleChangesScreen(),
          '/voice': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            return VoiceAssistantScreen(
              autoListenForQuestion:
                  args is VoiceAssistantRouteArgs && args.autoListenForQuestion,
            );
          },
          '/calendar/event-detail': (context) {
            final eventId =
                ModalRoute.of(context)!.settings.arguments as String;
            return EventDetailScreen(eventId: eventId);
          },
          '/documents/viewer': (context) {
            final settings = ModalRoute.of(context)?.settings;
            final documentId = settings?.arguments;
            if (documentId is String && documentId.isNotEmpty) {
              return DocumentViewerScreen(documentId: documentId);
            }
            return const _InvalidDocumentRouteScreen();
          },
          '/documents/library': (context) =>
              const MainShell(initialIndex: 4, showLibrary: true),
          '/quiz/my-quizzes': (context) =>
              const UserQuizLibraryScreen(playRouteName: '/quiz/play'),
          '/quiz/play': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            final play = args is QuizPlayArguments
                ? args
                : QuizPlayArguments(examId: args as String? ?? '');
            return QuizPlayScreen(examId: play.examId, isTimed: play.isTimed);
          },
          '/play': (context) {
            final args = ModalRoute.of(context)?.settings.arguments;
            final play = args is QuizPlayArguments
                ? args
                : QuizPlayArguments(examId: args as String? ?? '');
            return QuizPlayScreen(examId: play.examId, isTimed: play.isTimed);
          },
          '/review': (context) => QuizReviewScreen(
            result: ModalRoute.of(context)!.settings.arguments as QuizResult,
          ),
          '/chart': (context) => QuizChartScreen(
            result: ModalRoute.of(context)!.settings.arguments as QuizResult,
          ),
          '/quiz/result': (context) => QuizResultScreen(
            result: ModalRoute.of(context)!.settings.arguments as QuizResult,
          ),
        },
        onGenerateRoute: (settings) {
          final pathSegments = Uri.parse(settings.name ?? '').pathSegments;
          if (pathSegments.length == 3 &&
              pathSegments[0] == 'documents' &&
              pathSegments[1] == 'viewer' &&
              pathSegments[2].isNotEmpty) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => DocumentViewerScreen(documentId: pathSegments[2]),
            );
          }
          return null;
        },
      ),
    );
  }
}

class _InvalidDocumentRouteScreen extends StatelessWidget {
  const _InvalidDocumentRouteScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Liên kết tài liệu không hợp lệ hoặc đã hết hạn.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Quay lại'),
          ),
        ],
      ),
    ),
  );
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  void _incrementCounter() {
    setState(() {
      // This call to setState tells the Flutter framework that something has
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
      // called again, and so nothing would appear to happen.
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          // Column is also a layout widget. It takes a list of children and
          // arranges them vertically. By default, it sizes itself to fit its
          // children horizontally, and tries to be as tall as its parent.
          //
          // Column has various properties to control how it sizes itself and
          // how it positions its children. Here we use mainAxisAlignment to
          // center the children vertically; the main axis here is the vertical
          // axis because Columns are vertical (the cross axis would be
          // horizontal).
          //
          // TRY THIS: Invoke "debug painting" (choose the "Toggle Debug Paint"
          // action in the IDE, or press "p" in the console), to see the
          // wireframe for each widget.
          mainAxisAlignment: .center,
          children: [
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}
