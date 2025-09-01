import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import 'views/home.dart';
import 'views/collections.dart';
import 'views/add_item.dart';
import 'views/profile.dart';
import 'views/auth/login_view.dart';
import 'views/auth/register_view.dart';
import 'views/auth/forgot_password_view.dart';
import 'providers/auth_provider.dart' as app_auth;
import 'providers/localization_provider.dart';
import 'providers/data_refresh_provider.dart';
import 'firebase_options.dart';

/// ThemeProvider holds current theme state and syncs with Firestore
class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark; // Default to dark theme

  ThemeMode get themeMode => _themeMode;

  void setTheme(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  /// load from REST API
  Future<void> loadThemeFromFirestore(String userId) async {
    try {
      print('DEBUG: Skipping theme loading for performance testing');
      // Temporarily skip theme loading to test login performance
      return;
    } catch (e) {
      // Handle offline or connectivity issues gracefully
      print('Failed to load theme from REST API: $e');
      // Keep current theme or use default
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase with error handling
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('Firebase initialized successfully');
  } catch (e) {
    print('Firebase initialization error: $e');
  }

  // Configure Firestore for Android connectivity issues
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false, // disable offline (safer for your case)
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    await FirebaseFirestore.instance.enableNetwork();
    print('DEBUG: Firestore configured successfully');
  } catch (e) {
    print('Firestore configuration error: $e');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => app_auth.AuthProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => DataRefreshNotifier()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'TreasureBox',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.light, // 👈 match this
        ),
        useMaterial3: true,
        brightness: Brightness.light, // 👈 with this
      ),

      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark, // 👈 match this
        ),
        useMaterial3: true,
        brightness: Brightness.dark, // 👈 with this
      ),
      themeMode: themeProvider.themeMode, // controlled by Firestore + Provider
      home: const AuthWrapper(),
      routes: {
        '/login': (context) => const LoginView(),
        '/register': (context) => const RegisterView(),
        '/forgot-password': (context) => const ForgotPasswordView(),
      },
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  Widget build(BuildContext context) {
    return Consumer3<app_auth.AuthProvider, ThemeProvider, LocalizationProvider>(
      builder: (context, authProvider, themeProvider, localizationProvider, child) {
        if (authProvider.isAuthenticated && authProvider.user != null) {
          // Load preferences in background (non-blocking)
          _loadPreferencesInBackground(authProvider.user!.uid, themeProvider, localizationProvider);
          
          // Show main app immediately - no loading screen
          return const MainShell();
        } else {
          return const LoginView();
        }
      },
    );
  }

  void _loadPreferencesInBackground(String userId, ThemeProvider themeProvider, LocalizationProvider localizationProvider) {
    // Load preferences in background without blocking the UI
    Future.wait([
      themeProvider.loadThemeFromFirestore(userId),
      localizationProvider.loadLanguagePreference(),
    ]).catchError((e) {
      print('Background preference loading failed: $e');
      return <void>[];
    });
  }
}


// This is the shell that holds the BottomNavigationBar and the pages.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const HomeView(),
    const CollectionsView(),
    const AddItemView(),
    const ProfileView(),
  ];

  @override
  Widget build(BuildContext context) {
    final localizationProvider = Provider.of<LocalizationProvider>(context);
    
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (int idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home), 
            label: localizationProvider.getText('home')
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.collections), 
            label: localizationProvider.getText('collections')
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.add_box), 
            label: localizationProvider.getText('add_item')
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person), 
            label: localizationProvider.getText('profile')
          ),
        ],
      ),
    );
  }
}
