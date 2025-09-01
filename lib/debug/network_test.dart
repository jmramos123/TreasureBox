import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NetworkTestPage extends StatefulWidget {
  const NetworkTestPage({super.key});

  @override
  NetworkTestPageState createState() => NetworkTestPageState();
}

class NetworkTestPageState extends State<NetworkTestPage> {
  String _status = 'Testing...';

  @override
  void initState() {
    super.initState();
    _runTests();
  }

  Future<void> _runTests() async {
    setState(() => _status = 'Testing Firebase Auth...');
    
    try {
      // Test 1: Firebase Auth connection
      await FirebaseAuth.instance.signInAnonymously();
      setState(() => _status = 'Auth OK! Testing Firestore...');
      
      // Test 2: Firestore connection
      await FirebaseFirestore.instance
          .collection('test')
          .doc('test')
          .set({'timestamp': DateTime.now()});
      
      setState(() => _status = 'SUCCESS! Firebase is working on this device!');
    } catch (e) {
      setState(() => _status = 'FAILED: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Network Test')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _status,
                style: const TextStyle(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _runTests,
                child: const Text('Run Test Again'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
