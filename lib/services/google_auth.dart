import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleAuth {
  static const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static Future<void>? _initialization;

  static bool get _native =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static bool get isSupported => kIsWeb || _native;

  static Future<bool> signIn() async {
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      await auth.signInWithPopup(GoogleAuthProvider());
      return true;
    }

    await _initializeNative();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) {
        throw FirebaseAuthException(code: 'missing-google-id-token');
      }
      await auth.signInWithCredential(
        GoogleAuthProvider.credential(idToken: token),
      );
      return true;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
  }

  static Future<void> signOut() async {
    final auth = FirebaseAuth.instance;
    final linkedToGoogle =
        auth.currentUser?.providerData.any(
          (provider) => provider.providerId == 'google.com',
        ) ??
        false;
    await auth.signOut();
    if (_native && linkedToGoogle) {
      try {
        await _initializeNative();
        await GoogleSignIn.instance.signOut();
      } on Exception catch (error) {
        debugPrint(
          'No se pudo limpiar la sesión local de Google: ${error.runtimeType}',
        );
      }
    }
  }

  static Future<void> _initializeNative() async {
    try {
      await (_initialization ??= GoogleSignIn.instance.initialize(
        serverClientId: _webClientId.isEmpty ? null : _webClientId,
        clientId:
            defaultTargetPlatform == TargetPlatform.iOS &&
                _iosClientId.isNotEmpty
            ? _iosClientId
            : null,
      ));
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }
}
