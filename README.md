# 🏆 TreasureBox - Your Digital Collection Manager

A modern, elegant Flutter PWA for managing your precious collections with style and ease.

## ✨ Features

### 🔐 **Secure Authentication**
- Firebase Authentication integration
- Email/password registration and login
- Google Sign-In support
- Secure user session management

### 📚 **Collection Management**
- Create and organize multiple collections
- Beautiful, intuitive collection browsing
- Real-time updates across devices
- Elegant card-based UI design

### 🎯 **Item Management**
- Add items with detailed information (title, description, price, condition)
- Image URL support for visual catalogs
- Condition tracking (Mint, Near Mint, Excellent, Very Good, Good, Fair)
- Easy editing and deletion of items

### 🎨 **Modern UI/UX**
- Clean, professional Material Design
- Responsive layout that works on all devices
- Smooth animations and transitions
- Dark/light theme support
- Intuitive navigation

### 🌐 **Progressive Web App (PWA)**
- Works in any modern web browser
- Install on desktop or mobile devices
- Offline-capable architecture
- Fast loading and smooth performance

### ☁️ **Cloud-Powered**
- Firebase Firestore real-time database
- Automatic data synchronization
- Secure cloud storage
- Cross-device accessibility

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (3.8.0 or higher)
- Dart SDK
- Firebase project setup
- Web browser (Chrome, Firefox, Safari, Edge)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/jmramos123/TreasureBox.git
   cd treasurebox
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase**
   - Add your `firebase_options.dart` file
   - Ensure Firestore and Authentication are enabled

4. **Run the application**
   ```bash
   flutter run -d web-server --web-port 3000
   ```

5. **Access your app**
   - Open http://localhost:3000 in your browser
   - Create an account or sign in
   - Start building your collections!

## 📱 Usage

### Creating Collections
1. Sign in to your account
2. Navigate to the Collections tab
3. Tap the "+" button to create a new collection
4. Give it a name and start adding items

### Managing Items
1. Select a collection
2. Tap "Add Item" to include new pieces
3. Fill in details like title, description, price, and condition
4. Add image URLs to create visual catalogs
5. Edit or delete items as needed

### PWA Installation
- **Desktop**: Look for the install icon in your browser's address bar
- **Mobile**: Use "Add to Home Screen" from your browser menu
- **Offline**: Works even without internet connection once installed

## 🛠️ Built With

- **Flutter** - Google's UI toolkit for cross-platform development
- **Firebase** - Backend-as-a-Service for authentication and database
- **Material Design** - Google's design system for beautiful UIs
- **Provider** - State management solution
- **PWA** - Progressive Web App capabilities

## 🎯 Perfect For

- 📖 Comic book collectors
- 🎮 Video game enthusiasts  
- 🎵 Vinyl record collectors
- 📚 Book lovers
- 🃏 Trading card collectors
- 🎨 Art collectors
- 💎 Any valuable collection tracking

## 🌟 Key Highlights

- **Elegant Design**: Professional, modern interface that's a pleasure to use
- **Cross-Platform**: One codebase, works everywhere - web, mobile, desktop
- **Real-Time**: See your updates instantly across all devices
- **Secure**: Enterprise-grade Firebase security
- **Fast**: Optimized performance with smooth animations
- **Intuitive**: Easy to learn, powerful to use

## 📊 Technical Architecture

- **Frontend**: Flutter web with responsive design
- **Backend**: Firebase Firestore NoSQL database
- **Authentication**: Firebase Auth with multiple providers
- **State Management**: Provider pattern for reactive UI
- **Deployment**: PWA-ready for easy distribution

## 🔮 Future Enhancements

- Barcode scanning for automatic item entry
- Image upload and storage
- Collection sharing and social features
- Advanced search and filtering
- Export capabilities (PDF, CSV)
- Mobile apps for iOS and Android

---

**TreasureBox** - Where your collections come to life! 🎉

*Built with ❤️ using Flutter and Firebase*
