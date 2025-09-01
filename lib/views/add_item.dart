import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/auth_provider.dart' as app_auth;
import '../providers/localization_provider.dart';
import '../providers/data_refresh_provider.dart';
import 'barcode_scanner_view.dart';

class AddItemView extends StatefulWidget {
  const AddItemView({super.key});

  @override
  State<AddItemView> createState() => _AddItemViewState();
}

class _AddItemViewState extends State<AddItemView> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _imageUrlController = TextEditingController();

  String _selectedCondition = 'Mint';
  final List<String> _conditions = [
    'Mint',
    'Near Mint',
    'Excellent',
    'Very Good',
    'Good',
    'Fair'
  ];

  String? _selectedCollectionId;
  String? _selectedCollectionName;
  bool _isLoading = false;
  
  // REST API state management for collections
  List<Map<String, dynamic>> _collections = [];
  bool _collectionsLoading = true;
  String? _collectionsError;

  String? get _userId {
    final authProvider = Provider.of<app_auth.AuthProvider>(context, listen: false);
    return authProvider.user?.uid;
  }

  @override
  void initState() {
    super.initState();
    _loadCollections();
  }

  @override
  Widget build(BuildContext context) {
    final localizationProvider = Provider.of<LocalizationProvider>(context);
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        title: Text(localizationProvider.getText('add_item')),
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        foregroundColor: theme.colorScheme.onSurface,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header section
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_box,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localizationProvider.getText('add_new_item'),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Fill in the details below to add a new item to your collection',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),

              // Barcode scanner card
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick Fill',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scan a barcode to automatically fill product information',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _scanBarcode,
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Scan Barcode'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Main form card
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Item Information',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      
                      // Title field
                      TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: localizationProvider.getText('title'),
                          prefixIcon: const Icon(Icons.title),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: theme.colorScheme.surface,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return localizationProvider.getText('please_enter_title');
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Description field
                      TextFormField(
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: localizationProvider.getText('description'),
                          prefixIcon: const Icon(Icons.description),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: theme.colorScheme.surface,
                        ),
                        maxLines: 3,
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Price and condition row
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _priceController,
                              decoration: InputDecoration(
                                labelText: localizationProvider.getText('price_usd'),
                                prefixIcon: const Icon(Icons.attach_money),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: theme.colorScheme.surface,
                              ),
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 4,
                            child: DropdownButtonFormField<String>(
                              value: _selectedCondition,
                              decoration: InputDecoration(
                                labelText: localizationProvider.getText('condition'),
                                prefixIcon: const Icon(Icons.grade),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                filled: true,
                                fillColor: theme.colorScheme.surface,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                isDense: true,
                              ),
                              items: _conditions.map((condition) {
                                return DropdownMenuItem(
                                  value: condition,
                                  child: Text(
                                    condition,
                                    style: const TextStyle(fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    _selectedCondition = value;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Image URL field
                      TextFormField(
                        controller: _imageUrlController,
                        decoration: InputDecoration(
                          labelText: localizationProvider.getText('image_url'),
                          prefixIcon: const Icon(Icons.image),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          filled: true,
                          fillColor: theme.colorScheme.surface,
                          helperText: 'Optional: Paste an image URL here',
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Collection selection
                      Text(
                        'Collection',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      _buildCollectionSelector(localizationProvider, theme),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Action buttons
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _addItem,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add),
                  label: Text(
                    _isLoading 
                        ? 'Adding...' 
                        : localizationProvider.getText('add_item'),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _scanBarcode() async {
    try {
      // Navigate to barcode scanner view
      final Map<String, dynamic>? productInfo = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const BarcodeScannerView(),
        ),
      );

      if (productInfo != null) {
        // Auto-fill form with scanned product information
        setState(() {
          _titleController.text = productInfo['name'] ?? '';
          _descriptionController.text = productInfo['description'] ?? '';
          _imageUrlController.text = productInfo['imageUrl'] ?? '';
          if (productInfo['price'] != null && productInfo['price'] > 0) {
            _priceController.text = productInfo['price'].toStringAsFixed(2);
          }
        });

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Product information loaded: ${productInfo['name'] ?? 'Unknown'}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('ERROR: Barcode scanning failed: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to scan barcode: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _addItem() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(localizationProvider.getText('please_sign_in'))),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Use REST API as primary method
      print('DEBUG: Adding item via REST API (primary method)');
      await _addItemViaRestApi(userId);
      print('DEBUG: Item added successfully via REST API');
      
    } catch (restError) {
      print('ERROR: REST API failed: $restError');
      setState(() {
        _isLoading = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${localizationProvider.getText('error_adding_item')}: $restError'),
              ),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    // Clear the form and show success message
    _clearFormAndShowSuccess(localizationProvider);
  }

  // Collections loading methods
  Future<void> _loadCollections() async {
    final userId = _userId;
    if (userId == null) {
      setState(() {
        _collectionsLoading = false;
        _collectionsError = 'User not authenticated';
      });
      return;
    }

    try {
      setState(() {
        _collectionsLoading = true;
        _collectionsError = null;
      });

      final collections = await _getCollectionsViaRestApi(userId);
      setState(() {
        _collections = collections;
        _collectionsLoading = false;
      });
    } catch (e) {
      setState(() {
        _collectionsError = e.toString();
        _collectionsLoading = false;
      });
    }
  }

  Future<List<Map<String, dynamic>>> _getCollectionsViaRestApi(String userId) async {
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
            'name': doc['fields']['name']['stringValue'] ?? 'Unnamed Collection',
          });
        }
      }
      
      // Sort by name
      collections.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      
      print('DEBUG: Collections loaded for add item via REST API: ${collections.length}');
      return collections;
    } catch (e) {
      print('ERROR: Failed to load collections via REST API: $e');
      throw e;
    }
  }

  Widget _buildCollectionSelector(LocalizationProvider localizationProvider, ThemeData theme) {
    if (_userId == null) {
      return Card(
        color: theme.colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.warning,
                color: theme.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Text(
                localizationProvider.getText('please_sign_in'),
                style: TextStyle(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_collectionsLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Loading collections...'),
            ],
          ),
        ),
      );
    }

    if (_collectionsError != null) {
      return Card(
        color: theme.colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(
                    Icons.error,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Error loading collections: $_collectionsError',
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _loadCollections,
                child: Text(localizationProvider.getText('retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (_collections.isEmpty) {
      return Card(
        color: theme.colorScheme.surfaceVariant,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                Icons.info,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                localizationProvider.getText('no_collections_yet'),
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.folder_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  localizationProvider.getText('select_collection'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedCollectionId,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: localizationProvider.getText('choose_collection'),
              ),
              items: _collections.map((collection) {
                return DropdownMenuItem<String>(
                  value: collection['id'],
                  child: Text(collection['name']),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedCollectionId = value;
                  _selectedCollectionName = _collections
                      .firstWhere((collection) => collection['id'] == value)['name'];
                });
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return localizationProvider.getText('please_select_collection');
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addItemViaRestApi(String userId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User not authenticated');
    }

    // Get Firebase ID token for authentication
    final idToken = await user.getIdToken();
    
    // Create the item data
    final itemData = {
      'fields': {
        'title': {'stringValue': _titleController.text},
        'description': {'stringValue': _descriptionController.text},
        'price': {'doubleValue': double.tryParse(_priceController.text) ?? 0.0},
        'condition': {'stringValue': _selectedCondition},
        'collectionName': {'stringValue': _selectedCollectionName ?? ''},
        'userId': {'stringValue': userId},
        'createdAt': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
      }
    };

    // Add imageUrl only if it's not empty
    if (_imageUrlController.text.trim().isNotEmpty) {
      (itemData['fields'] as Map<String, dynamic>)['imageUrl'] = {'stringValue': _imageUrlController.text.trim()};
    }

    // Make REST API call to add the item
    final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/$_selectedCollectionId/items';
    
    final response = await http.post(
      Uri.parse(url),
      headers: {
        'Authorization': 'Bearer $idToken',
        'Content-Type': 'application/json',
      },
      body: json.encode(itemData),
    ).timeout(const Duration(seconds: 5));

    if (response.statusCode != 200) {
      throw Exception('Failed to add item via REST API: ${response.statusCode} - ${response.body}');
    }
  }

  void _clearFormAndShowSuccess(LocalizationProvider localizationProvider) {
    // Clear the form
    _titleController.clear();
    _descriptionController.clear();
    _priceController.clear();
    _imageUrlController.clear();
    setState(() {
      _selectedCollectionId = null;
      _selectedCollectionName = null;
      _selectedCondition = 'Mint';
      _isLoading = false;
    });

    // Notify other views that data has changed
    final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
    dataRefreshNotifier.notifyDataChanged();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            Text(localizationProvider.getText('item_added_successfully')),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }
}
