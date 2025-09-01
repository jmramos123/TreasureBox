import 'package:flutter/foundation.dart';

/// A simple global state manager for refreshing data across views
class DataRefreshNotifier extends ChangeNotifier {
  static final DataRefreshNotifier _instance = DataRefreshNotifier._internal();
  
  factory DataRefreshNotifier() {
    return _instance;
  }
  
  DataRefreshNotifier._internal();
  
  /// Call this method when data is updated (items added, edited, deleted)
  void notifyDataChanged() {
    notifyListeners();
  }
}
