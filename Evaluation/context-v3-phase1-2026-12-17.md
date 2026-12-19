# Context Analysis V3 · Faz 1

**Karar: kabul edildi.** 87 geliştirme fotoğrafının 261 Simulator koşusu tamamlandı. Bağlam doğruluğu 468/978 (%47,9) → 519/978 (%53,1). Puanlanabilir 51 referans iyileşti ve 0 doğru referans kaybedildi. Dondurulmuş 24 test fotoğrafı kullanılmadı.

## Payda denetimi

| Ölçüm evreni | Payda | Doğru bağlam | Yalnız Belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|
| Bağlamı puanlanabilir | 978 | 468 | 373 | 137 |
| Terimi puanlanabilir | 1023 | 481 | 402 | 140 |

978 = 468 + 373 + **137**. Önceki rapordaki 140 kanıtsız terimin üçü terim paydasında, bağlam paydasının dışında. Terim paydası 1.023 = 481 doğru bağlamlı etiket kanıtı + 402 yalnız Belirsiz + 140 kanıtsız. 13 ek doğru ve 29 ek Belirsiz terim, bağlamı puanlanmayan 45 atomun geri kalanını oluşturuyor. Bu 45 atom için ayrı beyan ve eşik doğruluğu hesaplanmadı.

370, 373 Belirsiz bağlam referansının deterministik terim kanıtı bulunan alt kümesi. Kalan üçünde yalnız fuzzy kanıt var. 370 kaydın 140'ı doğrudan ve 230'u ihtiyati. 137 bağlamı puanlanabilen kanıtsız kayıt 370'e dahil değil. Hesaplama doğru. Önceki tablonun karışık paydası burada ayrı gösterildi. Eski rapor korundu.

## V2 mimarisi ve hata dökümü

TextPrep satır sonlarını ve noktalama izlerini koruyor. Detektör bölüm ve cümle sınırlarının ardından bileşen kapsamını, deterministik terimi ve yerel yüklemi değerlendiriyor. V2 ortak üretim, bileşen kapsamı, negatif beyan ve bozuk kısa liste öğesi kuralları zaten vardı. Fuzzy kanıt ayrı bağlam etiketi taşıyor ve Belirsiz kalıyor.

370 kayıt 48 dondurulmuş ürün grubuna ait. CSV her satır için ham OCR kesiti, normalize kesit, beklenen sınıf, eski sonuç, ilgili işaretler ve kök nedenin teyit durumunu içeriyor. İşaretler aynı referansta üst üste gelebilir. Komşu OCR kutularının yatay ayrılığı fiziksel doğru sıralamayı tek başına doğrulamaz.

| Yerel kanıt işareti | Referans | Ürün grubu | Eski | Yeni |
|---|---:|---:|---:|---:|
| İçindekiler başlangıç/bitiş sınırı | 133 | 36 | 42 | 91 |
| Çok satırlı alerjen listesi | 125 | 14 | 72 | 53 |
| Aynı satırda farklı beyan türleri | 0 | 0 | 0 | 0 |
| İçerir/içerebilir kapsamı | 172 | 25 | 86 | 86 |
| Aynı hat/tesis uyarısı | 16 | 3 | 0 | 16 |
| Parantezli bileşik içerik | 130 | 34 | 47 | 83 |
| İç içe parantez | 22 | 8 | 6 | 16 |
| Noktalama bozukluğu veya sınır belirsizliği | 13 | 2 | 4 | 9 |
| Çok dilli etiket | 64 | 10 | 19 | 45 |
| Türkçe çekim/tamlayan | 225 | 30 | 126 | 99 |
| Hazırlama/servis önerisi | 9 | 3 | 3 | 6 |
| Saklama koşulları | 60 | 9 | 32 | 28 |
| Olumsuz beyan | 7 | 2 | 1 | 6 |
| OCR okuma sırası şüphesi | 25 | 7 | 2 | 23 |
| Diğer | 8 | 4 | 3 | 5 |

Tek kural değişikliğiyle sabit OCR üzerinde **51** referansta ürün/türev tamamlayıcısının kapsam hatası doğrulandı (27 eski, 24 yeni). Kalan satırlarda yerel işaretler var, fakat tekil kök neden deneysel olarak izole edilmedi.

IMG_7450 ve IMG_8559'da tam ihtiyati ifade «iz miktarda susam,sut ve sut» satırının ardından «turevleri icerebilir» olarak geliyor. IMG_8586'da «gluten, sut» satırını «urunleri, soya,» izliyor. IMG_7455'te «soya ve.» ile «urunlerini icerebilir» ayrı satırlarda. IMG_8591'de süt/soya beyanının parçaları adres ve beslenme satırlarıyla karışıyor. Bu sıralama adayına yeni kural uygulanmadı.

## Faz 1 kuralı

Tam «eser/iz miktarda … icerebilir» beyanında eşleşen öğeden sonra gelen dar ürün/türev tamamlayıcısı artık liste öğesinin parçası. Bir satır kesimi ancak bu tamamlayıcıyı geçerli bir liste ayracı veya tam yüklem izliyorsa köprüleniyor. «ile», yalnızca tamamlayıcının ardından ve başka tanınan öğeden önce olduğunda ayırıcı. Sert sınırlar, eksik yüklem, soru, tarif ve farklı dil sınırları korunuyor.

Bu kapsam seçildi çünkü tam yüklem ve tanınan terimler birlikte mevcut. Eksik başlık, kesik yüklem veya fiziksel OCR sırası hakkında çıkarım gerektirmeden ölçülebilir kazanım sağlıyor.

| Ürün fotoğrafı | Doğru sınıfa dönen atom | Küme |
|---|---:|---|
| IMG_7450.JPG | 6 | dataset |
| IMG_7453.JPG | 11 | dataset |
| IMG_7455.JPG | 10 | dataset |
| IMG_8559.JPG | 6 | dataset_v2 |
| IMG_8586.JPG | 18 | dataset_v2 |

## Aynı referans ve puanlama ile karşılaştırma

| Aşama ve küme | Terim yakalama | Doğru bağlam | Yalnız Belirsiz | Kanıtsız terim |
|---|---:|---:|---:|---:|
| Başlangıç · eski 30 | 510/585 (%87,2) | 327/570 (%57,4) | 168 | 75 |
| Başlangıç · yeni 57 | 373/438 (%85,2) | 141/408 (%34,6) | 205 | 65 |
| Başlangıç · birleşik | 883/1023 (%86,3) | 468/978 (%47,9) | 373 | 140 |
| Sabit OCR · eski 30 | 510/585 (%87,2) | 354/570 (%62,1) | 141 | 75 |
| Sabit OCR · yeni 57 | 373/438 (%85,2) | 165/408 (%40,4) | 181 | 65 |
| Sabit OCR · birleşik | 883/1023 (%86,3) | 519/978 (%53,1) | 322 | 140 |
| Simulator · eski 30 | 510/585 (%87,2) | 354/570 (%62,1) | 141 | 75 |
| Simulator · yeni 57 | 373/438 (%85,2) | 165/408 (%40,4) | 181 | 65 |
| Simulator · birleşik | 883/1023 (%86,3) | 519/978 (%53,1) | 322 | 140 |

| Aşama ve küme | Contains P / R / F1 | MayContain P / R / F1 | NegativeClaim P / R / F1 |
|---|---|---|---|
| Başlangıç · eski 30 | 89/89 (%100,0) · 89/159 (%56,0) · 178/248 (%71,8) | 232/232 (%100,0) · 232/405 (%57,3) · 464/637 (%72,8) | 6/6 (%100,0) · 6/6 (%100,0) · 12/12 (%100,0) |
| Başlangıç · yeni 57 | 81/81 (%100,0) · 81/183 (%44,3) · 162/264 (%61,4) | 60/60 (%100,0) · 60/225 (%26,7) · 120/285 (%42,1) | N/A · N/A · N/A |
| Başlangıç · birleşik | 170/170 (%100,0) · 170/342 (%49,7) · 340/512 (%66,4) | 292/292 (%100,0) · 292/630 (%46,3) · 584/922 (%63,3) | 6/6 (%100,0) · 6/6 (%100,0) · 12/12 (%100,0) |
| Simulator · eski 30 | 89/89 (%100,0) · 89/159 (%56,0) · 178/248 (%71,8) | 259/259 (%100,0) · 259/405 (%64,0) · 518/664 (%78,0) | 6/6 (%100,0) · 6/6 (%100,0) · 12/12 (%100,0) |
| Simulator · yeni 57 | 81/81 (%100,0) · 81/183 (%44,3) · 162/264 (%61,4) | 84/84 (%100,0) · 84/225 (%37,3) · 168/309 (%54,4) | N/A · N/A · N/A |
| Simulator · birleşik | 170/170 (%100,0) · 170/342 (%49,7) · 340/512 (%66,4) | 343/343 (%100,0) · 343/630 (%54,4) · 686/973 (%70,5) | 6/6 (%100,0) · 6/6 (%100,0) · 12/12 (%100,0) |

Precision ve F1 karara bağlanabilen tahminlere koşullu. Belirsiz kanıt kesin doğru sayılmadı. Bağlam ve terim paydaları aynı kalıyor. Yeni ürünlerde hedef negativeClaim referansı sıfır.

Ham OCR, normalize OCR ve görüntü meta verisi eşitliği sırasıyla 261/261, 261/261 ve 261/261. Sabit OCR ve yeni Simulator tespit kanıtı eşitliği 261/261.

Yeni kesin kanıt 55, kaybedilen kesin kanıt 0, referans dışı yeni kesin kanıt 0. Toplam SO₂ bilgisi belirsiz yeni kanıtlar 4, hiçbirinde eşik aşıldı işareti yok. Doğrulanamayan pozitif tahmin 13 → 15. Doğrulanmış yanlış fuzzy aday 0 → 0.

Karara bağlanamayan iki ek pozitif, IMG_7453 İyileştirilmiş ve IMG_7455 Orijinal koşularındaki ihtiyati sülfit grubu tahminleridir. Dört terim kanıtı iki tahmin atomuna karşılık geliyor. Bu iki atom doğruluk paydasına alınmadı.

Doğrulanmış yanlış contains / mayContain / negativeClaim başlangıçta 0 / 0 / 0, son durumda 0 / 0 / 0. Negatif kontrollerde kesin pozitif çıkmayan koşu 12/12 → 12/12.

| Süre, medyan / p95 (sn) | Başlangıç | Simulator |
|---|---:|---:|
| vision | 1,052 / 1,937 | 0,672 / 0,940 |
| ocrWithPreprocessing | 1,183 / 2,109 | 0,763 / 1,051 |
| normalizeDetect | 0,012 / 0,028 | 0,008 / 0,021 |
| pipeline | 1,203 / 2,151 | 0,771 / 1,070 |

Süreler ayrı Simulator koşularının gözlemi. Özellikle Vision süresi farklı çalıştırmalarda değişebilir. Sabit OCR tekrarının native macOS detektör süresi ayrı kaydedildi.

## Test ve dosyalar

Yeni odaklı regresyon önceki üretim kodunda satıra bölünmüş süt türevi örneğinde başarısız oldu. Sonraki çalıştırmada yeni regresyonlar ve mevcut V2 detektör testleri geçti. Yeni kapsam testleri tamamlayıcıyı, komşu kesin öğeyi, UTF-16 aralığını, eksik yüklemi, boş paragrafı, sert cümle sınırını, servis önerisini, soruyu ve fuzzy belirsizliğini kapsıyor. OCRResult, geometrik okuma sırası ve bölgesel OCR koruma regresyonları da geçti. Simulator değerlendirme hedefi mevcut iOS üretim dosyalarıyla derlendi ve çalıştırıldı.

- Üretim değişikliği AllergenDetector.swift içindeki ihtiyati liste kapsamıyla sınırlı. AllergenDetectorTests.swift yeni regresyonları içeriyor.
- replay-expanded-context.py dondurulmuş OCR çıktısını yeniden sınıflandırıyor. analyze-context-v3-phase1.py önceki puanlayıcıyı yeniden kullanıyor ve eşleşen fark çıktısını üretiyor.
- comparison.csv tüm eşlenmiş referansların iki karşılaştırmadaki durumunu, error-analysis.csv başlangıçtaki 370 kaydın OCR kanıtını içeriyor. JSON kayıt bazında yeni ve kayıp kanıtları taşıyor.

OCR, görüntü filtreleri, TextPrep, katalog, eşleşme eşikleri, manifest ve kaynak etiketler değiştirilmedi. ID 52 önerisi uygulanmadı.
