import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library.dart';
import 'radio_engine.dart';
import 'screens.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'dev.jooj.sulco_radio.audio',
    androidNotificationChannelName: 'Rádio tocando',
    androidNotificationOngoing: true,
  );
  final library = Library(await SharedPreferences.getInstance());
  runApp(MaterialApp(
    title: 'Sulco Rádio',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: ink, surface: bg),
      textTheme: GoogleFonts.encodeSansTextTheme().apply(bodyColor: ink, displayColor: ink),
    ),
    home: Home(library: library, engine: RadioEngine()),
  ));
}
