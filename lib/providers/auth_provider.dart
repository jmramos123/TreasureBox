import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'dart:convert';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  
  User? _user;
  bool _isLoading = false;

  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;

  AuthProvider() {
    // Listen to auth state changes
    _auth.authStateChanges().listen((User? user) {
      _user = user;
      notifyListeners();
    });
    
    // Initialize with current user if already signed in
    _user = _auth.currentUser;
  }

  Future<bool> signInWithEmailAndPassword(String email, String password) async {
    try {
      _isLoading = true;
      notifyListeners();

      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      _user = result.user;
      
      // Update last login in background (non-blocking)
      if (_user != null) {
        _createUserDocumentViaRestApi(_user!.uid, {
          'email': email,
          'lastLogin': DateTime.now().toUtc().toIso8601String(),
        }).catchError((error) {
          print('DEBUG: Background last login update failed: $error');
        });
      }
      
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('Sign in error: $e');
      return false;
    }
  }

  Future<bool> registerWithEmailAndPassword(String email, String password, String displayName) async {
    try {
      _isLoading = true;
      notifyListeners();

      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      _user = result.user;
      
      // Update display name
      await _user?.updateDisplayName(displayName);
      
      // Create user document via REST API (non-blocking for registration)
      if (_user != null) {
        // Don't await during registration - let this run in background to improve UX
        _createUserDocumentViaRestApi(_user!.uid, {
          'email': email,
          'displayName': displayName,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'preferences': {
            'theme': 'system',
          }
        }).catchError((error) {
          print('DEBUG: Background user document creation failed: $error');
        });
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('Registration error: $e');
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    try {
      _isLoading = true;
      notifyListeners();

      if (kIsWeb) {
        // Use Firebase Auth's signInWithPopup for web (modern approach)
        GoogleAuthProvider googleProvider = GoogleAuthProvider();
        
        // Set custom parameters to optimize the popup experience
        googleProvider.setCustomParameters({
          'prompt': 'select_account'
        });

        // Use signInWithPopup - this gives the best UX even with COOP warnings
        UserCredential result = await _auth.signInWithPopup(googleProvider);
        _user = result.user;
      } else {
        // Standard mobile approach using google_sign_in package
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        
        if (googleUser == null) {
          _isLoading = false;
          notifyListeners();
          return false;
        }

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        UserCredential result = await _auth.signInWithCredential(credential);
        _user = result.user;
      }

      // Create or update user document via REST API (non-blocking)
      if (_user != null) {
        // Don't await - let this run in background to improve login speed
        _createUserDocumentViaRestApi(_user!.uid, {
          'email': _user!.email,
          'displayName': _user!.displayName,
          'photoUrl': _user!.photoURL,
          'lastLogin': DateTime.now().toUtc().toIso8601String(),
          'preferences': {
            'theme': 'dark',
          }
        }).catchError((error) {
          print('DEBUG: Background user document update failed: $error');
        });
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('Google sign in error: $e');
      return false;
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut(); // Sign out from Google
    await _auth.signOut();
    _user = null;
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Quick method to check if user is already authenticated without waiting for REST API
  bool isQuickAuthAvailable() {
    return _auth.currentUser != null;
  }

  // REST API method for creating user documents
  Future<void> _createUserDocumentViaRestApi(String userId, Map<String, dynamic> userData) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Create user document data with proper field types
      final Map<String, dynamic> fieldsData = {};
      userData.forEach((key, value) {
        if (value == null) {
          fieldsData[key] = {'nullValue': null};
        } else if (value is Map<String, dynamic>) {
          // Handle nested objects like preferences
          final Map<String, dynamic> mapFields = {};
          value.forEach((subKey, subValue) {
            if (subValue != null) {
              mapFields[subKey] = {'stringValue': subValue.toString()};
            } else {
              mapFields[subKey] = {'nullValue': null};
            }
          });
          fieldsData[key] = {'mapValue': {'fields': mapFields}};
        } else {
          fieldsData[key] = {'stringValue': value.toString()};
        }
      });
      
      final requestData = {
        'fields': fieldsData,
      };
      
      // Create/update user document via REST API
      final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId';
      final response = await http.patch(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 15)); // Increased timeout for better reliability
      
      if (response.statusCode != 200) {
        throw Exception('Failed to create user document: ${response.statusCode}');
      }
      
      print('DEBUG: User document created/updated successfully via REST API');
    } catch (e) {
      print('ERROR: Failed to create user document via REST API: $e');
      // Don't throw error for auth operations, just log it
    }
  }
}
