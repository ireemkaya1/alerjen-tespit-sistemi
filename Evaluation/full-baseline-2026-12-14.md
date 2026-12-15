# Tam veri seti OCR başlangıç ölçümü · 14 Aralık 2026

90/90 koşu tamamlandı. Her biri 30 etiketli JPEG’den birini üç görüntü modundan biriyle işler. [Tam deney kaydı](full-baseline-2026-12-14.json) ham ve normalize OCR’ı, beklenen beyanları, üye ve grup kimliklerini, eşleşme türünü, OCR kanıtını, sınıfı, bağlamı ve karşılaştırmayı içerir.

## Veri denetimi

- Klasörde 31 JPEG, CSV’de 30 kayıt var. 30 satırın tümünde karşılık gelen dosya var. Kayıt numarası, dosya adı ve standartlaştırılmış ürün adına göre mükerrer kayıt yok. JPEG baytlarında SHA-256 ile bire bir kopya bulunmadı.
- `IMG_7445.JPG` etiketsiz ve önizlemesi siyah. Alerjen referansı olmadığı için 90 koşuya dahil edilmedi. `IMG_7446.JPG` CSV’de mısır gevreği için “daha net görüntü” olarak not edilmiş. Bu, diğer fotoğrafla ürün düzeyinde olası ilişkiyi gösterir, dosya eşitliği veya etiketsiz dosyanın kimliği doğrulanmış değildir.
- OCR ve CSV, önceki dosya adı uyuşmazlığını destekliyor. `IMG_7441.JPG` ton balığı, `IMG_7454.JPG` yer fıstığı, `IMG_7448.JPG` Chipotle sos, `IMG_7456.JPG` karides. Ürün adı veya marka görünmeyen/kısmen okunan ürünlerin kimliği CSV’den alındı. OCR tüm ticari adları bağımsız doğrulamadı.
- Altı referansta okunamayan ya da doğrulanması istenen bölüm var. `IMG_7421.JPG`, `IMG_7425.JPG`, `IMG_7427.JPG`, `IMG_7444.JPG`, `IMG_7450.JPG`, `IMG_7459.JPG`. `IMG_7433.JPG` kaydındaki “kuruyemiş kabuğu” herhangi bir tür ya da grup kimliğine zorlanmadı. Üç modda üç referans gözlemi puan dışı.

## Ölçüm tanımları

- Birim fotoğraf × mod × etiketlenmiş grup veya açıkça belirtilen üye × beyan sınıfı. Tekrarlanan kanıtlar puanı artırmaz. Grup düzeyinde referans grup düzeyinde karşılaştırılır.
- Terim yakalama, beklenen kimlik için herhangi bir kanıt. Doğru bağlam, beklenen `contains`, `mayContain` veya `negativeClaim` sınıfıyla eşleşme. Belirsiz oranı sadece belirsiz kanıtı bulunan beklentilerin oranı. Kanıtsız kaçırma eşleşme yok, sınıf kaçırma ise doğru sınıf yok. Bütün bu oranların paydası puanlanabilir beklentilerdir. Yakalananlar içinde bağlam doğruluğu **120/498 (%24,1)**.
- Mikro Precision, Recall ve F1 için TP doğru kimlik **ve** sınıf, FP CSV’de o sınıfta karşılığı bulunmayan kesin çıktı, FN eşleşmeyen referans. `unresolved` hiçbir kesin TP veya FP’ye girmez. İhtiyati `mayContain` beyanı ayrı bir sınıftır. “Pozitif” sütunu `contains` ve `mayContain`, “tüm beyanlar” sütunu buna `negativeClaim` ekler.
- CSV’de “Belirtilmemiş” yokluk kabul edilmedi. Referansın eksiksiz olmadığı yerlerde gerçek negatif sayısı, özgüllük, genel popülasyon precision’ı, sülfit konsantrasyonu ve tüm metin için güvenilir OCR CER/WER hesaplanamaz. Precision/Recall/F1 aşağıda **CSV referansına göre** verilmiştir. Sülfit beyanları madde varlığını değerlendirmeye dahil eder. Derişim eşiği puanlanmaz.

## Mod karşılaştırması

| Mod | Terim yakalama | Doğru bağlam | Yalnızca belirsiz | Kanıtsız | Sınıf kaçırma | Referans dışı aday / yanlış kesin pozitif |
|---|---:|---:|---:|---:|---:|---:|
| Orijinal | 172/195 (%88,2) | 38/195 (%19,5) | 134 (%68,7) | 23 (%11,8) | 157 (%80,5) | 3 / 0 |
| Gri Tonlama | 157/195 (%80,5) | 45/195 (%23,1) | 112 (%57,4) | 38 (%19,5) | 150 (%76,9) | 2 / 0 |
| İyileştirilmiş | 169/195 (%86,7) | 37/195 (%19,0) | 132 (%67,7) | 26 (%13,3) | 158 (%81,0) | 3 / 0 |
| **Toplam** | 498/585 (%85,1) | 120/585 (%20,5) | 378 (%64,6) | 87 (%14,9) | 465 (%79,5) | 8 / 0 |

| Mod | Pozitif TP / FP / FN | Pozitif Precision / Recall / F1 | Tüm beyanlar Precision / Recall / F1 |
|---|---:|---:|---:|
| Orijinal | 38 / 0 / 155 | %100,0 / %19,7 / %32,9 | %100,0 / %19,5 / %32,6 |
| Gri Tonlama | 45 / 0 / 148 | %100,0 / %23,3 / %37,8 | %100,0 / %23,1 / %37,5 |
| İyileştirilmiş | 37 / 0 / 156 | %100,0 / %19,2 / %32,2 | %100,0 / %19,0 / %31,9 |
| **Toplam** | 120 / 0 / 459 | %100,0 / %20,7 / %34,3 | %100,0 / %20,5 / %34,0 |

Gri Tonlama 45/195 ile en çok bağlam doğruladı. Orijinal 172/195 ile en çok terimi yakaladı. Beyan türüne göre doğru sınıf sayısı 65/165 doğrudan, 55/414 ihtiyati, 0/6 olumsuz. 8 referans dışı adayın hepsi belirsiz. Üçü karides ambalajındaki “balık pişirme önerileri” başlığından; beşi `IMG_7419.JPG` ve `IMG_7424.JPG` metinlerindeki sodyum metabisülfitten geliyor. İlk üçü ürün alerjeni bağlamına ait değil. Diğer beşinde madde etikette geçiyor, ancak derişim bilinmediği için bunlar doğrulanmış yanlış aday sayılmaz. Grup atanmamış 9 metin kanıtı ayrı saklandı ve bu 8 adaya dahil edilmedi.

## Alerjen kategorileri

| Alerjen grubu | Beklenen | Terim yakalama | Doğru bağlam | Belirsiz | Kanıtsız | Pozitif F1 |
|---|---:|---:|---:|---:|---:|---:|
| Gluten İçeren Tahıllar | 69 | 61 (%88,4) | 20 (%29,0) | 41 | 8 | %48,2 |
| Kabuklular | 3 | 3 (%100,0) | 3 (%100,0) | 0 | 0 | %100,0 |
| Yumurta | 54 | 45 (%83,3) | 22 (%40,7) | 23 | 9 | %57,9 |
| Balık | 3 | 3 (%100,0) | 0 (%0,0) | 3 | 0 | %0,0 |
| Yer Fıstığı | 48 | 38 (%79,2) | 6 (%12,5) | 32 | 10 | %22,2 |
| Soya Fasulyesi | 51 | 44 (%86,3) | 8 (%15,7) | 36 | 7 | %27,1 |
| Süt | 72 | 57 (%79,2) | 11 (%15,3) | 46 | 15 | %26,5 |
| Sert Kabuklu Meyveler | 183 | 152 (%83,1) | 29 (%15,8) | 123 | 31 | %27,4 |
| Kereviz | 18 | 17 (%94,4) | 5 (%27,8) | 12 | 1 | %43,5 |
| Hardal | 15 | 15 (%100,0) | 4 (%26,7) | 11 | 0 | %42,1 |
| Susam | 54 | 48 (%88,9) | 9 (%16,7) | 39 | 6 | %28,6 |
| Kükürt Dioksit ve Sülfitler | 15 | 15 (%100,0) | 3 (%20,0) | 12 | 0 | %33,3 |
| Acı Bakla | 0 | — | — | — | — | — |
| Yumuşakçalar | 0 | — | — | — | — | — |

## Ürünler

Mod hücreleri doğru bağlam / puanlanabilir beyan sayısını verir. Son sütun üç modda bulunan kimlikleri gösterir.

| Dosya | Ürün | Orijinal | Gri Tonlama | İyileştirilmiş | Terim yakalama |
|---|---|---:|---:|---:|---:|
| IMG_7419.JPG | Süsse Pötibör Bisküvi | 0/9 | 0/9 | 1/9 | 14/27 |
| IMG_7421.JPG | Süsse Kakaolu Pötibör Bisküvi | 0/9 | 0/9 | 0/9 | 0/27 |
| IMG_7422.JPG | Yaşam Kakaolu Tam Buğday Unlu Bisküvi | 2/9 | 1/9 | 1/9 | 27/27 |
| IMG_7423.JPG | Ülker Sütlü Kremalı Bisküvi | 5/7 | 5/7 | 5/7 | 21/21 |
| IMG_7424.JPG | Atıştır Çubuk Kraker | 0/9 | 1/9 | 0/9 | 21/27 |
| IMG_7425.JPG | Gof Gof Sütlü Çikolata Kaplamalı Gofret | 0/8 | 0/8 | 0/8 | 21/24 |
| IMG_7427.JPG | Kakaolu Kek | 0/6 | 0/6 | 0/6 | 5/18 |
| IMG_7430.JPG | %85 Bitter Çikolata | 0/9 | 0/9 | 0/9 | 27/27 |
| IMG_7431.JPG | Bol Sütlü Çikolata | 1/9 | 1/9 | 1/9 | 27/27 |
| IMG_7432.JPG | Fındıklı Sütlü Çikolata | 0/9 | 0/9 | 0/9 | 27/27 |
| IMG_7433.JPG | Proteinocean Tuzlu Karamelli Protein Bar | 0/5 | 0/5 | 0/5 | 9/15 |
| IMG_7434.JPG | Dost Tam Yağlı Homojenize Yoğurt | 1/1 | 1/1 | 1/1 | 3/3 |
| IMG_7435.JPG | Kaanlar Az Yağlı Taze Lor Peyniri | 0/1 | 0/1 | 0/1 | 3/3 |
| IMG_7436.JPG | Daphne Çikolatalı Puding | 0/8 | 1/8 | 1/8 | 20/24 |
| IMG_7437.JPG | Dost Kurabiye Aromalı Muzlu Sütlü İçecek | 2/3 | 2/3 | 2/3 | 9/9 |
| IMG_7441.JPG | Ayçiçek Yağlı Ton Balığı Konservesi | 0/1 | 0/1 | 0/1 | 3/3 |
| IMG_7442.JPG | Sade Kesme Makarna | 3/3 | 3/3 | 3/3 | 9/9 |
| IMG_7444.JPG | Yumurtalı Erişte | 2/3 | 2/3 | 2/3 | 9/9 |
| IMG_7446.JPG | Kelly's Corn Flakes Mısır Gevreği | 1/11 | 1/11 | 1/11 | 30/33 |
| IMG_7447.JPG | Heinz Mayonez | 3/4 | 3/4 | 1/4 | 10/12 |
| IMG_7448.JPG | Chipotle Sos | 0/8 | 0/8 | 0/8 | 21/24 |
| IMG_7449.JPG | Hazır Tavuk Çorbası | 8/10 | 8/10 | 2/10 | 29/30 |
| IMG_7450.JPG | Tam Buğday Ekmeği | 1/3 | 1/3 | 1/3 | 9/9 |
| IMG_7452.JPG | Ranch Sos | 2/9 | 3/9 | 3/9 | 27/27 |
| IMG_7453.JPG | Simbat Kavrulmuş Fındık İçi | 1/13 | 1/13 | 1/13 | 38/39 |
| IMG_7454.JPG | Simbat Kavrulmuş Tuzlu Yer Fıstığı | 2/7 | 7/7 | 7/7 | 21/21 |
| IMG_7455.JPG | Ballı Susamlı Kavrulmuş Leblebi | 1/12 | 1/12 | 1/12 | 35/36 |
| IMG_7456.JPG | Erba Seafood Dondurulmuş Karides | 1/1 | 1/1 | 1/1 | 3/3 |
| IMG_7459.JPG | Glutensiz Bademli ve Kayısılı Biscotti | 2/7 | 2/7 | 2/7 | 17/21 |
| IMG_7460.JPG | Glutensiz Fabrika Kaya Tuzlu Basmati Pirinç Patlağı | 0/1 | 0/1 | 0/1 | 3/3 |

## Hata kaynağı ve çözüm önceliği

Manuel `Text` alanı, OCR atlanarak aynı TextPrep ve AllergenDetector kaynaklarıyla macOS’ta tekrar işlendi. Ürün notları replay girdisine eklenmedi. Bu karşılaştırma tek başına nedensellik kurmaz. Manuel transkript ile OCR satır ve noktalaması farklı olabilir, bazı transkriptler eksiktir. 465 sınıf kaçırmasının **78’i** manuel metinde doğru çıktı ve OCR/satır düzeni duyarlılığına işaret etti. **309’u** eksik referans işareti olmayan manuel metinde de kaçırıldı ve öncelikle eşleştirme/bağlam incelemesi gerektiriyor. **78’i** eksiklik ya da doğrulama notu olan manuel metinde de kaçırıldığı için algoritma ile referans eksikliği arasında ayrılamadı. Her beyanın karşılaştırması JSON’da kayıtlı.

1. **İhtiyati kapsamı düzelt.** 414 ihtiyati beklentinin 300’ü Belirsiz, 59’u kanıtsız. Önce okunabilen “aynı hatta üretilmiştir” beyanları ve satıra bölünen listeler için kapsam testleri ekle. Eksik yüklemi kesin beyan gibi yorumlama.
2. **İçerik engellerini bileşenle sınırla.** Ton balığında üç modda da doğru terim var. `bitkisel yag` tüm içerik cümlesini engelliyor. Chipotle’da `suttozu` birleşik yazımı ve satır sonunda ayrılan `yumurta sarisi` için hedefli regresyonlar ekle.
3. **OCR başarısızlığını ayrı ele al.** `IMG_7421.JPG` üç modda yalnızca 12–39 karakter üretti. Yansıma ve dar okunabilir metin için odaklı çekim, etiket bölgesi seçimi veya yeniden çekim akışını ayrı bir deney olarak ölç. Orijinal ile Gri Tonlama arasındaki terim/bağlam farkı tek modun her ürün için üstün olmadığını gösteriyor.
4. **Olumsuz beyan sınırlarını güçlendir.** Basmati’nin bozuk uyarı başlığı ve Biscotti’nin ürün adıyla birleşen `gluten free` ifadesi, toplam altı beklentide doğru olumsuz sınıf üretmedi. Ürün beyanını marka veya saklama cümlesinden ayıran testler ekle.
5. **Referans kapsamını tamamla.** Kısmi transkriptleri yeniden doğrula, “kuruyemiş kabuğu” ve sülfitin varlık/derişim etiketlerini ayrı alanlarda tut. Karidesin “balık pişirme önerileri” başlığına bağlanan adayları referans dışı alıntı olarak işaretle.

## Tekrar çalıştırma

14 Aralık 2026, 21:21 TSİ. Önceki ortamla aynı iPhone 17 Simulator, iOS 27.2, Xcode 27.2 (27B52), macOS 27.2.1 arm64. 30 fotoğrafın tamamı JPEG, 4032 × 3024. Üretim Swift kaynakları, katalog ve Vision ayarları aynı. Ortak 24 koşunun ham OCR’ı, normalize metni ve kanıt çıktıları önceki kayda bire bir eşit.

```bash
bash Evaluation/run-simulator.sh ~/Desktop/dataset/Images /tmp/full-capture.json booted --all ~/Desktop/dataset/labels.csv
bash Evaluation/replay-reference.sh ~/Desktop/dataset/labels.csv > /tmp/full-reference.json
ruby Evaluation/compare.rb /tmp/full-capture.json ~/Desktop/dataset/labels.csv /tmp/full-compared.json
ruby Evaluation/analyze-full.rb /tmp/full-compared.json /tmp/full-reference.json Evaluation/new-full-baseline.json
```
