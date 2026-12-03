import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medconnect/app.dart';
import 'package:medconnect/core/theme/app_colors.dart';
import 'package:medconnect/data/mock_data.dart';
import 'package:medconnect/models/appointment.dart';

Appointment consulta(DateTime data, AppointmentStatus status) => Appointment(
      id: 'teste',
      doctorName: 'Dra. Teste',
      specialty: 'Cardiologia',
      clinicName: 'Clínica Teste',
      dateTime: data,
      status: status,
      avatarColor: AppColors.avatarGreen,
    );

void main() {
  final DateTime agora = DateTime(2026, 12, 3, 19);

  test('consulta que já passou não é futura, mesmo confirmada', () {
    final DateTime ontem = DateTime(2026, 12, 2, 9);
    final DateTime amanha = DateTime(2026, 12, 4, 9);
    bool futura(DateTime data, AppointmentStatus status) =>
        AppointmentFilter.upcoming.matches(consulta(data, status), now: agora);

    expect(futura(ontem, AppointmentStatus.confirmed), isFalse);
    expect(futura(ontem, AppointmentStatus.pending), isFalse);
    expect(futura(amanha, AppointmentStatus.confirmed), isTrue);
    expect(futura(amanha, AppointmentStatus.pending), isTrue);
    expect(futura(amanha, AppointmentStatus.canceled), isFalse);
    expect(futura(amanha, AppointmentStatus.done), isFalse);
  });

  test('os exemplos têm 2 futuras e 1 realizada em qualquer época do ano', () {
    for (final DateTime dia in <DateTime>[
      DateTime(2026, 1, 1),
      DateTime(2026, 3, 28, 11),
      DateTime(2026, 4, 15, 9, 30),
      DateTime(2026, 4, 18),
      DateTime(2026, 4, 22, 14),
      agora,
      DateTime(2028, 2, 29),
    ]) {
      final List<Appointment> lista = MockData.appointments(now: dia);
      final Iterable<Appointment> futuras = lista
          .where((a) => AppointmentFilter.upcoming.matches(a, now: dia));
      final Iterable<Appointment> realizadas =
          lista.where(AppointmentFilter.done.matches);
      expect(futuras, hasLength(2), reason: '$dia');
      expect(realizadas, hasLength(1), reason: '$dia');
      expect(realizadas.first.dateTime.isAfter(dia), isFalse, reason: '$dia');
    }
  });

  testWidgets('o calendário e o relógio abrem em português',
      (WidgetTester tester) async {
    final GlobalKey<NavigatorState> chave = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MedConnectApp(
        navigatorKey: chave,
        uid: 'test-uid',
        firestore: FakeFirebaseFirestore(),
      ),
    );
    await tester.pumpAndSettle();

    showDatePicker(
      context: chave.currentContext!,
      initialDate: DateTime(2026, 12, 4),
      firstDate: DateTime(2026, 12, 3),
      lastDate: DateTime(2027, 6, 1),
    );
    await tester.pumpAndSettle();
    expect(find.text('dezembro de 2026'), findsOneWidget);
    expect(find.textContaining('December'), findsNothing);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    showTimePicker(
      context: chave.currentContext!,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('AM'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
