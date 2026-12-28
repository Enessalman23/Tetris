import 'dart:async';

import 'package:flutter/material.dart';

import '../game/economy.dart';
import '../game/session.dart';
import '../l10n.dart';
import '../services/ads.dart';
import '../services/purchases.dart';
import '../services/sfx.dart';
import '../services/storage.dart';
import 'booster_icon.dart';
import 'theme_preview.dart';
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
          OutlineText(say('BEDAVA ALTIN', 'FREE COINS'),
              size: 20, color: kGold),
          const SizedBox(height: 6),
          OutlineText(
            left == 0
                ? say('Bugünlük bitti, yarın yine gel.',
                    'All used up, come back tomorrow.')
                : ready
                    ? say(
                        'Kısa bir reklam izle, $kAdCoins altın al. Kalan: $left',
                        'Watch a short ad for $kAdCoins coins. Left: $left')
                    : say('Reklam şu an hazır değil.', 'No ad ready yet.'),
            size: 14,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: say('REKLAM İZLE', 'WATCH AD'),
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
                    '${tr(booster.label)}  x${storage.boosters(booster)}',
                    size: 16,
                    color: kGold,
                    align: TextAlign.left,
                  ),
                  OutlineText(
                    tr(booster.description),
                    size: 13,
                    align: TextAlign.left,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PriceButton(
              label: say(
                  '${booster.label} satın al', 'Buy ${tr(booster.label)}'),
              price: booster.price,
              onTap: storage.coins < booster.price
                  ? null
                  : () => setState(() => storage.buyBooster(booster)),
            ),
          ],
        ),
      );

  /// One theme: a picture of its board, its name and how to get it.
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
      child: Column(
        children: [
          Semantics(
            container: true,
            button: true,
            enabled: open,
            selected: chosen,
            label: say('Tema ${theme.name}', 'Theme ${tr(theme.name)}'),
            excludeSemantics: true,
            onTap: onTap,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(
                children: [
                  ThemePreview(theme),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: OutlineText(
                      tr(theme.name),
                      size: 18,
                      color: chosen ? kGold : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // The same height in every state keeps the two columns level.
          SizedBox(
            height: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (open)
                    OutlineText(
                      chosen
                          ? say('SEÇİLİ', 'IN USE')
                          : say('SEÇMEK İÇİN DOKUN', 'TAP TO USE'),
                      size: 13,
                      color: chosen ? kGold : Colors.white,
                    )
                  else ...[
                    PriceButton(
                      label: say('${theme.name} temasını satın al',
                          'Buy the ${tr(theme.name)} theme'),
                      price: theme.price,
                      onTap: storage.coins < theme.price
                          ? null
                          : () {
                              if (storage.buyTheme(theme.id, theme.price)) {
                                choose();
                              }
                            },
                    ),
                    if (stars != null) ...[
                      const SizedBox(height: 4),
                      OutlineText(
                        say('ya da $stars yıldız', 'or $stars stars'),
                        size: 11,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _removeAds() {
    if (storage.adsRemoved) {
      return GameCard(
        highlight: true,
        child: OutlineText(
          say('Reklamlar kaldırıldı. Teşekkürler!', 'Ads removed. Thank you!'),
          size: 16,
          color: kGold,
        ),
      );
    }
    final price = Purchases.instance.price.value;
    return GameCard(
      child: Column(
        children: [
          OutlineText(say('REKLAMSIZ OYNA', 'PLAY WITHOUT ADS'),
              size: 20, color: kGold),
          const SizedBox(height: 6),
          OutlineText(
            price == null
                ? say('Mağazaya şu an ulaşılamıyor.',
                    'The store cannot be reached right now.')
                : say(
                    'Oyun arası reklamlar bir daha çıkmaz. Ödüllü reklamlar isteğine bağlı kalır.',
                    'No more ads between games. Reward ads stay optional.'),
            size: 14,
          ),
          const SizedBox(height: 8),
          GameButton(
            label: price == null
                ? say('REKLAMLARI KALDIR', 'REMOVE ADS')
                : say('KALDIR: $price', 'REMOVE: $price'),
            onTap: price == null
                ? null
                : () => unawaited(Purchases.instance.buyRemoveAds()),
          ),
          if (price != null) ...[
            const SizedBox(height: 8),
            GameButton(
              label: say('SATIN ALIMI GERİ YÜKLE', 'RESTORE PURCHASE'),
              onTap: () => unawaited(Purchases.instance.restore()),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GamePage(
        say('MAĞAZA', 'SHOP'),
        trailing: CoinBadge(storage.coins, size: 16),
        children: [
          ListenableBuilder(
            listenable: Listenable.merge(
                [Purchases.instance.price, Purchases.instance.changes]),
            builder: (_, _) => _removeAds(),
          ),
          ValueListenableBuilder(
            valueListenable: Ads.instance.loaded,
            builder: (_, _, _) => _freeCoins(),
          ),
          OutlineText(say('GÜÇLENDİRİCİLER', 'BOOSTERS'),
              size: 20, color: kGold),
          const SizedBox(height: 8),
          for (final booster in Booster.values) _booster(booster),
          const SizedBox(height: 8),
          OutlineText(say('TEMALAR', 'THEMES'), size: 20, color: kGold),
          const SizedBox(height: 8),
          for (var i = 0; i < kThemes.length; i += 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _theme(kThemes[i])),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < kThemes.length
                      ? _theme(kThemes[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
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
