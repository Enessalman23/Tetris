# Google Play mağaza metni

**Uygulama adı (en çok 30 karakter):** Dune Drop Puzzle: Kum Oyunu

**Kısa açıklama (en çok 80 karakter):**
Bloklar kuma dönüşür. Aynı rengi duvardan duvara ulaştır, patlat!

**Tam açıklama:**

Blokları bırak, gerçek kum taneleri gibi dökülüp yayılsın. Aynı renk kum sol duvardan sağ duvara
ulaştığında sıra patlar ve üstündekiler aşağı akar.

• Her tanenin ayrı hareket ettiği kum fiziği
• 6 bölümde 60 seviye
• Mağaza: güçlendiriciler ve 8 renk teması
• Günlük ödül ve görevler
• Bomba, su, gökkuşağı kumu, buz ve asit
• Rüzgar, tahta platformlar ve alttan yükselen kum
• Klasik, zamana karşı, günlük görev ve rahat mod
• Kombolar, 5 farklı patlama efekti, başarımlar ve açılabilir temalar
• Türkçe ve İngilizce
• İnternetsiz de oynanır; reklam içerir, aradaki reklamlar tek seferlik satın alımla kaldırılabilir

**Kategori:** Bulmaca
**İçerik derecelendirmesi:** anketi Play Console'da doldur (şiddet ve sohbet yok; uygulama içi satın alma ve reklam var). Hedef kitle: 13 yaş ve üstü.
**Gizlilik politikası adresi:** https://gist.github.com/Enessalman23/439c19e1a8666f959fc8ff436ca2db1c (docs/gizlilik.md değişirse burayı da güncelle)
**Veri güvenliği formu:** AdMob nedeniyle veri toplanıyor/paylaşılıyor (reklam kimliği, yaklaşık konum (IP), uygulama etkileşimleri, tanılama).
Google'ın güncel listesi: https://developers.google.com/admob/android/privacy/play-data-disclosure
**Reklam içeriyor:** Evet.
**Uygulama içi satın alma:** Evet ("Reklamları kaldır").

## İngilizce mağaza metni

**App name:** Dune Drop Puzzle: Sand Game

**Short description:**
Blocks turn to sand. Link one colour from wall to wall and blow it up!

**Full description:**

Drop a block and watch it pour and spread like real sand. When one colour reaches from the left
wall to the right wall, it explodes and everything above flows down.

• Sand physics with every grain moving on its own
• 60 levels in 6 chapters
• Bombs, water, rainbow sand, ice and acid
• Wind, wooden platforms and sand rising from below
• Classic, time attack, daily puzzle and relax modes
• 8 themes, boosters, daily rewards and missions
• Combos, 5 explosion styles and achievements
• Turkish and English
• Playable offline; contains ads, the ones between games can be removed with a one-time purchase

## Yüklenecek dosyalar

| Alan | Dosya |
|---|---|
| Uygulama paketi | `DuneDropPuzzle-2.2.1.aab` (depoda değil) |
| Uygulama simgesi | `store/icon-512.png` |
| Öne çıkan görsel | `store/feature-1024x500.png` |
| Telefon ekran görüntüleri | `store/ekran-1.png` … `ekran-6.png` |

## Senin yapman gerekenler

1. Google Play Console geliştirici hesabı aç (bir kerelik ücretli).
2. Yeni uygulama oluştur, yukarıdaki metin ve görselleri gir.
3. `.aab` dosyasını yükle. İmza anahtarını (`D:\KumSeli\imza\`) başka bir yere de yedekle.
4. Yeni kişisel hesaplarda Google, yayından önce belirli sayıda kişiyle kapalı test isteyebiliyor;
   güncel koşulu Console'da kontrol et.
5. AdMob uygulaması ve "geçiş" ile "ödüllü" reklam birimleri oluşturuldu, kimlikleri koda yazıldı.
   Uygulama mağazada yayınlanınca AdMob'da mağaza kaydını bağla; inceleme bitene kadar reklam sınırlı
   gösterilir.
6. AdMob'da "Privacy & messaging" bölümünden Avrupa izin mesajını yayınla.
7. Play Console'da ödeme profili oluştur; uygulama içi ürünlerden kimliği `remove_ads` olan tek
   seferlik bir ürün ekle, fiyatını belirle ve etkinleştir. Bu olmadan satın alma düğmesi pasif kalır.
