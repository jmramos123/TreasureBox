import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/localization_provider.dart';

class CollectionsView extends StatefulWidget {
  const CollectionsView({super.key});

  @override
  State<CollectionsView> createState() => _CollectionsViewState();
}

class _CollectionsViewState extends State<CollectionsView> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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

  String? get _userId {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return authProvider.user?.uid;
  }

  void _showCreateCollectionDialog() {
    final localizationProvider = Provider.of<LocalizationProvider>(context, listen: false);
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    final imageUrlController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(localizationProvider.getText('create_new_collection')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: InputDecoration(labelText: localizationProvider.getText('name'))),
            TextField(controller: descriptionController, decoration: InputDecoration(labelText: localizationProvider.getText('description'))),
            TextField(controller: imageUrlController, decoration: InputDecoration(labelText: localizationProvider.getText('image_url'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(localizationProvider.getText('cancel'))),
          ElevatedButton(
            onPressed: () async {
              final userId = _userId;
              if (userId == null) return;

              await _firestore
                  .collection('users')
                  .doc(userId)
                  .collection('collections')
                  .add({
                'name': nameController.text,
                'description': descriptionController.text,
                'imageUrl': imageUrlController.text.trim().isEmpty ? null : imageUrlController.text.trim(),
                'createdAt': Timestamp.now(),
              });

              if (!mounted) return;
              Navigator.pop(context); // <-- safe after mounted check
            },
            child: Text(localizationProvider.getText('create')),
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
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _firestore
                .collection('users')
                .doc(userId)
                .collection('collections')
                .doc(collectionId)
                .collection('items')
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final items = snapshot.data!.docs;
              if (items.isEmpty) return Text(localizationProvider.getText('no_items_yet'));

              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index].data();
                  final itemId = items[index].id;
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl'], width: 40, height: 40),
                    title: Text(item['title'] ?? localizationProvider.getText('unnamed')),
                    subtitle: Text('${localizationProvider.getText('price')}: \$${item['price'] ?? '0'}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () => _editItem(collectionId, itemId, item),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem(collectionId, itemId, item['title'] ?? localizationProvider.getText('unnamed')),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(localizationProvider.getText('close')))],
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
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _getAllItemsForUser(userId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const CircularProgressIndicator();
              final items = snapshot.data!;
              if (items.isEmpty) return Text(localizationProvider.getText('no_items_yet'));

              return ListView.builder(
                shrinkWrap: true,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: _buildSafeImage(item['imageUrl'], width: 40, height: 40),
                    title: Text(item['title'] ?? localizationProvider.getText('unnamed')),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${localizationProvider.getText('collection')}: ${item['collectionName']}'),
                        Text('${localizationProvider.getText('price')}: \$${item['price'] ?? '0'}'),
                      ],
                    ),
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

  // Add this helper method in your state class
  Future<List<Map<String, dynamic>>> _getAllItemsForUser(String userId) async {
    final collectionsSnapshot = await _firestore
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

    return allItems;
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
      appBar: AppBar(title: Text(localizationProvider.getText('collections'))),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _firestore
            .collection('users')
            .doc(userId)
            .collection('collections')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final collections = snapshot.data!.docs;

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 3 / 2,
            ),
            itemCount: collections.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  child: InkWell(
                    onTap: _showCreateCollectionDialog,
                    borderRadius: BorderRadius.circular(16),
                    child: const Center(child: Icon(Icons.add, size: 48)),
                  ),
                );
              } else if (index == 1) {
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
                final collection = collections[index - 2].data();
                return Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  child: InkWell(
                    onTap: () => _showCollectionItems(collections[index - 2].id),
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
        },
      ),
    );
  }

  // Edit item method
  void _editItem(String collectionId, String itemId, Map<String, dynamic> currentData) {
    final titleController = TextEditingController(text: currentData['title']);
    final descriptionController = TextEditingController(text: currentData['description']);
    final priceController = TextEditingController(text: currentData['price']?.toString() ?? '');
    final imageUrlController = TextEditingController(text: currentData['imageUrl'] ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: descriptionController, decoration: const InputDecoration(labelText: 'Description')),
              TextField(controller: priceController, decoration: const InputDecoration(labelText: 'Price'), keyboardType: TextInputType.number),
              TextField(controller: imageUrlController, decoration: const InputDecoration(labelText: 'Image URL')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final userId = _userId;
              if (userId == null) return;

              await _firestore
                  .collection('users')
                  .doc(userId)
                  .collection('collections')
                  .doc(collectionId)
                  .collection('items')
                  .doc(itemId)
                  .update({
                'title': titleController.text,
                'description': descriptionController.text,
                'price': double.tryParse(priceController.text) ?? 0.0,
                'imageUrl': imageUrlController.text.trim().isEmpty ? null : imageUrlController.text.trim(),
                'updatedAt': Timestamp.now(),
              });

              if (!mounted) return;
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // Delete item method
  void _deleteItem(String collectionId, String itemId, String itemTitle) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Item'),
        content: Text('Are you sure you want to delete "$itemTitle"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final userId = _userId;
              if (userId == null) return;

              await _firestore
                  .collection('users')
                  .doc(userId)
                  .collection('collections')
                  .doc(collectionId)
                  .collection('items')
                  .doc(itemId)
                  .delete();

              if (!mounted) return;
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
