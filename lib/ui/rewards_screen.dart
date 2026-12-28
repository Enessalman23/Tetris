import 'package:flutter/material.dart';

import '../game/economy.dart';
import '../game/session.dart';
import '../l10n.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'widgets.dart';

/// The daily login reward and the three missions of the day.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  Storage get storage => widget.storage;

  Widget _login(int day) {
    final ready = storage.rewardReady(day);
    final step = storage.rewardStep(day);
    return GameCard(
      highlight: ready,
      child: Column(
        children: [
          OutlineText(say('GÜNLÜK ÖDÜL', 'DAILY REWARD'),
              size: 20, color: kGold),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < kDailyRewards.length; i++)
                Container(
                  width: 62,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: i == step ? kGold : const Color(0xFF6B4A33),
                      width: 2,
                    ),
                    color: i < step || (i == step && !ready)
                        ? const Color(0x804A8F3A)
                        : null,
                  ),
                  child: Column(
                    children: [
                      OutlineText(say('${i + 1}. gün', 'Day ${i + 1}'), size: 11),
                      OutlineText('${kDailyRewards[i]}', size: 15),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          GameButton(
            label: ready
                ? say('ÖDÜLÜ AL', 'CLAIM')
                : say('YARIN YİNE GEL', 'COME BACK TOMORROW'),
            onTap: ready
                ? () => setState(() {
                      storage.claimReward(day);
                      Sfx.play('win');
                    })
                : null,
          ),
        ],
      ),
    );
  }

  Widget _mission(Mission mission, int day) {
    final claimed = storage.missionClaimed(mission, day);
    final ready = storage.missionReady(mission, day);
    final done = storage.tally(mission.tally, day).clamp(0, mission.target);
    return GameCard(
      highlight: ready,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlineText(tr(mission.text), size: 16, align: TextAlign.left),
                const SizedBox(height: 4),
                OutlineText(
                  '$done/${mission.target}   +${mission.reward} ${say('altın', 'coins')}',
                  size: 13,
                  color: kGold,
                  align: TextAlign.left,
                ),
              ],
            ),
          ),
          GameButton(
            label: claimed ? say('ALINDI', 'DONE') : say('AL', 'GET'),
            width: 100,
            height: 58,
            fontSize: 15,
            onTap: ready
                ? () => setState(() {
                      storage.claimMission(mission, day);
                      Sfx.play('win');
                    })
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = dayNumber(DateTime.now());
    return GamePage(
      say('GÖREVLER', 'MISSIONS'),
      trailing: CoinBadge(storage.coins, size: 16),
      children: [
        _login(day),
        OutlineText(say('BUGÜNÜN GÖREVLERİ', "TODAY'S MISSIONS"),
            size: 20, color: kGold),
        const SizedBox(height: 8),
        for (final mission in missionsOf(day)) _mission(mission, day),
      ],
    );
  }
}
