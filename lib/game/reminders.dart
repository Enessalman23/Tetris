/// Which notifications to leave behind for the coming week.
library;

import '../l10n.dart';

/// Hour of the day, in the phone's time, a reminder arrives.
const int kReminderHour = 19;

class Reminder {
  const Reminder(this.id, this.at, this.title, this.body);

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

const List<(String, String)> _messages = [
  ('Günlük ödülün hazır!', 'Altınını al, seriyi bozma.'),
  ('Yeni görevler geldi', 'Bugünün üç görevi seni bekliyor.'),
  ('Kum seni çağırıyor', 'Günlük görevde bugünkü skorun kaç olacak?'),
];

/// One reminder for each of the next seven days. Nothing for today, as the
/// player is here; after a week without playing they stop.
List<Reminder> planReminders(DateTime now) => [
      for (var day = 1; day <= 7; day++)
        Reminder(
          day,
          DateTime(now.year, now.month, now.day + day, kReminderHour),
          tr(_messages[(day - 1) % _messages.length].$1),
          tr(_messages[(day - 1) % _messages.length].$2),
        ),
    ];
