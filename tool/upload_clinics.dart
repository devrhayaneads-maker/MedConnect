// Envia a lista de clínicas (lib/data/clinics_seed.dart) para a coleção
// `clinics` do Firestore. O app só lê essa coleção (ver firestore.rules),
// então a carga é feita pela dona do projeto, com a conta do Google que
// tem acesso a ele no Firebase. Uso, na pasta do projeto:
//   dart run tool/upload_clinics.dart             (só mostra o que seria feito)
//   dart run tool/upload_clinics.dart --gravar    (grava a lista)
//   dart run tool/upload_clinics.dart --gravar --apagar-extras
//       (grava a lista e apaga da coleção o que não está nela)
//
// O token de acesso vem da variável de ambiente FIRESTORE_TOKEN: é o que o
// comando `gcloud auth print-access-token` mostra, e vale por cerca de uma
// hora. Sem o gcloud instalado, dá para rodar esse comando no navegador,
// em https://shell.cloud.google.com.
//
// Para testar no emulador, sem mexer no projeto real, defina a variável
// FIRESTORE_EMULATOR_HOST (por exemplo, 127.0.0.1:8080). Aí o token não é
// necessário.
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:medconnect/data/clinics_seed.dart';
import 'package:medconnect/models/clinic.dart';

Future<void> main(List<String> args) async {
  if (!const <String>{'--gravar', '--apagar-extras'}.containsAll(args)) {
    _fail(
      'Uso: dart run tool/upload_clinics.dart [--gravar] [--apagar-extras]',
    );
  }
  final bool shouldWrite = args.contains('--gravar');
  final bool deleteExtras = args.contains('--apagar-extras');

  final String? emulator = Platform.environment['FIRESTORE_EMULATOR_HOST'];
  final String token = emulator != null
      ? 'owner'
      : Platform.environment['FIRESTORE_TOKEN']?.trim() ?? '';
  if (token.isEmpty) {
    _fail(
      'Defina a variável FIRESTORE_TOKEN com o token que o comando '
      '"gcloud auth print-access-token" mostra.',
    );
  }

  final _ClinicsCollection collection = _ClinicsCollection(
    host: emulator != null
        ? 'http://$emulator'
        : 'https://firestore.googleapis.com',
    projectId: _readProjectId(),
    token: token,
  );

  try {
    final Map<String, String> current = await collection.readNames();
    final Set<String> listed = <String>{
      for (final Clinic clinic in ClinicsSeed.clinics) clinic.id,
    };
    final List<String> extras =
        current.keys.where((id) => !listed.contains(id)).toList();

    stdout
      ..writeln('Projeto: ${collection.projectId}')
      ..writeln('Na lista: ${listed.length} clínicas')
      ..writeln('No Firestore: ${current.length} clínicas')
      ..writeln('Fora da lista: ${extras.length}');
    for (final String id in extras) {
      stdout.writeln('  - $id (${current[id]})');
    }

    if (!shouldWrite) {
      stdout.writeln('Nada foi gravado. Para gravar, use --gravar.');
      return;
    }

    await collection.saveAll(ClinicsSeed.clinics);
    stdout.writeln('Gravadas: ${listed.length}');
    if (deleteExtras) {
      await collection.deleteAll(extras);
      stdout.writeln('Apagadas: ${extras.length}');
    }
  } on http.ClientException catch (error) {
    _fail('Sem resposta do Firestore: ${error.message}');
  } finally {
    collection.close();
  }
}

/// O mesmo projeto que a Firebase CLI usa neste repositório.
String _readProjectId() {
  final Map<String, Object?> config =
      jsonDecode(File('.firebaserc').readAsStringSync())
          as Map<String, Object?>;
  return (config['projects']! as Map<String, Object?>)['default']! as String;
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}

/// Coleção `clinics` pela API REST do Firestore. Com o token de quem tem
/// acesso ao projeto, quem decide é o IAM do Google, não o firestore.rules.
class _ClinicsCollection {
  _ClinicsCollection({
    required this.host,
    required this.projectId,
    required this.token,
  });

  /// Limite de gravações que o Firestore aceita por envio.
  static const int _maxWrites = 500;

  final String host;
  final String projectId;
  final String token;
  final http.Client _client = http.Client();

  String get _documents => 'projects/$projectId/databases/(default)/documents';

  Map<String, String> get _headers => <String, String>{
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'x-goog-user-project': projectId,
      };

  void close() => _client.close();

  /// Nome de cada clínica que já está na coleção, pelo id.
  Future<Map<String, String>> readNames() async {
    final Map<String, String> names = <String, String>{};
    String? pageToken;
    do {
      final Uri url = Uri.parse('$host/v1/$_documents/clinics').replace(
        queryParameters: <String, String>{
          'pageSize': '300',
          'mask.fieldPaths': 'name',
          if (pageToken != null) 'pageToken': pageToken,
        },
      );
      final Map<String, Object?> page =
          _decode(await _client.get(url, headers: _headers));
      for (final Object? item in page['documents'] as List? ?? const []) {
        final Map<String, Object?> doc = item! as Map<String, Object?>;
        final Map<String, Object?>? fields =
            doc['fields'] as Map<String, Object?>?;
        final Map<String, Object?>? name =
            fields?['name'] as Map<String, Object?>?;
        names[(doc['name']! as String).split('/').last] =
            name?['stringValue'] as String? ?? 'sem nome';
      }
      pageToken = page['nextPageToken'] as String?;
    } while (pageToken != null);
    return names;
  }

  /// Grava cada clínica por inteiro, criando ou substituindo o documento.
  Future<void> saveAll(List<Clinic> clinics) => _commit(
        <Map<String, Object?>>[
          for (final Clinic clinic in clinics)
            <String, Object?>{
              'update': <String, Object?>{
                'name': '$_documents/clinics/${clinic.id}',
                'fields': clinic
                    .toFirestore()
                    .map((field, value) => MapEntry(field, _encode(value))),
              },
            },
        ],
      );

  Future<void> deleteAll(List<String> ids) => _commit(
        <Map<String, Object?>>[
          for (final String id in ids)
            <String, Object?>{'delete': '$_documents/clinics/$id'},
        ],
      );

  Future<void> _commit(List<Map<String, Object?>> writes) async {
    for (int start = 0; start < writes.length; start += _maxWrites) {
      _decode(
        await _client.post(
          Uri.parse('$host/v1/$_documents:commit'),
          headers: _headers,
          body: jsonEncode(<String, Object?>{
            'writes': writes.skip(start).take(_maxWrites).toList(),
          }),
        ),
      );
    }
  }

  Map<String, Object?> _decode(http.Response response) {
    if (response.statusCode != 200) {
      _fail(
        'O Firestore respondeu ${response.statusCode}: '
        '${utf8.decode(response.bodyBytes)}',
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
  }

  /// Valor no formato da API REST do Firestore.
  static Map<String, Object?> _encode(Object? value) => switch (value) {
        final String text => <String, Object?>{'stringValue': text},
        final double number => <String, Object?>{'doubleValue': number},
        final List<String> items => <String, Object?>{
            'arrayValue': <String, Object?>{
              'values': items.map(_encode).toList(),
            },
          },
        _ => throw ArgumentError('Tipo sem conversão: ${value.runtimeType}'),
      };
}
