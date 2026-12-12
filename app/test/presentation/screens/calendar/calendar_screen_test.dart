import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nousdeux/core/constants/calendar_strings.dart';
import 'package:nousdeux/core/l10n/app_languages.dart';
import 'package:nousdeux/data/models/calendar_event_model.dart';
import 'package:nousdeux/domain/entities/calendar_event_entity.dart';
import 'package:nousdeux/presentation/providers/calendar_provider.dart';
import 'package:nousdeux/presentation/screens/calendar/calendar_event_form_screen.dart';
import 'package:nousdeux/presentation/screens/calendar/calendar_follow_screen.dart';
import 'package:nousdeux/presentation/screens/calendar/calendar_screen.dart';

import '../../../helpers/fixtures.dart';
import '../../../helpers/test_app.dart';

DateTime _today({int hour = 0, int minute = 0}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour, minute);
}

/// Another day of the current month (the 1st, or the 2nd on the 1st).
DateTime _otherDayThisMonth({int hour = 0}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day == 1 ? 2 : 1, hour);
}

DateTime _nextMonth({int hour = 0}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month + 1, 10, hour);
}

Finder _ownerDots({required bool mine}) =>
    find.byWidgetPredicate((w) => w is OwnerDot && w.isMine == mine);

void main() {
  Future<TestDeps> pumpCalendar(
    WidgetTester tester, {
    List<CalendarEventEntity> events = const [],
    String lang = 'fr',
    String? partnerName = 'Alex',
    List<Override> overrides = const [],
    DateTime? partnerSyncedAt,
  }) async {
    final deps = TestDeps(
      myProfile: profile(language: lang, partner: partnerId),
      partner: partnerProfile(
        username: partnerName,
        calendarSyncedAt: partnerSyncedAt,
      ),
      events: events,
    );
    await pumpScreen(
      tester,
      const CalendarHomeScreen(),
      deps: deps,
      overrides: overrides,
    );
    return deps;
  }

  for (final lang in AppLanguages.supported) {
    testWidgets('[$lang] the title stays on one line on a narrow phone', (
      tester,
    ) async {
      // An iPhone SE / small Android: 320 points wide, with large text.
      tester.view.physicalSize = const Size(960, 1704);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpCalendar(tester, lang: lang);

      final title = tester.renderObject<RenderParagraph>(
        find.text(calendarTitle(lang)),
      );
      final lines = title.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: calendarTitle(lang).length),
      );
      expect(lines.map((b) => b.top).toSet(), hasLength(1));
      expect(title.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('[$lang] header shows the month and the title', (tester) async {
      await pumpCalendar(tester, lang: lang);

      expect(find.text(calendarTitle(lang)), findsOneWidget);
      expect(
        find.text(
          DateFormat(
            'MMMM y',
            AppLanguages.dateLocale(lang),
          ).format(DateTime.now()).toUpperCase(),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip(calendarAdd(lang)), findsOneWidget);
    });

    testWidgets('[$lang] an empty month says nothing is planned', (
      tester,
    ) async {
      await pumpCalendar(tester, lang: lang);
      final month = DateFormat.MMMM(
        AppLanguages.dateLocale(lang),
      ).format(DateTime.now());

      expect(find.text(calendarNothingInMonth(lang, month)), findsOneWidget);
      expect(find.text(calendarCreateEvent(lang)), findsOneWidget);
    });
  }

  testWidgets('the arrows move between months, "today" comes back', (
    tester,
  ) async {
    await pumpCalendar(tester);
    final next = DateTime(DateTime.now().year, DateTime.now().month + 1);
    String label(DateTime m) => DateFormat(
      'MMMM y',
      AppLanguages.dateLocale('fr'),
    ).format(m).toUpperCase();

    await tester.tap(find.byTooltip(calendarNextMonth('fr')));
    await tester.pumpAndSettle();
    expect(find.text(label(next)), findsOneWidget);
    expect(
      find.text(
        calendarNothingInMonth(
          'fr',
          DateFormat.MMMM(AppLanguages.dateLocale('fr')).format(next),
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip(calendarToday('fr')));
    await tester.pumpAndSettle();
    expect(find.text(label(DateTime.now())), findsOneWidget);

    await tester.tap(find.byTooltip(calendarPreviousMonth('fr')));
    await tester.pumpAndSettle();
    expect(
      find.text(label(DateTime(DateTime.now().year, DateTime.now().month - 1))),
      findsOneWidget,
    );
  });

  testWidgets('a swipe left shows the next month, a swipe right the one '
      'before', (tester) async {
    await pumpCalendar(tester);
    final now = DateTime.now();
    String label(DateTime m) => DateFormat(
      'MMMM y',
      AppLanguages.dateLocale('fr'),
    ).format(m).toUpperCase();

    await tester.fling(
      find.text(
        calendarNothingInMonth(
          'fr',
          DateFormat.MMMM(AppLanguages.dateLocale('fr')).format(now),
        ),
      ),
      const Offset(-200, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(find.text(label(DateTime(now.year, now.month + 1))), findsOneWidget);

    for (var i = 0; i < 2; i++) {
      await tester.fling(
        find.text(calendarCreateEvent('fr')),
        const Offset(200, 0),
        800,
      );
      await tester.pumpAndSettle();
    }
    expect(find.text(label(DateTime(now.year, now.month - 1))), findsOneWidget);
  });

  testWidgets('a slow sideways drag or a scroll leaves the month alone', (
    tester,
  ) async {
    await pumpCalendar(tester);
    final now = DateTime.now();
    final month = find.text(
      DateFormat(
        'MMMM y',
        AppLanguages.dateLocale('fr'),
      ).format(now).toUpperCase(),
    );

    await tester.drag(
      find.text(calendarCreateEvent('fr')),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.text(calendarCreateEvent('fr')),
      const Offset(-20, -300),
      800,
    );
    await tester.pumpAndSettle();
    expect(month, findsOneWidget);
  });

  testWidgets('the empty-state action opens a new event form', (tester) async {
    await pumpCalendar(tester);

    await tester.tap(find.text(calendarCreateEvent('fr')));
    await tester.pumpAndSettle();

    expect(find.byType(CalendarEventFormScreen), findsOneWidget);
    expect(find.text(calendarEventNew('fr')), findsOneWidget);
  });

  testWidgets('the add button opens a new event form too', (tester) async {
    await pumpCalendar(tester, lang: 'en');

    await tester.tap(find.byTooltip(calendarAdd('en')));
    await tester.pumpAndSettle();

    expect(find.text(calendarEventNew('en')), findsOneWidget);
  });

  group("the month's events", () {
    final mine = event(
      id: 'mine',
      title: 'Cinéma',
      description: 'Séance de 20h',
      start: _today(hour: 19, minute: 45),
    );
    final theirs = event(
      id: 'theirs',
      title: 'Dentiste',
      start: _today(hour: 9, minute: 5),
      createdBy: partnerId,
    );
    final otherDay = event(
      id: 'other-day',
      title: 'Brunch',
      start: _otherDayThisMonth(hour: 11),
    );
    final later = event(id: 'later', title: 'Ski', start: _nextMonth(hour: 8));

    testWidgets('are listed by day and time, with their details', (
      tester,
    ) async {
      await pumpCalendar(tester, events: [mine, theirs, otherDay, later]);

      expect(find.text('Cinéma'), findsOneWidget);
      expect(find.text('Séance de 20h'), findsOneWidget);
      expect(find.text('19:45'), findsOneWidget);
      expect(find.text('Dentiste'), findsOneWidget);
      expect(find.text('09:05'), findsOneWidget);
      expect(find.text('Brunch'), findsOneWidget);
      expect(find.text('Ski'), findsNothing);
      // The morning appointment comes before the evening one.
      expect(
        tester.getTopLeft(find.text('Dentiste')).dy,
        lessThan(tester.getTopLeft(find.text('Cinéma')).dy),
      );
    });

    // Postgres sends timestamptz with an offset, which parses as UTC.
    testWidgets('a server row shows its local time', (tester) async {
      final noon = _today(hour: 12);
      final fromServer = CalendarEventModel.fromJson({
        'id': 'server',
        'couple_id': coupleId,
        'title': 'Déjeuner',
        'start_time': noon.toUtc().toIso8601String(),
        'created_by': meId,
      }).toEntity();

      await pumpCalendar(tester, events: [fromServer]);

      expect(find.text('Déjeuner'), findsOneWidget);
      expect(find.text('12:00'), findsOneWidget);
    });

    testWidgets('the next month shows its own events', (tester) async {
      await pumpCalendar(tester, events: [mine, later]);

      await tester.tap(find.byTooltip(calendarNextMonth('fr')));
      await tester.pumpAndSettle();

      expect(find.text('Ski'), findsOneWidget);
      expect(find.text('Cinéma'), findsNothing);
    });

    testWidgets('a swipe across the events turns the page too', (tester) async {
      await pumpCalendar(tester, events: [mine, later]);

      await tester.fling(find.text('Cinéma'), const Offset(-200, 0), 800);
      await tester.pumpAndSettle();

      expect(find.text('Ski'), findsOneWidget);
      expect(find.text('Cinéma'), findsNothing);
    });

    testWidgets('mine are marked "Me", the partner\'s with their name', (
      tester,
    ) async {
      await pumpCalendar(tester, events: [mine, theirs]);

      // Once on the event, once in the legend.
      expect(find.text(calendarMe('fr')), findsNWidgets(2));
      expect(find.text('Alex'), findsNWidgets(2));
      expect(_ownerDots(mine: true), findsNWidgets(2));
      expect(_ownerDots(mine: false), findsNWidgets(2));
    });

    testWidgets('a partner without a name is "Partner"', (tester) async {
      await pumpCalendar(
        tester,
        events: [theirs],
        lang: 'en',
        partnerName: '  ',
      );

      expect(find.text(calendarPartner('en')), findsNWidgets(2));
    });

    testWidgets('a countdown says so', (tester) async {
      await pumpCalendar(
        tester,
        events: [
          event(
            id: 'trip',
            title: 'Annecy',
            start: _today(hour: 18),
            isCountdown: true,
          ),
        ],
      );

      expect(find.text(calendarEventCountdown('fr')), findsOneWidget);
    });

    testWidgets('tapping an event opens it for editing', (tester) async {
      await pumpCalendar(tester, events: [mine]);

      await tester.tap(find.text('Cinéma'));
      await tester.pumpAndSettle();

      expect(find.text(calendarEventEdit('fr')), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Cinéma'), findsOneWidget);
    });

    testWidgets('long-press asks before deleting, for both of you', (
      tester,
    ) async {
      final deps = await pumpCalendar(tester, events: [mine, theirs]);

      await tester.longPress(find.text('Cinéma'));
      await tester.pumpAndSettle();
      expect(find.text(calendarDeleteEventTitle('fr')), findsOneWidget);
      expect(
        find.text(calendarDeleteEventConfirm('fr', 'Cinéma')),
        findsOneWidget,
      );

      await tester.tap(find.text(calendarCancel('fr')));
      await tester.pumpAndSettle();
      expect(deps.calendar.deletedIds, isEmpty);
      expect(find.text('Cinéma'), findsOneWidget);

      await tester.longPress(find.text('Cinéma'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(calendarDelete('fr')));
      await tester.pumpAndSettle();
      expect(deps.calendar.deletedIds, ['mine']);
      expect(find.text('Cinéma'), findsNothing);
      expect(find.text('Dentiste'), findsOneWidget);
    });
  });

  group('events from a followed phone calendar', () {
    final synced = event(
      id: 'synced',
      title: 'Dentiste',
      start: _today(hour: 9),
      end: _today(hour: 10),
      createdBy: partnerId,
      sourceKey: 'k-dentiste',
    );

    for (final lang in AppLanguages.supported) {
      testWidgets('[$lang] show a phone and open read-only, countdown aside', (
        tester,
      ) async {
        final deps = await pumpCalendar(tester, events: [synced], lang: lang);
        final from = calendarSyncedFrom(lang, 'Alex', mine: false);
        expect(
          find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == from),
          findsOneWidget,
        );

        await tester.tap(find.text('Dentiste'));
        await tester.pumpAndSettle();

        expect(find.text(calendarEventEdit(lang)), findsNothing);
        expect(find.text(from.toUpperCase()), findsOneWidget);
        expect(
          find.text(calendarSyncedReadOnly(lang, 'Alex', mine: false)),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(SwitchListTile, calendarEventCountdown(lang)),
        );
        await tester.pumpAndSettle();
        expect(deps.calendar.countdownCalls, [(id: 'synced', on: true)]);
      });

      testWidgets(
        '[$lang] the partner\'s calendar freshness is in the header',
        (tester) async {
          final at = DateTime.now().subtract(const Duration(minutes: 5));
          await pumpCalendar(tester, lang: lang, partnerSyncedAt: at);

          expect(
            find.text(
              calendarPartnerFresh(
                lang,
                'Alex',
                calendarAgo(lang, at, DateTime.now()),
              ),
            ),
            findsOneWidget,
          );
        },
      );
    }

    for (final lang in AppLanguages.supported) {
      testWidgets('[$lang] an all-day event says so instead of 00:00', (
        tester,
      ) async {
        final birthday = event(
          id: 'birthday',
          title: 'Anniversaire',
          start: _today(),
          end: _today(),
          sourceKey: 'k-birthday',
        );
        await pumpCalendar(tester, events: [birthday], lang: lang);

        expect(find.text(calendarAllDay(lang)), findsOneWidget);
        expect(find.text('00:00'), findsNothing);

        await tester.tap(find.text('Anniversaire'));
        await tester.pumpAndSettle();
        expect(find.textContaining(calendarAllDay(lang)), findsNWidgets(2));
        expect(find.textContaining('00:00'), findsNothing);
      });
    }

    testWidgets('long-press opens the same sheet, never a delete', (
      tester,
    ) async {
      final deps = await pumpCalendar(tester, events: [synced]);

      await tester.longPress(find.text('Dentiste'));
      await tester.pumpAndSettle();

      expect(find.text(calendarDeleteEventTitle('fr')), findsNothing);
      expect(
        find.text(calendarSyncedReadOnly('fr', 'Alex', mine: false)),
        findsOneWidget,
      );
      expect(deps.calendar.deletedIds, isEmpty);
    });

    testWidgets('no freshness line while the partner follows nothing', (
      tester,
    ) async {
      await pumpCalendar(tester);
      expect(find.textContaining('Alex ·'), findsNothing);
    });

    testWidgets('the phone calendar button opens the follow screen', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await pumpCalendar(tester);

      await tester.tap(find.byTooltip(calendarFollowLabel('fr')));
      await tester.pumpAndSettle();

      expect(find.byType(CalendarFollowScreen), findsOneWidget);
    });
  });

  testWidgets('a stream error is shown in place of the list', (tester) async {
    await pumpCalendar(
      tester,
      overrides: [
        calendarEventsProvider.overrideWith(
          (ref) => Stream.error(Exception('offline')),
        ),
      ],
    );

    expect(find.text('Exception: offline'), findsOneWidget);
    expect(find.text(calendarCreateEvent('fr')), findsNothing);
  });
}
