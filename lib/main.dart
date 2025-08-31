import 'package:flutter/material.dart';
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
import 'providers/auth_provider.dart';
import 'providers/localization_provider.dart';
import 'firebase_options.dart';

/// ThemeProvider holds current theme state and syncs with Firestore
class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark; // Default to dark theme

  ThemeMode get themeMode => _themeMode;

  void setTheme(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  /// load from Firestore (example assumes you have a currentUserId)
  Future<void> loadThemeFromFirestore(String userId) async {
    try {
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(userId).get();
      if (doc.exists && doc.data()!.containsKey('preferences')) {
        final prefs = doc['preferences'] as Map<String, dynamic>;
        final theme = prefs['theme'] ?? 'system';
        if (theme == 'dark') {
          _themeMode = ThemeMode.dark;
        } else if (theme == 'light') {
          _themeMode = ThemeMode.light;
        } else {
          _themeMode = ThemeMode.system;
        }
        notifyListeners();
      }
    } catch (e) {
      // Handle offline or connectivity issues gracefully
      print('Failed to load theme from Firestore: $e');
      // Keep current theme or use default
    }
  }

  /// save to Firestore
  Future<void> saveThemeToFirestore(String userId) async {
    String themeStr = _themeMode == ThemeMode.dark
        ? 'dark'
        : _themeMode == ThemeMode.light
            ? 'light'
            : 'system';

    await FirebaseFirestore.instance.collection('users').doc(userId).set({
      'preferences': {'theme': themeStr}
    }, SetOptions(merge: true));
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Configure Firestore for better mobile performance
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // Add connection timeout settings for mobile
  FirebaseFirestore.instance.enableNetwork();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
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
  bool _preferencesLoaded = false;

  @override
  Widget build(BuildContext context) {
    return Consumer3<AuthProvider, ThemeProvider, LocalizationProvider>(
      builder: (context, authProvider, themeProvider, localizationProvider, child) {
        if (authProvider.isAuthenticated && authProvider.user != null) {
          // If preferences haven't been loaded yet, load them and show loading screen
          if (!_preferencesLoaded) {
            _loadPreferences(authProvider.user!.uid, themeProvider, localizationProvider);
            return Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.inventory_2,
                      size: 64,
                      color: Theme.of(context).primaryColor,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'TreasureBox',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      'Loading your preferences...',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          // Preferences are loaded, show main app
          return const MainShell();
        } else {
          // User not authenticated, reset preferences loaded state
          _preferencesLoaded = false;
          return const LoginView();
        }
      },
    );
  }

  Future<void> _loadPreferences(String userId, ThemeProvider themeProvider, LocalizationProvider localizationProvider) async {
    try {
      await Future.wait([
        themeProvider.loadThemeFromFirestore(userId),
        localizationProvider.loadLanguagePreference(),
      ]);
    } catch (e) {
      // Handle connectivity issues gracefully
      print('Failed to load preferences: $e');
      // Continue with default values
    }
    
    if (mounted) {
      setState(() {
        _preferencesLoaded = true;
      });
    }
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
