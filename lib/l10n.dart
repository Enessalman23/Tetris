/// The game speaks Turkish and English.
///
/// Screens write both texts side by side with [say]. Texts that live in the
/// game's tables are written in Turkish there and looked up here with [tr].
library;

/// Set from the player's choice, or the phone's language on the first launch.
bool english = false;

String say(String turkish, String inEnglish) => english ? inEnglish : turkish;

String tr(String turkish) => english ? kEnglish[turkish] ?? turkish : turkish;

const Map<String, String> kEnglish = {
  // Chapters.
  'Kumullar': 'The Dunes',
  'Taş Vadi': 'Stone Valley',
  'Mor Fırtına': 'Purple Storm',
  'Renk Cümbüşü': 'Colour Riot',
  'Fırtına Gözü': 'Eye of the Storm',
  'Altın Çöl': 'Golden Desert',

  // Level names.
  'İlk Tanecik': 'First Grain',
  'İki Kıyı': 'Two Shores',
  'Puan Avı': 'Score Hunt',
  'Kızıl Hasat': 'Red Harvest',
  'İlk Kazı': 'First Dig',
  'Çifte Dalga': 'Double Wave',
  'Kum Saati': 'Hourglass',
  'Mavi Akıntı': 'Blue Current',
  'Gömülü Hazine': 'Buried Treasure',
  'Kumul Kapısı': 'Dune Gate',
  'İlk Kaya': 'First Rock',
  'İkiz Sütun': 'Twin Pillars',
  'Basamaklar': 'The Steps',
  'Sarı Damar': 'Yellow Vein',
  'Saklı Oda': 'Hidden Room',
  'Huni': 'The Funnel',
  'Köprü': 'The Bridge',
  'Dar Geçit': 'Narrow Pass',
  'Kayıp Mücevher': 'Lost Jewel',
  'Vadi Bekçisi': 'Valley Keeper',
  'Mor Sabah': 'Purple Morning',
  'Gökkuşağı': 'Rainbow',
  'Ametist': 'Amethyst',
  'Derin Kazı': 'Deep Dig',
  'Üç Kule': 'Three Towers',
  'Hızlı Kum': 'Quicksand',
  'Zümrüt Kasa': 'Emerald Vault',
  'Kum Fırtınası': 'Sandstorm',
  'Firavunun Mührü': "Pharaoh's Seal",
  'Beşli Dans': 'Dance of Five',
  'Derin Deniz': 'Deep Sea',
  'Zümrüt Yol': 'Emerald Road',
  'Taş Ada': 'Stone Island',
  'Çifte Sütun': 'Double Column',
  'Güneş Yamacı': 'Sunny Slope',
  'Gün Batımı': 'Sunset',
  'Kehribar': 'Amber',
  'Son Fırtına': 'Last Storm',
  'Kum Ustası': 'Sand Master',
  'Buz Kapısı': 'Ice Gate',
  'İlk Esinti': 'First Breeze',
  'Dönen Rüzgar': 'Turning Wind',
  'Tahta Köprü': 'Wooden Bridge',
  'Kereste Kampı': 'Lumber Camp',
  'Asit Yağmuru': 'Acid Rain',
  'Yükselen Kum': 'Rising Sand',
  'Donmuş Orman': 'Frozen Forest',
  'Fırtınanın Gözü': "The Storm's Eye",
  'Altın Kapı': 'Golden Gate',
  'Sıcak Rüzgar': 'Hot Wind',
  'Ahşap Kule': 'Wooden Tower',
  'Vaha': 'Oasis',
  'Kum Girdabı': 'Whirlpool',
  'Gizli Mezar': 'Secret Tomb',
  'Beş Renk Rüzgarı': 'Five Colour Wind',
  'Kervan Yolu': 'Caravan Road',
  'Firavunun Hazinesi': "Pharaoh's Hoard",
  'Altın Çölün Kalbi': 'Heart of the Desert',

  // Level hints.
  'Aynı renk kumu soldan sağa birleştir.':
      'Join one colour from the left wall to the right.',
  'Kum kayar: boşluğun yanına bırak.': 'Sand slides: drop beside the gap.',
  'Zincirleme patlamalar puanı katlar.': 'Chain reactions multiply points.',
  'Sadece kırmızı taneler sayılır.': 'Only red grains count.',
  'Parlayan kumu kendi rengiyle patlat.':
      'Blast the shining sand with its own colour.',
  'Yeni: BOMBA! Düştüğü yeri uçurur.': 'New: BOMB! Blows up where it lands.',
  'Süre dolarsa blok kendiliğinden düşer.':
      'When time runs out the block drops.',
  'Taşlar patlamaz; kum etrafından akar.':
      'Stones never blow up; sand flows around.',
  'Yeni: SU! Kumu düzleştirir.': 'New: WATER! It levels the sand.',
  'Yeni: GÖKKUŞAĞI! Her renkle eşleşir.':
      'New: RAINBOW! Matches every colour.',
  'Beş renk ve iki renkli bloklar!': 'Five colours and two-colour blocks!',
  'Yeni: BUZ! 2 blok sonra kuma çözülür.':
      'New: ICE! Melts into sand after 2 blocks.',
  'Yeni: RÜZGAR! Kum yana savrulur.': 'New: WIND! Sand drifts sideways.',
  'Rüzgar her 5 blokta yön değiştirir.': 'The wind turns every 5 blocks.',
  'Yeni: TAHTA! Yanında patlama olunca kırılır.':
      'New: WOOD! A blast beside it breaks it.',
  'Yeni: ASİT! Kumu ve tahtayı eritir.': 'New: ACID! Eats sand and wood.',
  'Dikkat: kum alttan yükseliyor!': 'Watch out: sand is rising from below!',
  'Güçlendiriciler zor anlarda işe yarar.':
      'Boosters help in tight spots.',

  // Colours.
  'Kırmızı': 'Red',
  'Mavi': 'Blue',
  'Yeşil': 'Green',
  'Sarı': 'Yellow',
  'Mor': 'Purple',

  // Boosters.
  'DEĞİŞTİR': 'SWAP',
  'SU': 'WATER',
  'BOMBA': 'BOMB',
  'GÖKKUŞAĞI': 'RAINBOW',
  'Eldeki bloğu atar, sıradakini getirir.':
      'Throws this block away and brings the next.',
  'Eldeki bloğu suya çevirir.': 'Turns this block into water.',
  'Eldeki bloğu bombaya çevirir.': 'Turns this block into a bomb.',
  'Eldeki blok her renge uyar.': 'This block matches every colour.',

  // Missions.
  '60 blok bırak': 'Drop 60 blocks',
  '120 blok bırak': 'Drop 120 blocks',
  '15 sıra patlat': 'Blast 15 rows',
  '30 sıra patlat': 'Blast 30 rows',
  '5 oyun bitir': 'Finish 5 games',
  '3 seviye kazan': 'Win 3 levels',
  '4 bomba kullan': 'Use 4 bombs',

  // Achievements.
  'İlk Patlama': 'First Blast',
  'Patlama Ustası': 'Blast Master',
  'Seri Başladı': 'On a Roll',
  'Durdurulamaz': 'Unstoppable',
  'Bombacı': 'Bomber',
  'Kum Tüccarı': 'Sand Trader',
  'Kum Sultanı': 'Sand Sultan',
  'Hızlı Eller': 'Quick Hands',
  'Günün Kumu': 'Daily Sand',
  'Kumulları Aştın': 'Over the Dunes',
  'Fırtınayı Dindirdin': 'Storm Tamer',
  'Altın Çölün Efendisi': 'Desert Lord',
  'Yıldız Avcısı': 'Star Hunter',
  'Bir sırayı patlat': 'Blast a row',
  '100 sıra patlat': 'Blast 100 rows',
  '3 kombo yap': 'Make a 3 combo',
  '5 kombo yap': 'Make a 5 combo',
  '10 bomba kullan': 'Use 10 bombs',
  'Klasikte 3000 puan': 'Score 3000 in Classic',
  'Klasikte 10000 puan': 'Score 10000 in Classic',
  'Zamana karşı 800 puan': 'Score 800 in Time Attack',
  'Bir günlük görev bitir': 'Finish a daily puzzle',
  '10 seviye kazan': 'Win 10 levels',
  '50 seviye kazan': 'Win 50 levels',
  '60 seviye kazan': 'Win 60 levels',
  '75 yıldız topla': 'Collect 75 stars',

  // Themes.
  'Çöl': 'Desert',
  'Neon': 'Neon',
  'Şeker': 'Candy',
  'Mücevher': 'Jewel',
  'Lav': 'Lava',
  'Orman': 'Forest',
  'Buzul': 'Glacier',

  // Cheers and unlocks.
  'GÜZEL!': 'NICE!',
  'HARİKA!': 'GREAT!',
  'MUHTEŞEM!': 'AMAZING!',
  'İNANILMAZ!': 'INCREDIBLE!',
  'EFSANE!': 'LEGENDARY!',
  'YENİ: BOMBA': 'NEW: BOMB',
  'YENİ: SU': 'NEW: WATER',
  'YENİ RENK: MOR': 'NEW COLOUR: PURPLE',
  'YENİ: GÖKKUŞAĞI': 'NEW: RAINBOW',
  'KARIŞIK BLOKLAR': 'MIXED BLOCKS',
  'YENİ: BUZ': 'NEW: ICE',
  'YENİ: ASİT': 'NEW: ACID',

  // Reminders.
  'Günlük ödülün hazır!': 'Your daily reward is ready!',
  'Altınını al, seriyi bozma.': 'Grab your coins and keep the streak.',
  'Yeni görevler geldi': 'New missions are here',
  'Bugünün üç görevi seni bekliyor.': "Today's three missions are waiting.",
  'Kum seni çağırıyor': 'The sand is calling',
  'Günlük görevde bugünkü skorun kaç olacak?':
      "What will you score in today's puzzle?",
};
