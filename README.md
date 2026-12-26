# Kum Seli

Düşen blokların kum tanelerine dönüştüğü bir mobil bulmaca oyunu (Flutter, Android).

## Oynanış

- Bloğu parmağınla sürükle; bıraktığın anda kuma dönüşür. Bloklar döndürülemez, rastgele
  yönde gelir; **SAKLA** ile birini kenara koyup sonra değiştirebilirsin. Yukarı kaydırmak bırakmayı iptal eder.
- Sıradaki 3 blok ekranın üstünde görünür.
- Aynı renk kum sol duvardan sağ duvara kesintisiz ulaşınca (çapraz temas da sayılır) patlar.
- Üstteki kumlar akar; art arda patlamalar kombo puanı verir.
- Kum kırmızı çizginin üstünde kalırsa oyun biter.

## Modlar

- **Klasik:** sonsuz oyun, süre giderek kısalır. Skor arttıkça yenilikler açılır: 1.000 mor,
  2.500 iki renkli bloklar, 5.000 beyaz, 8.000 turuncu.
- **Challenge:** 4 bölümde 40 seviye. İki renkli bloklar 21., beyaz 31., turuncu 36. seviyede gelir. Hedefler: patlatma, puan, renk toplama, işaretli kumu kazma.
  Kalan blok sayısına göre 1-3 yıldız.

## Kum fiziği

`lib/game/sand_world.dart`: 160×304 hücrelik tahta, yalnızca hareketli bölgelerin hesaplanması, tane başına hız ve yerçekimi ivmesi, yamaçtan
kayma, sert düşüşte sıçrama, hareketsiz taş engeller. Saf Dart olduğu için ekransız test edilir.

## Geliştirme

```sh
flutter pub get
flutter test                      # fizik, kurallar, arayüz ve 30 seviyenin kazanılabilirliği
flutter drive --profile --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart     # cihazda uçtan uca test
flutter build apk --release
dart run tool/solve_all.dart      # otomatik oyuncunun her seviyedeki sonucu
node tool/make_sfx.mjs            # ses efektlerini yeniden üretir
```

Seviyeler `lib/game/levels.dart` dosyasında metin olarak tasarlanır. Bir seviyeyi değiştirince
`flutter test` ile hâlâ kazanılabildiğini doğrula.

Release APK şu an Flutter'ın hata ayıklama anahtarıyla imzalanıyor. Google Play'e yüklemeden önce
kendi imza anahtarını tanımlaman gerekir.

## Varlıklar

- Görseller [PixelLab](https://pixellab.ai) ile üretildi.
- Ses efektleri `tool/make_sfx.mjs` ile sentezlendi.
- Yazı tipi: Jersey 10 (SIL Open Font License, `assets/fonts/OFL.txt`).
