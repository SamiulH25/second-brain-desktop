import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:window_manager/window_manager.dart';

import 'core/config/vault_config.dart';
import 'core/vault/vault.dart';
import 'features/notes/notes_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge-to-edge for Samsung One UI gesture nav + S Pen — transparent system bars
  if (Platform.isAndroid) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ));
  }
  if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
    try {
      await windowManager.ensureInitialized();
      const opts = WindowOptions(
        size: Size(1280, 800),
        minimumSize: Size(960, 600),
        center: true,
        backgroundColor: Color(0xFF0E0D12),
        titleBarStyle: TitleBarStyle.normal,
        title: 'Second Brain',
      );
      await windowManager.waitUntilReadyToShow(opts, () async {
        await windowManager.show();
        await windowManager.focus();
      });
    } catch (_) {}
  }
  final vaultPath = await VaultConfig.resolve();
  final themeModeStr = await VaultConfig.getThemeMode();
  runApp(ProviderScope(
      child: SecondBrainApp(
          vaultPath: vaultPath, initialThemeModeStr: themeModeStr)));
}

class SecondBrainApp extends ConsumerStatefulWidget {
  final String vaultPath;
  final String initialThemeModeStr;
  const SecondBrainApp(
      {super.key, required this.vaultPath, required this.initialThemeModeStr});

  @override
  ConsumerState<SecondBrainApp> createState() => _SecondBrainAppState();
}

class _SecondBrainAppState extends ConsumerState<SecondBrainApp> {
  late String themeModeStr;

  @override
  void initState() {
    super.initState();
    themeModeStr = widget.initialThemeModeStr;
  }

  ThemeMode get themeMode {
    switch (themeModeStr) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark;
    }
  }

  void _setTheme(String v) async {
    setState(() => themeModeStr = v);
    await VaultConfig.setThemeMode(v);
  }

  @override
  Widget build(BuildContext context) {
    final vault = Vault(path: widget.vaultPath);
    final baseDark = ColorScheme.fromSeed(
        seedColor: const Color(0xFF8B7FF5), brightness: Brightness.dark);
    return MaterialApp(
      title: 'Second Brain',
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B7FF5)),
        scaffoldBackgroundColor: const Color(0xFFFCFCF9),
        textTheme: GoogleFonts.interTextTheme(),
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()
        }),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: baseDark.copyWith(
            surface: const Color(0xFF18161F),
            surfaceTint: Colors.transparent,
            primary: const Color(0xFFA78BFA)),
        scaffoldBackgroundColor: const Color(0xFF0E0D12),
        canvasColor: const Color(0xFF18161F),
        cardColor: const Color(0xFF1E1D26),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        chipTheme: ChipThemeData(
            backgroundColor: const Color(0xFF252433),
            labelStyle: GoogleFonts.jetBrainsMono(fontSize: 11),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12))),
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()
        }),
      ),
      home: NotesPage(
          vault: vault, onThemeChanged: _setTheme, themeModeStr: themeModeStr),
      debugShowCheckedModeBanner: false,
    );
  }
}
