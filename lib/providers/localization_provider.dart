import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LocalizationProvider extends ChangeNotifier {
  String _currentLanguage = 'en';

  String get currentLanguage => _currentLanguage;

  static const Map<String, Map<String, String>> _translations = {
    'en': {
      // Navigation
      'home': 'Home',
      'collections': 'Collections',
      'add_item': 'Add Item',
      'profile': 'Profile',
      
      // Home page
      'welcome_back': 'Welcome back',
      'total_collections': 'Total Collections',
      'total_items': 'Total Items',
      'total_value': 'Total Value',
      'recently_added': 'Recently Added',
      'see_details': 'See Details',
      'view_details': 'View Details',
      'no_collections': 'No collections yet',
      'create_first_collection': 'Create your first collection',
      'add_collection': 'Add Collection',
      'weekly_growth': 'Weekly Growth',
      'monthly_growth': 'Monthly Growth',
      
      // Collections page
      'my_collections': 'My Collections',
      'all_items': 'All Items',
      'no_items': 'No items in this collection',
      'edit': 'Edit',
      'delete': 'Delete',
      'edit_item': 'Edit Item',
      'delete_item': 'Delete Item',
      'are_you_sure_delete': 'Are you sure you want to delete',
      'cancel': 'Cancel',
      'save': 'Save',
      'retry': 'Retry',
      'create_collection': 'Create Collection',
      'collection_name': 'Collection Name',
      'collection_description': 'Collection Description',
      'image_url': 'Image URL',
      'collection_created': 'Collection created successfully!',
      'collection_updated': 'Collection updated successfully!',
      'collection_deleted': 'Collection deleted successfully!',
      'item_updated': 'Item updated successfully!',
      'item_deleted': 'Item deleted successfully!',
      
      // Add Item page
      'add_new_item': 'Add New Item',
      'select_collection': 'Select Collection',
      'item_title': 'Item Title',
      'item_description': 'Item Description',
      'item_price': 'Item Price',
      'item_image_url': 'Item Image URL',
      'add_item_button': 'Add Item',
      'item_added': 'Item added successfully!',
      'please_fill_required': 'Please fill in all required fields',
      'please_select_collection': 'Please select a collection',
      
      // Collections specific
      'collection_items': 'Collection Items',
      'no_items_yet': 'No items yet',
      'create_new_collection': 'Create New Collection',
      'name': 'Name',
      'description': 'Description',
      'create': 'Create',
      'unnamed': 'Unnamed',
      'collection': 'Collection',
      'price': 'Price',
      'no_collections_found': 'No collections found',
      
      // Add item specific
      'title': 'Title',
      'price_usd': 'Price (\$)',
      'condition': 'Condition',
      'please_enter_title': 'Please enter a title',
      'item_added_successfully': 'Item added successfully!',
      'error_adding_item': 'Error adding item',
      
      // Profile page
      'profile_settings': 'Profile & Settings',
      'edit_profile': 'Edit Profile',
      'account_settings': 'Account Settings',
      'privacy_security': 'Privacy & Security',
      'app_settings': 'App Settings',
      'dark_mode': 'Dark Mode',
      'language': 'Language',
      'backup_sync': 'Backup & Sync',
      'export_data': 'Export Data',
      'legal_about': 'Legal & About',
      'terms_service': 'Terms of Service',
      'privacy_policy': 'Privacy Policy',
      'about_treasurebox': 'About TreasureBox',
      'sign_out': 'Sign Out',
      'sign_out_confirm': 'Are you sure you want to sign out?',
      'please_sign_in': 'Please sign in to view items.',
      'email': 'Email',
      'password': 'Password',
      'change_password': 'Change Password',
      'current_password': 'Current Password',
      'new_password': 'New Password',
      'confirm_password': 'Confirm Password',
      'edit_name': 'Edit Name',
      'display_name': 'Display Name',
      'select_language': 'Select Language',
      'english': 'English',
      'spanish': 'Español',
      'edit_profile_picture': 'Edit Profile Picture',
      'enter_image_url': 'Enter image URL',
      'backup_info': 'Your data is automatically backed up to Firebase Cloud Firestore.',
      'export_info': 'Export your collection data as JSON',
      'export_success': 'Data exported successfully',
      'export_summary': 'Export Summary:',
      'items': 'Items',
      'json_data': 'JSON Data:',
      'close': 'Close',
      'copy_to_clipboard': 'Copy to Clipboard',
      'copied_to_clipboard': 'Copied to clipboard!',
      'google_account': 'This is a Google account. Password cannot be changed.',
    },
    'es': {
      // Navigation
      'home': 'Inicio',
      'collections': 'Colecciones',
      'add_item': 'Agregar Artículo',
      'profile': 'Perfil',
      
      // Home page
      'welcome_back': 'Bienvenido de vuelta',
      'total_collections': 'Total de Colecciones',
      'total_items': 'Total de Artículos',
      'total_value': 'Valor Total',
      'recently_added': 'Agregados Recientemente',
      'see_details': 'Ver Detalles',
      'view_details': 'Ver Detalles',
      'no_collections': 'Aún no hay colecciones',
      'create_first_collection': 'Crea tu primera colección',
      'add_collection': 'Agregar Colección',
      'weekly_growth': 'Crecimiento Semanal',
      'monthly_growth': 'Crecimiento Mensual',
      
      // Collections page
      'my_collections': 'Mis Colecciones',
      'all_items': 'Todos los Artículos',
      'no_items': 'No hay artículos en esta colección',
      'edit': 'Editar',
      'delete': 'Eliminar',
      'edit_item': 'Editar Artículo',
      'delete_item': 'Eliminar Artículo',
      'are_you_sure_delete': '¿Estás seguro de que quieres eliminar',
      'cancel': 'Cancelar',
      'save': 'Guardar',
      'retry': 'Reintentar',
      'create_collection': 'Crear Colección',
      'collection_name': 'Nombre de la Colección',
      'collection_description': 'Descripción de la Colección',
      'image_url': 'URL de Imagen',
      'collection_created': '¡Colección creada exitosamente!',
      'collection_updated': '¡Colección actualizada exitosamente!',
      'collection_deleted': '¡Colección eliminada exitosamente!',
      'item_updated': '¡Artículo actualizado exitosamente!',
      'item_deleted': '¡Artículo eliminado exitosamente!',
      
      // Add Item page
      'add_new_item': 'Agregar Nuevo Artículo',
      'select_collection': 'Seleccionar Colección',
      'item_title': 'Título del Artículo',
      'item_description': 'Descripción del Artículo',
      'item_price': 'Precio del Artículo',
      'item_image_url': 'URL de Imagen del Artículo',
      'add_item_button': 'Agregar Artículo',
      'item_added': '¡Artículo agregado exitosamente!',
      'please_fill_required': 'Por favor completa todos los campos requeridos',
      'please_select_collection': 'Por favor selecciona una colección',
      
      // Collections specific
      'collection_items': 'Artículos de la Colección',
      'no_items_yet': 'Aún no hay artículos',
      'create_new_collection': 'Crear Nueva Colección',
      'name': 'Nombre',
      'description': 'Descripción',
      'create': 'Crear',
      'unnamed': 'Sin nombre',
      'collection': 'Colección',
      'price': 'Precio',
      'no_collections_found': 'No se encontraron colecciones',
      
      // Add item specific
      'title': 'Título',
      'price_usd': 'Precio (\$)',
      'condition': 'Condición',
      'please_enter_title': 'Por favor ingresa un título',
      'item_added_successfully': '¡Artículo agregado exitosamente!',
      'error_adding_item': 'Error al agregar artículo',
      
      // Profile page
      'profile_settings': 'Perfil y Configuración',
      'edit_profile': 'Editar Perfil',
      'account_settings': 'Configuración de Cuenta',
      'privacy_security': 'Privacidad y Seguridad',
      'app_settings': 'Configuración de la App',
      'dark_mode': 'Modo Oscuro',
      'language': 'Idioma',
      'backup_sync': 'Respaldo y Sincronización',
      'export_data': 'Exportar Datos',
      'legal_about': 'Legal y Acerca de',
      'terms_service': 'Términos de Servicio',
      'privacy_policy': 'Política de Privacidad',
      'about_treasurebox': 'Acerca de TreasureBox',
      'sign_out': 'Cerrar Sesión',
      'sign_out_confirm': '¿Estás seguro de que quieres cerrar sesión?',
      'please_sign_in': 'Por favor inicia sesión para ver los artículos.',
      'email': 'Correo',
      'password': 'Contraseña',
      'change_password': 'Cambiar Contraseña',
      'current_password': 'Contraseña Actual',
      'new_password': 'Nueva Contraseña',
      'confirm_password': 'Confirmar Contraseña',
      'edit_name': 'Editar Nombre',
      'display_name': 'Nombre para Mostrar',
      'select_language': 'Seleccionar Idioma',
      'english': 'English',
      'spanish': 'Español',
      'edit_profile_picture': 'Editar Foto de Perfil',
      'enter_image_url': 'Ingresa la URL de la imagen',
      'backup_info': 'Tus datos se respaldan automáticamente en Firebase Cloud Firestore.',
      'export_info': 'Exporta los datos de tu colección como JSON',
      'export_success': 'Datos exportados exitosamente',
      'export_summary': 'Resumen de Exportación:',
      'items': 'Artículos',
      'json_data': 'Datos JSON:',
      'close': 'Cerrar',
      'copy_to_clipboard': 'Copiar al Portapapeles',
      'copied_to_clipboard': '¡Copiado al portapapeles!',
      'google_account': 'Esta es una cuenta de Google. La contraseña no se puede cambiar.',
    },
  };

  String getText(String key) {
    return _translations[_currentLanguage]?[key] ?? 
           _translations['en']?[key] ?? 
           key;
  }

  Future<void> loadLanguagePreference() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        
        if (doc.exists && doc.data()?['language'] != null) {
          _currentLanguage = doc.data()!['language'];
        } else {
          // Set default language based on device locale
          final deviceLocale = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
          _currentLanguage = (deviceLocale == 'es') ? 'es' : 'en';
          // Save the default language to Firestore
          await saveLanguagePreference(_currentLanguage);
        }
        notifyListeners();
      } catch (e) {
        // If there's an error, default to English
        _currentLanguage = 'en';
        notifyListeners();
      }
    }
  }

  Future<void> setLanguage(String language) async {
    if (_currentLanguage != language) {
      _currentLanguage = language;
      notifyListeners();
      await saveLanguagePreference(language);
    }
  }

  Future<void> saveLanguagePreference(String language) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'language': language});
      } catch (e) {
        // Handle error silently - language preference is not critical
      }
    }
  }
}
