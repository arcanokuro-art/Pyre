import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:pyre/features/creators/creator_form.dart';
import 'package:pyre/features/creators/creator_schema.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/screens/chat_appearance_screen.dart';
import 'package:pyre/screens/chat_behaviors_screen.dart';
import 'package:pyre/screens/network_settings_screen.dart';
import 'package:pyre/screens/presets_screen.dart';
import 'package:pyre/screens/regex_rules_screen.dart';
import 'package:pyre/screens/theme_settings_screen.dart';
import 'package:pyre/screens/creator_presets_screen.dart';
import 'package:pyre/screens/live_sheet_settings_screen.dart';
import 'package:pyre/screens/script_settings_screen.dart';
import 'package:pyre/screens/system_note_settings_screen.dart';
import 'package:pyre/screens/guide_settings_screen.dart';
import 'package:pyre/screens/api_connections_screen.dart';
import 'package:pyre/screens/backup_restore_screen.dart';
import 'package:pyre/screens/character_creator_screen.dart';
import 'package:pyre/screens/characters_screen.dart';
import 'package:pyre/screens/chat_settings_screen.dart';
import 'package:pyre/screens/chats_screen.dart';
import 'package:pyre/screens/long_term_memory_screen.dart';
import 'package:pyre/screens/more_screen.dart';
import 'package:pyre/screens/storage_screen.dart';
import 'package:pyre/services/store_backend.dart';
import 'package:pyre/state/app_store.dart';
import 'package:pyre/theme.dart';
import 'package:pyre/widgets/setting_slider.dart';

class _TestPaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _TestPaths(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _Storage implements StoreBackend {
  @override
  Future<Map<String, dynamic>?> load() async => null;
  @override
  Future<void> save(Map<String, dynamic> blob) async {}
  @override
  Future<void> clear() async {}
}

const _capture = bool.fromEnvironment('R13_CAPTURAS');
bool _reviewFont = false;

Future<void> _captureScreen(WidgetTester tester, String name) async {
  if (!_capture) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('r13-capture')),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final directory = Directory('build/r13-capturas');
    await directory.create(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
  });
}

ThemeData _testTheme(TargetPlatform platform) {
  final theme = emberTheme();
  final family = _capture && _reviewFont ? 'R13Review' : null;
  return theme.copyWith(
    platform: platform,
    textTheme: theme.textTheme.apply(fontFamily: family),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: family),
  );
}

Widget _app(AppStore store, Widget screen, TargetPlatform platform) {
  return ChangeNotifierProvider<AppStore>.value(
    value: store,
    child: RepaintBoundary(
      key: const ValueKey('r13-capture'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: _testTheme(platform),
        home: screen,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporaryDirectory;
  setUpAll(() async {
    if (_capture && Platform.isLinux) {
      final font = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      if (await font.exists()) {
        final loader = FontLoader('R13Review')
          ..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
        await loader.load();
        _reviewFont = true;
      }
    }
    temporaryDirectory = await Directory.systemTemp.createTemp('pyre-r13-');
    PathProviderPlatform.instance = _TestPaths(temporaryDirectory.path);
  });
  tearDownAll(() async {
    await temporaryDirectory.delete(recursive: true);
  });
  testWidgets('Control con texto largo y preajuste en pantalla estrecha', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
      AppStore(storage: _Storage()),
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
        child: Scaffold(body: SingleChildScrollView(child: SliderCard(
          label: 'Límite de tokens de respuesta',
          subtitle: 'Cantidad máxima de tokens',
          value: 0.5, min: 0, max: 1, divisions: 10,
          display: '0.5', overrideValue: '0.7', onChanged: (_) {},
        ))),
      ),
      TargetPlatform.android,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Límite de tokens de respuesta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final platform in [TargetPlatform.linux, TargetPlatform.android]) {
    final size = platform == TargetPlatform.linux
        ? const Size(1280, 800)
        : const Size(360, 800);

    void setSize(WidgetTester tester) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('Biblioteca y filtros ${platform.name}', (tester) async {
      setSize(tester);
      final store = AppStore(storage: _Storage());
      store.addCharacter(Character(id: 'c1', name: 'Aria'));
      await tester.pumpWidget(_app(store, const CharactersScreen(), platform));
      await tester.pumpAndSettle();
      expect(find.text('Personajes'), findsOneWidget);
      expect(find.text('Buscar personaje'), findsOneWidget);
      expect(find.text('Etiquetas'), findsOneWidget);
      expect(Localizations.localeOf(tester.element(find.byType(CharactersScreen))),
          const Locale('es', 'MX'));
      await _captureScreen(tester, '${platform.name}-biblioteca');
      await tester.ensureVisible(find.text('Etiquetas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Etiquetas'));
      await tester.pumpAndSettle();
      await _captureScreen(tester, '${platform.name}-etiquetas');
    });

    for (final kind in CreatorKind.values) {
      testWidgets('Creador ${kind.name} ${platform.name}', (tester) async {
        setSize(tester);
        final store = AppStore(storage: _Storage());
        final schema = await tester.runAsync(() => CreatorSchema.load(kind));
        expect(schema, isNotNull);
        await tester.pumpWidget(_app(store, Scaffold(
          body: CreatorForm(kind: kind, schema: schema!, initial: const {}, onChanged: (_) {}),
        ), platform));
        await tester.pumpAndSettle();
        expect(find.text('Nombre *'), findsOneWidget);
        await _captureScreen(tester, '${platform.name}-${kind.name}');
      });
    }

    final surfaces = <String, Widget>{
      'chat-appearance': const ChatAppearanceScreen(),
      'chat-behaviors': const ChatBehaviorsScreen(),
      'network-settings': const NetworkSettingsScreen(),
      'presets': const PresetsScreen(),
      'regex-rules': const RegexRulesScreen(),
      'theme-settings': const ThemeSettingsScreen(),
      'creator-presets': const CreatorPresetsScreen(),
      'live-sheet-settings': const LiveSheetSettingsScreen(),
      'script-settings': const ScriptSettingsScreen(),
      'system-note-settings': const SystemNoteSettingsScreen(),
      'guide-settings': const GuideSettingsScreen(),
      'conversaciones': const ChatsScreen(),
      'mas': const MoreScreen(),
      'ajustes-chat': const ChatSettingsScreen(),
      'conexiones': const ApiConnectionsScreen(),
      'memoria': const LongTermMemoryScreen(),
      'respaldo': const BackupRestoreScreen(),
      'almacenamiento': const StorageScreen(),
      'creador-ia': const CharacterCreatorScreen(),
    };
    for (final entry in surfaces.entries) {
      testWidgets('Pantalla ${entry.key} ${platform.name}', (tester) async {
        setSize(tester);
        final store = AppStore(storage: _Storage());
        await tester.pumpWidget(_app(store, entry.value, platform));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(Scaffold), findsWidgets);
        if (entry.key == 'conversaciones') {
          expect(find.text('Aún no hay conversaciones'), findsOneWidget);
          expect(find.text('Nueva conversación'), findsWidgets);
        }
        await _captureScreen(tester, '${platform.name}-${entry.key}');
      });
    }
  }
}
