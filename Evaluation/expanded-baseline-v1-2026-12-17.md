# Genişletilmiş geliştirme veri seti başlangıç ölçümü

17 Aralık 2026 · Dondurulmuş geliştirme manifesti

**261 koşu, 87 fotoğraf, 78 ürün grubu.** Durumlar {'completed': 261}. Bağımsız test ve raf görüntüsü çalıştırılmadı.

Ortam iPhone 17, iOS 27.2, Xcode 27.2 / Build version 27B52. Git tabanı 485c54d8a7ba501ec5e18f23724f7d0621bc2bf0. Kaynak ve manifest özetleri JSON’da.

Üretim yoluyla aynı Vision sırası ve birincil aday, Core Image modları, TextPrep, katalog ve exact/fuzzy bağlam kuralları kullanıldı. Geometrik sıralama ve bölgesel yeniden OCR deneyleri üretim çağrısında kapalı. Alternatifler üretim çağrısındaki gibi istenmedi.

## Fotoğraf × mod

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Birleşik | 261 | 883/1023 (%86.3) | 468/978 (%47.9) | 373 | 140 |
| dataset | 90 | 510/585 (%87.2) | 327/570 (%57.4) | 168 | 75 |
| dataset_v2 | 171 | 373/438 (%85.2) | 141/408 (%34.6) | 205 | 65 |
| enhanced | 87 | 297/341 (%87.1) | 142/326 (%43.6) | 141 | 44 |
| grayscale | 87 | 285/341 (%83.6) | 161/326 (%49.4) | 110 | 56 |
| original | 87 | 301/341 (%88.3) | 165/326 (%50.6) | 122 | 40 |

### Veri seti ve mod

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| dataset / enhanced | 30 | 176/195 (%90.3) | 100/190 (%52.6) | 71 | 19 |
| dataset / grayscale | 30 | 160/195 (%82.1) | 114/190 (%60.0) | 41 | 35 |
| dataset / original | 30 | 174/195 (%89.2) | 113/190 (%59.5) | 56 | 21 |
| dataset_v2 / enhanced | 57 | 121/146 (%82.9) | 42/136 (%30.9) | 70 | 25 |
| dataset_v2 / grayscale | 57 | 125/146 (%85.6) | 47/136 (%34.6) | 69 | 21 |
| dataset_v2 / original | 57 | 127/146 (%87.0) | 52/136 (%38.2) | 66 | 19 |

### Görüntü kalitesi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Net | 105 | 460/480 (%95.8) | 314/465 (%67.5) | 131 | 20 |
| Orta | 141 | 410/489 (%83.8) | 154/459 (%33.6) | 229 | 79 |
| Zor | 15 | 13/54 (%24.1) | 0/54 (%0.0) | 13 | 41 |

### Alerjen kategorisi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| gluten-cereals | 147 | 128/144 (%88.9) | 91/138 (%65.9) | 31 | 16 |
| crustaceans | 12 | 12/12 (%100.0) | 3/12 (%25.0) | 9 | 0 |
| eggs | 84 | 76/87 (%87.4) | 41/87 (%47.1) | 35 | 11 |
| fish | 18 | 13/18 (%72.2) | 6/18 (%33.3) | 7 | 5 |
| peanuts | 78 | 60/75 (%80.0) | 33/75 (%44.0) | 27 | 15 |
| soybeans | 84 | 73/84 (%86.9) | 37/84 (%44.0) | 36 | 11 |
| milk | 144 | 123/141 (%87.2) | 55/141 (%39.0) | 68 | 18 |
| tree-nuts | 108 | 222/273 (%81.3) | 130/273 (%47.6) | 92 | 51 |
| celery | 33 | 32/33 (%97.0) | 18/33 (%54.5) | 14 | 1 |
| mustard | 33 | 30/33 (%90.9) | 9/33 (%27.3) | 21 | 3 |
| sesame | 84 | 78/84 (%92.9) | 45/84 (%53.6) | 33 | 6 |
| sulfur-dioxide-sulfites | 50 | 36/39 (%92.3) | N/A (0/0) | 0 | 3 |
| lupin | 0 | N/A (0/0) | N/A (0/0) | 0 | 0 |
| molluscs | 0 | N/A (0/0) | N/A (0/0) | 0 | 0 |

### Ürün kategorisi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Atıştırmalık | 15 | 66/69 (%95.7) | 14/66 (%21.2) | 49 | 3 |
| Bakliyat ve pirinç | 6 | 0/3 (%0.0) | 0/3 (%0.0) | 0 | 3 |
| Balık | 3 | 3/3 (%100.0) | 3/3 (%100.0) | 0 | 0 |
| Bisküvi | 18 | 99/141 (%70.2) | 63/135 (%46.7) | 30 | 42 |
| Bitkisel içecek | 3 | 9/9 (%100.0) | 1/9 (%11.1) | 8 | 0 |
| Deniz ürünü | 3 | 3/3 (%100.0) | 3/3 (%100.0) | 0 | 0 |
| Dondurulmuş deniz ürünü | 12 | 19/24 (%79.2) | 0/18 (%0.0) | 16 | 5 |
| Dondurulmuş hazır yemek | 12 | 48/48 (%100.0) | 18/45 (%40.0) | 27 | 0 |
| Ekmek | 3 | 9/9 (%100.0) | 3/9 (%33.3) | 6 | 0 |
| Ekmek ve unlu mamul | 9 | 33/33 (%100.0) | 16/33 (%48.5) | 17 | 0 |
| Gofret | 3 | 22/24 (%91.7) | 6/24 (%25.0) | 16 | 2 |
| Kahvaltılık gevrek | 9 | 61/75 (%81.3) | 45/69 (%65.2) | 10 | 14 |
| Kahvaltılık ve sürülebilir ürün | 12 | 30/36 (%83.3) | 18/36 (%50.0) | 12 | 6 |
| Kek | 3 | 5/18 (%27.8) | 0/18 (%0.0) | 5 | 13 |
| Konserve balık | 3 | 0/3 (%0.0) | 0/3 (%0.0) | 0 | 3 |
| Konserve ve hazır yemek | 9 | 27/27 (%100.0) | 20/27 (%74.1) | 7 | 0 |
| Kraker | 3 | 23/27 (%85.2) | 18/27 (%66.7) | 5 | 4 |
| Kuru meyve | 6 | N/A (0/0) | N/A (0/0) | 0 | 0 |
| Kuruyemiş | 6 | 59/60 (%98.3) | 23/57 (%40.4) | 33 | 1 |
| Makarna | 6 | 18/18 (%100.0) | 15/18 (%83.3) | 3 | 0 |
| Makarna ve noodle | 12 | 14/15 (%93.3) | 9/15 (%60.0) | 5 | 1 |
| Protein bar | 3 | 9/15 (%60.0) | 3/15 (%20.0) | 6 | 6 |
| Sos | 9 | 61/63 (%96.8) | 49/60 (%81.7) | 9 | 2 |
| Sos ve çeşni | 21 | 34/57 (%59.6) | 15/57 (%26.3) | 19 | 23 |
| Süt ve süt ürünü | 9 | 9/9 (%100.0) | 7/9 (%77.8) | 2 | 0 |
| Süt ürünü | 6 | 6/6 (%100.0) | 3/6 (%50.0) | 3 | 0 |
| Sütlü içecek | 9 | 15/15 (%100.0) | 11/15 (%73.3) | 4 | 0 |
| Sütlü tatlı | 3 | 20/24 (%83.3) | 7/24 (%29.2) | 13 | 4 |
| Turşu ve sirke | 6 | 3/3 (%100.0) | N/A (0/0) | 0 | 0 |
| Tuz ve baharat | 12 | 36/36 (%100.0) | 3/30 (%10.0) | 27 | 0 |
| Çikolata | 9 | 81/81 (%100.0) | 68/81 (%84.0) | 13 | 0 |
| Çorba | 3 | 30/30 (%100.0) | 27/30 (%90.0) | 3 | 0 |
| Şarküteri ve et | 15 | 31/39 (%79.5) | 0/33 (%0.0) | 25 | 8 |

## Puanlama ve beyanlar

Referans birimi, elle etiketlenmiş grup, belirtilmişse üye ve beyan sınıfıdır. Her fotoğraf ve modda aynı birim bir kez sayıldı. Terim yakalama için bağlam sınıfı aranmadı. Belirsiz kanıt doğru bağlam sayılmadı. Doğru bağlam paydası, uygun referans beyanlarının toplamı. Çelişkili sonuçlar kanıt düzeyinde ayrı tutuldu.

Terim paydasına alınmayan eşlenmiş referans: 6. Bağlam paydasına alınmayan eşlenmiş referans: 51. Türü eşlenemeyen ve CSV alanı doğrulanamayan kayıtlar kesin sınıf olmadı. Sülfit bileşenleri terim yakalamada izlenir. SO₂ eşiği belirsizken bağlam doğruluğuna katılmaz. ID 44’te yer fıstığı ve gluten ihtiyati kapsamı ile ID 65–66’da buğday lifinden çıkarılan gluten kapsamı bağlam puanı dışında.

Precision yalnız doğrulanmış ve değerlendirilebilir tahminleri kullanır. Referans dışı ancak doğrulanamayan tahminler ayrıca sayılır. Koşullu F1 bu precision ve etiketli beyan recall’uyla hesaplandı. N/A sıfır paydayı gösterir.

| Sınıf | TP | Doğrulanmış yanlış | FN | Koşullu Precision | Recall | Koşullu F1 | Karara bağlanamayan tahmin |
|---|---:|---:|---:|---:|---:|---:|---:|
| contains | 170 | 0 | 172 | 170/170 (%100.0) | 170/342 (%49.7) | 340/512 (%66.4) | 7 |
| mayContain | 292 | 0 | 338 | 292/292 (%100.0) | 292/630 (%46.3) | 584/922 (%63.3) | 6 |
| negativeClaim | 6 | 0 | 0 | 6/6 (%100.0) | 6/6 (%100.0) | 12/12 (%100.0) | 0 |

Doğrulanmış yanlış fuzzy adayları **0**. Karara bağlanamayan fuzzy adayları **0**. Yeni kümede hedef sınıf için olumsuz beyan referansı bulunmuyor. Birleşik olumsuz beyan recall’ı eski etiketlerden geliyor.

## Ürün grubu ve tekrar çekimler

Ürün düzeyinde her grup için manifest sırası ve referans kapsamına göre önceden seçilen tek temsilci fotoğraf kullanıldı. Temsilci metrikleri her mod için ayrı. Modlar ve tekrar çekimler ürün sayısını artırmaz. P035 ekmek bağlantısı ihtiyatlı gruplama olarak korundu.

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| original | 78 | 282/318 (%88.7) | 162/305 (%53.1) | 108 | 36 |
| grayscale | 78 | 266/318 (%83.6) | 158/305 (%51.8) | 96 | 52 |
| enhanced | 78 | 280/318 (%88.1) | 140/305 (%45.9) | 128 | 38 |

| ProductID | Çekimler | Fotoğraf başına doğru bağlam (3 mod) | Temsilci |
|---|---|---|---|
| P035 | IMG_7450.JPG, IMG_8559.JPG | IMG_7450.JPG 3/9 (%33.3), IMG_8559.JPG 3/9 (%33.3) | IMG_7450.JPG |
| P014 | IMG_7456.JPG, IMG_8534.JPG | IMG_7456.JPG 3/3 (%100.0), IMG_8534.JPG 0/3 (%0.0) | IMG_7456.JPG |
| P011 | IMG_8530.JPG, IMG_8531.JPG | IMG_8530.JPG 0/9 (%0.0), IMG_8531.JPG 0/9 (%0.0) | IMG_8530.JPG |
| P018 | IMG_8540.JPG, IMG_8541.JPG | IMG_8540.JPG 2/9 (%22.2), IMG_8541.JPG 0/9 (%0.0) | IMG_8540.JPG |
| P027 | IMG_8551.JPG, IMG_8552.JPG | IMG_8551.JPG 0/6 (%0.0), IMG_8552.JPG 6/6 (%100.0) | IMG_8552.JPG |
| P058 | IMG_8583.JPG, IMG_8584.JPG | IMG_8583.JPG N/A (0/0), IMG_8584.JPG N/A (0/0) | IMG_8583.JPG |
| P065 | IMG_8590.JPG, IMG_8591.JPG | IMG_8590.JPG 0/6 (%0.0), IMG_8591.JPG 0/6 (%0.0) | IMG_8591.JPG |
| P075 | IMG_8601.JPG, IMG_8602.JPG | IMG_8601.JPG 0/6 (%0.0), IMG_8602.JPG 0/6 (%0.0) | IMG_8601.JPG |
| P078 | IMG_8604.JPG, IMG_8605.JPG | IMG_8604.JPG 3/15 (%20.0), IMG_8605.JPG 5/15 (%33.3) | IMG_8604.JPG |

## Önceki 90 koşuyla eşleştirilmiş karşılaştırma

Bu tabloda eski raporun kapalı CSV referans tanımı aynen kullanıldı. Örneğin etiket dışı tahminleri yanlış sayma kuralı bu tabloyla sınırlı. Ana tablolar doğrulanamayan adayları ayırır.

| Koşu | Referans | Terim | Doğru bağlam | Contains + MayContain P / R / F1 |
|---|---:|---:|---:|---|
| Faz 3 referansı | 585 | 510 | 333 | 327/327 (%100.0) / 327/579 (%56.5) / 654/906 (%72.2) |
| Yeni eski-veri koşusu | 585 | 510 | 333 | 327/327 (%100.0) / 327/579 (%56.5) / 654/906 (%72.2) |

14 Aralık ilk referansında terim 498/585, doğru bağlam 120/585. Bu satır arşivden alındı.

90 eşleştirilmiş koşuda birebir aynı ham OCR, normalize OCR ve tespit kanıtı sayıları sırasıyla 90, 90 ve 90. Normalize metin aynı olduğu halde değişen tespitler: 0.

## Negatif kontroller ve süre

4 geliştirme negatif kontrolü, 12 koşu. Contains veya mayContain çıkmayan koşu 12/12. Hiçbir kesin beyan çıkmayan koşu 12/12. Belirsiz aday içeren koşu 0/12. Kontroller görünür panel kapsamıyla sınırlı.

| Süre | n | Medyan (sn) | p95 (sn) |
|---|---:|---:|---:|
| vision | 261 | 1.052 | 1.937 |
| ocrWithPreprocessing | 261 | 1.183 | 2.109 |
| normalizeDetect | 261 | 0.012 | 0.028 |
| pipeline | 261 | 1.203 | 2.151 |
| enhanced · pipeline | 87 | 1.228 | 2.349 |
| grayscale · pipeline | 87 | 1.182 | 2.456 |
| original · pipeline | 87 | 1.166 | 1.903 |

Toplam süre görüntü ön işleme ve Vision, ardından TextPrep ve tespiti kapsar. UI, dosya yükleme ve JSON yazma hariç. CER ve WER **N/A**. Etiket Text alanları birebir, tam OCR referansı değil.

## Manuel referans ve hata analizi

56 alan bulgusunun 48 adedi geliştirme kayıtlarında. Çalışma dışındaki bulgular ölçüme alınmadı.

| İnceleme işareti | Tüm denetimde kayıt |
|---|---:|
| Başka kare kullanıldı | 3 |
| Doğrulama gerekli | 18 |
| Kapsam kontrolü | 13 |
| Kısaltılmış | 5 |
| Onay bekleyen düzeltme | 1 |
| SO₂ miktarı doğrulanamadı | 16 |

Toplam SO₂ koşulu ayrı izlenen 18 geliştirme fotoğrafı ve 53 koşu JSON’da kayıtlı. Bu sayıya referans, OCR kanıtı veya doğrulama notuyla işaretlenenler girer.

ID 52 Text önerisi kaynak kayda uygulanmadı.

**Eski değer**

İçindekiler: Buğday unu, mozzarella peyniri (pastörize inek sütü, peynir kültürü, peynir mayası, tuz, koruyucu), su, domates püresi, mısır, kapya biber, piliç sucuk, siyah zeytin, bitkisel yağ, maya, şeker, buğday irmiği, piliç sosis, soya proteini, sodyum kazeinat, amonyum sülfit karamel, buğday gluteni, baharat karışımı, kabartıcılar, buğday malt unu, emülgatör, antioksidan.

**Önerilen değer**

İçindekiler: Buğday unu, mozzarella peyniri (pastörize inek sütü, peynir kültürü, peynir mayası, tuz, koruyucu), su, domates püresi, mısır, kapya biber, piliç sucuk, siyah zeytin, bitkisel yağ, maya, şeker, buğday irmiği, piliç sosis, soya proteini, sodyum kazeinat, amonyum sülfit karamel, buğday gluteni, baharat karışımı, kabartıcılar (sodyum hidrojen karbonat, sodyum asit pirofosfat), buğday malt unu, emülgatör, antioksidan.

Neden sıralaması, puanlanabilir başarısız referans atomlarından çıkarıldı. Aynı hata birden fazla gözlem taşıyabilir. Çok satırlı yapı, parantez ve dil geçişi tek başına nedensellik kanıtı değildir. OCR metninde dayanak terim bulunamaması, karakter bozulmasıyla tamamen okunmama arasında kesin ayrım sağlamaz.

| Neden veya doğrulama durumu | Gözlem |
|---|---:|
| Doğru terimde bağlam sınıfı eksik | 370 |
| OCR metninde dayanak terim bulunamadı | 93 |
| Kök neden doğrulanamadı | 50 |
| OCR karakter hatası | 5 |
| Kelime birleşmesi veya bölünmesi | N/A — nedensellik doğrulanmadı |
| Bilgi tabanında eksik terim | N/A — nedensellik doğrulanmadı |
| OCR metninde tam terim var, eşleşme yok | N/A — nedensellik doğrulanmadı |
| Fuzzy Matching yetersizliği | N/A — nedensellik doğrulanmadı |
| Çok satırlı ihtiyati beyan | N/A — nedensellik doğrulanmadı |
| Parantezli bileşik içerik | N/A — nedensellik doğrulanmadı |
| Çok dilli etiket | N/A — nedensellik doğrulanmadı |
| Yanlış okuma sırası | N/A — nedensellik doğrulanmadı |
| Görüntü kalitesi | N/A — nedensellik doğrulanmadı |
| Ground truth belirsizliği | ayrı hariç tutulan atom 57 |

Toplam 14 fuzzy kanıt var. Manuel Text tekrarında 329 başarısız atom doğru sınıfa ulaştı. Bunların 231 tanesinde OCR'da doğru terim zaten eşleşmişti. Bu fark terim dışında yüklem, noktalama ve satır kapsamının da incelenmesini gerektiriyor. Manuel tekrar kısmi Text’in etkisini ortadan kaldırmaz.

| Başarısız atomdaki yapısal gözlem | Sayı |
|---|---:|
| Gözlenen çok satırlı ihtiyati bağlam | 117 |
| Gözlenen parantezli bileşik içerik | 130 |
| Gözlenen çok dilli etiket | 100 |
| Zor kalite | 54 |

- IMG_8522.JPG sarımsaklı mayonezde üç modda yumurta sarısı ve parantezli hardal terimi eşleşti, doğrudan bağlam kurulamadı. Yumurta, manuel Text tekrarında doğru sınıfa ulaştı.
- IMG_8530.JPG BBQ sosunun gri ve iyileştirilmiş koşularında yer fıstığı ve kaju için referans dayanakları OCR metninde bulunamadı. Bu kanıtlar manuel Text tekrarında geri geldi.
- IMG_8591.JPG için buğday lifi nedeniyle gelen gluten beyanı karara bağlanamadı. IMG_8563.JPG üzerindeki yoğurt/dondurma sözcükleri servis önerisinden gelen üç belirsiz aday üretti.

Öncelik sırası tabloda doğrulanabilen sayımlara dayanır. İlk olarak doğru terimi okuyup sınıf üretemeyen bağlam örnekleri ve manuel tekrar ile geri gelen OCR kayıpları incelenebilir. Fuzzy eşik etkisi, yanlış okuma sırası ve görüntü kalitesini ayrı deney olmadan nedensel olarak puanlamadım.

JSON koşu düzeyinde ham ve normalize OCR, katalog kanıtı, referans, hata, süre ve kaynak sürümlerini içerir. Metrik CSV’sinde kırılımlar ve paydalar, hata CSV’sinde kayıt ve kanıt düzeyinde ayrıntı bulunur.
