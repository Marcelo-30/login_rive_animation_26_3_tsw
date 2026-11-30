import 'package:material_ui/material_ui.dart';

import '../models/tournament.dart';
import '../services/football_api.dart';
import '../widgets/action_form.dart';
import '../widgets/tournament_card.dart';
import 'settings_screen.dart';
import 'tournament_screen.dart';

class TournamentsScreen extends StatefulWidget {
  const TournamentsScreen({super.key, this.api});

  final FootballApi? api;

  @override
  State<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends State<TournamentsScreen> {
  late final FootballApi _api = widget.api ?? FootballApi();
  late Future<List<Tournament>> _tournaments = _api.getTournaments();
  final _search = TextEditingController();
  String? _season;

  Future<void> _refresh() async {
    final request = _api.getTournaments();
    setState(() {
      _tournaments = request;
    });
    try {
      await request;
    } on ApiException {
      // FutureBuilder displays the error and allows another attempt.
    }
  }

  Future<void> _showEditor([Tournament? tournament]) async {
    final saved = await showActionForm(
      context,
      title: tournament == null ? 'Nuevo torneo' : 'Editar torneo',
      inputs: [
        FormInput(
          'name',
          'Nombre',
          initialValue: tournament?.name ?? '',
          maxLength: 100,
        ),
        FormInput(
          'season',
          'Temporada',
          initialValue: tournament?.season ?? '',
          maxLength: 20,
        ),
        FormInput(
          'imageUrl',
          'URL pública de la portada',
          initialValue: tournament?.imageUrl ?? '',
          hint: 'https://…',
          maxLength: 2048,
          optional: true,
          validate: (text) {
            final url = Uri.tryParse(text);
            if (url == null ||
                !{'http', 'https'}.contains(url.scheme) ||
                url.host.isEmpty ||
                text.contains(RegExp(r'\s'))) {
              return 'Pega una URL HTTP o HTTPS válida.';
            }
            return null;
          },
        ),
      ],
      submit: (values) async {
        final name = values['name']!;
        final season = values['season']!;
        final imageUrl = values['imageUrl']!.isEmpty
            ? null
            : values['imageUrl'];
        if (tournament == null) {
          await _api.createTournament(
            name: name,
            season: season,
            imageUrl: imageUrl,
          );
        } else {
          await _api.updateTournament(
            tournament.tournamentId,
            name: name,
            season: season,
            imageUrl: imageUrl,
          );
        }
      },
    );
    if (saved && mounted) {
      _showMessage(
        tournament == null ? 'Torneo creado.' : 'Torneo actualizado.',
      );
      await _refresh();
    }
  }

  Future<void> _delete(Tournament tournament) async {
    final deleted = await showActionForm(
      context,
      title: 'Eliminar torneo',
      description:
          '¿Eliminar «${tournament.name}»? También se eliminarán sus equipos, jugadores y partidos.',
      submitLabel: 'Eliminar',
      submit: (_) => _api.deleteTournament(tournament.tournamentId),
    );
    if (deleted && mounted) {
      _showMessage('Torneo eliminado.');
      await _refresh();
    }
  }

  Future<void> _openTournament(Tournament tournament) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TournamentScreen(api: _api, tournament: tournament),
      ),
    );
    if (mounted) await _refresh();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _search.dispose();
    if (widget.api == null) _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'Fútbol',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Configuración',
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          icon: const Icon(Icons.settings_outlined),
        ),
        const SizedBox(width: 8),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      tooltip: 'Nuevo torneo',
      label: const Text('Nuevo torneo'),
      icon: const Icon(Icons.add),
      onPressed: _showEditor,
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: FutureBuilder<List<Tournament>>(
            future: _tournaments,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) return _buildError(snapshot.error);
              return _buildCatalog(snapshot.data ?? []);
            },
          ),
        ),
      ),
    ),
  );

  Widget _buildError(Object? error) {
    final unavailable =
        error is ApiException &&
        (error.connectionFailed || (error.statusCode ?? 0) >= 500);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              unavailable ? Icons.cloud_off_outlined : Icons.error_outline,
              size: 44,
            ),
            const SizedBox(height: 12),
            Text(
              unavailable
                  ? 'Servidor no disponible'
                  : 'No se pudo cargar el catálogo',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              unavailable
                  ? 'Comprueba la conexión con el servidor de torneos.'
                  : 'Intenta cargar los torneos de nuevo.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalog(List<Tournament> tournaments) {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final seasons = {
      for (final tournament in tournaments)
        tournament.season.toLowerCase(): tournament.season,
    };
    final seasonKeys = seasons.keys.toList()..sort((a, b) => b.compareTo(a));
    final season = seasons.containsKey(_season) ? _season : null;
    final filtered =
        tournaments
            .where(
              (tournament) =>
                  (season == null ||
                      tournament.season.toLowerCase() == season) &&
                  tournament.name.toLowerCase().contains(query),
            )
            .toList()
          ..sort((a, b) => b.tournamentId.compareTo(a.tournamentId));
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Torneos',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Buscar torneo por nombre',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpiar búsqueda',
                              icon: const Icon(Icons.clear),
                              onPressed: () => setState(_search.clear),
                            ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerLow,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (seasons.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('Todas las temporadas'),
                            selected: season == null,
                            onSelected: (_) => setState(() => _season = null),
                          ),
                          for (final key in seasonKeys)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: ChoiceChip(
                                label: Text(seasons[key]!),
                                selected: season == key,
                                onSelected: (selected) => setState(
                                  () => _season = selected ? key : null,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    '${filtered.length} ${filtered.length == 1 ? 'torneo' : 'torneos'}',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 90),
                child: Text(
                  tournaments.isEmpty
                      ? 'No hay torneos registrados. Crea el primero con Nuevo torneo.'
                      : 'No hay torneos que coincidan con la búsqueda.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.crossAxisExtent;
                  final columns = width < 380 || textScale > 1.5
                      ? 1
                      : (width / 225).round().clamp(2, 4);
                  return SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 144 + 92 * textScale,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final tournament = filtered[index];
                      return TournamentCard(
                        tournament: tournament,
                        onOpen: () => _openTournament(tournament),
                        onEdit: () => _showEditor(tournament),
                        onDelete: () => _delete(tournament),
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
