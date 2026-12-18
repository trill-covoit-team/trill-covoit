import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:trill_covoit/core/location/address_autocomplete_field.dart';
import 'package:trill_covoit/core/location/address_suggestion.dart';
import 'package:trill_covoit/core/location/geocoding_service.dart';
import 'package:trill_covoit/core/theme/app_theme.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};

  http.Response geoJsonResponse(List<Map<String, dynamic>> features) {
    return http.Response(
      jsonEncode({'type': 'FeatureCollection', 'features': features}),
      200,
      headers: jsonHeaders,
    );
  }

  Map<String, dynamic> addressFeature({
    required String label,
    required double lng,
    required double lat,
    required double score,
    String context = '31, Haute-Garonne, Occitanie',
  }) => {
    'type': 'Feature',
    'geometry': {
      'type': 'Point',
      'coordinates': [lng, lat],
    },
    'properties': {'label': label, 'context': context, 'score': score, '_type': 'address'},
  };

  Map<String, dynamic> poiFeature({
    required String toponym,
    required double lng,
    required double lat,
    required double score,
    String postcode = '31000',
    String city = 'Toulouse',
    String category = 'gare voyageurs uniquement',
  }) => {
    'type': 'Feature',
    'geometry': {
      'type': 'Point',
      'coordinates': [lng, lat],
    },
    'properties': {
      'toponym': toponym,
      'postcode': [postcode],
      'city': [city],
      'category': [category],
      'score': score,
      '_type': 'poi',
    },
  };

  Widget buildHarness({
    required MockClientHandler handler,
    required ValueChanged<AddressSuggestion?> onSelected,
    TextEditingController? controller,
  }) {
    final service = GeocodingService(client: MockClient(handler));
    return Provider<GeocodingService>.value(
      value: service,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: _AutocompleteHarness(controller: controller, onSelected: onSelected),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'Autocomplétion IGN : debounce, sans Authorization, fusion BAN/POI et inversion [lng, lat]',
    (tester) async {
      final requests = <http.Request>[];
      AddressSuggestion? selected;

      await tester.pumpWidget(
        buildHarness(
          onSelected: (s) => selected = s,
          handler: (request) async {
            requests.add(request);
            if (request.url.queryParameters['autocomplete'] == '1') {
              return geoJsonResponse([
                addressFeature(
                  label: 'Place de la Mairie 31170 Tournefeuille',
                  lng: 1.3457,
                  lat: 43.5832,
                  score: 0.70,
                ),
                // Quasi-doublon POI légèrement mieux scoré (+0.02 <= 0.05) :
                // l'adresse BAN doit être conservée pour son contexte département/région.
                poiFeature(
                  toponym: 'Place de la Mairie',
                  postcode: '31170',
                  city: 'Tournefeuille',
                  category: 'place',
                  lng: 1.3457,
                  lat: 43.5832,
                  score: 0.72,
                ),
              ]);
            }
            return geoJsonResponse([
              poiFeature(toponym: 'Gare Matabiau', lng: 1.453496, lat: 43.611448, score: 0.92),
            ]);
          },
        ),
      );

      // Moins de 3 caractères : aucune requête envoyée.
      await tester.enterText(find.byType(TextFormField), 'Ma');
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, isEmpty);

      // Requête complète + attente du debounce (350 ms).
      await tester.enterText(find.byType(TextFormField), 'Matabiau Gare SNCF');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(requests, hasLength(2));
      for (final req in requests) {
        expect(req.url.host, 'data.geopf.fr');
        expect(req.url.path, '/geocodage/search');
        expect(req.url.queryParameters['q'], 'Matabiau Gare SNCF');
        expect(req.url.queryParameters['index'], 'address,poi');
        expect(req.url.queryParameters['limit'], '5');
        expect(req.headers.containsKey('Authorization'), isFalse);
      }
      expect(requests.map((r) => r.url.queryParameters['autocomplete']).toSet(), {'0', '1'});

      // POI et adresse BAN fusionnés, dédoublonnés et triés par score décroissant.
      expect(find.text('Gare Matabiau, 31000 Toulouse'), findsOneWidget);
      expect(find.text('Gare voyageurs uniquement'), findsOneWidget);
      expect(find.text('Place de la Mairie 31170 Tournefeuille'), findsOneWidget);
      expect(find.text('31, Haute-Garonne, Occitanie'), findsOneWidget);
      expect(find.text('Place de la Mairie, 31170 Tournefeuille'), findsNothing);

      final gareY = tester.getTopLeft(find.text('Gare Matabiau, 31000 Toulouse')).dy;
      final mairieY = tester.getTopLeft(find.text('Place de la Mairie 31170 Tournefeuille')).dy;
      expect(gareY, lessThan(mairieY));

      // Sélection : vérifie l'inversion GeoJSON [lng, lat] -> (lat, lng).
      await tester.tap(find.text('Gare Matabiau, 31000 Toulouse'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      expect(selected!.label, 'Gare Matabiau, 31000 Toulouse');
      expect(selected!.lat, 43.611448);
      expect(selected!.lng, 1.453496);
      expect(find.text('Place de la Mairie 31170 Tournefeuille'), findsNothing);
    },
  );

  testWidgets(
    'Modification manuelle et bouton Effacer réinitialisent la sélection sans appel inutile sur espace final',
    (tester) async {
      var requestCount = 0;
      AddressSuggestion? selected;
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildHarness(
          controller: controller,
          onSelected: (s) => selected = s,
          handler: (request) async {
            requestCount++;
            return geoJsonResponse([
              poiFeature(toponym: 'Gare Matabiau', lng: 1.453496, lat: 43.611448, score: 0.92),
            ]);
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'Gare Matabiau');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gare Matabiau, 31000 Toulouse'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      final countAfterSelect = requestCount;

      // Ajout d'un simple espace final : conserve la sélection et ne relance pas d'appel IGN.
      await tester.enterText(find.byType(TextFormField), 'Gare Matabiau, 31000 Toulouse ');
      await tester.pump(const Duration(milliseconds: 400));
      expect(selected, isNotNull);
      expect(requestCount, countAfterSelect);

      // Édition réelle du texte : réinitialise la sélection à null.
      await tester.enterText(find.byType(TextFormField), 'Gare Matab');
      await tester.pump();
      expect(selected, isNull);

      // Clic sur le bouton Effacer : vide le champ et annule le debounce en cours.
      await tester.tap(find.byTooltip('Effacer'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(controller.text, isEmpty);
      expect(selected, isNull);
      expect(requestCount, countAfterSelect);
    },
  );

  testWidgets('Ignore les réponses obsolètes arrivées après une requête plus récente', (
    tester,
  ) async {
    final slowFirst = Completer<http.Response>();

    await tester.pumpWidget(
      buildHarness(
        onSelected: (_) {},
        handler: (request) {
          if (request.url.queryParameters['q'] == 'Toulouse') {
            return slowFirst.future;
          }
          return Future.value(
            geoJsonResponse([
              addressFeature(
                label: 'Aéroport de Blagnac 31700 Blagnac',
                lng: 1.3668,
                lat: 43.6307,
                score: 0.90,
              ),
            ]),
          );
        },
      ),
    );

    // 1re requête bloquée.
    await tester.enterText(find.byType(TextFormField), 'Toulouse');
    await tester.pump(const Duration(milliseconds: 350));

    // 2e requête rapide.
    await tester.enterText(find.byType(TextFormField), 'Blagnac');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Aéroport de Blagnac 31700 Blagnac'), findsOneWidget);

    // La 1re requête arrive en retard et ne doit pas écraser les résultats courants.
    slowFirst.complete(
      geoJsonResponse([
        addressFeature(
          label: 'Place du Capitole 31000 Toulouse',
          lng: 1.4430,
          lat: 43.6043,
          score: 0.95,
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aéroport de Blagnac 31700 Blagnac'), findsOneWidget);
    expect(find.text('Place du Capitole 31000 Toulouse'), findsNothing);
  });

  testWidgets('Résilience si un appel échoue, et message d\'erreur si les deux échouent', (
    tester,
  ) async {
    var failBoth = false;

    await tester.pumpWidget(
      buildHarness(
        onSelected: (_) {},
        handler: (request) async {
          if (failBoth || request.url.queryParameters['autocomplete'] == '1') {
            return http.Response('Service Unavailable', 503);
          }
          return geoJsonResponse([
            poiFeature(
              toponym: 'I.U.T. Rangueil',
              category: 'enseignement supérieur',
              lng: 1.464745,
              lat: 43.570548,
              score: 0.70,
            ),
          ]);
        },
      ),
    );

    // Un seul appel échoue (503) : les résultats de l'autre s'affichent quand même.
    await tester.enterText(find.byType(TextFormField), 'IUT Rangueil');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('I.U.T. Rangueil, 31000 Toulouse'), findsOneWidget);
    expect(find.text('Enseignement supérieur'), findsOneWidget);

    // Les deux appels échouent : le message d'erreur s'affiche proprement.
    failBoth = true;
    await tester.enterText(find.byType(TextFormField), 'IUT Rangueil Toulouse');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text("La recherche d'adresse est temporairement indisponible."), findsOneWidget);
  });
}

class _AutocompleteHarness extends StatefulWidget {
  final TextEditingController? controller;
  final ValueChanged<AddressSuggestion?> onSelected;

  const _AutocompleteHarness({this.controller, required this.onSelected});

  @override
  State<_AutocompleteHarness> createState() => _AutocompleteHarnessState();
}

class _AutocompleteHarnessState extends State<_AutocompleteHarness> {
  TextEditingController? _ownedController;
  AddressSuggestion? _selected;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AddressAutocompleteField(
      controller: _controller,
      selectedSuggestion: _selected,
      onSuggestionSelected: (suggestion) {
        setState(() => _selected = suggestion);
        widget.onSelected(suggestion);
      },
      labelText: 'Adresse de départ',
      hintText: 'Ex. Gare Matabiau',
      prefixIcon: Icons.place_outlined,
    );
  }
}
