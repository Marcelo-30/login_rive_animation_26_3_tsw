import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'x_browser.dart' if (dart.library.js_interop) 'x_browser_web.dart';

class XAuth {
  static const _browserOverride = String.fromEnvironment('X_AUTH_BROWSER_URL');
  static const _attemptDuration = Duration(minutes: 5);

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get isSupported => kIsWeb || _isAndroid;

  static Future<String?> requestToken(Completer<void> cancellation) async {
    final random = Random.secure();
    final verifier = _encode(List.generate(32, (_) => random.nextInt(256)));
    final challenge = _encode(sha256.convert(ascii.encode(verifier)).bytes);
    final api = Uri.parse(ApiConfig.baseUrl);
    final browser = _browserBase(api);
    final start = _endpoint(
      browser,
      'start',
    ).replace(queryParameters: {'challenge': challenge});
    final closeBrowser = await openXBrowser(start);
    if (closeBrowser == null) {
      throw const XSignInException(
        'No se pudo abrir X. Permite las ventanas emergentes o revisa tu navegador.',
      );
    }

    final client = http.Client();
    final timer = Stopwatch()..start();
    Completer<void>? resume;
    final lifecycle = _isAndroid
        ? AppLifecycleListener(
            onResume: () {
              resume?.complete();
              resume = null;
            },
          )
        : null;

    Future<void> waitForApp() async {
      while (lifecycle != null &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed &&
          !cancellation.isCompleted &&
          timer.elapsed < _attemptDuration) {
        final nextResume = resume ??= Completer<void>();
        await Future.any<void>([nextResume.future, cancellation.future])
            .timeout(_attemptDuration - timer.elapsed, onTimeout: () {});
      }
    }

    try {
      while (!cancellation.isCompleted && timer.elapsed < _attemptDuration) {
        await waitForApp();
        if (cancellation.isCompleted || timer.elapsed >= _attemptDuration) {
          break;
        }
        final response = await Future.any<http.Response?>([
          client
              .post(
                _endpoint(api, 'result'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({'verifier': verifier}),
              )
              .timeout(const Duration(seconds: 8)),
          cancellation.future.then((_) => null),
        ]);
        if (response == null || cancellation.isCompleted) return null;

        switch (response.statusCode) {
          case 200:
            final data = jsonDecode(response.body);
            final token = data is Map ? data['token'] : null;
            if (token is String && token.isNotEmpty) {
              await waitForApp();
              if (cancellation.isCompleted) return null;
              if (timer.elapsed >= _attemptDuration) break;
              if (kDebugMode) debugPrint('X sign-in: Firebase token received.');
              return token;
            }
            throw const XSignInException('Firebase no devolvió una sesión.');
          case 202:
            await Future.any<void>([
              Future<void>.delayed(const Duration(seconds: 2)),
              cancellation.future,
            ]);
          case 204:
            return null;
          case 410:
            throw const XSignInException(
              'El intento expiró. Vuelve a iniciar sesión con X.',
            );
          case 503:
            throw const XSignInException(
              'Configura las credenciales de X y Firebase en el servidor.',
            );
          default:
            throw const XSignInException(
              'El servidor no pudo verificar tu cuenta de X. Inténtalo de nuevo.',
            );
        }
      }
      if (cancellation.isCompleted) return null;
      throw const XSignInException(
        'El intento expiró. Vuelve a iniciar sesión con X.',
      );
    } on TimeoutException {
      throw const XSignInException(
        'El servidor tardó en responder. Revisa tu conexión e inténtalo de nuevo.',
      );
    } on http.ClientException {
      throw const XSignInException(
        'No se pudo conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.',
      );
    } finally {
      lifecycle?.dispose();
      client.close();
      closeBrowser();
    }
  }

  static Uri _browserBase(Uri api) {
    if (_browserOverride.isNotEmpty) return Uri.parse(_browserOverride);
    // El navegador y el callback deben usar el mismo host para la cookie de X.
    final androidDebug = kDebugMode && _isAndroid;
    if (api.scheme == 'http' &&
        (androidDebug || api.host == 'localhost' || api.host == '10.0.2.2')) {
      return api.replace(host: '127.0.0.1');
    }
    return api;
  }

  static Uri _endpoint(Uri base, String action) => base.replace(
    path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}/auth/x/$action',
  );

  static String _encode(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');
}

class XSignInException implements Exception {
  const XSignInException(this.message);

  final String message;
}
