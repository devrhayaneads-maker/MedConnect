import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medconnect/app.dart';
import 'package:medconnect/controllers/clinics_controller.dart';
import 'package:medconnect/data/clinics_seed.dart';
import 'package:medconnect/models/clinic.dart';
import 'package:medconnect/repositories/clinics_repository.dart';

const Clinic _remoteClinic = Clinic(
  id: 'cismiv',
  name: 'Clínica que veio do Firestore',
  address: 'Centro, Viçosa - MG',
  phone: '',
  rating: 5,
  specialties: <String>['Clínica Geral'],
);

/// Repositório em que o teste decide o que a leitura devolve.
class _ControlledRepository extends ClinicsRepository {
  _ControlledRepository() : super(firestore: FakeFirebaseFirestore());

  final StreamController<List<Clinic>> reads = StreamController<List<Clinic>>();

  @override
  Stream<List<Clinic>> watchClinics() => reads.stream;
}

ClinicsController _controllerFor(ClinicsRepository repository) {
  final ClinicsController controller = ClinicsController(repository);
  addTearDown(controller.dispose);
  return controller;
}

List<String> _names(ClinicsController controller) =>
    controller.filtered.map((clinic) => clinic.name).toList();

/// O firestore.rules do projeto, adaptado ao interpretador de regras dos
/// testes: ele não lê a linha da versão nem conhece o `create`.
String _projectRules() => File('firestore.rules')
    .readAsStringSync()
    .replaceFirst("rules_version = '2';", '')
    .replaceAll('create', 'write');

FakeFirebaseFirestore _firestoreWithRules({String? uid}) =>
    FakeFirebaseFirestore(
      securityRules: _projectRules(),
      authObject: Stream<Map<String, dynamic>?>.value(
        uid == null ? null : <String, dynamic>{'uid': uid},
      ),
    );

void main() {
  group('Lista de clínicas', () {
    test('usa a lista local quando a coleção vem vazia', () async {
      final ClinicsController controller =
          _controllerFor(ClinicsRepository(firestore: FakeFirebaseFirestore()));
      await pumpEventQueue();

      expect(_names(controller), hasLength(5));
      expect(_names(controller), contains('MedCenter'));

      controller.setQuery('viçosa - mg');
      expect(controller.filtered, hasLength(ClinicsSeed.clinics.length));
    });

    test('mostra o Firestore quando a coleção tem clínicas', () async {
      final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
      final DocumentReference<Map<String, Object?>> doc =
          firestore.collection('clinics').doc(_remoteClinic.id);
      await doc.set(_remoteClinic.toFirestore());
      final ClinicsController controller =
          _controllerFor(ClinicsRepository(firestore: firestore));
      await pumpEventQueue();

      expect(_names(controller), <String>[_remoteClinic.name]);

      // Se a coleção for esvaziada, volta para a lista local.
      await doc.delete();
      await pumpEventQueue();
      expect(_names(controller), contains('MedCenter'));
    });

    test('usa a lista local quando a leitura falha', () async {
      final _ControlledRepository repository = _ControlledRepository();
      final ClinicsController controller = _controllerFor(repository);

      // Antes de qualquer resposta, a lista local já está na tela.
      expect(_names(controller), contains('MedCenter'));

      repository.reads.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      await pumpEventQueue();
      expect(_names(controller), contains('MedCenter'));

      // Uma falha depois de uma leitura boa não apaga o que já foi lido.
      repository.reads.add(const <Clinic>[_remoteClinic]);
      await pumpEventQueue();
      repository.reads.addError(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
      await pumpEventQueue();
      expect(_names(controller), <String>[_remoteClinic.name]);
    });

    test('segue a ordem por id, a mesma do Firestore', () async {
      final ClinicsController controller =
          _controllerFor(_ControlledRepository());
      controller.setQuery('viçosa - mg');

      final List<String> ids =
          controller.filtered.map((clinic) => clinic.id).toList();
      expect(ids, orderedEquals(<String>[...ids]..sort()));
    });

    test('abrir o app não grava nada na coleção', () async {
      final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
      _controllerFor(ClinicsRepository(firestore: firestore));
      await pumpEventQueue();

      final QuerySnapshot<Map<String, Object?>> clinics =
          await firestore.collection('clinics').get();
      expect(clinics.docs, isEmpty);
    });
  });

  group('Regras do Firestore', () {
    test('quem está autenticado lê as clínicas', () async {
      final FakeFirebaseFirestore firestore = _firestoreWithRules(uid: 'ana');
      await expectLater(
        firestore.collection('clinics').doc('cismiv').get(),
        completes,
      );
    });

    test('quem não está autenticado não lê', () async {
      final FakeFirebaseFirestore firestore = _firestoreWithRules();
      await expectLater(
        firestore.collection('clinics').doc('cismiv').get(),
        throwsException,
      );
    });

    test('ninguém grava nem apaga clínicas pelo app', () async {
      for (final String? uid in <String?>['ana', null]) {
        final DocumentReference<Map<String, Object?>> clinic =
            _firestoreWithRules(uid: uid).collection('clinics').doc('cismiv');

        await expectLater(
          clinic.set(_remoteClinic.toFirestore()),
          throwsException,
        );
        await expectLater(
          clinic.update(<String, Object?>{'name': 'Outra'}),
          throwsException,
        );
        await expectLater(clinic.delete(), throwsException);
      }
    });

    testWidgets('o app funciona com as clínicas só para leitura',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MedConnectApp(
          navigatorKey: GlobalKey<NavigatorState>(),
          uid: 'test-uid',
          firestore: _firestoreWithRules(uid: 'test-uid'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clínicas'));
      await tester.pumpAndSettle();

      expect(
        find.text('AMO Oftalmologia — Clínica e Cirúrgica'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'medcenter');
      await tester.pumpAndSettle();
      expect(find.text('MedCenter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
