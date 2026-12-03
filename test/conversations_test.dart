import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medconnect/controllers/conversations_controller.dart';
import 'package:medconnect/data/mock_data.dart';
import 'package:medconnect/repositories/conversations_repository.dart';

typedef _Snapshot = QuerySnapshot<Map<String, Object?>>;

class _FakeMetadata extends Fake implements SnapshotMetadata {
  _FakeMetadata({required this.isFromCache});

  @override
  final bool isFromCache;
}

/// Resposta vazia do aparelho (cache) ou do servidor.
class _EmptySnapshot extends Fake implements _Snapshot {
  _EmptySnapshot({required bool fromCache})
      : metadata = _FakeMetadata(isFromCache: fromCache);

  @override
  final SnapshotMetadata metadata;

  @override
  List<QueryDocumentSnapshot<Map<String, Object?>>> get docs =>
      <QueryDocumentSnapshot<Map<String, Object?>>>[];
}

/// Repositório em que o teste decide o que a leitura devolve e se a
/// criação das conversas de demonstração funciona.
class _ControlledRepository extends ConversationsRepository {
  _ControlledRepository({this.seedFails = false})
      : super('ana', firestore: FakeFirebaseFirestore());

  final bool seedFails;
  final StreamController<_Snapshot> reads = StreamController<_Snapshot>();
  int seeds = 0;

  @override
  Stream<_Snapshot> watchConversationDocs() => reads.stream;

  @override
  Future<void> seedDemoData() async {
    seeds++;
    if (seedFails) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    }
  }
}

ConversationsController _controllerFor(ConversationsRepository repository) {
  final ConversationsController controller =
      ConversationsController(repository);
  addTearDown(controller.dispose);
  return controller;
}

List<String> _names(ConversationsController controller) =>
    controller.filtered.map((c) => c.clinicName).toList();

final FirebaseException _unavailable =
    FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');

void main() {
  test('paciente nova recebe as conversas de demonstração', () async {
    final ConversationsController controller = _controllerFor(
      ConversationsRepository('ana', firestore: FakeFirebaseFirestore()),
    );
    await pumpEventQueue();

    expect(
      _names(controller),
      unorderedEquals(MockData.conversations().map((c) => c.clinicName)),
    );
    expect(
      controller.byId('sao-lucas')!.messages,
      hasLength(
        MockData.conversations()
            .firstWhere((c) => c.id == 'sao-lucas')
            .messages
            .length,
      ),
    );
    expect(controller.totalUnread, greaterThan(0));
  });

  test('quem já tem conversas não recebe as de demonstração', () async {
    final FakeFirebaseFirestore firestore = FakeFirebaseFirestore();
    await firestore
        .collection('users/ana/conversations')
        .doc('minha-clinica')
        .set(<String, Object?>{
      'clinicName': 'Minha clínica',
      'lastMessageAt': Timestamp.now(),
      'unreadCount': 0,
    });
    final ConversationsController controller =
        _controllerFor(ConversationsRepository('ana', firestore: firestore));
    await pumpEventQueue();

    expect(_names(controller), <String>['Minha clínica']);
  });

  test('sem internet não cria nada; cria quando o servidor responde',
      () async {
    final _ControlledRepository repository = _ControlledRepository();
    _controllerFor(repository);

    repository.reads.add(_EmptySnapshot(fromCache: true));
    await pumpEventQueue();
    expect(repository.seeds, 0);

    repository.reads.add(_EmptySnapshot(fromCache: false));
    await pumpEventQueue();
    expect(repository.seeds, 1);

    // Uma vez só, mesmo que o servidor responda vazio de novo.
    repository.reads.add(_EmptySnapshot(fromCache: false));
    await pumpEventQueue();
    expect(repository.seeds, 1);
  });

  test('a lista continua funcionando se criar as de demonstração falhar',
      () async {
    final _ControlledRepository repository =
        _ControlledRepository(seedFails: true);
    final ConversationsController controller = _controllerFor(repository);

    repository.reads.add(_EmptySnapshot(fromCache: false));
    await pumpEventQueue();
    expect(repository.seeds, 1);

    // As conversas que chegam depois aparecem normalmente.
    final FakeFirebaseFirestore other = FakeFirebaseFirestore();
    await other.collection('c').doc('x').set(<String, Object?>{
      'clinicName': 'Chegou depois',
      'lastMessageAt': Timestamp.now(),
      'unreadCount': 2,
    });
    repository.reads.add(await other.collection('c').get());
    await pumpEventQueue();
    expect(_names(controller), <String>['Chegou depois']);
    expect(controller.totalUnread, 2);
  });

  test('uma falha de leitura não derruba a lista', () async {
    final _ControlledRepository repository = _ControlledRepository();
    final ConversationsController controller = _controllerFor(repository);

    repository.reads.addError(_unavailable);
    await pumpEventQueue();
    expect(_names(controller), isEmpty);

    final FakeFirebaseFirestore other = FakeFirebaseFirestore();
    await other.collection('c').doc('x').set(<String, Object?>{
      'clinicName': 'Voltou',
      'lastMessageAt': Timestamp.now(),
      'unreadCount': 0,
    });
    repository.reads.add(await other.collection('c').get());
    await pumpEventQueue();
    expect(_names(controller), <String>['Voltou']);
  });
}
