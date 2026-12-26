import 'package:flutter/material.dart';

import 'data/repositories/settings_repository.dart';
import 'data/repositories/stock_repository.dart';
import 'ui/core/app_controller.dart';
import 'ui/core/app_theme.dart';
import 'ui/features/home/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController(
    stockRepository: StockRepository(),
    settingsRepository: SettingsRepository(),
  );
  controller.initialize();
  runApp(StockSignalApp(controller: controller));
}

class StockSignalApp extends StatelessWidget {
  const StockSignalApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '智析股訊 Stock Signal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme(),
      home: HomeShell(appController: controller),
    );
  }
}
