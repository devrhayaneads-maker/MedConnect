import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'screens/start/no_connection_app.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';

final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Trava a orientação em retrato, como no protótipo (moldura de celular).
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  // Barra de status/navegação consistente em qualquer aparelho (evita
  // que a cor padrão do fabricante apareça atrás do recorte/câmera).
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.white,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _start();
}

/// Entra com a identificação anônima e abre o app. Na primeira abertura
/// isso precisa de internet: se não der, mostra uma tela para tentar de
/// novo, em vez de ficar parado na abertura.
Future<void> _start() async {
  final String uid;
  try {
    uid = await AuthService.ensureSignedIn()
        .timeout(const Duration(seconds: 15));
  } catch (error) {
    debugPrint('Falha no login anônimo: $error');
    runApp(const NoConnectionApp(onRetry: _start));
    return;
  }

  await NotificationService.init(_navigatorKey);
  runApp(MedConnectApp(navigatorKey: _navigatorKey, uid: uid));
}
