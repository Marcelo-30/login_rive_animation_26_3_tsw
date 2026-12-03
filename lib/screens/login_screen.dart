import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart' hide Image;
import 'package:firebase_auth/firebase_auth.dart';

import '../services/google_auth.dart';
import '../services/x_auth.dart';
import 'tournaments_screen.dart';
import 'signup_screen.dart';
import 'password_reset_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Mostrar u ocultar la contraseña.
  bool _isObscure = true;

  // Controlador de la animación.
  StateMachineController? _controller;

  // Inputs de Rive.
  SMIBool? _isChecking;
  SMIBool? _isHandsUp;
  SMITrigger? _trigSuccess;
  SMITrigger? _trigFail;
  SMINumber? _numLook;

  // Temporizador para detener la mirada al dejar de escribir.
  Timer? _typingDebounce;

  // Control del foco.
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  // Controladores de texto.
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool _isLoading = false;
  bool _celebrating = false;
  Completer<void>? _cancelX;

  @override
  void initState() {
    super.initState();

    _emailFocusNode.addListener(() {
      if (_emailFocusNode.hasFocus) {
        _isHandsUp?.change(false);
        _numLook?.value = 50.0;
      } else {
        _typingDebounce?.cancel();
        _isChecking?.change(false);
      }
    });

    _passwordFocusNode.addListener(() {
      if (_passwordFocusNode.hasFocus) {
        _typingDebounce?.cancel();
        _isChecking?.change(false);
      }

      _isHandsUp?.change(_passwordFocusNode.hasFocus);
    });
  }

  // Vincular los inputs del archivo Rive.
  void _onRiveInit(Artboard artboard) {
    final controller = StateMachineController.fromArtboard(
      artboard,
      'Login Machine',
    );

    if (controller == null) {
      debugPrint('No se encontró la máquina "Login Machine".');
      return;
    }

    _controller = controller;
    artboard.addController(controller);

    _isChecking = controller.findSMI<SMIBool>('isChecking');
    _isHandsUp = controller.findSMI<SMIBool>('isHandsUp');
    _trigSuccess = controller.findSMI<SMITrigger>('trigSuccess');
    _trigFail = controller.findSMI<SMITrigger>('trigFail');
    _numLook = controller.findSMI<SMINumber>('numLook');

    if (_trigSuccess == null) {
      debugPrint('No se encontró el trigger "trigSuccess".');

      for (final input in controller.inputs) {
        debugPrint('Input disponible: ${input.name}');
      }
    }
  }

  Future<void> _onLogin() async {
    if (_isLoading) return;
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      _clearBearFocus();
      _showFailure('Escribe tu correo y contraseña.');
      return;
    }
    await _authenticate(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return false;
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );
      return true;
    }, 'Credenciales inválidas');
  }

  void _clearBearFocus() {
    FocusScope.of(context).unfocus();
    _typingDebounce?.cancel();
    _isChecking?.change(false);
    _isHandsUp?.change(false);
    _numLook?.value = 50.0;
  }

  Future<void> _authenticate(
    Future<bool> Function() signIn,
    String message, {
    String? Function(String code)? messageForCode,
  }) async {
    if (_isLoading) return;
    _clearBearFocus();
    setState(() => _isLoading = true);
    try {
      if (!await signIn() || !mounted) return;
      setState(() => _celebrating = true);
      _trigSuccess?.fire();
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const TournamentsScreen()),
      );
    } on XSignInException catch (error) {
      if (mounted) _showFailure(error.message);
    } on FirebaseAuthException catch (error) {
      if (mounted &&
          error.code != 'popup-closed-by-user' &&
          error.code != 'cancelled-popup-request') {
        _showFailure(messageForCode?.call(error.code) ?? message);
      }
    } on Exception {
      if (mounted) _showFailure(message);
    } finally {
      if (mounted && !_celebrating) setState(() => _isLoading = false);
    }
  }

  Future<bool> _signInWithX() async {
    final cancellation = Completer<void>();
    _cancelX = cancellation;
    final String? token;
    try {
      token = await XAuth.requestToken(cancellation);
    } finally {
      if (mounted) setState(() => _cancelX = null);
    }
    if (!mounted || cancellation.isCompleted || token == null) return false;
    try {
      final result = await FirebaseAuth.instance.signInWithCustomToken(token);
      return result.user != null;
    } on FirebaseAuthException catch (error) {
      if (kDebugMode) debugPrint('X sign-in: Firebase error ${error.code}.');
      rethrow;
    }
  }

  void _cancelXSignIn() {
    final cancellation = _cancelX;
    if (cancellation != null && !cancellation.isCompleted) {
      cancellation.complete();
    }
  }

  void _showFailure(String message) {
    _trigFail?.fire();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Seguir con la mirada el texto del correo.
  void _onEmailChanged(String value) {
    _typingDebounce?.cancel();

    _isHandsUp?.change(false);
    _isChecking?.change(true);

    final look = (value.length / 80.0 * 100).clamp(0.0, 100.0).toDouble();

    _numLook?.value = look;

    _typingDebounce = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;

      _isChecking?.change(false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final colors = Theme.of(context).colorScheme;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFF788B81)),
    );
    final focusedBorder = fieldBorder.copyWith(
      borderSide: BorderSide(color: colors.primary, width: 2),
    );
    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
    );
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w700);
    final socialButtonStyle = OutlinedButton.styleFrom(
      foregroundColor: colors.primary,
      side: const BorderSide(color: Color(0xFFD5E3DA)),
      shape: buttonShape,
      textStyle: buttonText,
    );
    final supportsX = XAuth.isSupported;
    final waitingForX = _cancelX != null;
    final cardHeight = supportsX ? 622.0 : 560.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF2ED),
      body: SingleChildScrollView(
        child: SafeArea(
          child: Container(
            margin: EdgeInsets.symmetric(
              horizontal: size.width > 464 ? (size.width - 432) / 2 : 16,
              vertical: size.height > cardHeight + 32
                  ? (size.height - cardHeight) / 2
                  : 16,
            ),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFDCE8DF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x10214636),
                  blurRadius: 28,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: size.width,
                  height: 168,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F7F3),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: RiveAnimation.asset(
                    'assets/login-bear-animation.riv',
                    onInit: _onRiveInit,
                  ),
                ),
                const SizedBox(height: 18),

                // Email.
                TextField(
                  controller: emailCtrl,
                  focusNode: _emailFocusNode,
                  onChanged: _onEmailChanged,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) {
                    _passwordFocusNode.requestFocus();
                  },
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: const Icon(Icons.mail_outline),
                    filled: true,
                    fillColor: const Color(0xFFF5F8F6),
                    border: fieldBorder,
                    enabledBorder: fieldBorder,
                    focusedBorder: focusedBorder,
                  ),
                ),
                const SizedBox(height: 12),

                // Password.
                TextField(
                  controller: passCtrl,
                  focusNode: _passwordFocusNode,
                  onChanged: (_) {
                    _typingDebounce?.cancel();
                    _isChecking?.change(false);
                    _isHandsUp?.change(true);
                  },
                  obscureText: _isObscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _onLogin(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    filled: true,
                    fillColor: const Color(0xFFF5F8F6),
                    border: fieldBorder,
                    enabledBorder: fieldBorder,
                    focusedBorder: focusedBorder,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isObscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _isObscure = !_isObscure;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 4),

                SizedBox(
                  width: size.width,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerRight,
                      foregroundColor: colors.primary,
                      textStyle: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: _isLoading
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            builder: (_) => PasswordResetDialog(
                              initialEmail: emailCtrl.text.trim(),
                            ),
                          ),
                    child: const Text(
                      'Forgot password?',
                      textAlign: TextAlign.right,
                    ),
                  ),
                ),
                const SizedBox(height: 6),

                MaterialButton(
                  minWidth: size.width,
                  height: 50,
                  color: colors.primary,
                  disabledColor: colors.primary.withValues(alpha: 0.65),
                  elevation: 0,
                  highlightElevation: 0,
                  shape: buttonShape,
                  onPressed: _isLoading ? null : _onLogin,
                  child: _isLoading && !_celebrating
                      ? SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            color: colors.onPrimary,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          'Login',
                          style: buttonText.copyWith(color: colors.onPrimary),
                        ),
                ),
                if (GoogleAuth.isSupported) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: size.width,
                    height: 50,
                    child: OutlinedButton(
                      style: socialButtonStyle,
                      onPressed: _isLoading
                          ? null
                          : () => _authenticate(
                              GoogleAuth.signIn,
                              'No se pudo iniciar sesión con Google. Inténtalo de nuevo.',
                            ),
                      child: const Text('Continuar con Google'),
                    ),
                  ),
                ],
                if (supportsX) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: size.width,
                    height: 50,
                    child: OutlinedButton.icon(
                      style: socialButtonStyle,
                      onPressed: waitingForX
                          ? _cancelXSignIn
                          : _isLoading
                          ? null
                          : () => _authenticate(
                              _signInWithX,
                              'No se pudo iniciar sesión con X. Inténtalo de nuevo.',
                              messageForCode: (code) => switch (code) {
                                'network-request-failed' => 'No se pudo conectar con Firebase. Revisa tu conexión.',
                                'custom-token-mismatch' => 'Flutter y el servidor deben usar el mismo proyecto Firebase.',
                                'invalid-custom-token' => 'Firebase rechazó el token. Vuelve a iniciar sesión con X.',
                                'app-not-authorized' || 'invalid-api-key' => 'Revisa el registro y la clave de Firebase para Android.',
                                _ =>
                                  'Firebase no pudo abrir la sesión ($code).',
                              },
                            ),
                      icon: Image.asset(
                        'assets/x-logo-black.png',
                        width: 18,
                        height: 18,
                        excludeFromSemantics: true,
                      ),
                      label: Text(waitingForX ? 'Cancelar' : 'Continuar con X'),
                    ),
                  ),
                ],
                const SizedBox(height: 8),

                SizedBox(
                  width: size.width,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Flexible(
                        child: Text(
                          "Don't have an account?",
                          style: TextStyle(color: Color(0xFF52655B)),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.primary,
                        ),
                        onPressed: _isLoading
                            ? null
                            : () async {
                                final registered = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SignUpScreen(),
                                  ),
                                );
                                if (!context.mounted || registered != true) {
                                  return;
                                }
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Cuenta creada. Ya puedes iniciar sesión.',
                                    ),
                                  ),
                                );
                              },
                        child: const Text(
                          'Sign up',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cancelXSignIn();
    _typingDebounce?.cancel();

    emailCtrl.dispose();
    passCtrl.dispose();

    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();

    _controller?.dispose();

    super.dispose();
  }
}
