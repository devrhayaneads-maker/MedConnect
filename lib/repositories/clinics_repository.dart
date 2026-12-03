import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/clinic.dart';

/// Acesso ao Firestore para a coleção pública `clinics` (curada
/// manualmente, ver `lib/data/clinics_seed.dart`). O app só lê: a
/// escrita é bloqueada em `firestore.rules` e a carga é feita com
/// `tool/upload_clinics.dart`.
class ClinicsRepository {
  ClinicsRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, Object?>> get _clinicsRef =>
      _firestore.collection('clinics');

  Stream<List<Clinic>> watchClinics() => _clinicsRef.snapshots().map(
        (snapshot) => snapshot.docs
            .map((doc) => Clinic.fromFirestore(doc.id, doc.data()))
            .toList(),
      );
}
