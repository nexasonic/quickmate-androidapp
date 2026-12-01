import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../core/api_service.dart';
import '../core/app_dialogs.dart';
import '../core/app_language.dart';
import '../core/storage_service.dart';
import 'auth_service.dart';

class UserLocationData {
  final double latitude;
  final double longitude;
  final String placeName;
  final bool hasExactGps;
  final DateTime lastUpdated;

  UserLocationData({
    required this.latitude,
    required this.longitude,
    required this.placeName,
    this.hasExactGps = false,
    DateTime? lastUpdated,
  }) : lastUpdated = lastUpdated ?? DateTime.now();

  UserLocationData copyWith({
    double? latitude,
    double? longitude,
    String? placeName,
    bool? hasExactGps,
  }) {
    return UserLocationData(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      placeName: placeName ?? this.placeName,
      hasExactGps: hasExactGps ?? this.hasExactGps,
      lastUpdated: DateTime.now(),
    );
  }
}

class PresenceService with WidgetsBindingObserver {
  static final PresenceService _instance = PresenceService._internal();
  factory PresenceService() => _instance;
  PresenceService._internal();

  static Timer? _pingTimer;
  static bool _isObserverRegistered = false;
  static bool _isSyncing = false;
  static Future<bool>? _gpsEnsureInFlight;
  static Future<bool>? _bgPromptInFlight;
  static Future<LocationPermission>? _permissionRequestInFlight;
  static bool _hasPromptedGpsFallbackThisSession = false;
  static bool _hasPromptedPermissionThisSession = false;

  @visibleForTesting
  static Future<bool> Function()? isLocationServiceEnabledOverride;
  @visibleForTesting
  static Future<LocationPermission> Function()? checkPermissionOverride;
  @visibleForTesting
  static Future<LocationPermission> Function()? requestPermissionOverride;
  @visibleForTesting
  static Future<Position> Function(LocationSettings? settings)? getCurrentPositionOverride;
  @visibleForTesting
  static Future<bool> Function()? openLocationSettingsOverride;
  @visibleForTesting
  static Future<bool> Function()? openAppSettingsOverride;
  @visibleForTesting
  static TargetPlatform? targetPlatformOverride;

  // Live device coordinates and geocoded place name
  static double currentLatitude = 9.8920;
  static double currentLongitude = 76.7190;
  static String currentPlaceName = 'Thodupuzha';
  static double? _lastGeocodedLat;
  static double? _lastGeocodedLng;

  /// Reactive Location State Notifier broadcasting live location across the app
  static final ValueNotifier<UserLocationData> locationNotifier = ValueNotifier<UserLocationData>(
    UserLocationData(
      latitude: currentLatitude,
      longitude: currentLongitude,
      placeName: currentPlaceName,
      hasExactGps: false,
    ),
  );

  static TargetPlatform get _effectivePlatform =>
      targetPlatformOverride ?? defaultTargetPlatform;

  static Future<bool> _isLocationServiceEnabled() {
    if (isLocationServiceEnabledOverride != null) {
      return isLocationServiceEnabledOverride!();
    }
    return Geolocator.isLocationServiceEnabled();
  }

  static Future<LocationPermission> _checkLocationPermission() {
    if (checkPermissionOverride != null) {
      return checkPermissionOverride!();
    }
    return Geolocator.checkPermission();
  }

  static Future<LocationPermission> _requestLocationPermissionSerialized() async {
    if (_permissionRequestInFlight != null) {
      return _permissionRequestInFlight!;
    }
    final future = requestPermissionOverride != null
        ? requestPermissionOverride!()
        : Geolocator.requestPermission();
    _permissionRequestInFlight = future;
    try {
      return await future;
    } finally {
      _permissionRequestInFlight = null;
    }
  }

  static Future<Position> _getCurrentPosition(LocationSettings settings) {
    if (getCurrentPositionOverride != null) {
      return getCurrentPositionOverride!(settings);
    }
    return Geolocator.getCurrentPosition(locationSettings: settings);
  }

  static Future<bool> _openLocationSettings() {
    if (openLocationSettingsOverride != null) {
      return openLocationSettingsOverride!();
    }
    return Geolocator.openLocationSettings();
  }

  static Future<bool> _openAppSettings() {
    if (openAppSettingsOverride != null) {
      return openAppSettingsOverride!();
    }
    return Geolocator.openAppSettings();
  }

  @visibleForTesting
  static void resetTestState() {
    stopPeriodicPing();
    _gpsEnsureInFlight = null;
    _bgPromptInFlight = null;
    _permissionRequestInFlight = null;
    _hasPromptedGpsFallbackThisSession = false;
    _hasPromptedPermissionThisSession = false;
    isLocationServiceEnabledOverride = null;
    checkPermissionOverride = null;
    requestPermissionOverride = null;
    getCurrentPositionOverride = null;
    openLocationSettingsOverride = null;
    openAppSettingsOverride = null;
    targetPlatformOverride = null;
  }

  /// Checks location permission and mobile GPS state on app open/resume.
  /// If GPS is off on Android, invokes Play Services location resolution dialog first
  /// (one-tap Turn On), falling back to a QuickMate prompt that opens device Location Settings.
  static Future<bool> ensureDeviceGpsEnabled({
    BuildContext? context,
    bool forcePrompt = false,
  }) async {
    if (_gpsEnsureInFlight != null) {
      return _gpsEnsureInFlight!;
    }
    final future = _ensureDeviceGpsEnabledInternal(
      context: context,
      forcePrompt: forcePrompt,
    );
    _gpsEnsureInFlight = future;
    try {
      return await future;
    } finally {
      _gpsEnsureInFlight = null;
    }
  }

  static Future<bool> _ensureDeviceGpsEnabledInternal({
    BuildContext? context,
    bool forcePrompt = false,
  }) async {
    try {
      LocationPermission permission = await _checkLocationPermission();
      if (permission == LocationPermission.denied) {
        permission = await _requestLocationPermissionSerialized();
      }

      if (permission == LocationPermission.deniedForever) {
        if (context != null &&
            context.mounted &&
            (forcePrompt || !_hasPromptedPermissionThisSession)) {
          _hasPromptedPermissionThisSession = true;
          await AppDialogs.showPermissionActionModal(
            context,
            title: context.tr('location_permission_title'),
            message: context.tr('location_permission_desc'),
            actionLabel: context.tr('open_settings'),
            cancelLabel: context.tr('later'),
            icon: Icons.location_disabled_rounded,
            iconColor: Colors.orange,
            onAction: () async {
              await _openAppSettings();
            },
          );
        }
        return false;
      }

      if (permission == LocationPermission.denied) {
        return false;
      }

      _hasPromptedPermissionThisSession = false;

      bool serviceEnabled = await _isLocationServiceEnabled();
      if (serviceEnabled) {
        _hasPromptedGpsFallbackThisSession = false;
        return true;
      }

      // On Android, calling getCurrentPosition triggers Google Play Services' native
      // one-tap "Turn on device location" dialog when GPS is off.
      if (!kIsWeb && _effectivePlatform == TargetPlatform.android) {
        try {
          final pos = await _getCurrentPosition(
            AndroidSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: const Duration(seconds: 25),
            ),
          );
          _hasPromptedGpsFallbackThisSession = false;
          await _applyResolvedGpsPosition(pos);
          return true;
        } catch (e) {
          debugPrint('[PresenceService] Android GPS resolution skipped/declined: $e');
        }

        serviceEnabled = await _isLocationServiceEnabled();
        if (serviceEnabled) {
          _hasPromptedGpsFallbackThisSession = false;
          return true;
        }
      }

      if (context != null &&
          context.mounted &&
          (forcePrompt || !_hasPromptedGpsFallbackThisSession)) {
        _hasPromptedGpsFallbackThisSession = true;
        await AppDialogs.showPermissionActionModal(
          context,
          title: context.tr('gps_off_title'),
          message: context.tr('gps_off_desc'),
          actionLabel: context.tr('turn_on_gps'),
          cancelLabel: context.tr('later'),
          icon: Icons.gps_off_rounded,
          iconColor: const Color(0xFFF59E0B),
          onAction: () async {
            await _openLocationSettings();
          },
        );
      }

      return false;
    } on MissingPluginException {
      return false;
    } on UnimplementedError {
      return false;
    } catch (e) {
      debugPrint('[PresenceService] ensureDeviceGpsEnabled error: $e');
      return false;
    }
  }

  static Future<LocationPermission?> getLocationPermissionStatus() async {
    try {
      return await _checkLocationPermission();
    } on MissingPluginException {
      return null;
    } on UnimplementedError {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Open App Settings so the user can select "Allow all the time" or enable permissions.
  static Future<bool> openDeviceAppSettings() async {
    try {
      return await _openAppSettings();
    } on MissingPluginException {
      return false;
    } on UnimplementedError {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Show Google Play's mandatory Prominent Disclosure before directing users to
  /// grant background location ("Allow all the time") in App Settings.
  static Future<bool> promptBackgroundLocationIfNeeded({
    required BuildContext context,
    bool forcePrompt = false,
  }) async {
    if (_bgPromptInFlight != null) {
      return _bgPromptInFlight!;
    }
    final future = _promptBackgroundLocationInternal(
      context: context,
      forcePrompt: forcePrompt,
    );
    _bgPromptInFlight = future;
    try {
      return await future;
    } finally {
      _bgPromptInFlight = null;
    }
  }

  static Future<bool> _promptBackgroundLocationInternal({
    required BuildContext context,
    bool forcePrompt = false,
  }) async {
    if (kIsWeb || _effectivePlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final permission = await _checkLocationPermission();
      if (permission == LocationPermission.always) {
        return true;
      }
      if (permission != LocationPermission.whileInUse) {
        return false;
      }
      if (!forcePrompt && StorageService.hasShownBackgroundLocationDisclosure()) {
        return false;
      }
      if (!context.mounted) {
        return false;
      }

      await StorageService.saveBackgroundLocationDisclosureShown(true);
      if (!context.mounted) {
        return false;
      }

      await AppDialogs.showPermissionActionModal(
        context,
        title: context.tr('bg_location_disclosure_title'),
        message: context.tr('bg_location_disclosure_desc'),
        actionLabel: context.tr('continue_label'),
        cancelLabel: context.tr('not_now'),
        icon: Icons.my_location_rounded,
        iconColor: const Color(0xFF094943),
        onAction: () async {
          await _openAppSettings();
        },
      );
      return false;
    } on MissingPluginException {
      return false;
    } on UnimplementedError {
      return false;
    } catch (e) {
      debugPrint('[PresenceService] promptBackgroundLocationIfNeeded error: $e');
      return false;
    }
  }

  static Future<void> _applyResolvedGpsPosition(Position pos) async {
    await pingServer(pos.latitude, pos.longitude);
  }

  /// Fetch live GPS position directly from physical device or Android Emulator location sensor
  static Future<Position?> _fetchDeviceGpsPosition() async {
    try {
      bool serviceEnabled = await _isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('[PresenceService] Location service disabled on device');
        return null;
      }

      LocationPermission permission = await _checkLocationPermission();
      if (permission == LocationPermission.denied) {
        permission = await _requestLocationPermissionSerialized();
        if (permission == LocationPermission.denied) {
          debugPrint('[PresenceService] Location permission denied by user');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('[PresenceService] Location permission denied forever');
        return null;
      }

      final pos = await _getCurrentPosition(
        const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      debugPrint('[PresenceService] Real Device GPS fetched: ${pos.latitude}, ${pos.longitude}');
      return pos;
    } catch (e) {
      debugPrint('[PresenceService] Geolocator error, checking last known position: $e');
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  /// Start 30-second periodic GPS location & presence ping
  static void startPeriodicPing() {
    if (!_isObserverRegistered) {
      WidgetsBinding.instance.addObserver(_instance);
      _isObserverRegistered = true;
    }

    _restoreCachedGuestLocation();

    _pingTimer?.cancel();

    // Send immediate ping first upon starting
    pingServer();

    // Schedule every 45 seconds in foreground to align with server presence throttle
    _pingTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      pingServer();
    });
  }

  /// Immediately restores last cached coordinates into memory without waiting for GPS.
  static void restoreCachedLocation() => _restoreCachedGuestLocation();

  static void _restoreCachedGuestLocation() {
    final cached = StorageService.getGuestLocation();
    if (cached != null) {
      if (cached['latitude'] != null && cached['longitude'] != null) {
        currentLatitude = (cached['latitude'] as num).toDouble();
        currentLongitude = (cached['longitude'] as num).toDouble();
      }
      if (cached['place_name'] != null && cached['place_name'].toString().isNotEmpty) {
        currentPlaceName = cached['place_name'].toString();
      }
    }
  }

  /// Stop & cancel periodic ping timer
  static void stopPeriodicPing() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  /// Handle App Lifecycle transitions (foreground / background)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_pingTimer == null || !_pingTimer!.isActive) {
        startPeriodicPing();
      }
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Stop foreground 45s loop when backgrounded; Workmanager handles periodic background sync.
      stopPeriodicPing();
    }
  }

  /// Update current location coordinates with high accuracy (up to 7 decimal places) and sync
  static Future<bool> updateLocation(double lat, double lng, {String? placeName}) async {
    currentLatitude = double.parse(lat.toStringAsFixed(7));
    currentLongitude = double.parse(lng.toStringAsFixed(7));

    if (placeName != null && placeName.isNotEmpty) {
      currentPlaceName = placeName;
    }

    await StorageService.saveGuestLocation(currentLatitude, currentLongitude, currentPlaceName);
    _notifyLocationChange(hasGps: true);
    return await pingServer(lat, lng, currentPlaceName);
  }

  /// Reverse-geocode place_name dynamically from coordinates
  static Future<String> _getOrFetchPlaceName(double lat, double lng) async {
    if (_lastGeocodedLat != null && _lastGeocodedLng != null) {
      final latDiff = (lat - _lastGeocodedLat!).abs();
      final lngDiff = (lng - _lastGeocodedLng!).abs();
      if (latDiff < 0.001 && lngDiff < 0.001 && currentPlaceName.isNotEmpty && currentPlaceName != 'Location Available' && currentPlaceName != AppLanguage.trCode('location_available')) {
        return currentPlaceName;
      }
    }

    try {
      final url = Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng');
      final response = await http.get(
        url,
        headers: {'User-Agent': 'QuickMateApp/1.0'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data['address'] as Map<String, dynamic>?;
        if (address != null) {
          final city = address['city'] ??
              address['town'] ??
              address['village'] ??
              address['suburb'] ??
              address['county'] ??
              address['state_district'];
          if (city != null && city.toString().isNotEmpty) {
            currentPlaceName = city.toString();
            _lastGeocodedLat = lat;
            _lastGeocodedLng = lng;
            return currentPlaceName;
          }
        }
      }
    } catch (_) {}

    return currentPlaceName.isNotEmpty ? currentPlaceName : AppLanguage.trCode('location_available');
  }

  /// Send presence ping with high precision latitude, longitude, and place_name every 30s
  static Future<bool> pingServer([double? lat, double? lng, String? placeName]) async {
    if (_isSyncing) return false;
    _isSyncing = true;

    try {
      // Query physical mobile device or Android Emulator location sensor if coordinates are not explicitly passed
      if (lat == null || lng == null) {
        final pos = await _fetchDeviceGpsPosition();
        if (pos != null) {
          lat = pos.latitude;
          lng = pos.longitude;
        }
      }

      if (lat != null && lng != null) {
        currentLatitude = double.parse(lat.toStringAsFixed(7));
        currentLongitude = double.parse(lng.toStringAsFixed(7));
        if (placeName != null && placeName.isNotEmpty) {
          currentPlaceName = placeName;
        } else {
          currentPlaceName = await _getOrFetchPlaceName(currentLatitude, currentLongitude);
        }

        // Save live location locally in SharedPreferences for distance calculation and guest map view
        await StorageService.saveGuestLocation(currentLatitude, currentLongitude, currentPlaceName);
        _notifyLocationChange(hasGps: true);

        // If user is logged in, sync with database backend
        if (AuthService.isLoggedIn()) {
          final bool showLocation = StorageService.getPrivacyShowLocation();
          final payload = {
            'latitude': currentLatitude,
            'longitude': currentLongitude,
            'lat': currentLatitude,
            'lng': currentLongitude,
            'place_name': currentPlaceName,
            'location': currentPlaceName,
            'show_location': showLocation,
            'privacy_show_location': showLocation,
          };

          debugPrint('[PresenceService] Syncing GPS ping to ${ApiConfig.baseUrl}/presence/ping: $currentLatitude, $currentLongitude ($currentPlaceName), show_location=$showLocation');

          final response = await ApiService.post(
            '${ApiConfig.baseUrl}/presence/ping',
            body: payload,
          );

          debugPrint('[PresenceService] Sync response: status=${response.statusCode}, success=${response.success}');
          return response.success;
        } else {
          debugPrint('[PresenceService] Guest GPS updated locally in SharedPreferences: $currentLatitude, $currentLongitude ($currentPlaceName)');
          return true;
        }
      } else {
        currentPlaceName = await _getOrFetchPlaceName(currentLatitude, currentLongitude);
        await StorageService.saveGuestLocation(currentLatitude, currentLongitude, currentPlaceName);
        _notifyLocationChange(hasGps: false);

        if (AuthService.isLoggedIn()) {
          final bool showLocation = StorageService.getPrivacyShowLocation();
          final payload = {
            'latitude': double.parse(currentLatitude.toStringAsFixed(7)),
            'longitude': double.parse(currentLongitude.toStringAsFixed(7)),
            'lat': double.parse(currentLatitude.toStringAsFixed(7)),
            'lng': double.parse(currentLongitude.toStringAsFixed(7)),
            'place_name': currentPlaceName,
            'location': currentPlaceName,
            'show_location': showLocation,
            'privacy_show_location': showLocation,
          };

          final response = await ApiService.post(
            '${ApiConfig.baseUrl}/presence/ping',
            body: payload,
          );

          return response.success;
        }
        return true;
      }
    } catch (e) {
      debugPrint('[PresenceService] Ping error: $e');
      if (AuthService.isLoggedIn()) {
        final fallbackResponse = await ApiService.post(
          '${ApiConfig.baseUrl}/presence/ping',
          body: {},
        );
        return fallbackResponse.success;
      }
      return false;
    } finally {
      _isSyncing = false;
    }
  }

  static void _notifyLocationChange({required bool hasGps}) {
    locationNotifier.value = UserLocationData(
      latitude: currentLatitude,
      longitude: currentLongitude,
      placeName: currentPlaceName,
      hasExactGps: hasGps,
    );
  }
}
