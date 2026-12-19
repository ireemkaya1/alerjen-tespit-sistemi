# Birleşik geliştirme baseline’ı

2026-12-19 · Dondurulmuş geliştirme manifesti

**324 koşu, 108 fotoğraf, 97 geçici ürün grubu.** Durumlar {'completed': 324}. Ölçüm yalnızca geliştirme kümesini kapsıyor.

Ortam iPhone 17, iOS 27.2. Derleme girdileri ve donmuş manifest için sonradan doğrulanan hash’ler JSON’da.

Üretim yoluyla aynı Vision sırası ve birincil aday, Core Image modları, TextPrep, katalog ve exact/fuzzy bağlam kuralları kullanıldı. Geometrik sıralama ve bölgesel yeniden OCR deneyleri üretim çağrısında kapalı. Alternatifler üretim çağrısındaki gibi istenmedi.

Ham Simulator JSON’u çalıştırma anına ait kaynak, manifest veya yapılandırma hash’leri içermiyor. Ham çıktı ve replay arşivlerinin hash’leri, geçici runner ve ikili dosya eşleşmeleri, manifest ve güncel kaynak hash’leri sonradan kaydedildi. Replay’in içerdiği metinler etiketlerle eşleştirildi. Replay JSON’unda çalıştırma anına ait kaynak hash’i bulunmuyor.

V3 ID 6 (IMG_8718.JPG, V3-P006) ve V2 P075 (IMG_8601.JPG, IMG_8602.JPG) geliştirme kümesinde. Ürün örtüşmesi teyit edilmedi. Manifestte ürün kimlikleri ayrı ve grup sayısı geçici. V3 referansları onaylı üç beyan sütunundan katalog grubuna ve açıkça belirtilmiş üyeye eşlendi. Kısmi panellerde görünen etiket kanıtı puanlandı. Doğrulanamadı işaretli alan payda dışında kaldı.

## Context V3 Faz 1 ile eşleştirilmiş karşılaştırma

Aynı 261 fotoğraf-mod çifti ve aynı uygun referans atomları üzerinde Faz 1 519/978 (%53.1), birleşik koşunun ortak bölümü 519/978 (%53.1) doğru bağlam.
Ham OCR 261, normalize OCR 261, tespit kanıtı 261 ve tahmin değerlendirmesi 261 koşuda eşit. Koşu durumu, kanıtı veya referans sonucu değişen kayıt sayısı 0. Birleşik ve V3 satırları kendi referans kapsamlarıyla verildi.

## Fotoğraf × mod

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Birleşik | 324 | 1146/1302 (%88.0) | 660/1251 (%52.8) | 438 | 156 |
| dataset | 90 | 510/585 (%87.2) | 354/570 (%62.1) | 141 | 75 |
| dataset_v2 | 171 | 373/438 (%85.2) | 165/408 (%40.4) | 181 | 65 |
| dataset_v3 | 63 | 263/279 (%94.3) | 141/273 (%51.6) | 116 | 16 |
| enhanced | 108 | 385/434 (%88.7) | 211/417 (%50.6) | 158 | 49 |
| grayscale | 108 | 372/434 (%85.7) | 215/417 (%51.6) | 141 | 62 |
| original | 108 | 389/434 (%89.6) | 234/417 (%56.1) | 139 | 45 |

### Veri seti ve mod

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| dataset / enhanced | 30 | 176/195 (%90.3) | 113/190 (%59.5) | 58 | 19 |
| dataset / grayscale | 30 | 160/195 (%82.1) | 116/190 (%61.1) | 39 | 35 |
| dataset / original | 30 | 174/195 (%89.2) | 125/190 (%65.8) | 44 | 21 |
| dataset_v2 / enhanced | 57 | 121/146 (%82.9) | 50/136 (%36.8) | 62 | 25 |
| dataset_v2 / grayscale | 57 | 125/146 (%85.6) | 55/136 (%40.4) | 61 | 21 |
| dataset_v2 / original | 57 | 127/146 (%87.0) | 60/136 (%44.1) | 58 | 19 |
| dataset_v3 / enhanced | 21 | 88/93 (%94.6) | 48/91 (%52.7) | 38 | 5 |
| dataset_v3 / grayscale | 21 | 87/93 (%93.5) | 44/91 (%48.4) | 41 | 6 |
| dataset_v3 / original | 21 | 88/93 (%94.6) | 49/91 (%53.8) | 37 | 5 |

### Görüntü kalitesi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Net | 147 | 663/693 (%95.7) | 460/675 (%68.1) | 185 | 30 |
| Orta | 162 | 470/555 (%84.7) | 200/522 (%38.3) | 240 | 85 |
| Zor | 15 | 13/54 (%24.1) | 0/54 (%0.0) | 13 | 41 |

### Alerjen kategorisi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| gluten-cereals | 183 | 163/180 (%90.6) | 115/174 (%66.1) | 42 | 17 |
| crustaceans | 18 | 18/18 (%100.0) | 9/18 (%50.0) | 9 | 0 |
| eggs | 96 | 88/99 (%88.9) | 53/99 (%53.5) | 35 | 11 |
| fish | 21 | 13/18 (%72.2) | 6/18 (%33.3) | 7 | 5 |
| peanuts | 105 | 84/102 (%82.4) | 45/102 (%44.1) | 39 | 18 |
| soybeans | 99 | 87/99 (%87.9) | 52/99 (%52.5) | 35 | 12 |
| milk | 183 | 162/180 (%90.0) | 87/180 (%48.3) | 75 | 18 |
| tree-nuts | 147 | 302/363 (%83.2) | 176/363 (%48.5) | 126 | 61 |
| celery | 45 | 44/45 (%97.8) | 29/45 (%64.4) | 15 | 1 |
| mustard | 45 | 41/45 (%91.1) | 19/45 (%42.2) | 22 | 4 |
| sesame | 102 | 96/102 (%94.1) | 63/102 (%61.8) | 33 | 6 |
| sulfur-dioxide-sulfites | 56 | 42/45 (%93.3) | N/A (0/0) | 0 | 3 |
| lupin | 0 | N/A (0/0) | N/A (0/0) | 0 | 0 |
| molluscs | 6 | 6/6 (%100.0) | 6/6 (%100.0) | 0 | 0 |

### Ürün kategorisi

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| Atıştırmalık | 18 | 81/84 (%96.4) | 36/81 (%44.4) | 42 | 3 |
| Bakliyat ve pirinç | 6 | 0/3 (%0.0) | 0/3 (%0.0) | 0 | 3 |
| Balık | 3 | 3/3 (%100.0) | 3/3 (%100.0) | 0 | 0 |
| Bisküvi | 21 | 111/153 (%72.5) | 70/147 (%47.6) | 35 | 42 |
| Bitkisel içecek | 6 | 12/12 (%100.0) | 4/12 (%33.3) | 8 | 0 |
| Deniz ürünü | 3 | 3/3 (%100.0) | 3/3 (%100.0) | 0 | 0 |
| Dondurulmuş deniz ürünü | 21 | 34/39 (%87.2) | 9/30 (%30.0) | 19 | 5 |
| Dondurulmuş hazır yemek | 15 | 54/54 (%100.0) | 24/51 (%47.1) | 27 | 0 |
| Ekmek | 3 | 9/9 (%100.0) | 9/9 (%100.0) | 0 | 0 |
| Ekmek ve unlu mamul | 21 | 81/81 (%100.0) | 62/78 (%79.5) | 16 | 0 |
| Gofret | 3 | 22/24 (%91.7) | 6/24 (%25.0) | 16 | 2 |
| Kahvaltılık gevrek | 9 | 61/75 (%81.3) | 45/69 (%65.2) | 10 | 14 |
| Kahvaltılık ve sürülebilir ürün | 18 | 52/63 (%82.5) | 34/63 (%54.0) | 18 | 11 |
| Kek | 6 | 17/30 (%56.7) | 12/30 (%40.0) | 5 | 13 |
| Konserve balık | 3 | 0/3 (%0.0) | 0/3 (%0.0) | 0 | 3 |
| Konserve ve hazır yemek | 9 | 27/27 (%100.0) | 20/27 (%74.1) | 7 | 0 |
| Kraker | 3 | 23/27 (%85.2) | 18/27 (%66.7) | 5 | 4 |
| Kuru meyve | 6 | N/A (0/0) | N/A (0/0) | 0 | 0 |
| Kuruyemiş | 12 | 91/102 (%89.2) | 41/99 (%41.4) | 47 | 11 |
| Makarna | 6 | 18/18 (%100.0) | 15/18 (%83.3) | 3 | 0 |
| Makarna ve noodle | 12 | 14/15 (%93.3) | 9/15 (%60.0) | 5 | 1 |
| Protein bar | 9 | 44/51 (%86.3) | 5/51 (%9.8) | 39 | 7 |
| Sos | 9 | 61/63 (%96.8) | 49/60 (%81.7) | 9 | 2 |
| Sos ve çeşni | 24 | 34/57 (%59.6) | 15/57 (%26.3) | 19 | 23 |
| Süt ve süt ürünü | 9 | 9/9 (%100.0) | 7/9 (%77.8) | 2 | 0 |
| Süt ürünü | 6 | 6/6 (%100.0) | 3/6 (%50.0) | 3 | 0 |
| Sütlü içecek | 9 | 15/15 (%100.0) | 11/15 (%73.3) | 4 | 0 |
| Sütlü tatlı | 3 | 20/24 (%83.3) | 7/24 (%29.2) | 13 | 4 |
| Turşu ve sirke | 6 | 3/3 (%100.0) | N/A (0/0) | 0 | 0 |
| Tuz ve baharat | 18 | 99/99 (%100.0) | 48/93 (%51.6) | 45 | 0 |
| Çikolata | 9 | 81/81 (%100.0) | 68/81 (%84.0) | 13 | 0 |
| Çorba | 3 | 30/30 (%100.0) | 27/30 (%90.0) | 3 | 0 |
| Şarküteri ve et | 15 | 31/39 (%79.5) | 0/33 (%0.0) | 25 | 8 |

## Puanlama ve beyanlar

Referans birimi, elle etiketlenmiş grup, belirtilmişse üye ve beyan sınıfıdır. Her fotoğraf ve modda aynı birim bir kez sayıldı. Terim yakalama için bağlam sınıfı aranmadı. Belirsiz kanıt doğru bağlam sayılmadı. Doğru bağlam paydası, uygun referans beyanlarının toplamı. Çelişkili sonuçlar kanıt düzeyinde ayrı tutuldu.

Terim paydasına alınmayan eşlenmiş referans: 6. Bağlam paydasına alınmayan eşlenmiş referans: 57. Türü eşlenemeyen ve CSV alanı doğrulanamayan kayıtlar kesin sınıf olmadı. Sülfit bileşenleri terim yakalamada izlenir. SO₂ eşiği belirsizken bağlam doğruluğuna katılmaz. ID 44’te yer fıstığı ve gluten ihtiyati kapsamı ile ID 65–66’da buğday lifinden çıkarılan gluten kapsamı bağlam puanı dışında.

Precision yalnız doğrulanmış ve değerlendirilebilir tahminleri kullanır. Referans dışı ancak doğrulanamayan tahminler ayrıca sayılır. Koşullu F1 bu precision ve etiketli beyan recall’uyla hesaplandı. N/A sıfır paydayı gösterir.

Bağlam paydasında 438 yalnız belirsiz, 153 kanıtsız, 0 yanlış bağlam var. Terim paydasında kanıtsız atom sayısı 156. Değerlendirme kapsamı, karar verilen kesin tahminlerin bütün kesin tahminlere oranı.

| Sınıf | TP | Doğrulanmış yanlış | FN | Koşullu Precision | Recall | Koşullu F1 | Kapsam | Karara bağlanamayan tahmin |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| contains | 220 | 0 | 200 | 220/220 (%100.0) | 220/420 (%52.4) | 440/640 (%68.8) | 220/227 (%96.9) | 7 |
| mayContain | 428 | 0 | 382 | 428/428 (%100.0) | 428/810 (%52.8) | 856/1238 (%69.1) | 428/439 (%97.5) | 11 |
| negativeClaim | 12 | 0 | 9 | 12/12 (%100.0) | 12/21 (%57.1) | 24/33 (%72.7) | 12/12 (%100.0) | 0 |

Doğrulanmış yanlış fuzzy adayları **0**. Karara bağlanamayan fuzzy adayları **0**.

## Ürün grubu ve tekrar çekimler

Ürün düzeyinde her grup için manifest sırası ve referans kapsamına göre önceden seçilen tek temsilci fotoğraf kullanıldı. Temsilci metrikleri her mod için ayrı. Modlar ve tekrar çekimler ürün sayısını artırmaz. P035 ekmek bağlantısı ihtiyatlı gruplama olarak korundu.

| Kırılım | Koşu | Terim yakalama | Doğru bağlam | Yalnız belirsiz | Kanıt yok |
|---|---:|---:|---:|---:|---:|
| original | 97 | 361/402 (%89.8) | 226/387 (%58.4) | 121 | 41 |
| grayscale | 97 | 344/402 (%85.6) | 209/387 (%54.0) | 121 | 58 |
| enhanced | 97 | 359/402 (%89.3) | 204/387 (%52.7) | 141 | 43 |

| ProductID | Çekimler | Fotoğraf başına doğru bağlam (3 mod) | Temsilci |
|---|---|---|---|
| P035 | IMG_7450.JPG, IMG_8559.JPG | IMG_7450.JPG 9/9 (%100.0), IMG_8559.JPG 9/9 (%100.0) | IMG_7450.JPG |
| P014 | IMG_7456.JPG, IMG_8534.JPG | IMG_7456.JPG 3/3 (%100.0), IMG_8534.JPG 0/3 (%0.0) | IMG_7456.JPG |
| P011 | IMG_8530.JPG, IMG_8531.JPG | IMG_8530.JPG 0/9 (%0.0), IMG_8531.JPG 0/9 (%0.0) | IMG_8530.JPG |
| P018 | IMG_8540.JPG, IMG_8541.JPG | IMG_8540.JPG 2/9 (%22.2), IMG_8541.JPG 0/9 (%0.0) | IMG_8540.JPG |
| P027 | IMG_8551.JPG, IMG_8552.JPG | IMG_8551.JPG 0/6 (%0.0), IMG_8552.JPG 6/6 (%100.0) | IMG_8552.JPG |
| P058 | IMG_8583.JPG, IMG_8584.JPG | IMG_8583.JPG N/A (0/0), IMG_8584.JPG N/A (0/0) | IMG_8583.JPG |
| P065 | IMG_8590.JPG, IMG_8591.JPG | IMG_8590.JPG 0/6 (%0.0), IMG_8591.JPG 0/6 (%0.0) | IMG_8591.JPG |
| P075 | IMG_8601.JPG, IMG_8602.JPG | IMG_8601.JPG 0/6 (%0.0), IMG_8602.JPG 0/6 (%0.0) | IMG_8601.JPG |
| P078 | IMG_8604.JPG, IMG_8605.JPG | IMG_8604.JPG 3/15 (%20.0), IMG_8605.JPG 5/15 (%33.3) | IMG_8604.JPG |
| V3-P014 | IMG_8727.JPG, IMG_8733.JPG | IMG_8727.JPG 2/18 (%11.1), IMG_8733.JPG 0/18 (%0.0) | IMG_8727.JPG |
| V3-P016 | IMG_8730.JPG, IMG_8731.JPG | IMG_8730.JPG 9/9 (%100.0), IMG_8731.JPG 7/9 (%77.8) | IMG_8730.JPG |

## Önceki 90 koşuyla eşleştirilmiş karşılaştırma

Bu tabloda eski raporun kapalı CSV referans tanımı aynen kullanıldı. Örneğin etiket dışı tahminleri yanlış sayma kuralı bu tabloyla sınırlı. Ana tablolar doğrulanamayan adayları ayırır.

| Koşu | Referans | Terim | Doğru bağlam | Contains + MayContain P / R / F1 |
|---|---:|---:|---:|---|
| Faz 3 referansı | 585 | 510 | 333 | 327/327 (%100.0) / 327/579 (%56.5) / 654/906 (%72.2) |
| Yeni eski-veri koşusu | 585 | 510 | 362 | 356/356 (%100.0) / 356/579 (%61.5) / 712/935 (%76.1) |

14 Aralık ilk referansında terim 498/585, doğru bağlam 120/585. Bu satır arşivden alındı.

90 eşleştirilmiş koşuda birebir aynı ham OCR, normalize OCR ve tespit kanıtı sayıları sırasıyla 90, 90 ve 85. Normalize metin aynı olduğu halde değişen tespitler: 5.

## Negatif kontroller ve süre

4 geliştirme negatif kontrolü, 12 koşu. Contains veya mayContain çıkmayan koşu 12/12. Hiçbir kesin beyan çıkmayan koşu 12/12. Belirsiz aday içeren koşu 0/12. Kontroller görünür panel kapsamıyla sınırlı.

| Süre | n | Medyan (sn) | p95 (sn) |
|---|---:|---:|---:|
| vision | 324 | 0.870 | 1.614 |
| ocrWithPreprocessing | 324 | 0.977 | 1.812 |
| normalizeDetect | 324 | 0.010 | 0.025 |
| pipeline | 324 | 0.993 | 1.839 |
| enhanced · pipeline | 108 | 1.047 | 1.865 |
| grayscale · pipeline | 108 | 0.968 | 1.784 |
| original · pipeline | 108 | 0.963 | 1.895 |

Toplam süre görüntü ön işleme ve Vision, ardından TextPrep ve tespiti kapsar. UI, dosya yükleme ve JSON yazma hariç. CER ve WER **N/A**. Etiket Text alanları birebir, tam OCR referansı değil.

## Manuel referans ve hata analizi

V2 inceleme dosyasında ölçülen geliştirme fotoğraflarıyla ilişkili 48 alan bulgusu var.

| İnceleme işareti | Tüm denetimde kayıt |
|---|---:|
| Başka kare kullanıldı | 3 |
| Doğrulama gerekli | 18 |
| Kapsam kontrolü | 11 |
| Kısaltılmış | 4 |
| Onay bekleyen düzeltme | 1 |
| SO₂ miktarı doğrulanamadı | 11 |

Toplam SO₂ koşulu ayrı izlenen 20 geliştirme fotoğrafı ve 59 koşu JSON’da kayıtlı. Bu sayıya referans, OCR kanıtı veya doğrulama notuyla işaretlenenler girer.

ID 52 Text önerisi kaynak kayda uygulanmadı.

**Eski değer**

İçindekiler: Buğday unu, mozzarella peyniri (pastörize inek sütü, peynir kültürü, peynir mayası, tuz, koruyucu), su, domates püresi, mısır, kapya biber, piliç sucuk, siyah zeytin, bitkisel yağ, maya, şeker, buğday irmiği, piliç sosis, soya proteini, sodyum kazeinat, amonyum sülfit karamel, buğday gluteni, baharat karışımı, kabartıcılar, buğday malt unu, emülgatör, antioksidan.

**Önerilen değer**

İçindekiler: Buğday unu, mozzarella peyniri (pastörize inek sütü, peynir kültürü, peynir mayası, tuz, koruyucu), su, domates püresi, mısır, kapya biber, piliç sucuk, siyah zeytin, bitkisel yağ, maya, şeker, buğday irmiği, piliç sosis, soya proteini, sodyum kazeinat, amonyum sülfit karamel, buğday gluteni, baharat karışımı, kabartıcılar (sodyum hidrojen karbonat, sodyum asit pirofosfat), buğday malt unu, emülgatör, antioksidan.

Neden sıralaması, puanlanabilir başarısız referans atomlarından çıkarıldı. Aynı hata birden fazla gözlem taşıyabilir. Çok satırlı yapı, parantez ve dil geçişi tek başına nedensellik kanıtı değildir. OCR metninde dayanak terim bulunamaması, karakter bozulmasıyla tamamen okunmama arasında kesin ayrım sağlamaz.

| Neden veya doğrulama durumu | Gözlem |
|---|---:|
| Doğru terimde bağlam sınıfı eksik | 435 |
| OCR metninde dayanak terim bulunamadı | 96 |
| Kök neden doğrulanamadı | 63 |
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
| Ground truth belirsizliği | ayrı hariç tutulan atom 66 |

Toplam 17 fuzzy kanıt var. Manuel Text tekrarında 419 başarısız atom doğru sınıfa ulaştı. Bunların 313 tanesinde OCR'da doğru terim zaten eşleşmişti. Bu fark terim dışında yüklem, noktalama ve satır kapsamının da incelenmesini gerektiriyor. Manuel tekrar kısmi Text’in etkisini ortadan kaldırmaz.

| Başarısız atomdaki yapısal gözlem | Sayı |
|---|---:|
| Gözlenen çok satırlı ihtiyati bağlam | 111 |
| Gözlenen parantezli bileşik içerik | 156 |
| Gözlenen çok dilli etiket | 147 |
| Zor kalite | 54 |

- IMG_8522.JPG sarımsaklı mayonezde üç modda yumurta sarısı ve parantezli hardal terimi eşleşti, doğrudan bağlam kurulamadı. Yumurta, manuel Text tekrarında doğru sınıfa ulaştı.
- IMG_8530.JPG BBQ sosunun gri ve iyileştirilmiş koşularında yer fıstığı ve kaju için referans dayanakları OCR metninde bulunamadı. Bu kanıtlar manuel Text tekrarında geri geldi.
- IMG_8591.JPG için buğday lifi nedeniyle gelen gluten beyanı karara bağlanamadı. IMG_8563.JPG üzerindeki yoğurt/dondurma sözcükleri servis önerisinden gelen üç belirsiz aday üretti.

Öncelik sırası tabloda doğrulanabilen sayımlara dayanır. İlk olarak doğru terimi okuyup sınıf üretemeyen bağlam örnekleri ve manuel tekrar ile geri gelen OCR kayıpları incelenebilir. Fuzzy eşik etkisi, yanlış okuma sırası ve görüntü kalitesini ayrı deney olmadan nedensel olarak puanlamadım.

JSON koşu düzeyinde ham ve normalize OCR, katalog kanıtı, referans, hata, süre ve kaynak sürümlerini içerir. Metrik CSV’sinde kırılımlar ve paydalar, hata CSV’sinde kayıt ve kanıt düzeyinde ayrıntı bulunur.
