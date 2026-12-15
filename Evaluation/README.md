# Gerçek ürün OCR başlangıç ölçümü

14 Aralık 2026, 20:35 TSİ. İstenen altı dosyada **18/18**, ürün adı uyuşmazlığını tamamlamak için eklenen iki dosyada **6/6** deney OCR metni üretti. [Ayrıntılı JSON](baseline-2026-12-14.json) her deneyin manuel referansını, ham ve normalize OCR metnini, üye ve grup bazında eşleşmeleri, exact/fuzzy türlerini, OCR alıntılarını, UTF-16 aralıklarını ve karşılaştırma sonuçlarını içeriyor.

## Dosyalar ve referans

Ürün kimliği için dosya adıyla birleştirilen `labels.csv` kullanıldı. Noktalı virgül ayracıyla 30 kayıt okundu. `labels.numbers` arşivinin gömülü tablo önizlemesi incelendi ve ürün/dosya eşleşmeleri CSV ile karşılaştırıldı. Önizleme bazı uzun hücreleri kestiği için tam metin ve puanlama kaynağı CSV oldu.

| Dosya | CSV’deki ürün | Kapsam |
|---|---|---|
| IMG_7460.JPG | Glutensiz Fabrika Kaya Tuzlu Basmati Pirinç Patlağı | İstenen dosya |
| IMG_7459.JPG | Glutensiz Bademli ve Kayısılı Biscotti | İstenen dosya |
| IMG_7434.JPG | Dost Tam Yağlı Homojenize Yoğurt | İstenen dosya |
| IMG_7442.JPG | Sade Kesme Makarna | İstenen dosya |
| IMG_7441.JPG | Ayçiçek Yağlı Ton Balığı Konservesi | İstenen dosya, Chipotle sos adıyla uyuşmuyor |
| IMG_7454.JPG | Simbat Kavrulmuş Tuzlu Yer Fıstığı | İstenen dosya, karides adıyla uyuşmuyor |
| IMG_7448.JPG | Chipotle Sos | Adı istenen ürünün CSV’deki dosyası |
| IMG_7456.JPG | Erba Seafood Dondurulmuş Karides | Adı istenen ürünün CSV’deki dosyası |

CSV’deki `Allergens` ve `Trace` alanları sırasıyla `contains` ve `mayContain` referansı olarak kullanıldı. Basmati’nin `Glüten içermez` cümlesi ve Biscotti’nin transkriptteki glutensiz ürün beyanı ile manuel notu `negativeClaim` referansına alındı. `Belirtilmemiş` yeni negatif beyan üretmez. Üyesi açıkça yazılmış sert kabuklu meyveler ve karides, üye kimliğiyle puanlandı. Grup düzeyindeki etiketler grup düzeyinde puanlandı. Biscotti’de sülfit için etiketin varlık beyanı değerlendirildi. Konsantrasyon bilinmediği için mevzuat eşiğine puan verilmedi.

Bir beklenen sınıf bulunamadığında JSON bunu terim kanıtı yok, yalnızca belirsiz kanıt var veya farklı kesin bağlam var olarak kaydeder. Son iki durum ayrı izlenir. Yanlış pozitif, referansta karşılığı bulunmayan `contains` veya `mayContain` çıktısıdır. Bu, eldeki manuel referansa göre bir ölçümdür. Referans dışı belirsiz adaylar ayrı alandadır.

## Sonuçlar

Her hücre **beklenen sınıfı doğru bulunan / beklenen toplam** sayısını gösterir. Tüm koşular teknik olarak tamamlandı.

| Ürün | Orijinal | Gri Tonlama | İyileştirilmiş |
|---|---:|---:|---:|
| Basmati | 0/1 | 0/1 | 0/1 |
| Biscotti | 2/7 | 2/7 | 2/7 |
| Dost yoğurt | 1/1 | 1/1 | 1/1 |
| Sade kesme makarna | 3/3 | 3/3 | 3/3 |
| Ton balığı | 0/1 | 0/1 | 0/1 |
| Yer fıstığı | 2/7 | 7/7 | 7/7 |
| **İstenen dosyalar** | **8/20** | **13/20** | **13/20** |
| Chipotle sos · ek | 0/8 | 0/8 | 0/8 |
| Karides · ek | 1/1 | 1/1 | 1/1 |

| Kapsam | Beklenen | Doğru sınıf | Kanıt yok | Yalnızca belirsiz | Farklı kesin bağlam | Yanlış pozitif |
|---|---:|---:|---:|---:|---:|---:|
| İstenen 18 koşu | 60 | 34 | 4 | 22 | 0 | 0 |
| Ek 6 koşu | 27 | 3 | 3 | 21 | 0 | 0 |
| **Toplam** | **87** | **37** | **7** | **43** | **0** | **0** |

Bu örneklemde üç fuzzy kanıtın tamamı Biscotti’deki `kukurt doksit` → `kukurt dioksit` eşleşmesiydi. Her biri uzaklık 1, sınıf `unresolved`, bağlam `contains`, sülfit eşiği `unresolved`. Karideste balık da belirsiz metin kanıtı olarak görüldü. Karidesin kesin sınıfı kabuklular grubunda kaldı.

## Öncelikli sorunlar

1. **Yüksek · Ton balığında açık içerik tespiti.** Üç modda da `icindekiler: ton baligi, bitkisel yag ...` okunuyor, balık Belirsiz kalıyor. İzole tekrar testinde yalnızca `bitkisel` sözcüğü çıkarıldığında aynı `ton baligi` kanıtı `contains` oldu. Bu, içerik bölümündeki genel engelin ilgili bileşen yerine tüm cümleyi etkilediğini gösteriyor.
2. **Yüksek · Chipotle sos.** Üç modda da `yagsiz suttozu` eşleşmedi. Yumurta OCR satırı `yumurta` ile bitiyor ve `sarisi` sonraki satırda başlıyor. Yumurta kanıtı Belirsiz kaldı. `ayni hatta uretilmistir` metni okunmasına rağmen manuel olarak etiketlenen altı çapraz bulaşma uyarısının tümü Belirsiz kaldı.
3. **Yüksek · İhtiyati liste ve OCR bozulması.** Yer fıstığı Orijinal modda `kaju fistigr` okudu ve beş ağaç yemişi beyanının tamamı Belirsiz kaldı. İki işlenmiş modda beşinin bağlamı da doğru bulundu. Biscotti’de `icerebilir` üç modda da yok. Fındık Belirsiz, yer fıstığı kanıtsız, susam Orijinal ve İyileştirilmiş modda Belirsiz. Gri Tonlama’da `sdsam` için aday oluşmadı.
4. **Orta · Olumsuz beyanlar.** Basmati Orijinal modda bildirilen `alarjen uyarsi:gluten icermez.` hatası tekrarlandı. Diğer iki mod da başlığı farklı biçimde bozdu. Üç modda da gluten Belirsiz. Biscotti’de ürün adıyla birleşik `gluten free almond & apricot ...` metni üç modda da Belirsiz.
5. **Tekrar üretilemeyen sınıflandırma farkı · Biscotti Gri Tonlama.** `icerir` sonrasında nokta yerine virgül okundu. Yumurta ve badem yine `contains` oldu. Bu çalıştırmada üç modda da iki doğrudan beyan doğru sınıflandırıldı.

## Ortam ve tekrar çalıştırma

- macOS 27.2.1 (26B131) arm64, Xcode 27.2 (27B52), iOS Simulator SDK 27.2, iPhone 17 Simulator, iOS 27.2. Başlangıç kaydı `FB156D5E-77F6-4FC1-98D1-9C9E0C9E12B2`.
- Sekiz dosyanın tamamı 4032 × 3024 piksel, 8 bit, üç bileşenli JPEG. JPEG baytları geçici test paketine kopyalandı. Uygulamadaki gibi `UIImage(data:)` kullanıldı ve EXIF yönü işlendi. Görüntü kitaplığından fotoğraf seçme adımı ile nihai UI bu ölçümün dışında.
- Test uygulaması üretim kaynaklarını doğrudan derliyor. `OCR.recognize`, `ImagePrep`, `TextPrep`, `AllergenStore` ve `AllergenDetector` aynı dosyalardan çalışıyor. Vision ayarı `.accurate`, dil düzeltme kapalı, tercih edilen diller çalışma zamanında destekleniyorsa `tr-TR` ve `en-US`. Gri Tonlama doygunluk 0 ve kontrast 1.0. İyileştirilmiş kontrast 1.15 ve keskinlik 0.4.
- Ölçümde depo tabanı `e03afb1` ve mevcut çalışma ağacı kullanıldı. Detector SHA-256: `0bb1970abb3a64e0453030bb1e0b697dc6b521132f00cb07c3ef512b7a353885`. Katalog SHA-256: `5e1f15226b26ebe2c896f0c57a01fc18bd16f4b33dceebd8e35faf7c9ff2bef4`. Fotoğraf ve CSV karmaları JSON’da.

Hazır bir iOS Simulator cihazı açıkken proje kökünden, yeni çıktı yollarıyla çalıştırın:

```bash
bash Evaluation/run-simulator.sh ~/Desktop/dataset/Images /tmp/alerjen-run.json booted
ruby Evaluation/compare.rb /tmp/alerjen-run.json ~/Desktop/dataset/labels.csv Evaluation/alerjen-run.json
```

Başlangıç dosyasında 24 OCR sonucu, fotoğraf SHA-256 değerleri ve tüm kanıtların metin aralıkları doğrulandı. Mevcut exact, fuzzy, bağlam, olumsuz beyan, Basmati ve Biscotti regresyon paketi geçti. Bu ölçüm her fotoğraf ve mod için bir çalıştırma içerir. Cihazlar ya da tekrarlanan çalıştırmalar arası değişkenlik ölçülmedi.
