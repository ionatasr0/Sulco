import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'library.dart';
import 'look.dart';
import 'player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Celular de 4 GB: capas abertas ocupam no máximo 60 MB.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 60 << 20;
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light.copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Look.wood,
  ));
  LicenseRegistry.addLicense(() async* {
    for (final font in ['barlow', 'michroma']) {
      yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/LICENCA-$font.txt'));
    }
  });
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  final player = await AudioService.init(
    builder: SulcoPlayer.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.joojdevs.sulco.audio',
      androidNotificationChannelName: 'Vitrola',
      // Fica em primeiro plano também na pausa: o Android 12+ derruba o app que tenta
      // voltar a tocar em segundo plano (depois de uma ligação, por exemplo).
      androidStopForegroundOnPause: false,
      androidNotificationIcon: 'drawable/ic_sulco_notification',
    ),
  );
  runApp(MaterialApp(
    title: 'Sulco',
    debugShowCheckedModeBanner: false,
    theme: sulcoTheme(),
    home: Home(library: Library(), player: player),
  ));
}
