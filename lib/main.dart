import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'core/app_language.dart';
import 'core/app_theme.dart';
import 'core/storage_service.dart';
import 'services/ads_service.dart';
import 'services/background_location_service.dart';
import 'services/chat_notification_service.dart';
import 'splash_screen.dart';

void _configureAndroidPhotoPicker() {
  final ImagePickerPlatform pickerPlatform = ImagePickerPlatform.instance;
  if (pickerPlatform is ImagePickerAndroid) {
    // Use Android System Photo Picker so image uploads need zero READ_MEDIA_* permissions.
    pickerPlatform.useAndroidPhotoPicker = true;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureAndroidPhotoPicker();
  await StorageService.init();
  await AdsService.init();
  initTheme();
  AppLanguage.initLanguage();

  // Initialize local notifications early so cold-start notification taps are captured
  await ChatNotificationService.initialize(null, false);

  // Initialize and register 15-30 min silent background location & chat task (WorkManager)
  await BackgroundLocationManager.startPeriodicLocationTask();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, themeMode, child) {
        return ValueListenableBuilder<Locale>(
          valueListenable: appLocaleNotifier,
          builder: (context, locale, child) {
            return MaterialApp(
              navigatorKey: ChatNotificationService.navigatorKey,
              debugShowCheckedModeBanner: false,
              title: 'QuickMate',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeMode,
              locale: locale,
              supportedLocales: const [
                Locale('en', ''),
                Locale('hi', ''),
                Locale('ml', ''),
                Locale('ta', ''),
                Locale('te', ''),
                Locale('kn', ''),
              ],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                FallbackMaterialLocalizationsDelegate(),
                FallbackCupertinoLocalizationsDelegate(),
              ],
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}
