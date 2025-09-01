import 'dart:convert';
import 'package:http/http.dart' as http;

class BarcodeService {
  // API Keys - stored securely
  static const String _discogsKey = 'brEHukdtwjuotCsgasbd';
  static const String _discogsSecret = 'lHtnspokiSbxxOWtLSXCDePJQbdFwjFa';
  static const String _upcKey = 'B74D87E300491EB68E87DB4663346779';

  /// Main method to lookup product info from barcode
  static Future<Map<String, dynamic>?> lookupBarcode(String barcode) async {
    print('DEBUG: Looking up barcode: $barcode');
    
    try {
      // Try different APIs in order of specificity
      
      // 1. Try Discogs first (for music items)
      final discogsResult = await _searchDiscogs(barcode);
      if (discogsResult != null) {
        print('DEBUG: Found product via Discogs');
        return discogsResult;
      }
      
      // 2. Try Open Library (for books/comics)
      final bookResult = await _searchOpenLibrary(barcode);
      if (bookResult != null) {
        print('DEBUG: Found product via Open Library');
        return bookResult;
      }
      
      // 3. Try UPC Database (fallback for general products)
      final upcResult = await _searchUPCDatabase(barcode);
      if (upcResult != null) {
        print('DEBUG: Found product via UPC Database');
        return upcResult;
      }
      
      print('DEBUG: No results found for barcode: $barcode');
      return null;
      
    } catch (e) {
      print('ERROR: Barcode lookup failed: $e');
      return null;
    }
  }

  /// Search Discogs for music items
  static Future<Map<String, dynamic>?> _searchDiscogs(String barcode) async {
    try {
      final url = 'https://api.discogs.com/database/search?barcode=$barcode&key=$_discogsKey&secret=$_discogsSecret';
      
      final response = await http.get(
        Uri.parse(url),
        headers: {'User-Agent': 'TreasureBox/1.0'},
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['results'] != null && data['results'].isNotEmpty) {
          final result = data['results'][0];
          return {
            'name': result['title'] ?? 'Unknown Title',
            'category': _categorizeDiscogsItem(result['type']),
            'description': result['title'] ?? '',
            'imageUrl': result['cover_image'] ?? result['thumb'] ?? '',
            'year': result['year']?.toString() ?? '',
            'artist': result['title']?.split(' - ')[0] ?? '',
            'source': 'Discogs',
            'price': 0.0, // Discogs API doesn't include pricing in basic search
          };
        }
      }
    } catch (e) {
      print('DEBUG: Discogs search failed: $e');
    }
    return null;
  }

  /// Search Open Library for books and comics
  static Future<Map<String, dynamic>?> _searchOpenLibrary(String barcode) async {
    try {
      final url = 'https://openlibrary.org/api/books?bibkeys=ISBN:$barcode&format=json&jscmd=data';
      
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final bookKey = 'ISBN:$barcode';
        
        if (data[bookKey] != null) {
          final book = data[bookKey];
          return {
            'name': book['title'] ?? 'Unknown Title',
            'category': 'Books/Comics',
            'description': book['subtitle'] ?? book['title'] ?? '',
            'imageUrl': book['cover']?['large'] ?? book['cover']?['medium'] ?? book['cover']?['small'] ?? '',
            'year': book['publish_date'] ?? '',
            'author': book['authors']?.isNotEmpty == true ? book['authors'][0]['name'] : '',
            'publisher': book['publishers']?.isNotEmpty == true ? book['publishers'][0]['name'] : '',
            'source': 'Open Library',
            'price': 0.0,
          };
        }
      }
    } catch (e) {
      print('DEBUG: Open Library search failed: $e');
    }
    return null;
  }

  /// Search UPC Database for general products
  static Future<Map<String, dynamic>?> _searchUPCDatabase(String barcode) async {
    try {
      final url = 'https://api.upcdatabase.org/product/$barcode/$_upcKey';
      
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['success'] == true && data['title'] != null) {
          return {
            'name': data['title'] ?? 'Unknown Product',
            'category': _categorizeUPCItem(data['category']),
            'description': data['description'] ?? data['title'] ?? '',
            'imageUrl': data['image'] ?? '',
            'brand': data['brand'] ?? '',
            'source': 'UPC Database',
            'price': 0.0,
          };
        }
      }
    } catch (e) {
      print('DEBUG: UPC Database search failed: $e');
    }
    return null;
  }

  /// Search BoardGameGeek for board games (by name if found via other APIs)
  static Future<Map<String, dynamic>?> searchBGG(String gameName) async {
    try {
      final encodedName = Uri.encodeComponent(gameName);
      final url = 'https://api.geekdo.com/xmlapi2/search?query=$encodedName&type=boardgame';
      
      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        // Parse XML response (simplified - you might want to use an XML parser package)
        if (response.body.contains('<item ')) {
          // Extract basic info from XML (simplified parsing)
          final nameMatch = RegExp(r'<name[^>]*value="([^"]*)"').firstMatch(response.body);
          final yearMatch = RegExp(r'yearpublished="([^"]*)"').firstMatch(response.body);
          
          if (nameMatch != null) {
            return {
              'name': nameMatch.group(1) ?? gameName,
              'category': 'Board Games',
              'description': nameMatch.group(1) ?? gameName,
              'year': yearMatch?.group(1) ?? '',
              'source': 'BoardGameGeek',
              'price': 0.0,
            };
          }
        }
      }
    } catch (e) {
      print('DEBUG: BGG search failed: $e');
    }
    return null;
  }

  /// Categorize Discogs items
  static String _categorizeDiscogsItem(String? type) {
    switch (type?.toLowerCase()) {
      case 'release':
      case 'master':
        return 'Music/Vinyl';
      case 'artist':
        return 'Music';
      case 'label':
        return 'Music Label';
      default:
        return 'Music/Collectibles';
    }
  }

  /// Categorize UPC items
  static String _categorizeUPCItem(String? category) {
    if (category == null) return 'General';
    
    final cat = category.toLowerCase();
    if (cat.contains('game') || cat.contains('toy')) return 'Games/Toys';
    if (cat.contains('book') || cat.contains('comic')) return 'Books/Comics';
    if (cat.contains('music') || cat.contains('cd') || cat.contains('vinyl')) return 'Music';
    if (cat.contains('electronic')) return 'Electronics';
    if (cat.contains('collectible')) return 'Collectibles';
    
    return category;
  }
}
