import 'package:flutter/material.dart';

/// Full home screen with bottom nav implemented in Part 8.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blood Connect')),
      body: const Center(child: Text('Home — coming in Part 8')),
    );
  }
}
