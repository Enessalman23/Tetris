# Kum Seli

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

Challenge'da sırasıyla 6., 12. ve 18. seviyede tanıtılır.

## Modlar

- **Klasik:** sonsuz oyun, süre giderek kısalır. Skor arttıkça yenilikler açılır: 300 bomba,
  700 su, 1.000 mor, 1.500 gökkuşağı, 2.500 iki renkli bloklar.
- **Challenge:** 4 bölümde 40 seviye. Beşinci renk ve iki renkli bloklar 21. seviyede gelir. Hedefler: patlatma, puan, renk toplama, işaretli kumu kazma.
  Kalan blok sayısına göre 1-3 yıldız.

## Kum fiziği

`lib/game/sand_world.dart`: 160×304 hücrelik tahta, yalnızca hareketli bölgelerin hesaplanması, tane başına hız ve yerçekimi ivmesi, yamaçtan
kayma, sert düşüşte sıçrama, hareketsiz taş engeller. Saf Dart olduğu için ekransız test edilir.

## Geliştirme

```sh
flutter pub get
flutter test                      # fizik, kurallar, arayüz ve 40 seviyenin kazanılabilirliği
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

- Görseller [PixelLab](https://pixellab.ai) ile üretildi; bomba `tool/make_bomb.py` ile çizildi.
- Ses efektleri `tool/make_sfx.mjs` ile sentezlendi.
- Yazı tipi: Jersey 10 (SIL Open Font License, `assets/fonts/OFL.txt`).
