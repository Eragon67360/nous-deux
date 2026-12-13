import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:nousdeux/core/utils/provider_retry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nousdeux/core/errors/failures.dart';
import 'package:nousdeux/core/l10n/app_languages.dart';
import 'package:nousdeux/presentation/providers/auth_provider.dart';
import 'package:nousdeux/presentation/providers/locale_provider.dart';
import 'package:nousdeux/presentation/providers/location_provider.dart';
import 'package:nousdeux/presentation/providers/pairing_provider.dart';
import 'package:nousdeux/presentation/providers/profile_provider.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

void main() {
  ProviderContainer containerFor(TestDeps deps) {
    final container = ProviderContainer(
      retry: noProviderRetry,
      overrides: deps.overrides,
    );
    addTearDown(container.dispose);
    return container;
  }

  group('myProfileProvider', () {
    test('loads the profile of the signed-in user', () async {
      final deps = TestDeps(myProfile: profile(username: 'Camille'));
      final c = containerFor(deps);
      c.listen(myProfileProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        (await (c..listen(myProfileProvider, (_, _) {})).read(
          myProfileProvider.future,
        ))?.username,
        'Camille',
      );
    });

    test('is null when signed out, without asking the repository', () async {
      final deps = TestDeps(user: null);
      final c = containerFor(deps);
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        await (c..listen(myProfileProvider, (_, _) {})).read(
          myProfileProvider.future,
        ),
        isNull,
      );
      expect(deps.profiles.getOrCreateCalls, 0);
    });

    test('a server failure is an error, not a missing account', () async {
      final deps = TestDeps()
        ..profiles.loadFailure = const ServerFailure('504');
      final c = containerFor(deps);
      c.listen(myProfileProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      await expectLater(
        (c..listen(myProfileProvider, (_, _) {})).read(
          myProfileProvider.future,
        ),
        throwsA(isA<ProfileUnavailableException>()),
      );
    });
  });

  group('partnerProfileProvider', () {
    test('loads the partner named on my profile', () async {
      final c = containerFor(
        TestDeps(partner: partnerProfile(username: 'Alex')),
      );
      c.listen(partnerProfileProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        (await (c..listen(partnerProfileProvider, (_, _) {})).read(
          partnerProfileProvider.future,
        ))?.username,
        'Alex',
      );
    });

    test('is null without a partner', () async {
      final c = containerFor(TestDeps());
      c.listen(partnerProfileProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        await (c..listen(partnerProfileProvider, (_, _) {})).read(
          partnerProfileProvider.future,
        ),
        isNull,
      );
    });

    test('is null when the partner profile cannot be read', () async {
      // Partner id on my profile, but the repository has no such profile.
      final c = containerFor(TestDeps(myProfile: profile(partner: partnerId)));
      c.listen(partnerProfileProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        await (c..listen(partnerProfileProvider, (_, _) {})).read(
          partnerProfileProvider.future,
        ),
        isNull,
      );
    });
  });

  group('myCoupleProvider', () {
    test('returns the couple from the repository', () async {
      final c = containerFor(TestDeps(couple: couple()));
      c.listen(myCoupleProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        (await (c..listen(myCoupleProvider, (_, _) {})).read(
          myCoupleProvider.future,
        ))?.id,
        coupleId,
      );
    });

    test('is null when signed out', () async {
      final c = containerFor(TestDeps(user: null, couple: couple()));
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        await (c..listen(myCoupleProvider, (_, _) {})).read(
          myCoupleProvider.future,
        ),
        isNull,
      );
    });
  });

  group('location sharing providers', () {
    test('mine comes from the repository when signed in', () async {
      final c = containerFor(
        TestDeps(myLocation: location(lat: 48.85, lng: 2.35)),
      );
      c.listen(myLocationSharingProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      final mine = await (c..listen(myLocationSharingProvider, (_, _) {})).read(
        myLocationSharingProvider.future,
      );
      expect(mine?.isSharing, isTrue);
      expect(mine?.hasPosition, isTrue);
    });

    test("partner's is only fetched when I have a partner", () async {
      final withPartner = containerFor(
        TestDeps(
          partner: partnerProfile(),
          partnerLocation: location(userId: partnerId, lat: 1, lng: 2),
        ),
      );
      withPartner.listen(partnerLocationSharingProvider, (_, _) {});
      await (withPartner..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        (await (withPartner..listen(partnerLocationSharingProvider, (_, _) {}))
                .read(partnerLocationSharingProvider.future))
            ?.userId,
        partnerId,
      );

      final alone = containerFor(
        TestDeps(partnerLocation: location(userId: partnerId, lat: 1, lng: 2)),
      );
      alone.listen(partnerLocationSharingProvider, (_, _) {});
      await (alone..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      expect(
        await (alone..listen(partnerLocationSharingProvider, (_, _) {})).read(
          partnerLocationSharingProvider.future,
        ),
        isNull,
      );
    });
  });

  group('appLocaleProvider', () {
    test('follows the profile language once loaded', () async {
      final c = containerFor(TestDeps(myProfile: profile(language: 'en')));
      c.listen(appLocaleProvider, (_, _) {});
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      await (c..listen(myProfileProvider, (_, _) {})).read(
        myProfileProvider.future,
      );
      expect(c.read(appLocaleProvider), const Locale('en'));
    });

    test("falls back to the phone's language without a profile", () async {
      final c = containerFor(TestDeps(user: null));
      await (c..listen(currentUserProvider, (_, _) {})).read(
        currentUserProvider.future,
      );
      await (c..listen(myProfileProvider, (_, _) {})).read(
        myProfileProvider.future,
      );
      final device = ui.PlatformDispatcher.instance.locale;
      expect(c.read(appLocaleProvider), Locale(AppLanguages.forDevice(device)));
    });
  });

  test('deviceLanguageProvider maps the device locale to an app language', () {
    final container = ProviderContainer(retry: noProviderRetry);
    addTearDown(container.dispose);
    final device = ui.PlatformDispatcher.instance.locale;
    expect(
      container.read(deviceLanguageProvider),
      AppLanguages.forDevice(device),
    );
  });
}
