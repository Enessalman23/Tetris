# Dune Drop Puzzle

Düşen blokların kum tanelerine dönüştüğü bir mobil bulmaca oyunu (Flutter, Android).

## Oynanış

- Bloğu parmağınla sürükle; bıraktığın anda kuma dönüşür. Bloklar döndürülemez, rastgele
  yönde gelir; Yukarı kaydırmak bırakmayı iptal eder.
- Sıradaki 3 blok ekranın üstünde görünür.
- Aynı renk kum sol duvardan sağ duvara kesintisiz ulaşınca (çapraz temas da sayılır) patlar.
- Üstteki kumlar akar; art arda patlamalar (zincirleme ya da peş peşe
  bloklarla) kombo sayılır, puanı katlar.
- Kum kırmızı çizginin üstünde kalırsa oyun biter; tüm kum alev alıp yanar.
- Patlamalar sırayla 5 farklı tarzda oynar.

## Özel bloklar

Sıradaki blokların arasında gelir; ek bir tuş yoktur.

- **Bomba:** bütün halde düşer, değdiği yeri (taşlar dahil) uçurur. Nişan alırken patlama alanı görünür.
- **Su:** yayılır, altındaki kum yığınını düzleştirir ve bir süre sonra uçar.
- **Gökkuşağı kumu:** her renkle eşleşir.
- **Buz:** bütün halde durur, sıraya katılmaz; iki blok sonra renginde kuma çözülür.
- **Asit:** değdiği kumu, buzu ve tahtayı eritir.

Challenge'da sırasıyla 6., 12., 18., 41. ve 46. seviyede tanıtılır.
5. bölümde ayrıca rüzgar, patlamayla kırılan tahta ve alttan yükselen kum vardır.

## Modlar

- **Klasik:** sonsuz oyun, süre giderek kısalır. Skor arttıkça yenilikler açılır: 300 bomba,
  700 su, 1.000 mor, 1.500 gökkuşağı, 2.500 iki renkli bloklar, 3.500 buz, 5.000 asit.
- **Challenge:** 6 bölümde 60 seviye. Hedefler: patlatma, puan, renk toplama, işaretli kumu kazma.
  Kalan blok sayısına göre 1-3 yıldız.
- **Zamana karşı:** 90 saniyede en yüksek skor.
- **Günlük görev:** o gün herkese aynı 40 blok.
- **Rahat mod:** süre yok, oyun bitmez; kum dolunca taban açılır.

13 başarım, müzik, ses, titreşim ve bildirim ayarları vardır.

İlk oyunda kısa bir öğretici çıkar. Dil cihaza göre Türkçe ya da İngilizce açılır, Ayarlar'dan
değiştirilir (metinler `lib/l10n.dart`). Her temanın kendi renkleri, arka planı ve kum dokusu vardır.

## Altın, mağaza, reklam, bildirim

- **Altın** seviyelerden, skordan, günlük ödülden, üç günlük görevden ve ödüllü reklamdan kazanılır.
- **Mağaza:** dört güçlendirici (değiştir, su, bomba, gökkuşağı) ve 8 tema (bazıları yıldızla da açılır).
  Gerçek parayla tek satış "Reklamları kaldır"dır (`remove_ads`, tek seferlik; Google Play
  Faturalandırma). Ürün Play Console'da tanımlanmadan düğme pasif kalır.
- **Reklam:** AdMob; oyunlar arasında seyrek geçiş reklamı (en az 3 oyun ve 2 dakika arayla; satın
  alımla kalkar), ikinci şans, iki kat altın ve bedava altın için isteğe bağlı ödüllü reklam. Gerçek kimlikler yalnızca yayın
  derlemesinde kullanılır; elle denenecek APK `--dart-define=TEST_ADS=true` ile derlenir.
- **Bildirim:** ilk açılışta izin istenir; 7 gün boyunca akşam 19:00 için yerel hatırlatma kurulur.

## Kum fiziği

`lib/game/sand_world.dart`: 160×304 hücrelik tahta, yalnızca hareketli bölgelerin hesaplanması, tane başına hız ve yerçekimi ivmesi, yamaçtan
kayma, sert düşüşte sıçrama, hareketsiz taş engeller. Saf Dart olduğu için ekransız test edilir.

## Geliştirme

```sh
flutter pub get
flutter test                      # fizik, kurallar, arayüz ve 60 seviyenin kazanılabilirliği
flutter drive --profile --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart     # cihazda uçtan uca test
flutter build apk --release --dart-define=TEST_ADS=true   # kendi telefonunda denemek için
flutter build appbundle           # mağaza paketi, gerçek reklamlarla
dart run tool/solve_all.dart      # otomatik oyuncunun her seviyedeki sonucu
node tool/make_sfx.mjs            # ses efektlerini yeniden üretir
node tool/make_music.mjs          # arka plan müziğini yeniden üretir
python tool/make_store.py         # mağaza simgesi ve öne çıkan görsel
```

Seviyeler `lib/game/levels.dart` dosyasında metin olarak tasarlanır. Bir seviyeyi değiştirince
`flutter test` ile hâlâ kazanılabildiğini doğrula.

Cihaz testi profil derlemesini `.test` ekli ayrı bir paket adıyla kurar; yüklü oyuna dokunmaz.

## Yayınlama

`flutter build appbundle` Google Play paketini `android/key.properties` içindeki yükleme anahtarıyla
imzalar (dosya depoda yoktur). `flutter build apk` elle kurulan kopyalar güncellenebilsin diye hata
ayıklama anahtarını kullanır. Mağaza metni ve görselleri `store/`, gizlilik politikası
`docs/gizlilik.md` altındadır.

## Varlıklar

- Görseller [PixelLab](https://pixellab.ai) ile üretildi; bomba `tool/make_bomb.py` ile çizildi.
- Ses efektleri `tool/make_sfx.mjs`, müzik `tool/make_music.mjs` ile sentezlendi.
- Yazı tipi: Jersey 10 (SIL Open Font License, `assets/fonts/OFL.txt`).
