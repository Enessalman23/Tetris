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
• İnternetsiz de oynanır; reklam içerir

**Kategori:** Bulmaca
**İçerik derecelendirmesi:** anketi Play Console'da doldur (şiddet, sohbet, satın alma yok; reklam var). Hedef kitle: 13 yaş ve üstü.
**Gizlilik politikası adresi:** https://github.com/Enessalman23/Tetris/blob/main/docs/gizlilik.md
**Veri güvenliği formu:** AdMob nedeniyle veri toplanıyor/paylaşılıyor (reklam kimliği, yaklaşık konum (IP), uygulama etkileşimleri, tanılama).
Google'ın güncel listesi: https://developers.google.com/admob/android/privacy/play-data-disclosure
**Reklam içeriyor:** Evet.

## Yüklenecek dosyalar

| Alan | Dosya |
|---|---|
| Uygulama paketi | `DuneDropPuzzle-2.1.0.aab` (depoda değil) |
| Uygulama simgesi | `store/icon-512.png` |
| Öne çıkan görsel | `store/feature-1024x500.png` |
| Telefon ekran görüntüleri | `store/ekran-1.png` … `ekran-6.png` |

## Senin yapman gerekenler

1. Google Play Console geliştirici hesabı aç (bir kerelik ücretli).
2. Yeni uygulama oluştur, yukarıdaki metin ve görselleri gir.
3. `.aab` dosyasını yükle. İmza anahtarını (`D:\KumSeli\imza\`) başka bir yere de yedekle.
4. Yeni kişisel hesaplarda Google, yayından önce belirli sayıda kişiyle kapalı test isteyebiliyor;
   güncel koşulu Console'da kontrol et.
5. https://admob.google.com adresinde hesap aç, uygulamayı ekle, bir "geçiş" ve bir "ödüllü" reklam
   birimi oluştur. Uygulama kimliğini `android/app/src/main/AndroidManifest.xml`, birim kimliklerini
   `lib/services/ads.dart` içine yaz. Şu an Google'ın test kimlikleri var; para kazandırmaz.
6. AdMob'da "Privacy & messaging" bölümünden Avrupa izin mesajını yayınla.
