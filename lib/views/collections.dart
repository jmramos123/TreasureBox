import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../providers/auth_provider.dart' as custom_auth;
import '../providers/localization_provider.dart';
import '../providers/data_refresh_provider.dart';

class CollectionsView extends StatefulWidget {
  const CollectionsView({super.key});

  @override
  State<CollectionsView> createState() => _CollectionsViewState();
}

class _CollectionsViewState extends State<CollectionsView> {
  // REST API state management
  List<Map<String, dynamic>> _collections = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCollectionsData();
  }

  String? get _userId {
    final authProvider = Provider.of<custom_auth.AuthProvider>(context, listen: false);
    return authProvider.user?.uid;
  }

  // Helper function to safely display images
  Widget _buildSafeImage(String? imageUrl, {double? width, double? height, BoxFit? fit}) {
    if (imageUrl == null || imageUrl.isEmpty || imageUrl == '""' || imageUrl == "''") {
      return Container(
        width: width ?? 40,
        height: height ?? 40,
        color: Colors.grey[300],
        child: Icon(Icons.image, color: Colors.grey[600], size: (width ?? 40) * 0.6),
      );
    }
    
    // Clean the URL (remove quotes if they exist)
    final cleanUrl = imageUrl.replaceAll('"', '').replaceAll("'", '').trim();
    
    // Validate URL format
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      return Container(
        width: width ?? 40,
        height: height ?? 40,
        color: Colors.grey[300],
        child: Icon(Icons.broken_image, color: Colors.red[400], size: (width ?? 40) * 0.6),
      );
    }

    return Image.network(
      cleanUrl,
      width: width,
      height: height,
      fit: fit ?? BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          width: width ?? 40,
          height: height ?? 40,
          color: Colors.grey[300],
          child: Icon(Icons.broken_image, color: Colors.red[400], size: (width ?? 40) * 0.6),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizationProvider = Provider.of<LocalizationProvider>(context);
    final userId = _userId;
    if (userId == null) {
      return Scaffold(
        body: Center(child: Text(localizationProvider.getText('please_sign_in'))),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(localizationProvider.getText('collections')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshCollections,
          ),
        ],
      ),
      body: _buildCollectionsBody(localizationProvider),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateCollectionDialog,
        child: const Icon(Icons.add),
      ),
    );
  }

  // REST API data loading methods
  Future<void> _loadCollectionsData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userId = _userId;
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      final collections = await _getCollectionsViaRestApi(userId);
      setState(() {
        _collections = collections;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _refreshCollections() {
    _loadCollectionsData();
  }

  Widget _buildCollectionsBody(LocalizationProvider localizationProvider) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Error: $_error'),
            ElevatedButton(
              onPressed: _refreshCollections,
              child: Text(localizationProvider.getText('retry')),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 3 / 2,
      ),
      itemCount: _collections.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: InkWell(
              onTap: _showAllItems,
              borderRadius: BorderRadius.circular(16),
              child: Center(
                child: Text(localizationProvider.getText('all_items'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
          );
        } else {
          final collection = _collections[index - 1];
          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 4,
            child: InkWell(
              onTap: () => _showCollectionItems(collection['id']),
              borderRadius: BorderRadius.circular(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      child: _buildSafeImage(collection['imageUrl'], fit: BoxFit.cover),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      collection['name'] ?? 'Unnamed',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      },
    );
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
            'description': doc['fields']['description']?['stringValue'] ?? '',
            'imageUrl': doc['fields']['imageUrl']?['stringValue'],
            'createdAt': doc['fields']['createdAt']?['timestampValue'],
          });
        }
      }
      
      // Sort by creation date (newest first)
      collections.sort((a, b) {
        final aTime = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime(1970);
        final bTime = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      
      print('DEBUG: Collections loaded via REST API: ${collections.length}');
      return collections;
    } catch (e) {
      print('ERROR: Failed to load collections via REST API: $e');
      rethrow;
    }
  }

  void _showCreateCollectionDialog() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    final imageUrlController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('create_collection')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: localizationProvider.getText('collection_name')),
            ),
            TextField(
              controller: descriptionController,
              decoration: InputDecoration(labelText: localizationProvider.getText('description')),
            ),
            TextField(
              controller: imageUrlController,
              decoration: InputDecoration(labelText: localizationProvider.getText('image_url')),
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
              final userId = _userId;
              if (userId == null) return;

              try {
                // Use REST API as primary method
                await _createCollectionViaRestApi(userId, {
                  'name': nameController.text,
                  'description': descriptionController.text,
                  'imageUrl': imageUrlController.text.trim().isEmpty ? null : imageUrlController.text.trim(),
                });

                if (!mounted) return;
                
                // Notify other views that data has changed
                final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
                dataRefreshNotifier.notifyDataChanged();
                
                Navigator.pop(context);
                _refreshCollections(); // Reload collections after creation
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error creating collection: $e')),
                );
              }
            },
            child: Text(localizationProvider.getText('create')),
          ),
        ],
      ),
    );
  }

  void _showAllItems() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('all_items')),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsViaRestApi(userId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Error: ${snapshot.error}'),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _showAllItems(); // Retry
                        },
                        child: Text(localizationProvider.getText('retry')),
                      ),
                    ],
                  ),
                );
              }

              final allItems = snapshot.data ?? [];
              if (allItems.isEmpty) {
                return Center(
                  child: Text(localizationProvider.getText('no_items_yet')),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                itemCount: allItems.length,
                itemBuilder: (context, index) {
                  final item = allItems[index];
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl']),
                    title: Text(item['title'] ?? localizationProvider.getText('unnamed')),
                    subtitle: Text('${item['collectionName']} - \$${item['price']?.toStringAsFixed(2) ?? '0.00'}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _editItem(item['collectionId'], item['itemId'], item),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem(item['collectionId'], item['itemId'], item['title'] ?? localizationProvider.getText('unnamed')),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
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

  void _showCollectionItems(String collectionId) {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('collection_items')),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getCollectionItemsViaRestApi(userId, collectionId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Error: ${snapshot.error}'),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _showCollectionItems(collectionId); // Retry
                        },
                        child: Text(localizationProvider.getText('retry')),
                      ),
                    ],
                  ),
                );
              }

              final items = snapshot.data ?? [];
              if (items.isEmpty) {
                return Center(
                  child: Text(localizationProvider.getText('no_items_yet')),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl']),
                    title: Text(item['title'] ?? localizationProvider.getText('unnamed')),
                    subtitle: Text('\$${item['price']?.toStringAsFixed(2) ?? '0.00'}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _editItem(collectionId, item['id'], item),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem(collectionId, item['id'], item['title'] ?? localizationProvider.getText('unnamed')),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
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

  // REST API methods for collections
  Future<void> _createCollectionViaRestApi(String userId, Map<String, dynamic> collectionData) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Create collection data with proper field types
      final requestData = {
        'fields': {
          'name': {'stringValue': collectionData['name']},
          'description': {'stringValue': collectionData['description']},
          'createdAt': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
        }
      };
      
      // Add imageUrl if provided
      if (collectionData['imageUrl'] != null && collectionData['imageUrl'].toString().trim().isNotEmpty) {
        requestData['fields']!['imageUrl'] = {'stringValue': collectionData['imageUrl']};
      }
      
      // Create collection via REST API
      final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections';
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode != 200) {
        throw Exception('Failed to create collection: ${response.statusCode}');
      }
      
      print('DEBUG: Collection created successfully via REST API');
    } catch (e) {
      print('ERROR: Failed to create collection via REST API: $e');
      rethrow;
    }
  }

  // Get items from a specific collection via REST API
  Future<List<Map<String, dynamic>>> _getCollectionItemsViaRestApi(String userId, String collectionId) async {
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
            'title': doc['fields']['title']['stringValue'] ?? 'Unnamed Item',
            'description': doc['fields']['description']?['stringValue'] ?? '',
            'price': doc['fields']['price']?['doubleValue'] ?? 0.0,
            'imageUrl': doc['fields']['imageUrl']?['stringValue'],
            'createdAt': doc['fields']['createdAt']?['timestampValue'],
          });
        }
      }
      
      // Sort by creation date (newest first)
      items.sort((a, b) {
        final aTime = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime(1970);
        final bTime = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      
      print('DEBUG: Collection items loaded via REST API: ${items.length}');
      return items;
    } catch (e) {
      print('ERROR: Failed to load collection items via REST API: $e');
      rethrow;
    }
  }

  // Get all items from all collections via REST API
  Future<List<Map<String, dynamic>>> _getAllItemsViaRestApi(String userId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // First, load all collections
      final collections = await _getCollectionsViaRestApi(userId);
      final List<Map<String, dynamic>> allItems = [];

      // For each collection, load its items
      for (var collection in collections) {
        final collectionId = collection['id'];
        final collectionName = collection['name'];
        
        try {
          // Load items from this collection
          final itemsUrl = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/$collectionId/items';
          final itemsResponse = await http.get(
            Uri.parse(itemsUrl),
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
          ).timeout(const Duration(seconds: 5));
          
          if (itemsResponse.statusCode == 200) {
            final itemsData = json.decode(itemsResponse.body);
            
            if (itemsData['documents'] != null) {
              for (var doc in itemsData['documents']) {
                final docId = doc['name'].split('/').last;
                allItems.add({
                  'itemId': docId,
                  'collectionId': collectionId,
                  'collectionName': collectionName,
                  'title': doc['fields']['title']['stringValue'] ?? 'Unnamed Item',
                  'description': doc['fields']['description']?['stringValue'] ?? '',
                  'price': doc['fields']['price']?['doubleValue'] ?? 0.0,
                  'imageUrl': doc['fields']['imageUrl']?['stringValue'],
                  'createdAt': doc['fields']['createdAt']?['timestampValue'],
                });
              }
            }
          }
        } catch (e) {
          print('WARNING: Failed to load items from collection $collectionId: $e');
          // Continue with other collections
        }
      }
      
      // Sort all items by creation date (newest first)
      allItems.sort((a, b) {
        final aTime = DateTime.tryParse(a['createdAt'] ?? '') ?? DateTime(1970);
        final bTime = DateTime.tryParse(b['createdAt'] ?? '') ?? DateTime(1970);
        return bTime.compareTo(aTime);
      });
      
      print('DEBUG: All items loaded via REST API: ${allItems.length}');
      return allItems;
    } catch (e) {
      print('ERROR: Failed to load all items via REST API: $e');
      rethrow;
    }
  }

  // Edit item method
  void _editItem(String collectionId, String itemId, Map<String, dynamic> currentData) {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final titleController = TextEditingController(text: currentData['title']);
    final priceController = TextEditingController(text: currentData['price']?.toString() ?? '');
    final descriptionController = TextEditingController(text: currentData['description'] ?? '');
    final imageUrlController = TextEditingController(text: currentData['imageUrl'] ?? '');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('edit_item')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: InputDecoration(labelText: localizationProvider.getText('title')),
            ),
            TextField(
              controller: priceController,
              decoration: InputDecoration(labelText: localizationProvider.getText('price')),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: descriptionController,
              decoration: InputDecoration(labelText: localizationProvider.getText('description')),
            ),
            TextField(
              controller: imageUrlController,
              decoration: InputDecoration(labelText: localizationProvider.getText('image_url')),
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
              final userId = _userId;
              if (userId == null) return;

              try {
                await _updateItemViaRestApi(userId, collectionId, itemId, {
                  'title': titleController.text,
                  'price': double.tryParse(priceController.text) ?? 0.0,
                  'description': descriptionController.text,
                  'imageUrl': imageUrlController.text.trim().isEmpty ? null : imageUrlController.text.trim(),
                });

                if (!mounted) return;
                
                // Notify other views that data has changed
                final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
                dataRefreshNotifier.notifyDataChanged();
                
                Navigator.pop(context);
                Navigator.pop(context); // Close the items dialog
                _showCollectionItems(collectionId); // Refresh the items list
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error updating item: $e')),
                );
              }
            },
            child: Text(localizationProvider.getText('save')),
          ),
        ],
      ),
    );
  }

  // Delete item with confirmation
  void _deleteItem(String collectionId, String itemId, String itemTitle) {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('delete_item')),
        content: Text('${localizationProvider.getText('are_you_sure_delete')} "$itemTitle"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(localizationProvider.getText('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final userId = _userId;
              if (userId == null) return;

              try {
                await _deleteItemViaRestApi(userId, collectionId, itemId);

                if (!mounted) return;
                
                // Notify other views that data has changed
                final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
                dataRefreshNotifier.notifyDataChanged();
                
                Navigator.pop(context); // Close confirmation dialog
                Navigator.pop(context); // Close the items dialog
                _showCollectionItems(collectionId); // Refresh the items list
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error deleting item: $e')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(localizationProvider.getText('delete'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Update item via REST API
  Future<void> _updateItemViaRestApi(String userId, String collectionId, String itemId, Map<String, dynamic> itemData) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Create update data with proper field types
      final requestData = {
        'fields': {
          'title': {'stringValue': itemData['title']},
          'price': {'doubleValue': itemData['price']},
          'description': {'stringValue': itemData['description']},
          'updatedAt': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
        }
      };
      
      // Add imageUrl if provided
      if (itemData['imageUrl'] != null && itemData['imageUrl'].toString().trim().isNotEmpty) {
        requestData['fields']!['imageUrl'] = {'stringValue': itemData['imageUrl']};
      }
      
      // Update item via REST API
      final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/$collectionId/items/$itemId';
      final response = await http.patch(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: json.encode(requestData),
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode != 200) {
        throw Exception('Failed to update item: ${response.statusCode}');
      }
      
      print('DEBUG: Item updated successfully via REST API');
    } catch (e) {
      print('ERROR: Failed to update item via REST API: $e');
      rethrow;
    }
  }

  // Delete item via REST API
  Future<void> _deleteItemViaRestApi(String userId, String collectionId, String itemId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Delete item via REST API
      final url = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/$collectionId/items/$itemId';
      final response = await http.delete(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
        },
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode != 200) {
        throw Exception('Failed to delete item: ${response.statusCode}');
      }
      
      print('DEBUG: Item deleted successfully via REST API');
    } catch (e) {
      print('ERROR: Failed to delete item via REST API: $e');
      rethrow;
    }
  }
}
