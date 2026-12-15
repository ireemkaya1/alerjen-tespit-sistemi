# Context Analysis V2 · Faz 4

Aynı 30 etiketli JPEG ve üç görüntü modu ile iPhone 17 / iOS 27.2 Simulator üzerinde **90/90 deney** tamamlandı. Ham OCR, normalize OCR, görüntü meta verisi ve referanslar başlangıç dahil beş çalışmada da bire bir aynıydı. [Deney kaydı](context-v2-phase4-2026-12-15.json) · [Ürün bazında OCR ve bağlam dökümü](context-v2-phase4-ocr-audit-2026-12-15.json)

## Karşılaştırma

| CSV referansına göre ölçüt | Başlangıç | Faz 1 | Faz 2 | Faz 3 | Faz 4 |
|---|---:|---:|---:|---:|---:|
| Terim yakalama | 498/585 (%85,1) | 504/585 (%86,2) | 508/585 (%86,8) | 508/585 (%86,8) | **510/585 (%87,2)** |
| Doğru bağlam | 120/585 (%20,5) | 238/585 (%40,7) | 265/585 (%45,3) | 271/585 (%46,3) | **333/585 (%56,9)** |
| Doğru contains | 65/165 | 65/165 | 92/165 | 92/165 | **92/165** |
| Doğru mayContain | 55/414 | 173/414 | 173/414 | 173/414 | **235/414 (%56,8)** |
| Doğru negativeClaim | 0/6 | 0/6 | 0/6 | 6/6 | **6/6** |
| Yalnızca Belirsiz | 378 | 266 | 243 | 237 | **177** |
| Kanıt yok | 87 | 81 | 77 | 77 | **75** |
| Yanlış kesin pozitif | 0 | 0 | 0 | 0 | **0** |
| Yanlış olumsuz beyan | 0 | 0 | 0 | 0 | **0** |
| contains / mayContain Precision | %100 | %100 | %100 | %100 | **%100** |
| contains / mayContain Recall | %20,7 | %41,1 | %45,8 | %45,8 | **%56,5** |
| contains / mayContain F1 | %34,3 | %58,3 | %62,8 | %62,8 | **%72,2** |

Üç kesin bağlam sınıfı birlikte, Faz 4 Precision %100, Recall %56,9 ve F1 %72,5 verdi. Doğru bağlam Orijinal modda 94’ten 115’e, Gri Tonlama’da 97’den 116’ya ve İyileştirilmiş modda 80’den 102’ye çıktı. 62 doğru ihtiyat sonucu daha önce Belirsizdi. İki ek kanıtsız beklenti yaklaşık kanıt kazandı ve Belirsiz kaldı. Faz 3’teki beş referans dışı Belirsiz aday sayısı değişmedi. Olumsuz beyan ölçümü iki etiketin üçer moddaki karşılığıdır.

## Kök neden ve ölçülebilir kapsam

Önceki detektör, alerjen terimlerini çıkardıktan sonra listede izin verilen bağlaç ve noktalama dışındaki bir sözcük kalırsa **bütün** ihtiyati kapsamı reddediyordu. Tam yüklem ve bağımsız birden fazla kesin alerjen aynı bağlamda olsa bile sonuç Belirsiz kalıyordu. Örneğin IMG_7424’te bozuk yumurta sözcüğü yanındaki susam, fındık ve diğer doğru terimleri etkiliyordu. IMG_7430’da bitişik veya hatalı ürün eki, IMG_7454’te ise katalog teriminin yalnız ilk sözcüğünün okunması aynı sorunu doğuruyordu.

Faz 3’ün 241 başarısız ihtiyati beklentisi içinde **11 ürünün 19 görüntü modu kaydında 122 potansiyel beklenti** bulundu. Tarama tam eser/iz miktarda kalıbı, tam icerebilir, en fazla beş bitişik satır, arada sert cümle sınırı bulunmaması ve pencere içinde deterministik alerjen kanıtı koşullarını kullandı. Bu sayı kaba üst aday kümesidir. Kapsam doğrulamasından geçen **62 beklenti, yedi gerçek ürünün 11 görüntü modu kaydına** yayıldı. Kalan 60 tarama adayı listenin bütünü için yeterli sözdizimi kanıtı sağlamadı.

| Ürün | Ek doğru mayContain | Görüntü modu |
|---|---:|---|
| IMG_7419 · Süsse Pötibör Bisküvi | 5 | İyileştirilmiş |
| IMG_7424 · Atıştır Çubuk Kraker | 17 | Üç mod |
| IMG_7430 · %85 Bitter Çikolata | 23 | Üç mod |
| IMG_7433 · Tuzlu Karamelli Protein Bar | 3 | Orijinal |
| IMG_7436 · Daphne Çikolatalı Puding | 5 | Gri Tonlama |
| IMG_7449 · Hazır Tavuk Çorbası | 5 | İyileştirilmiş |
| IMG_7454 · Kavrulmuş Tuzlu Yer Fıstığı | 4 | Orijinal |

## Kural ve güvenlik kontrolleri

- AllergenDetector.swift içinde toleranslı yol tam miktar kalıbı ve tam icerebilir bulunan bağlamda devreye giriyor. En az iki bağımsız deterministik öğe ile en fazla iki kısa, ayraçla sınırlanmış bozuk öğeye izin veriliyor. Kısmen eşleşen bir öğe, komşuları için atlanabilse de kendi başına kesin beyan kazanmıyor. Fuzzy adaylar mevcut eşiklerle hesaplanıyor ve Belirsiz kalıyor.
- Sert cümle, paragraf ve yabancı dil bölüm sınırları korunuyor. Satır devamı için bağlaç, virgül veya iki tarafta tanınan öğe aranıyor. Nokta toleransı, açık ihtiyat listesinde virgül veya ve sonrasındaki satır sonu gibi dar bir noktada uygulanıyor. Yüklemi eksik, bağlacı açıkta kalmış veya soru biçimindeki listeler yeni yoldan doğrulanmıyor. Saklama, pişirme ve yabancı dil işaretleri de bu yolu engelleyebiliyor.
- Testler yeni kural öncesinde örnek süt–fındık–susam listesinde başarısız oldu. Düzeltme sonrasında tüm eski ve yeni regresyonlar geçti. Testler çoklu bozuk öğeyi, tanınmayan listeyi, eksik yüklemi, ayraç ve paragraf sınırlarını, dosya kaynağındaki metin aralıklarını, fuzzy ile exact kanıtı ve karşıt beyanların birlikte korunmasını kapsıyor.
- Önceki kesin kanıtlar grup, üye, sınıf, terim ve UTF-16 aralığı ile karşılaştırıldı. Kayıp kesin kanıt ve yeni kesin olumsuz beyan bulunmadı. Gerçek koşulardaki çelişkili grup sayısı 0 kaldı. Olumlu, ihtiyati ve olumsuz karşıt kanıtlar sentetik regresyonda birlikte doğrulandı.

| Önceki test grubu | Exact doğru / yanlış aday / kaçan / yanlış kesin pozitif | Exact + Fuzzy doğru / yanlış aday / kaçan / yanlış kesin pozitif |
|---|---:|---:|
| 22 girdi, 24 beklenen terim | 10 / 0 / 14 / 0 | 19 / 1 / 5 / 0 |
| 8 girdi, 7 beklenen terim | 3 / 0 / 4 / 0 | 7 / 0 / 0 / 0 |

İki grup Faz 3 ile aynı. Temiz iOS Simulator derlemesi çıkış kodu 0 ile tamamlandı. Xcode genel Simulator hedefi hakkında metadata mesajları yazdı.

## OCR Optimization V2 için kalan iş

| Kalan baskın neden | Sayı |
|---|---:|
| Karakter hatası | 106 |
| OCR kaybı | 65 |
| Noktalama | 30 |
| İhtiyati kapsam | 18 |
| İçerik kapsamı | 17 |
| Terim sınırı | 8 |
| Katalog / dil kapsamı | 5 |
| Bilinçli güvenlik belirsizliği | 3 |
| **Toplam** | **252** |

73 doğrudan ve 179 ihtiyati beklenti kaldı. Baskın nedenler Faz 3 vaka incelemesinden, OCR metni değişmeyen fakat Faz 4’te hâlâ hatalı olan kayıtlar süzülerek yeniden sayıldı. Eksik veya doğrulama gerektiren manuel referanslar ikincil etken olarak tutuldu. IMG_7433 için türü belirsiz kuruyemiş kabuğu üç modda puan dışı kaldı. IMG_7421, IMG_7425, IMG_7427, IMG_7444, IMG_7450 ve IMG_7459’da referans doğrulaması gerekiyor. Bu ölçümler geliştirme veri setine ve mevcut CSV kapsamına bağlıdır.

| Sorun | Ürün örnekleri ve gözlenen işaret |
|---|---|
| Okunamayan bölgeler | IMG_7421 ve IMG_7427’de Türkçe etiket alanları, IMG_7433’te Gri Tonlama ve İyileştirilmiş ihtiyat bloğu, IMG_7459’da ihtiyati yüklem. |
| Karakter değiştirme, silme ve ekleme | IMG_7422’de eser → ecer, IMG_7449 İyileştirilmiş modda findik → fidik, IMG_7430’da urunu → urunui. |
| Birleşik ve bölünmüş kelimeler | IMG_7425 soya urunuicerebilir, IMG_7444 sut urunuicerir, IMG_7450 sut / turevleri. |
| Noktalama | IMG_7448 İyileştirilmiş modda modifiye misir. içerik listesini kesiyor. IMG_7455 Orijinal modda soya ve. listeden önce yalancı cümle sonu oluşturuyor. |
| Okuma sırası göstergeleri | IMG_7455’te yalnız icerebilir, kod satırlarının arasına giriyor. IMG_7459’da İngilizce metin kısa ve parçalı satırlar halinde. IMG_7424’te birden fazla dil ve tablo metni birbirini izliyor. Geometrik okuma sırasını doğrulamak için kutu kayıtları gerekiyor. |
| Yansıma, bulanıklık, düşük kontrast | CSV notları IMG_7419, IMG_7422, IMG_7425, IMG_7427, IMG_7435 ve IMG_7450’de yansıma veya parlak yüzey, IMG_7436’da küçük metin ve kıvrım bildiriyor. Görüntü kalitesi kayıtlarından bulanıklık ve düşük kontrast için ürün bazında doğrulanmış bir eşik ya da nedensel atama yapılamıyor. |

OCR.swift, Vision gözlemlerini mevcut sırada dolaşıp yalnızca topCandidates(1) ile ilk adayın string değerini alıyor ve satır sonlarıyla birleştiriyor. Confidence, gözlem veya sözcük kutuları ve alternatif metin adayları uygulama ve değerlendirme çıktılarında tutulmuyor. [Apple Vision metin tanıma dokümantasyonu](https://developer.apple.com/documentation/vision/recognizing-text-in-images)

**Önerilen sıra.** Önce mevcut OCR metnini değiştirmeden Vision gözlem sırasını, kutuları, ilk adayın confidence değerini ve birkaç alternatif adayı değerlendirme kaydında sakla. Okunamayan bölge ile hatalı okuma sırasını aynı hata olarak saymamak için seçilmiş ürünlerde satır ve blok düzeyinde referans oluştur. Ardından kutu tabanlı satır gruplamasını ve ilgili görüntü bölgelerinde yeniden okumayı ayrı deneyler olarak ölç. Karakter ve kelime hata oranlarını, beyan kapsamını ve yeni yanlış kesin sonuçları birlikte izle. OCR ayarları ve bu önerideki deneyler Faz 4’te uygulanmadı. UI, kullanıcı profili, risk motoru ve Levenshtein eşikleri korundu.
