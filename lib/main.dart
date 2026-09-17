import 'package:flutter/material.dart';

import 'package:tmessage/src/store.dart';
import 'package:tmessage/src/vx/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // localStorage инициализируется до первого билда (токен/кэш профиля).
  await LocalDb.initPrefs();
  runApp(const VxApp());
}
