import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../services/google_auth.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _signingOut = false;

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await GoogleAuth.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo cerrar sesión.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final colors = Theme.of(context).colorScheme;
    final createdAt = user?.metadata.creationTime?.toLocal();
    final date = createdAt == null
        ? 'Sin fecha registrada'
        : DateFormat('dd/MM/yyyy · HH:mm').format(createdAt);
    const avatar = Icon(Icons.person_outline, size: 34);
    return PopScope(
      canPop: !_signingOut,
      child: Scaffold(
        appBar: AppBar(title: const Text('Configuración')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (user == null)
                    const Text('No hay una sesión activa.')
                  else
                    Card(
                      color: colors.primaryContainer,
                      elevation: 0,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: colors.surface,
                                  foregroundColor: colors.primary,
                                  child: switch (user.photoURL) {
                                    final String url when url.isNotEmpty =>
                                      ClipOval(
                                        child: Image.network(
                                          url,
                                          width: 60,
                                          height: 60,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => avatar,
                                        ),
                                      ),
                                    _ => avatar,
                                  },
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    user.displayName ?? 'Mi perfil',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            const Text('Correo'),
                            SelectableText(
                              user.email ?? 'Sin correo registrado',
                            ),
                            const SizedBox(height: 12),
                            const Text('UID'),
                            SelectableText(user.uid),
                            const SizedBox(height: 12),
                            const Text('Fecha de creación'),
                            Text(date),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: _signingOut ? null : _signOut,
                    icon: const Icon(Icons.logout),
                    label: Text(
                      _signingOut ? 'Cerrando sesión…' : 'Cerrar sesión',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
