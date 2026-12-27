import 'dart:async';

import 'package:flutter/material.dart';

import '../game/economy.dart';
import '../game/session.dart';
import '../services/ads.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'booster_icon.dart';
import 'themes.dart';
import 'widgets.dart';

/// Boosters and colour themes for coins, and free coins for watching an ad.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.storage});

  final Storage storage;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  bool _watching = false;

  Storage get storage => widget.storage;

  Future<void> _watch() async {
    if (_watching) return;
    setState(() => _watching = true);
    final earned = await Ads.instance.showRewarded();
    if (earned) {
      storage.countAd(dayNumber(DateTime.now()));
      await storage.addCoins(kAdCoins);
      Sfx.play('win');
    }
    if (mounted) setState(() => _watching = false);
  }

  Widget _freeCoins() {
    final left = storage.adsLeft(dayNumber(DateTime.now()));
    final ready = Ads.instance.rewardedReady;
    return GameCard(
      child: Column(
        children: [
          const OutlineText('BEDAVA ALTIN', size: 20, color: kGold),
          const SizedBox(height: 6),
          OutlineText(
            left == 0
                ? 'Bugünlük bitti, yarın yine gel.'
                : ready
                    ? 'Kısa bir reklam izle, $kAdCoins altın al. Kalan: $left'
                    : 'Reklam şu an hazır değil.',
            size: 14,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: 'REKLAM İZLE',
            onTap: left > 0 && ready && !_watching ? _watch : null,
          ),
        ],
      ),
    );
  }

  Widget _booster(Booster booster) => GameCard(
        child: Row(
          children: [
            BoosterIcon(booster, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlineText(
                    '${booster.label}  x${storage.boosters(booster)}',
                    size: 16,
                    color: kGold,
                    align: TextAlign.left,
                  ),
                  OutlineText(
                    booster.description,
                    size: 13,
                    align: TextAlign.left,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PriceButton(
              label: '${booster.label} satın al',
              price: booster.price,
              onTap: storage.coins < booster.price
                  ? null
                  : () => setState(() => storage.buyBooster(booster)),
            ),
          ],
        ),
      );

  Widget _theme(GameTheme theme) {
    final open = theme.openFor(storage);
    final chosen = storage.themeId == theme.id;
    void choose() {
      setState(() {
        applyTheme(theme);
        unawaited(storage.setTheme(theme.id));
      });
    }

    final VoidCallback? onTap = open
        ? () {
            Sfx.play('click');
            choose();
          }
        : null;
    final stars = theme.stars;
    return GameCard(
      highlight: chosen,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              enabled: open,
              selected: chosen,
              label: 'Tema ${theme.name}',
              excludeSemantics: true,
              onTap: onTap,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlineText(
                      chosen ? '${theme.name} (seçili)' : theme.name,
                      size: 17,
                      align: TextAlign.left,
                    ),
                    if (!open && stars != null)
                      OutlineText(
                        'ya da $stars yıldız',
                        size: 12,
                        align: TextAlign.left,
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final color in theme.sand)
                          Container(
                            width: 18,
                            height: 18,
                            margin: const EdgeInsets.only(right: 4),
                            color: color,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!open)
            PriceButton(
              label: '${theme.name} temasını satın al',
              price: theme.price,
              onTap: storage.coins < theme.price
                  ? null
                  : () {
                      if (storage.buyTheme(theme.id, theme.price)) choose();
                    },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GamePage(
        'MAĞAZA',
        trailing: CoinBadge(storage.coins, size: 16),
        children: [
          ValueListenableBuilder(
            valueListenable: Ads.instance.loaded,
            builder: (_, _, _) => _freeCoins(),
          ),
          const OutlineText('GÜÇLENDİRİCİLER', size: 20, color: kGold),
          const SizedBox(height: 8),
          for (final booster in Booster.values) _booster(booster),
          const SizedBox(height: 8),
          const OutlineText('TEMALAR', size: 20, color: kGold),
          const SizedBox(height: 8),
          for (final theme in kThemes) _theme(theme),
        ],
      );
}

/// A small gold button that shows what something costs.
class PriceButton extends StatelessWidget {
  const PriceButton({
    super.key,
    required this.label,
    required this.price,
    required this.onTap,
  });

  final String label;
  final int price;
  final VoidCallback? onTap;

  void _buy() {
    Sfx.play('click');
    onTap!();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        onTap: onTap == null ? null : _buy,
        child: GestureDetector(
          onTap: onTap == null ? null : _buy,
          child: Opacity(
            opacity: onTap == null ? 0.45 : 1,
            child: Container(
              width: 78,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xF0A8652C),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: kGold, width: 2),
              ),
              child: FittedBox(child: CoinBadge(price, size: 15)),
            ),
          ),
        ),
      );
}
