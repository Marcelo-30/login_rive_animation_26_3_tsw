import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/google_auth.dart';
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
    String message,
  ) async {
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
    } on FirebaseAuthException catch (error) {
      if (mounted &&
          error.code != 'popup-closed-by-user' &&
          error.code != 'cancelled-popup-request') {
        _showFailure(message);
      }
    } on Exception {
      if (mounted) _showFailure(message);
    } finally {
      if (mounted && !_celebrating) setState(() => _isLoading = false);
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

    return Scaffold(
      body: SingleChildScrollView(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                SizedBox(
                  width: size.width,
                  height: 200,
                  child: RiveAnimation.asset(
                    'assets/login-bear-animation.riv',
                    onInit: _onRiveInit,
                  ),
                ),
                const SizedBox(height: 10),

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
                    hintText: 'Email',
                    prefixIcon: const Icon(Icons.email),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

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
                    hintText: 'Password',
                    prefixIcon: const Icon(Icons.lock),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                const SizedBox(height: 10),

                SizedBox(
                  width: size.width,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerRight,
                      foregroundColor: Colors.black,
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
                      style: TextStyle(decoration: TextDecoration.underline),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                MaterialButton(
                  minWidth: size.width,
                  height: 50,
                  color: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onPressed: _isLoading ? null : _onLogin,
                  child: _isLoading && !_celebrating
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Login',
                          style: TextStyle(color: Colors.white),
                        ),
                ),
                if (GoogleAuth.isSupported) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: size.width,
                    height: 50,
                    child: OutlinedButton(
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
                const SizedBox(height: 12),

                SizedBox(
                  width: size.width,
                  child: Row(
                    children: [
                      const Text("Don't have an account?"),
                      TextButton(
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
                          style: TextStyle(
                            color: Colors.black,
                            decoration: TextDecoration.underline,
                            fontWeight: FontWeight.bold,
                          ),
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
    _typingDebounce?.cancel();

    emailCtrl.dispose();
    passCtrl.dispose();

    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();

    _controller?.dispose();

    super.dispose();
  }
}
