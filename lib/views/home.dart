import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String? get _userId {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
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
    if (userId == null) return Stream.value(0);
    
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('collections')
        .snapshots()
        .asyncMap((collectionsSnapshot) async {
      int totalItems = 0;
      for (var collection in collectionsSnapshot.docs) {
        final itemsSnap = await collection.reference.collection('items').get();
        totalItems += itemsSnap.size;
      }
      return totalItems;
    });
  }

  // Stream for total value that updates in real-time
  Stream<double> _getTotalValueStream() {
    final userId = _userId;
    if (userId == null) return Stream.value(0.0);
    
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('collections')
        .snapshots()
        .asyncMap((collectionsSnapshot) async {
      double totalValue = 0.0;
      for (var collection in collectionsSnapshot.docs) {
        final itemsSnap = await collection.reference.collection('items').get();
        for (var item in itemsSnap.docs) {
          totalValue += (item['price'] ?? 0).toDouble();
        }
      }
      return totalValue;
    });
  }

  // Stream for recent items that updates automatically
  Stream<List<Map<String, dynamic>>> _getRecentUserItemsStream() {
    final userId = _userId;
    if (userId == null) return Stream.value([]);
    
    return Stream.periodic(const Duration(seconds: 3)).asyncMap((_) async {
      try {
        final collectionsSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('collections')
            .get();

        List<Map<String, dynamic>> allItems = [];

        for (var collectionDoc in collectionsSnapshot.docs) {
          final itemsSnapshot = await collectionDoc.reference
              .collection('items')
              .orderBy('createdAt', descending: true)
              .get();
          
          for (var itemDoc in itemsSnapshot.docs) {
            final itemData = itemDoc.data();
            itemData['itemId'] = itemDoc.id;
            itemData['collectionId'] = collectionDoc.id;
            itemData['collectionName'] = collectionDoc['name'];
            allItems.add(itemData);
          }
        }

        // Sort by createdAt and limit to 5 most recent
        allItems.sort((a, b) {
          final aTime = (a['createdAt'] as Timestamp).millisecondsSinceEpoch;
          final bTime = (b['createdAt'] as Timestamp).millisecondsSinceEpoch;
          return bTime.compareTo(aTime); // descending order
        });

        return allItems.take(5).toList();
      } catch (e) {
        // Return empty list if there's an error (like connectivity issues)
        return <Map<String, dynamic>>[];
      }
    });
  }

  // Function to show all items sorted by date (most recent first)
  void _showAllItemsByDate() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('all_items')),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsByDate(userId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final items = snapshot.data!;
              if (items.isEmpty) return Text(localizationProvider.getText('no_items'));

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
                      'Added: ${_formatDate((item['createdAt'] as Timestamp).toDate())}',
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
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final userId = _userId;
    if (userId == null) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('all_items')),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsByPrice(userId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final items = snapshot.data!;
              if (items.isEmpty) return Text(localizationProvider.getText('no_items'));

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
                        Text('Added: ${_formatDate((item['createdAt'] as Timestamp).toDate())}'),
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
    final collectionsSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('collections')
        .get();

    List<Map<String, dynamic>> allItems = [];

    for (var collectionDoc in collectionsSnapshot.docs) {
      final itemsSnapshot = await collectionDoc.reference.collection('items').get();
      for (var itemDoc in itemsSnapshot.docs) {
        final itemData = itemDoc.data();
        itemData['itemId'] = itemDoc.id;
        itemData['collectionId'] = collectionDoc.id;
        itemData['collectionName'] = collectionDoc['name'];
        allItems.add(itemData);
      }
    }

    // Sort by date (most recent first)
    allItems.sort((a, b) {
      final aTime = (a['createdAt'] as Timestamp).millisecondsSinceEpoch;
      final bTime = (b['createdAt'] as Timestamp).millisecondsSinceEpoch;
      return bTime.compareTo(aTime);
    });

    return allItems;
  }

  // Helper function to get all items sorted by price
  Future<List<Map<String, dynamic>>> _getAllItemsByPrice(String userId) async {
    final collectionsSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('collections')
        .get();

    List<Map<String, dynamic>> allItems = [];

    for (var collectionDoc in collectionsSnapshot.docs) {
      final itemsSnapshot = await collectionDoc.reference.collection('items').get();
      for (var itemDoc in itemsSnapshot.docs) {
        final itemData = itemDoc.data();
        itemData['itemId'] = itemDoc.id;
        itemData['collectionId'] = collectionDoc.id;
        itemData['collectionName'] = collectionDoc['name'];
        allItems.add(itemData);
      }
    }

    // Sort by price (highest to lowest)
    allItems.sort((a, b) {
      final aPrice = (a['price'] ?? 0).toDouble();
      final bPrice = (b['price'] ?? 0).toDouble();
      return bPrice.compareTo(aPrice);
    });

    return allItems;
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
                      stream: _getRecentUserItemsStream(),
                      builder: (context, snapshot) {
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
                                              "Added ${_formatDate((data['createdAt'] as Timestamp).toDate())}",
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
}
