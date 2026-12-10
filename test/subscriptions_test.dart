import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickmate/core/app_language.dart';
import 'package:quickmate/core/storage_service.dart';
import 'package:quickmate/models/subscription_models.dart';
import 'package:quickmate/models/user_model.dart';
import 'package:quickmate/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AppLanguage.currentLanguageCode = 'en';
    appLocaleNotifier.value = const Locale('en');
  });

  test('SubscriptionOverview and UserModel parse ads config and limits cleanly', () {
    final overview = SubscriptionOverview.fromJson({
      'active_subscription': {
        'id': 9,
        'plan_id': 2,
        'title': 'Business Pro',
        'amount_paid': 299,
        'currency': 'INR',
        'expiry_days': 30,
        'is_lifetime': false,
        'expiry_label': '29 days left',
        'status': 'active',
        'ads_enabled': true,
        'ads_interval_minutes': 12,
        'ads_label': 'Ads every 12 mins',
        'limits': {
          'live_work': 10,
          'business': 2,
          'business_items': 50,
          'business_posts': 20,
        },
      },
      'usage': [
        {
          'key': 'live_work',
          'label': 'Live Work Cards',
          'singular': 'Live Work Card',
          'used': 4,
          'limit': 10,
          'is_unlimited': false,
          'remaining': 6,
          'can_create': true,
          'has_subscription': true,
        },
      ],
      'plans': [
        {
          'id': 2,
          'title': 'Business Pro',
          'slug': 'business-pro',
          'description': 'For growing businesses',
          'amount': 299,
          'formatted_amount': '₹299',
          'is_free': false,
          'expiry_days': 30,
          'expiry_label': '30 Days',
          'ads_enabled': true,
          'ads_interval_minutes': 12,
          'ads_label': 'Ads every 12 mins',
          'is_current': true,
          'can_select': true,
          'action_state': 'renew',
          'role_limits': [
            {'key': 'live_work', 'label': 'Live Work Cards', 'limit': 10, 'is_unlimited': false},
          ],
        },
      ],
      'account_type': 'business',
      'account_type_label': 'Business',
    });

    expect(overview.activeSubscription?.title, 'Business Pro');
    expect(overview.activeSubscription?.adsEnabled, isTrue);
    expect(overview.activeSubscription?.adsIntervalMinutes, 12);
    expect(overview.usageMap['live_work']?.used, 4);
    expect(overview.usageMap['live_work']?.limit, 10);
    expect(overview.plans.first.actionState, 'renew');

    final user = UserModel.fromJson({
      'id': 1,
      'name': 'Demo',
      'account_type': 'business',
      'active_subscription': overview.activeSubscription!.toJson(),
    });
    expect(user.hasActiveSubscription, isTrue);
    expect(user.activePlanTitle, 'Business Pro');
    expect(user.adsEnabled, isTrue);
    expect(user.adsIntervalMinutes, 12);
  });

  testWidgets('ProfileScreen shows Subscriptions menu item directly above Settings', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final subFinder = find.text('Subscriptions');
    final settingsFinder = find.text('Settings');

    expect(subFinder, findsOneWidget);
    expect(settingsFinder, findsOneWidget);

    final subDy = tester.getTopLeft(subFinder).dy;
    final settingsDy = tester.getTopLeft(settingsFinder).dy;
    expect(subDy, lessThan(settingsDy));
  });
}
