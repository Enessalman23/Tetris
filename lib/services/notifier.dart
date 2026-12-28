import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../game/reminders.dart';
import '../l10n.dart';
import 'storage.dart';

/// What the game needs from the system's notifications. This one does
/// nothing, which is what tests and unsupported platforms get.
class Notifier {
  static Notifier instance = Notifier();

  /// Asks the system for permission; true when notifications are allowed.
  Future<bool> requestPermission() async => false;

  /// Whether the system lets the app notify right now.
  Future<bool> allowed() async => false;

  /// Replaces whatever was planned with [reminders].
  Future<void> schedule(List<Reminder> reminders) async {}

  Future<void> cancelAll() async {}

  /// Plans the week ahead, or clears it when reminders are switched off.
  Future<void> refresh(Storage storage) async {
    try {
      if (storage.notifyOn && await allowed()) {
        await schedule(planReminders(DateTime.now()));
      } else {
        await cancelAll();
      }
    } catch (error) {
      // Reminders are a nicety; they never stop the game.
      debugPrint('Reminders: $error');
    }
  }

  /// On the first launch asks for permission, then plans the reminders.
  Future<void> start(Storage storage) async {
    try {
      if (!storage.askedNotify) {
        await storage.setAskedNotify();
        await requestPermission();
      }
    } catch (error) {
      debugPrint('Notification permission: $error');
    }
    await refresh(storage);
  }
}

/// Reminders scheduled on the phone itself; no server is involved.
class LocalNotifier extends Notifier {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
      )
      .then((_) {});

  Future<AndroidFlutterLocalNotificationsPlugin?> _android() async {
    await _init();
    return _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
  }

  @override
  Future<bool> requestPermission() async =>
      await (await _android())?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> allowed() async =>
      await (await _android())?.areNotificationsEnabled() ?? false;

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    await _init();
    await _plugin.cancelAll();
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        // An exact moment, so no time zone database is needed.
        scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            say('Hatırlatmalar', 'Reminders'),
            channelDescription: say('Günlük ödül ve görev hatırlatmaları',
                'Daily reward and mission reminders'),
          ),
        ),
        // No need to be on the minute, so no exact alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }
}
