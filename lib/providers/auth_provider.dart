import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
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
      
      // Create user document in Firestore
      if (_user != null) {
        await _firestore.collection('users').doc(_user!.uid).set({
          'email': email,
          'displayName': displayName,
          'createdAt': Timestamp.now(),
          'preferences': {
            'theme': 'system',
          }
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

      // Create or update user document in Firestore
      if (_user != null) {
        await _firestore.collection('users').doc(_user!.uid).set({
          'email': _user!.email,
          'displayName': _user!.displayName,
          'photoUrl': _user!.photoURL,
          'lastLogin': Timestamp.now(),
          'preferences': {
            'theme': 'dark',
          }
        }, SetOptions(merge: true)); // merge: true to not overwrite existing data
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
}
