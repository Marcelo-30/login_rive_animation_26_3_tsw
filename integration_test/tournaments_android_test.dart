import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:login_rive_animation/screens/tournaments_screen.dart';
import 'package:login_rive_animation/services/football_api.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'retries the catalog and writes a tournament from the mobile UI',
    (tester) async {
      final client = _SwitchableClient();
      final api = FootballApi(client: client);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final title = 'Copa QA $stamp';
      final updatedTitle = '$title final';
      final season = 'QA $stamp';
      const image = String.fromEnvironment('TEST_TOURNAMENT_IMAGE_URL');

      addTearDown(() async {
        client.offline = false;
        try {
          final leftovers = await api.getTournaments(name: title);
          for (final tournament in leftovers) {
            if (tournament.name == title || tournament.name == updatedTitle) {
              await api.deleteTournament(tournament.tournamentId);
            }
          }
        } finally {
          api.close();
        }
      });

      await tester.pumpWidget(MaterialApp(home: TournamentsScreen(api: api)));
      await tester.pumpAndSettle();
      expect(find.text('Servidor no disponible'), findsOneWidget);
      client.offline = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Torneos'), findsOneWidget);

      await tester.tap(find.byTooltip('Nuevo torneo'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), title);
      await tester.enterText(fields.at(1), season);
      if (image.isNotEmpty) await tester.enterText(fields.at(2), image);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);

      await tester.enterText(find.byType(TextField), title.toUpperCase());
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('1 torneo'), findsOneWidget);
      final filter = find.widgetWithText(ChoiceChip, season);
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(filter).selected, isTrue);
      if (image.isNotEmpty) {
        await precacheImage(
          NetworkImage(image),
          tester.element(find.text(title)),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      }

      await tester.tap(find.byTooltip('Editar torneo'));
      await tester.pumpAndSettle();
      await tester.enterText(fields.at(0), updatedTitle);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text(updatedTitle), findsOneWidget);
      final persisted = (await api.getTournaments(name: updatedTitle)).single;
      expect(persisted.season, season);
      expect(persisted.imageUrl, image.isEmpty ? null : image);

      await tester.tap(find.byTooltip('Eliminar torneo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('También se eliminarán'), findsOneWidget);
      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text(updatedTitle), findsNothing);
      expect(await api.getTournaments(name: updatedTitle), isEmpty);
    },
  );
}

class _SwitchableClient extends http.BaseClient {
  final _delegate = http.Client();
  bool offline = true;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('Sin conexión', request.url);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}
