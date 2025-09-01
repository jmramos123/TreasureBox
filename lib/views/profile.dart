import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../main.dart'; // for ThemeProvider
import '../providers/auth_provider.dart' as auth;
import '../providers/localization_provider.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final authProvider = Provider.of<auth.AuthProvider>(context);
    final localizationProvider = Provider.of<LocalizationProvider>(context);
    final isDark = themeProvider.themeMode == ThemeMode.dark;
    final user = authProvider.user;
    final isGoogleSignIn = user?.providerData.any((info) => info.providerId == 'google.com') ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(localizationProvider.getText('profile_settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _editProfilePicture(),
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundImage: user?.photoURL != null 
                              ? NetworkImage(user!.photoURL!) 
                              : null,
                          child: user?.photoURL == null 
                              ? const Icon(Icons.person, size: 32) 
                              : null,
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.edit, size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.displayName ?? 'User',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text(user?.email ?? 'No email'),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _editProfileName(),
                    child: Text(localizationProvider.getText('edit_profile')),
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Account Settings
          Text(localizationProvider.getText('account_settings'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          _buildTile(
            Icons.security, 
            localizationProvider.getText('privacy_security'), 
            () => _showPrivacySecurityDialog(isGoogleSignIn)
          ),

          const SizedBox(height: 24),

          // App Settings
          Text(localizationProvider.getText('app_settings'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          SwitchListTile(
            value: isDark,
            onChanged: (bool value) async {
              if (value) {
                themeProvider.setTheme(ThemeMode.dark);
                if (user?.uid != null) {
                  await _updateUserDataViaRestApi(user!.uid, {
                    'preferences': {'theme': 'dark'}
                  });
                }
              } else {
                themeProvider.setTheme(ThemeMode.light);
                if (user?.uid != null) {
                  await _updateUserDataViaRestApi(user!.uid, {
                    'preferences': {'theme': 'light'}
                  });
                }
              }
            },
            title: Text(localizationProvider.getText('dark_mode')),
            secondary: const Icon(Icons.dark_mode),
          ),
          _buildTile(
            Icons.language, 
            localizationProvider.getText('language'), 
            () => _showLanguageDialog()
          ),
          _buildTile(
            Icons.backup, 
            localizationProvider.getText('backup_sync'), 
            () => _showBackupDialog()
          ),
          _buildTile(
            Icons.download, 
            localizationProvider.getText('export_data'), 
            () => _exportUserData()
          ),

          const SizedBox(height: 24),

          // Legal & About
          Text(localizationProvider.getText('legal_about'),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          _buildTile(
            Icons.description, 
            localizationProvider.getText('terms_service'), 
            () => _showTermsOfService()
          ),
          _buildTile(
            Icons.privacy_tip_outlined, 
            localizationProvider.getText('privacy_policy'), 
            () => _showPrivacyPolicy()
          ),
          _buildTile(
            Icons.info_outline, 
            localizationProvider.getText('about_treasurebox'), 
            () => _showAboutDialog()
          ),

          const SizedBox(height: 32),

          // Sign out
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              // Show confirmation dialog
              final shouldLogout = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(localizationProvider.getText('sign_out')),
                  content: Text(localizationProvider.getText('sign_out_confirm')),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(localizationProvider.getText('cancel')),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      child: Text(localizationProvider.getText('sign_out')),
                    ),
                  ],
                ),
              );
              
              if (shouldLogout == true && context.mounted) {
                await authProvider.signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: Text(localizationProvider.getText('sign_out')),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  // Edit profile picture
  void _editProfilePicture() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final urlController = TextEditingController(text: FirebaseAuth.instance.currentUser?.photoURL ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('edit_profile_picture')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(localizationProvider.getText('enter_image_url')),
            const SizedBox(height: 16),
            TextField(
              controller: urlController,
              decoration: InputDecoration(
                labelText: localizationProvider.getText('image_url'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await user.updatePhotoURL(urlController.text.trim().isEmpty ? null : urlController.text.trim());
                
                // Use REST API as primary method for Firestore update
                await _updateUserDataViaRestApi(user.uid, {'photoURL': urlController.text.trim().isEmpty ? null : urlController.text.trim()});
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(localizationProvider.getText('save')),
          ),
        ],
      ),
    );
  }

  // Edit profile name
  void _editProfileName() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final nameController = TextEditingController(text: FirebaseAuth.instance.currentUser?.displayName ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('edit_name')),
        content: TextField(
          controller: nameController,
          decoration: InputDecoration(
            labelText: localizationProvider.getText('display_name'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await user.updateDisplayName(nameController.text.trim());
                
                // Use REST API as primary method for Firestore update
                await _updateUserDataViaRestApi(user.uid, {'displayName': nameController.text.trim()});
              }
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(localizationProvider.getText('save')),
          ),
        ],
      ),
    );
  }

  // Show privacy and security dialog
  void _showPrivacySecurityDialog(bool isGoogleSignIn) {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final user = FirebaseAuth.instance.currentUser;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('privacy_security')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${localizationProvider.getText('email')}: ${user?.email ?? 'N/A'}'),
            const SizedBox(height: 16),
            if (isGoogleSignIn)
              Text(localizationProvider.getText('google_account'))
            else
              ElevatedButton(
                onPressed: () => _changePassword(),
                child: Text(localizationProvider.getText('change_password')),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('cancel')),
          ),
        ],
      ),
    );
  }

  // Change password
  void _changePassword() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('change_password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentPasswordController,
              decoration: InputDecoration(labelText: localizationProvider.getText('current_password')),
              obscureText: true,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: newPasswordController,
              decoration: InputDecoration(labelText: localizationProvider.getText('new_password')),
              obscureText: true,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: confirmPasswordController,
              decoration: InputDecoration(labelText: localizationProvider.getText('confirm_password')),
              obscureText: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPasswordController.text == confirmPasswordController.text) {
                try {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user != null) {
                    // Re-authenticate user
                    final credential = EmailAuthProvider.credential(
                      email: user.email!,
                      password: currentPasswordController.text,
                    );
                    await user.reauthenticateWithCredential(credential);
                    
                    // Update password
                    await user.updatePassword(newPasswordController.text);
                    
                    if (context.mounted) {
                      Navigator.pop(context);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Password updated successfully')),
                      );
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: ${e.toString()}')),
                    );
                  }
                }
              }
            },
            child: Text(localizationProvider.getText('save')),
          ),
        ],
      ),
    );
  }

  // Show language dialog
  void _showLanguageDialog() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('select_language')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(localizationProvider.getText('english')),
              leading: Radio<String>(
                value: 'en',
                groupValue: localizationProvider.currentLanguage,
                onChanged: (value) {
                  localizationProvider.setLanguage(value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: Text(localizationProvider.getText('spanish')),
              leading: Radio<String>(
                value: 'es',
                groupValue: localizationProvider.currentLanguage,
                onChanged: (value) {
                  localizationProvider.setLanguage(value!);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Show backup dialog
  void _showBackupDialog() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('backup_sync')),
        content: Text(localizationProvider.getText('backup_info')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('close')),
          ),
        ],
      ),
    );
  }

  // Export user data
  void _exportUserData() async {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Use REST API instead of Firestore directly
        final collectionsData = await _getCollectionsDataViaRestApi(user.uid);

        final data = {
          'user': {
            'uid': user.uid,
            'email': user.email,
            'displayName': user.displayName,
            'exportDate': DateTime.now().toIso8601String(),
          },
          'collections': <Map<String, dynamic>>[],
          'summary': {
            'totalCollections': 0,
            'totalItems': 0,
            'totalValue': 0.0,
          },
        };

        int totalItems = 0;
        double totalValue = 0.0;

        for (final collection in collectionsData) {
          final collectionId = collection['id'];
          final itemsData = await _getCollectionItemsDataViaRestApi(user.uid, collectionId);
          
          double collectionValue = 0.0;
          for (final item in itemsData) {
            final price = (item['price'] as num?)?.toDouble() ?? 0.0;
            collectionValue += price;
          }
          
          totalItems += itemsData.length;
          totalValue += collectionValue;
          
          (data['collections'] as List<Map<String, dynamic>>).add({
            'id': collectionId,
            'data': collection,
            'items': itemsData,
            'itemCount': itemsData.length,
            'totalValue': collectionValue,
          });
        }

        data['summary'] = {
          'totalCollections': collectionsData.length,
          'totalItems': totalItems,
          'totalValue': totalValue,
        };

        final jsonString = const JsonEncoder.withIndent('  ').convert(data);

        if (context.mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(localizationProvider.getText('export_data')),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(localizationProvider.getText('export_summary')),
                    const SizedBox(height: 8),
                    Text('${localizationProvider.getText('collections')}: ${(data['summary'] as Map)['totalCollections']}'),
                    Text('${localizationProvider.getText('items')}: ${(data['summary'] as Map)['totalItems']}'),
                    Text('${localizationProvider.getText('total_value')}: \$${((data['summary'] as Map)['totalValue'] as double).toStringAsFixed(2)}'),
                    const SizedBox(height: 16),
                    Text(localizationProvider.getText('json_data')),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            jsonString,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(localizationProvider.getText('close')),
                ),
                ElevatedButton(
                  onPressed: () {
                    // Copy to clipboard
                    Clipboard.setData(ClipboardData(text: jsonString));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(localizationProvider.getText('copied_to_clipboard'))),
                    );
                  },
                  child: Text(localizationProvider.getText('copy_to_clipboard')),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  // Show Terms of Service
  void _showTermsOfService() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('terms_service')),
        content: const SingleChildScrollView(
          child: Text('''
TreasureBox Terms of Service

1. Acceptance of Terms
By using TreasureBox, you agree to these terms of service.

2. Use of Service
TreasureBox is a personal collection management app. You may use it to catalog and manage your personal collections.

3. User Content
You retain ownership of any content you upload. You are responsible for ensuring you have the right to use any images or content you add.

4. Privacy
We respect your privacy. Your data is stored securely and is not shared with third parties without your consent.

5. Limitation of Liability
TreasureBox is provided "as is" without warranties. We are not liable for any data loss or damages.

6. Changes to Terms
We may update these terms at any time. Continued use constitutes acceptance of new terms.

7. Contact
For questions about these terms, contact us through the app.

Last updated: August 2025
          '''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('close')),
          ),
        ],
      ),
    );
  }

  // Show Privacy Policy
  void _showPrivacyPolicy() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('privacy_policy')),
        content: const SingleChildScrollView(
          child: Text('''
TreasureBox Privacy Policy

1. Information We Collect
- Account information (email, display name)
- Collection data (items, images, descriptions, prices)
- App preferences (theme, language)

2. How We Use Your Information
- To provide the collection management service
- To sync your data across devices
- To improve the app experience

3. Data Storage
- Your data is stored securely in Firebase Cloud Firestore
- Images are stored as URLs you provide
- We do not store images on our servers

4. Data Sharing
- We do not sell or share your personal data
- Data is only shared as required by law

5. Data Security
- We use industry-standard security measures
- Your data is encrypted in transit and at rest

6. Your Rights
- You can export your data at any time
- You can delete your account and data
- You can update your information

7. Cookies and Tracking
- We use minimal tracking for authentication
- No advertising cookies are used

8. Contact
For privacy questions, contact us through the app.

Last updated: August 2025
          '''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('close')),
          ),
        ],
      ),
    );
  }

  // Show About dialog
  void _showAboutDialog() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localizationProvider.getText('about_treasurebox')),
        content: const SingleChildScrollView(
          child: Text('''
TreasureBox v1.0.0

A beautiful and intuitive collection management app for organizing your treasured items.

✨ Features:
• Create unlimited collections
• Add detailed item information
• Upload images and track values
• Real-time synchronization
• Dark/Light theme support
• Multi-language support
• Secure cloud backup

🛠️ Built with:
• Flutter
• Firebase
• Material Design 3

🎯 Purpose:
TreasureBox helps you catalog, organize, and appreciate your collections, whether they're coins, stamps, art, or any treasured items.

📧 Support:
For support or feedback, please contact us through the app settings.

Thank you for using TreasureBox!

© 2025 TreasureBox Team
          '''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('close')),
          ),
        ],
      ),
    );
  }

  // REST API method for updating user data
  Future<void> _updateUserDataViaRestApi(String userId, Map<String, dynamic> updateData) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Create update request data
      final Map<String, dynamic> fieldsUpdate = {};
      updateData.forEach((key, value) {
        if (value == null) {
          fieldsUpdate[key] = {'nullValue': null};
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
          fieldsUpdate[key] = {'mapValue': {'fields': mapFields}};
        } else {
          fieldsUpdate[key] = {'stringValue': value.toString()};
        }
      });
      
      final requestData = {
        'fields': fieldsUpdate,
      };
      
      // Update user document via REST API
      final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId';
      final response = await http.patch(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode != 200) {
        throw Exception('Failed to update user data: ${response.statusCode}');
      }
      
      print('DEBUG: User data updated successfully via REST API');
    } catch (e) {
      print('ERROR: Failed to update user data via REST API: $e');
      throw e;
    }
  }

  // Get collections data via REST API
  Future<List<Map<String, dynamic>>> _getCollectionsDataViaRestApi(String userId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Load collections from REST API
      final collectionsUrl = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections';
      final collectionsResponse = await http.get(
        Uri.parse(collectionsUrl),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));
      
      if (collectionsResponse.statusCode != 200) {
        throw Exception('Failed to load collections: ${collectionsResponse.statusCode}');
      }
      
      final collectionsData = json.decode(collectionsResponse.body);
      final List<Map<String, dynamic>> collections = [];
      
      if (collectionsData['documents'] != null) {
        for (var doc in collectionsData['documents']) {
          final docId = doc['name'].split('/').last;
          collections.add({
            'id': docId,
            'name': doc['fields']['name']?['stringValue'] ?? 'Unnamed Collection',
            'description': doc['fields']['description']?['stringValue'] ?? '',
            'imageUrl': doc['fields']['imageUrl']?['stringValue'],
            'createdAt': doc['fields']['createdAt']?['timestampValue'],
          });
        }
      }
      
      print('DEBUG: Collections loaded for export via REST API: ${collections.length}');
      return collections;
    } catch (e) {
      print('ERROR: Failed to load collections via REST API: $e');
      rethrow;
    }
  }

  // Get collection items data via REST API
  Future<List<Map<String, dynamic>>> _getCollectionItemsDataViaRestApi(String userId, String collectionId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Load items from REST API
      final itemsUrl = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/$collectionId/items';
      final itemsResponse = await http.get(
        Uri.parse(itemsUrl),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));
      
      if (itemsResponse.statusCode != 200) {
        throw Exception('Failed to load collection items: ${itemsResponse.statusCode}');
      }
      
      final itemsData = json.decode(itemsResponse.body);
      final List<Map<String, dynamic>> items = [];
      
      if (itemsData['documents'] != null) {
        for (var doc in itemsData['documents']) {
          final docId = doc['name'].split('/').last;
          items.add({
            'id': docId,
            'title': doc['fields']['title']?['stringValue'] ?? 'Unnamed Item',
            'description': doc['fields']['description']?['stringValue'] ?? '',
            'price': doc['fields']['price']?['doubleValue'] ?? 0.0,
            'condition': doc['fields']['condition']?['stringValue'] ?? '',
            'imageUrl': doc['fields']['imageUrl']?['stringValue'],
            'createdAt': doc['fields']['createdAt']?['timestampValue'],
          });
        }
      }
      
      print('DEBUG: Collection items loaded for export via REST API: ${items.length}');
      return items;
    } catch (e) {
      print('ERROR: Failed to load collection items via REST API: $e');
      rethrow;
    }
  }
}
