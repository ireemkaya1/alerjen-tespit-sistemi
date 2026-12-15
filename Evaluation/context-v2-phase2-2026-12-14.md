# Context Analysis V2 · Faz 2

Aynı 30 JPEG, üç görüntü modu ve uygulamanın Vision, Core Image ve TextPrep akışıyla iPhone 17 / iOS 27.2 Simulator üzerinde **90/90 deney** tamamlandı. Her deneyin ham OCR metni, normalize OCR metni ve görüntü meta verisi, başlangıç ve Faz 1 kayıtlarıyla bire bir eşleşti. CSV beklentileri, anotasyonlar ve koşu durumları da üç kayıtta aynı. Yeni [deney JSON’u](context-v2-phase2-2026-12-14.json) önceki [başlangıç](full-baseline-2026-12-14.md) ve [Faz 1](context-v2-phase1-2026-12-14.md) raporlarından ayrı kaydedildi.

## Karşılaştırma

| CSV referansına göre ölçüt | Başlangıç | Faz 1 | Faz 2 |
|---|---:|---:|---:|
| Terim yakalama | 498/585 (%85,1) | 504/585 (%86,2) | **508/585 (%86,8)** |
| Doğru bağlam | 120/585 (%20,5) | 238/585 (%40,7) | **265/585 (%45,3)** |
| Doğru `contains` | 65/165 (%39,4) | 65/165 (%39,4) | **92/165 (%55,8)** |
| Doğru `mayContain` | 55/414 (%13,3) | 173/414 (%41,8) | **173/414 (%41,8)** |
| Doğru `negativeClaim` | 0/6 | 0/6 | 0/6 |
| Yalnızca Belirsiz | 378 | 266 | **243** |
| Kanıt yok | 87 | 81 | **77** |
| Referans dışı Belirsiz aday | 8 | 8 | **5** |
| Yanlış kesin pozitif beyan | 0 | 0 | **0** |
| `contains` / `mayContain` Precision | %100 | %100 | **%100** |
| `contains` / `mayContain` Recall | %20,7 | %41,1 | **%45,8** |
| `contains` / `mayContain` F1 | %34,3 | %58,3 | **%62,8** |

Referans, aynı alerjen grubu/üyesi ve bağlam sınıfı üzerinden puanlandı. Belirsiz adaylar terim yakalamaya dahil edildi. Kesin bağlam veya Precision/Recall hesabında doğru pozitif sayılmadı. Faz 2’de 25 beyan Belirsiz’den, iki beyan kanıtsızdan doğru sınıfa geçti. İki kanıtsız beyan Belirsiz kanıt kazandı. Faz 1’e göre üç referans dışı balık adayı, karides ürününün “balık pişirme önerileri” başlığındaki eşleşmelerdi ve artık üretilmiyor. Kalan beş referans dışı aday sülfit kanıtı ve Belirsiz sınıfında. Türü atanamayan üç fıstık sözcüğü ayrı sayılıyor.

| Görüntü modu | Başlangıç doğru bağlam | Faz 1 doğru bağlam | Faz 2 doğru bağlam | Faz 2 Belirsiz | Faz 2 kanıt yok |
|---|---:|---:|---:|---:|---:|
| Orijinal | 38/195 | 81/195 | 92/195 | 82 | 21 |
| Gri Tonlama | 45/195 | 87/195 | 95/195 | 65 | 35 |
| İyileştirilmiş | 37/195 | 70/195 | 78/195 | 96 | 21 |

## Faz 1’de kaçan 100 doğrudan beyan

Faz 1’de 72 beklenti yalnızca Belirsiz kanıt üretirken 28’inde kanıt yoktu. Aynı görsel ve moddaki OCR metni, kanıt kapsamı ve manuel metin tekrar koşusu incelendi. Bir vakada birden fazla neden mümkün olduğunda aşağıdaki tablo baskın nedeni gösterir. İkincil etkenler ve açıklamalar [100 kayıtlık kök neden dökümünde](context-v2-phase2-contains-audit-2026-12-14.json) tutuldu.

| Baskın neden | Sayı | Örnek |
|---|---:|---|
| İçerik listesi kapsamı | 48 | İçindekiler başlığından sonraki fiziksel satır kırılması veya `(toz karisim)` başlık açıklaması. Bazı vakalarda başlığın OCR ile bozulması da katkıda bulundu. |
| OCR kaynaklı kayıp veya karakter hatası | 27 | Çok az okunabilir metin veren `IMG_7421`, bileşen satırı kaybolan `IMG_7427` ve `kukurt doksit` üreten Biscotti. |
| Bağlam engelleyicisi | 12 | Aynı kapsamda bitkisel yağın ton balığı veya süt proteinini gölgelemesi, aroma sarmalayıcılarının ayrıştırılması. |
| Terim sınırı | 12 | `suttozu`, `peyniralti suyu` ve ürün adıyla yüklemin bitiştiği `sut urunuicerir`. Sonuncusu Faz 2’de ayrıştırılmadı. |
| Katalog dil kapsamı | 1 | `IMG_7424` Orijinal modunda açık süt tozu ifadesi Fransızca listede. Türkçe liste ilgili ifadeyi taşımıyor. |

## Uygulanan değişiklikler

- **Detektör.** Engelleyiciler en yakın bileşende ve ilgili aroma sarmalayıcısında denetleniyor. Virgül, noktalı virgül, parantez ve köşeli parantez bileşen sınırı olarak ele alınıyor. Ondalık virgüller ve yüzde içeren parantezlerde sayı yapısı korunuyor. Tam içindekiler başlığından sonra sınırlı başlık açıklamaları ve sözcük devamı ya da kapanan parantezle desteklenen satır geçişleri kabul ediliyor. Pişirme/hazırlama başlıkları kapsamı kesiyor. Olumlu yüklemde tanınmış terimden hemen sonra gelen `urunu` / `turevi` türü ifadeler koordineli beyanın içinde tutuluyor.
- **Kanıt modeli ve Simulator kayıt aracı.** Açıkça tanımlanmış boşluk varyasyonları ile satıra bölünen katalog eşleşmeleri `wordBoundary` olarak kaydediliyor. Kod `suttozu`, `peyniralti suyu`, `peyniraltisuyu`, `bugdayunu` ve ilgili süt tozu varyantlarını katalogdaki kanonik terimlere bağlıyor. Ayrı yazılmış `soya lesitini` katalogda exact kalıyor. Alt dize yerine sözcük sınırı korunuyor. 39 sınır varyasyonu kanıtının 18’i içerik, üçü ihtiyat ve 18’i Belirsiz. Altı fuzzy kanıtın tamamı Belirsiz. Bütün kanıtların UTF-16 aralığından alınan metin kayıtlı OCR eşleşmesiyle doğrulandı.
- **Regresyon testleri.** Ton balığı ve bitkisel yağ, bileşen kardeşleri, iç içe parantez ve noktalı virgül, birleşik ve satıra bölünmüş terimler, oranlar, aroma, pişirme ve saklama, süt yerine bitkisel içecek, çelişki ve belirsiz sülfit eşiği kapsandı. Üretim düzeltmesinden önce yeni regresyonlar başarısız oldu. Tam regresyon paketi son kaynaklarda geçti.

UI, OCR ve TextPrep kaynakları, katalog ve Levenshtein eşikleri aynı. Çelişki kanıtları korunuyor. Konsantrasyon bilgisi olmayan hiçbir sülfit kaydı doğrulanmış mevzuat eşiği üretmedi.

## Ürün bazında kazanım ve kayıp

| İyileşen ürün | Ek doğru içerik beyanı | Kanıt |
|---|---:|---|
| Yaşam Kakaolu Tam Buğday Unlu Bisküvi · IMG_7422 | +1 | Orijinal modda süt |
| Ülker Sütlü Kremalı Bisküvi · IMG_7423 | +6 | Üç modda gluten ve süt |
| Gof Gof Sütlü Çikolata Kaplamalı Gofret · IMG_7425 | +2 | İyileştirilmiş modda gluten ve süt |
| Fındıklı Sütlü Çikolata · IMG_7432 | +4 | Üç modda süt, Orijinal modda fındık |
| Dost Kurabiye Aromalı Muzlu Sütlü İçecek · IMG_7437 | +3 | Üç modda süt |
| Ayçiçek Yağlı Ton Balığı Konservesi · IMG_7441 | +3 | Üç modda balık |
| Chipotle Sos · IMG_7448 | +4 | Orijinal ve Gri Tonlama modlarında yumurta ve süt |
| Hazır Tavuk Çorbası · IMG_7449 | +4 | Üç modda gluten, Orijinal modda süt |

**Kötüleşen ürünler:** 0. Önceden doğru olan hiçbir referans sınıfı kaybolmadı. Kesin kanıtlar grup, üye, terim, sınıf ve OCR başlangıç konumuyla karşılaştırıldığında Faz 1’deki kanıtlar da korundu. Yeni kesin beyanlarda CSV’ye göre yanlış pozitif bulunmadı. CSV dışında kalan ifadelerde bu ölçümün kapsamı sınırlıdır.

## Doğrulama ve kalan sınırlar

| Önceki değerlendirme grubu | Exact doğru / yanlış aday / kaçan / yanlış kesin pozitif | Exact + Fuzzy doğru / yanlış aday / kaçan / yanlış kesin pozitif |
|---|---:|---:|
| 22 girdi, 24 beklenen terim | 10 / 0 / 14 / 0 | 19 / 1 / 5 / 0 |
| 8 girdi, 7 beklenen terim | 3 / 0 / 4 / 0 | 7 / 0 / 0 / 0 |

İki grupta metrikler Faz 1 ile aynı. Exact değerlendirmede fuzzy dalı geçici test akışında kapatıldı. `somun → somon` hâlâ Belirsiz aday. Temiz iOS Simulator derlemesi çıkış kodu 0 ile tamamlandı. Xcode genel Simulator hedefi için hedef metadata mesajı yazdı.

- Chipotle’ın İyileştirilmiş modunda `modifiye misir.` sonundaki OCR noktası listeyi kesiyor. Yumurta ve süt bu modda kesin sınıfa ulaşmadı. Faz 2, belirsiz noktaları genel olarak silmiyor.
- Bozuk veya kayıp bölüm başlıkları ve süt ürünü ile fiilin birleşmesi sonucu eksik kalan vakalar, sözcük sınırı ve bölüm kapsamı açısından ayrı incelenebilir. Negatif beyanın 0/6 sonucu bu çalışmada değişmedi.
- `IMG_7421`, `IMG_7425`, `IMG_7427`, `IMG_7444`, `IMG_7450` ve `IMG_7459` için CSV’de kısmi veya doğrulama gerektiren notlar var. `IMG_7433` için “kuruyemiş kabuğu” her modda puan dışı. Bazı sülfit miktarları bilinmiyor. “Belirtilmemiş” etiketi bir yokluk beyanı olarak puanlanmadı.

Bu sonuçlar 30 fotoğraftan oluşan geliştirme veri setinin sonuçlarıdır.
