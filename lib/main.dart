import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/file_house_repository.dart';
import 'data/house_store.dart';
import 'data/perch_settings.dart';
import 'services/reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final reminders = LocalReminderService();
  final store = HouseStore(FileHouseRepository(), reminders: reminders);
  final settings = SettingsController(FileSettingsRepository());
  await Future.wait(<Future<void>>[
    store.load(),
    settings.load(),
    reminders.init(),
  ]);

  runApp(PerchApp(store: store, settings: settings));
}
