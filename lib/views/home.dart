import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import '../providers/auth_provider.dart' as app_auth;
import '../providers/localization_provider.dart';
import '../providers/data_refresh_provider.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  bool _isConnectivityTested = false;
  bool _isUsingRestApi = false;
  
  // Cache streams to prevent rebuilding (except recent items which get fresh streams)
  Stream<int>? _cachedTotalItemsStream;
  Stream<double>? _cachedTotalValueStream;
  
  // StreamController for recent items to avoid completion issues
  final StreamController<List<Map<String, dynamic>>> _recentItemsController = 
      StreamController<List<Map<String, dynamic>>>.broadcast();
  
  Timer? _refreshTimer;
  
  // Shared cache for REST API data to avoid multiple calls
  Map<String, dynamic>? _sharedDataCache;
  DateTime? _cacheTimestamp;
  static const Duration _cacheExpiry = Duration(minutes: 5);
  
  // Refresh counter to force data reload
  int _refreshCounter = 0;
  
  @override
  void initState() {
    super.initState();
    // Test connectivity for real Android devices
    if (!kIsWeb && !_isConnectivityTested) {
      _testAndFixConnectivity();
    }
    
    // Initialize streams once
    _initializeStreams();
    
    // Listen for data refresh notifications from other views
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
      dataRefreshNotifier.addListener(_onDataRefreshNotified);
    });
  }
  
  @override
  void dispose() {
    final dataRefreshNotifier = Provider.of<DataRefreshNotifier>(context, listen: false);
    dataRefreshNotifier.removeListener(_onDataRefreshNotified);
    _refreshTimer?.cancel();
    _recentItemsController.close();
    super.dispose();
  }
  
  void _onDataRefreshNotified() {
    print('DEBUG: Data refresh notification received, refreshing home view');
    refreshData();
  }
  
  void _initializeStreams() {
    final userId = _userId;
    if (userId != null) {
      print('DEBUG: Initializing streams for user: $userId');
      _cachedTotalItemsStream = Stream.fromFuture(_getTotalItemsData(userId)).asBroadcastStream();
      _cachedTotalValueStream = Stream.fromFuture(_getTotalValueData(userId)).asBroadcastStream();
      // Load recent items independently
      _loadRecentItems(userId);
    }
  }
  
  void _loadRecentItems(String userId) async {
    try {
      final recentItems = await _getRecentItemsData(userId);
      print('DEBUG: StreamController adding ${recentItems.length} recent items');
      _recentItemsController.add(recentItems);
    } catch (e) {
      print('DEBUG: StreamController error loading recent items: $e');
      _recentItemsController.addError(e);
    }
  }
  
  void _refreshStreams() {
    if (mounted) {
      setState(() {
        _cachedTotalItemsStream = null;
        _cachedTotalValueStream = null;
        // Clear shared cache when streams refresh
        _sharedDataCache = null;
        _cacheTimestamp = null;
        // Increment refresh counter to force UI updates
        _refreshCounter++;
      });
      _initializeStreams();
    }
  }

  // Manual refresh method for immediate updates (call this when items are added)
  void refreshData() {
    _refreshStreams();
  }
  
  Future<void> _testAndFixConnectivity() async {
    _isConnectivityTested = true;
    try {
      print('DEBUG: Testing real device Firebase connectivity...');
      
      // Force enable network
      await FirebaseFirestore.instance.enableNetwork();
      
      // Test with a simple read operation
      await FirebaseFirestore.instance
          .collection('test-connectivity')
          .limit(1)
          .get(const GetOptions(source: Source.server));
          
      print('DEBUG: Real device connectivity test PASSED');
    } catch (e) {
      print('DEBUG: Real device connectivity test FAILED: $e');
      
      // Try to clear settings and reconfigure
      try {
        await FirebaseFirestore.instance.clearPersistence();
        await FirebaseFirestore.instance.enableNetwork();
        print('DEBUG: Cleared persistence and re-enabled network');
      } catch (clearError) {
        print('DEBUG: Failed to clear persistence: $clearError');
      }
    }
  }

  // REST API fallback methods
  
  // Shared cache method that loads all data once for better performance
  Future<Map<String, dynamic>> _getSharedDataCache(String userId) async {
    // Return cached data if still valid
    if (_sharedDataCache != null && 
        _cacheTimestamp != null && 
        DateTime.now().difference(_cacheTimestamp!) < _cacheExpiry) {
      print('DEBUG: Using cached REST API data');
      return _sharedDataCache!;
    }
    
    print('DEBUG: Loading fresh data via REST API...');
    
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }
      
      // Get the Firebase ID token for authentication
      final idToken = await user.getIdToken();
      
      // Load collections first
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
      
      // Load all items for all collections
      final List<Map<String, dynamic>> allItems = [];
      int totalItems = 0;
      double totalValue = 0.0;
      
      for (var collection in collections) {
        final itemsUrl = 'https://firestore.googleapis.com/v1/projects/treasurebox-ead7d/databases/(default)/documents/users/$userId/collections/${collection['id']}/items';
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
              final fields = doc['fields'];
              
              // Handle different price field types from Firestore REST API
              double price = 0.0;
              if (fields['price'] != null) {
                final priceField = fields['price'];
                if (priceField['doubleValue'] != null) {
                  // doubleValue might be a string or number from REST API
                  final doubleVal = priceField['doubleValue'];
                  if (doubleVal is String) {
                    price = double.tryParse(doubleVal) ?? 0.0;
                  } else {
                    price = doubleVal.toDouble();
                  }
                } else if (priceField['integerValue'] != null) {
                  // integerValue might be a string or number from REST API
                  final intVal = priceField['integerValue'];
                  if (intVal is String) {
                    price = double.tryParse(intVal) ?? 0.0;
                  } else {
                    price = intVal.toDouble();
                  }
                } else if (priceField['stringValue'] != null) {
                  price = double.tryParse(priceField['stringValue']) ?? 0.0;
                }
              }
              
              final item = {
                'itemId': docId,
                'collectionId': collection['id'],
                'collectionName': collection['name'],
                'title': fields['title']?['stringValue'] ?? 'Unnamed Item',
                'price': price,
                'createdAt': fields['createdAt']?['timestampValue'] ?? DateTime.now().toIso8601String(),
                'image': fields['image']?['stringValue'],
                'description': fields['description']?['stringValue'],
              };
              
              allItems.add(item);
              totalItems++;
              totalValue += price;
            }
          }
        }
      }
      
      // Sort items by creation date for recent items
      allItems.sort((a, b) {
        final aTime = _parseCreatedAt(a['createdAt']).millisecondsSinceEpoch;
        final bTime = _parseCreatedAt(b['createdAt']).millisecondsSinceEpoch;
        return bTime.compareTo(aTime); // descending order
      });
      
      // Cache the results
      _sharedDataCache = {
        'collections': collections,
        'allItems': allItems,
        'totalItems': totalItems,
        'totalValue': totalValue,
        'recentItems': allItems.take(5).toList(),
      };
      _cacheTimestamp = DateTime.now();
      
      // Mark that we're using REST API for the banner
      setState(() {
        _isUsingRestApi = true;
      });
      
      print('DEBUG: Cached data - Collections: ${collections.length}, Items: $totalItems, Value: $totalValue');
      return _sharedDataCache!;
      
    } catch (e) {
      print('DEBUG: Failed to load shared data cache: $e');
      rethrow;
    }
  }
  String? get _userId {
    final authProvider = Provider.of<app_auth.AuthProvider>(context, listen: false);
    final user = authProvider.user;
    if (user != null) {
      print('DEBUG: Current user - ID: ${user.uid}, Email: ${user.email}');
      print('DEBUG: Firebase project: ${Firebase.app().options.projectId}');
    }
    return user?.uid;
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
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          width: width ?? 40,
          height: height ?? 40,
          color: Colors.grey[200],
          child: Center(
            child: SizedBox(
              width: (width ?? 40) * 0.5,
              height: (height ?? 40) * 0.5,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
    );
  }

  // Stream for total items that updates in real-time
  Stream<int> _getTotalItemsStream() {
    final userId = _userId;
    if (userId == null) {
      print('DEBUG: User ID is null');
      return Stream.value(0);
    }
    
    // Return cached stream if available
    if (_cachedTotalItemsStream != null) {
      return _cachedTotalItemsStream!;
    }
    
    print('DEBUG: Starting total items stream for user: $userId');
    
    // Create and cache the stream
    _cachedTotalItemsStream = Stream.fromFuture(_getTotalItemsData(userId)).asBroadcastStream();
    return _cachedTotalItemsStream!;
  }

  Future<int> _getTotalItemsData(String userId) async {
    try {
      // Try Firestore SDK first with very short timeout
      final collectionsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('collections')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(milliseconds: 100));
      
      print('DEBUG: Collections snapshot received: ${collectionsSnapshot.docs.length} collections (from server)');
      
      if (collectionsSnapshot.docs.isEmpty) {
        print('DEBUG: No collections found');
        return 0;
      }
      
      int totalItems = 0;
      for (var collection in collectionsSnapshot.docs) {
        final itemsSnap = await collection.reference
            .collection('items')
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(milliseconds: 100));
        totalItems += itemsSnap.size;
        print('DEBUG: Collection ${collection.id} has ${itemsSnap.size} items');
      }
      
      print('DEBUG: Total items calculated: $totalItems');
      return totalItems;
    } catch (error) {
      print('DEBUG: Error in total items stream: $error');
      
      // Skip Firestore for future calls if we know it's unavailable
      print('DEBUG: Firestore SDK failed, trying shared REST API cache...');
      
      // Mark that we're using REST API
      setState(() {
        _isUsingRestApi = true;
      });
      
      // Use shared cache for better performance
      try {
        final sharedData = await _getSharedDataCache(userId);
        final totalItems = sharedData['totalItems'] as int;
        print('DEBUG: Shared cache total items: $totalItems');
        return totalItems;
      } catch (restError) {
        print('DEBUG: Shared cache also failed: $restError');
        return 0;
      }
    }
  }

  // Stream for total value that updates in real-time
  Stream<double> _getTotalValueStream() {
    final userId = _userId;
    if (userId == null) {
      print('DEBUG: User ID is null for total value');
      return Stream.value(0.0);
    }
    
    // Return cached stream if available
    if (_cachedTotalValueStream != null) {
      return _cachedTotalValueStream!;
    }
    
    print('DEBUG: Starting total value stream for user: $userId');
    
    // Create and cache the stream
    _cachedTotalValueStream = Stream.fromFuture(_getTotalValueData(userId)).asBroadcastStream();
    return _cachedTotalValueStream!;
  }

  Future<double> _getTotalValueData(String userId) async {
    try {
      // Try Firestore SDK first with very short timeout
      final collectionsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('collections')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(milliseconds: 100));
      
      print('DEBUG: Total value - Collections snapshot received: ${collectionsSnapshot.docs.length} collections (from server)');
      
      if (collectionsSnapshot.docs.isEmpty) {
        print('DEBUG: No collections found for total value');
        return 0.0;
      }
      
      double totalValue = 0.0;
      for (var collection in collectionsSnapshot.docs) {
        final itemsSnap = await collection.reference
            .collection('items')
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(milliseconds: 100));
        double collectionValue = 0.0;
        for (var item in itemsSnap.docs) {
          collectionValue += (item['price'] ?? 0).toDouble();
        }
        totalValue += collectionValue;
        print('DEBUG: Collection ${collection.id} total value contribution: $collectionValue');
      }
      
      print('DEBUG: Total value calculated: $totalValue');
      return totalValue;
    } catch (error) {
      print('DEBUG: Error in total value stream: $error');
      
      // Skip Firestore for future calls if we know it's unavailable
      print('DEBUG: Firestore SDK failed for value, trying shared REST API cache...');
      
      // Mark that we're using REST API
      setState(() {
        _isUsingRestApi = true;
      });
      
      // Fallback to REST API if server fails
      try {
        final sharedData = await _getSharedDataCache(userId);
        final totalValue = sharedData['totalValue'] as double;
        print('DEBUG: Shared cache total value: $totalValue');
        return totalValue;
      } catch (restError) {
        print('DEBUG: Shared cache also failed for value: $restError');
        return 0.0;
      }
    }
  }

  // Stream for recent items that updates automatically
  Stream<List<Map<String, dynamic>>> _getRecentUserItemsStream() {
    final userId = _userId;
    if (userId == null) {
      print('DEBUG: Recent items stream - userId is null');
      return Stream.value([]);
    }
    
    // Return the controller stream
    print('DEBUG: Recent items stream - returning controller stream for user: $userId');
    return _recentItemsController.stream;
  }

  Future<List<Map<String, dynamic>>> _getRecentItemsData(String userId) async {
    try {
      // Use REST API as primary method
      print('DEBUG: Loading recent items via REST API (primary method)');
      final sharedData = await _getSharedDataCache(userId);
      final recentItems = sharedData['recentItems'] as List<Map<String, dynamic>>;
      
      print('DEBUG: Recent items via REST API: ${recentItems.length}');
      return recentItems;
    } catch (e) {
      print('ERROR: REST API failed for recent items: $e');
      // Return empty list if REST API fails
      return <Map<String, dynamic>>[];
    }
  }

  // Function to show all items sorted by date (most recent first)
  void _showAllItemsByDate() {
    print('DEBUG: _showAllItemsByDate called');
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) {
      print('DEBUG: userId is null, cannot show items');
      return;
    }

    print('DEBUG: Showing dialog for all items by date, userId: $userId');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('all_items')),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsByDate(userId),
            builder: (context, snapshot) {
              print('DEBUG: FutureBuilder for date - connectionState: ${snapshot.connectionState}, hasData: ${snapshot.hasData}, hasError: ${snapshot.hasError}');
              if (snapshot.hasError) {
                print('DEBUG: FutureBuilder error: ${snapshot.error}');
                return Text('Error: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                print('DEBUG: FutureBuilder - no data yet, showing loading');
                return const CircularProgressIndicator();
              }
              final items = snapshot.data!;
              print('DEBUG: FutureBuilder - got ${items.length} items');
              if (items.isEmpty) {
                print('DEBUG: FutureBuilder - items list is empty');
                return Text(localizationProvider.getText('no_items'));
              }

              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl'], width: 40, height: 40),
                    title: Text(item['title'] ?? "Unnamed"),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Collection: ${item['collectionName']}'),
                        Text('Condition: ${item['condition'] ?? 'Not specified'}'),
                      ],
                    ),
                    trailing: Text(
                      'Added: ${_formatDate(_parseCreatedAt(item['createdAt']))}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    isThreeLine: true,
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
          )
        ],
      ),
    );
  }

  // Function to show all items sorted by price (highest to lowest)
  void _showAllItemsByPrice() {
    print('DEBUG: _showAllItemsByPrice called');
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) {
      print('DEBUG: userId is null, cannot show items');
      return;
    }

    print('DEBUG: Showing dialog for all items by price, userId: $userId');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('all_items')),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsByPrice(userId),
            builder: (context, snapshot) {
              print('DEBUG: FutureBuilder for price - connectionState: ${snapshot.connectionState}, hasData: ${snapshot.hasData}, hasError: ${snapshot.hasError}');
              if (snapshot.hasError) {
                print('DEBUG: FutureBuilder price error: ${snapshot.error}');
                return Text('Error: ${snapshot.error}');
              }
              if (!snapshot.hasData) {
                print('DEBUG: FutureBuilder price - no data yet, showing loading');
                return const CircularProgressIndicator();
              }
              final items = snapshot.data!;
              print('DEBUG: FutureBuilder price - got ${items.length} items');
              if (items.isEmpty) {
                print('DEBUG: FutureBuilder price - items list is empty');
                return Text(localizationProvider.getText('no_items'));
              }

              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl'], width: 40, height: 40),
                    title: Text(item['title'] ?? "Unnamed"),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Collection: ${item['collectionName']}'),
                        Text('Added: ${_formatDate(_parseCreatedAt(item['createdAt']))}'),
                      ],
                    ),
                    trailing: Text(
                      '\$${item['price'] ?? '0'}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    isThreeLine: true,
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
          )
        ],
      ),
    );
  }

  // Helper function to get all items sorted by date
  Future<List<Map<String, dynamic>>> _getAllItemsByDate(String userId) async {
    print('DEBUG: _getAllItemsByDate called - using REST API as primary method');
    try {
      // Use REST API as primary method
      return await _getAllItemsViaRestApi(userId, sortByDate: true);
    } catch (e) {
      print('ERROR: REST API failed for all items by date: $e');
      return <Map<String, dynamic>>[];
    }
  }

  // Helper function to get all items sorted by price
  Future<List<Map<String, dynamic>>> _getAllItemsByPrice(String userId) async {
    print('DEBUG: _getAllItemsByPrice called - using REST API as primary method');
    try {
      // Use REST API as primary method
      return await _getAllItemsViaRestApi(userId, sortByDate: false);
    } catch (e) {
      print('ERROR: REST API failed for all items by price: $e');
      return <Map<String, dynamic>>[];
    }
  }

  // Helper function to get all items via REST API with sorting
  Future<List<Map<String, dynamic>>> _getAllItemsViaRestApi(String userId, {required bool sortByDate}) async {
    try {
      print('DEBUG: _getAllItemsViaRestApi called, sortByDate: $sortByDate');
      
      // Use existing shared cache data if available
      final cacheData = await _getSharedDataCache(userId);
      print('DEBUG: Retrieved cache data: ${cacheData.keys}');
      
      final cachedItems = cacheData['allItems'] as List<Map<String, dynamic>>? ?? [];
      print('DEBUG: Cached items count: ${cachedItems.length}');
      
      if (cachedItems.isEmpty) {
        print('DEBUG: No cached items found');
        return [];
      }
      
      // Sort the cached items based on the requested sort order
      final sortedItems = List<Map<String, dynamic>>.from(cachedItems);
      if (sortByDate) {
        // Sort by date (most recent first)
        sortedItems.sort((a, b) {
          final aTime = _parseCreatedAt(a['createdAt']).millisecondsSinceEpoch;
          final bTime = _parseCreatedAt(b['createdAt']).millisecondsSinceEpoch;
          return bTime.compareTo(aTime);
        });
        print('DEBUG: Sorted ${sortedItems.length} items by date');
      } else {
        // Sort by price (highest to lowest)
        sortedItems.sort((a, b) {
          final aPrice = (a['price'] ?? 0).toDouble();
          final bPrice = (b['price'] ?? 0).toDouble();
          return bPrice.compareTo(aPrice);
        });
        print('DEBUG: Sorted ${sortedItems.length} items by price');
      }
      
      print('DEBUG: Returning ${sortedItems.length} items from shared cache, sorted by ${sortByDate ? 'date' : 'price'}');
      
      // Debug: print first few items
      for (int i = 0; i < sortedItems.length && i < 3; i++) {
        final item = sortedItems[i];
        print('DEBUG: Item $i - title: ${item['title']}, price: ${item['price']}, collection: ${item['collectionName']}');
      }
      
      return sortedItems;
    } catch (e) {
      print('DEBUG: Error in _getAllItemsViaRestApi: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizationProvider = Provider.of<LocalizationProvider>(context);
    
    return Scaffold(
      appBar: AppBar(title: Text(localizationProvider.getText('home'))),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // REST API indicator banner
            if (_isUsingRestApi)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Data loaded via REST API (bypassing Google Play Services)',
                        style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Top cards row
            Row(
              children: [
                Expanded(
                  child: StreamBuilder<int>(
                    stream: _getTotalItemsStream(),
                    builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Card(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(child: CircularProgressIndicator()),
                              ),
                            );
                          }
                          
                          // Show offline indicator if there's an error
                          if (snapshot.hasError) {
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.cloud_off, color: Colors.orange, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          localizationProvider.getText('total_items'),
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      "0",
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      "Offline",
                                      style: TextStyle(fontSize: 12, color: Colors.orange),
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    localizationProvider.getText('total_items'),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "${snapshot.data ?? 0}",
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: TextButton(
                                      onPressed: _showAllItemsByDate,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        minimumSize: Size.zero,
                                      ),
                                      child: Text(
                                        localizationProvider.getText('see_details'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: StreamBuilder<double>(
                    stream: _getTotalValueStream(),
                    builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Card(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(child: CircularProgressIndicator()),
                              ),
                            );
                          }
                          
                          // Show offline indicator if there's an error
                          if (snapshot.hasError) {
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.cloud_off, color: Colors.orange, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          localizationProvider.getText('total_value'),
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      "\$0.00",
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      "Offline",
                                      style: TextStyle(fontSize: 12, color: Colors.orange),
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    localizationProvider.getText('total_value'),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    "\$${(snapshot.data ?? 0.0).toStringAsFixed(2)}",
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: TextButton(
                                      onPressed: _showAllItemsByPrice,
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        minimumSize: Size.zero,
                                      ),
                                      child: Text(
                                        localizationProvider.getText('see_details'),
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Recent items section
            Expanded(
              child: _userId != null
                  ? StreamBuilder<List<Map<String, dynamic>>>(
                      key: ValueKey('recent_items_${_userId}_$_refreshCounter'),
                      stream: _getRecentUserItemsStream(),
                      builder: (context, snapshot) {
                        print('DEBUG: Recent items StreamBuilder - connectionState: ${snapshot.connectionState}, hasData: ${snapshot.hasData}, dataLength: ${snapshot.data?.length}');
                        
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Card(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          );
                        }
                        
                        if (!snapshot.hasData || snapshot.data!.isEmpty) {
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    snapshot.hasError ? Icons.cloud_off : Icons.inventory_2_outlined,
                                    size: 64,
                                    color: snapshot.hasError ? Colors.orange : Colors.grey[400],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    snapshot.hasError 
                                        ? "Working Offline"
                                        : localizationProvider.getText('no_collections'),
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: snapshot.hasError ? Colors.orange : Colors.grey[600],
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    snapshot.hasError
                                        ? "Check your internet connection"
                                        : localizationProvider.getText('create_first_collection'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[500],
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        
                        final docs = snapshot.data!;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.schedule,
                                      size: 20,
                                      color: Theme.of(context).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      localizationProvider.getText('recently_added'),
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                    ),
                                    const Spacer(),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Expanded(
                                  child: ListView.builder(
                                    itemCount: docs.length,
                                    itemBuilder: (context, index) {
                                      final data = docs[index];
                                      return ListTile(
                                        leading: _buildSafeImage(data['imageUrl'], width: 40, height: 40),
                                        title: Text(data['title'] ?? "Unnamed"),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text("Collection: ${data['collectionName']}"),
                                            Text(
                                              "Added ${_formatDate(_parseCreatedAt(data['createdAt']))}",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                        trailing: Text(
                                          "\$${data['price'] ?? 0}",
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        isThreeLine: true,
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  : Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.login,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              localizationProvider.getText('please_sign_in'),
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        return "${difference.inMinutes}m ago";
      }
      return "${difference.inHours}h ago";
    } else if (difference.inDays == 1) {
      return "Yesterday";
    } else if (difference.inDays < 7) {
      return "${difference.inDays}d ago";
    } else {
      return "${date.day}/${date.month}/${date.year}";
    }
  }

  // Helper to parse createdAt field (can be Timestamp or String from REST API)
  DateTime _parseCreatedAt(dynamic createdAt) {
    if (createdAt is Timestamp) {
      return createdAt.toDate();
    } else if (createdAt is String) {
      try {
        return DateTime.parse(createdAt);
      } catch (e) {
        print('DEBUG: Failed to parse timestamp string: $createdAt');
        return DateTime.now();
      }
    } else {
      print('DEBUG: Unknown createdAt type: ${createdAt.runtimeType}');
      return DateTime.now();
    }
  }
}
