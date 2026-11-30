import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/tournaments_screen.dart';

Future<void> main() async {
  // Encender el puente nativo antes de usar Firebase
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar Firebase usando las credenciales de firebase_options.dart
  const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  const androidApiKey = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
  const iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  final appId = kIsWeb
      ? ''
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => androidAppId,
          TargetPlatform.iOS => iosAppId,
          _ => '',
        };
  final options = firebaseOptions.copyWith(
    appId: appId.isEmpty ? null : appId,
    apiKey:
        !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            androidApiKey.isNotEmpty
        ? androidApiKey
        : null,
  );
  await Firebase.initializeApp(options: options);

  final user = await FirebaseAuth.instance.authStateChanges().first;
  runApp(MyApp(hasSession: user != null));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.hasSession = false});

  final bool hasSession;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Torneos de fútbol',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF16654C)),
      ),
      home: hasSession ? const TournamentsScreen() : const LoginScreen(),
    );
  }
}
