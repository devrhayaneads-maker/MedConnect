import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/clinics_seed.dart';
import '../models/clinic.dart';
import '../repositories/clinics_repository.dart';

/// Estado reativo da tela "Encontrar clínica" (busca por nome/especialidade),
/// assinando a coleção `clinics` do Firestore em tempo real. Enquanto a
/// leitura não chega, ou se ela vier vazia ou falhar, a tela usa a lista
/// local (`ClinicsSeed.clinics`).
class ClinicsController extends ChangeNotifier {
  ClinicsController(this._repository) {
    _listen();
  }

  final ClinicsRepository _repository;
  StreamSubscription<List<Clinic>>? _subscription;
  List<Clinic> _clinics = _localClinics;
  String _query = '';

  /// Lista local na mesma ordem em que o Firestore devolve a coleção
  /// (por id), para os cards não mudarem de lugar quando a leitura chega.
  static final List<Clinic> _localClinics = <Clinic>[...ClinicsSeed.clinics]
    ..sort((a, b) => a.id.compareTo(b.id));

  /// Amostra exibida quando o campo de busca está vazio — o restante
  /// das clínicas cadastradas só aparece quando a paciente busca.
  static const List<String> _featuredIds = <String>[
    'medcenter',
    'clinica-center-vicosa',
    'salude-clinicas-integradas',
    'cismiv',
    'amo-oftalmologia',
  ];

  String get query => _query;

  bool get isShowingFeatured => _query.trim().isEmpty;

  List<Clinic> get filtered {
    if (_query.trim().isEmpty) {
      return _clinics.where((c) => _featuredIds.contains(c.id)).toList();
    }
    return _clinics.where((c) => c.matches(_query)).toList();
  }

  void setQuery(String query) {
    if (_query == query) return;
    _query = query;
    notifyListeners();
  }

  void _listen() {
    _subscription = _repository.watchClinics().listen(
      (clinics) {
        _clinics = clinics.isEmpty ? _localClinics : clinics;
        notifyListeners();
      },
      // Se a leitura falhar, fica a lista que já está na tela.
      onError: (Object error) =>
          debugPrint('Falha ao ler as clínicas do Firestore: $error'),
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
