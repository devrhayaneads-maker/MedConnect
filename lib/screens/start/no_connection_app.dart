import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/phone_frame.dart';

/// App mostrado quando não dá para criar a identificação anônima na
/// primeira abertura (sem internet, por exemplo): uma tela só, com a
/// opção de tentar de novo.
class NoConnectionApp extends StatelessWidget {
  const NoConnectionApp({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MedConnect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) =>
          PhoneFrame(child: child ?? const SizedBox.shrink()),
      home: _NoConnectionScreen(onRetry: onRetry),
    );
  }
}

class _NoConnectionScreen extends StatefulWidget {
  const _NoConnectionScreen({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<_NoConnectionScreen> createState() => _NoConnectionScreenState();
}

class _NoConnectionScreenState extends State<_NoConnectionScreen> {
  bool _connecting = false;

  Future<void> _retry() async {
    setState(() => _connecting = true);
    await widget.onRetry();
    // Se conectou, o app já tomou o lugar desta tela.
    if (mounted) setState(() => _connecting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.wifi_off_outlined,
                  size: 48,
                  color: AppColors.textGray,
                ),
                const SizedBox(height: 12),
                Text(
                  'Não foi possível conectar',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Na primeira vez, o MedConnect precisa de internet '
                  'para abrir. Confira a conexão e tente de novo.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _connecting ? null : _retry,
                    child: Text(
                      _connecting ? 'Conectando...' : 'Tentar de novo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
