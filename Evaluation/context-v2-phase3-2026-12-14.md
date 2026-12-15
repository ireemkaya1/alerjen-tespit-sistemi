# Context Analysis V2 · Faz 3

Aynı 30 JPEG ve üç görüntü moduyla iPhone 17 / iOS 27.2 Simulator üzerinde **90/90 deney** tamamlandı. Ham OCR, normalize OCR, görüntü meta verisi ve referanslar dört çalışmada da bire bir aynıydı. Kanıtların UTF-16 aralıkları kayıtlı OCR eşleşmeleriyle doğrulandı. [Deney kaydı](context-v2-phase3-2026-12-14.json) · [Hata dökümü](context-v2-phase3-error-audit-2026-12-14.json)

## Sonuçlar

| CSV referansına göre ölçüt | Başlangıç | Faz 1 | Faz 2 | Faz 3 |
|---|---:|---:|---:|---:|
| Terim yakalama | 498/585 (%85,1) | 504/585 (%86,2) | 508/585 (%86,8) | **508/585 (%86,8)** |
| Doğru bağlam | 120/585 (%20,5) | 238/585 (%40,7) | 265/585 (%45,3) | **271/585 (%46,3)** |
| Doğru contains | 65/165 | 65/165 | 92/165 | **92/165** |
| Doğru mayContain | 55/414 | 173/414 | 173/414 | **173/414** |
| Doğru negativeClaim | 0/6 | 0/6 | 0/6 | **6/6** |
| Yalnızca Belirsiz | 378 | 266 | 243 | **237** |
| Kanıt yok | 87 | 81 | 77 | **77** |
| Yanlış kesin pozitif | 0 | 0 | 0 | **0** |
| CSV referansına göre yanlış olumsuz beyan | 0 | 0 | 0 | **0** |
| contains / mayContain Precision | %100 | %100 | %100 | **%100** |
| contains / mayContain Recall | %20,7 | %41,1 | %45,8 | **%45,8** |
| contains / mayContain F1 | %34,3 | %58,3 | %62,8 | **%62,8** |
| Üç kesin sınıf birlikte Precision | %100 | %100 | %100 | **%100** |
| Üç kesin sınıf birlikte Recall | %20,5 | %40,7 | %45,3 | **%46,3** |
| Üç kesin sınıf birlikte F1 | %34,0 | %57,8 | %62,4 | **%63,3** |

Altı olumsuz kayıt **iki üründeki iki gerçek etiket beyanının** üçer modda ölçümüdür. Kazanım Basmati ve Biscotti’de üçer doğrulamadır. Doğru bağlam sayısı Orijinal modda 92’den 94’e, Gri Tonlama’da 95’ten 97’ye ve İyileştirilmiş modda 78’den 80’e çıktı.

Faz 2 ile bire bir kanıt karşılaştırmasında grup, üye, eşleşen terim, sınıf ve OCR aralığı temelinde kaybolan veya eklenen contains ve mayContain kanıtı **0**. Her iki fazın 90 deneyinde çelişki işaretlenen grup sayısı **0**. Sentetik karşıt beyan testleri contains + negativeClaim, mayContain + negativeClaim ve exact beyan + yaklaşık karşıt kanıt durumlarında iki tarafın korunduğunu doğruluyor. Yaklaşık kanıt Belirsiz kalıyor.

## Kök neden ve uygulama

| Ürün | Orijinal / Gri Tonlama / İyileştirilmiş OCR | Faz 2’deki engel |
|---|---|---|
| Basmati · IMG_7460 | `alarjen uyarsi:gluten icermez` / `narjen uyansi:gluten icermez` / `alarjen uyamsi:gluten icermez` | Başlık eşleşmeyince `linkedClaim` tam okunan alerjen adını çıkardıktan sonra kalan başlık sözcüklerini liste artığı sayıyordu. |
| Biscotti · IMG_7459 | `gluten free almond & apricot bisci` / `gluten free almond & apricot biscc` / `gluten free almond & apricot bisco` | `classify` yalnızca tek başına veya kısa bir ürün ön ekiyle kullanılan `gluten free` ifadesini kabul ediyordu. Gıda başlığındaki ek sözcükler eşitlik denetimini bozuyordu. |

- **AllergenDetector.swift.** Olumsuz yüklem listesine `bulunmaz` eklendi. Sınırlı bir kural, iki sözcüğün tanınabilir iskeleti ve iki nokta bulunduğunda başlığı olumsuz beyan denetiminin dışında tutuyor. Tam yüklem bilinen alerjen terimlerinden oluşan koordineli listeye bağlanıyor. Yarım fiil, soru ve koşullu yapı kesin olumsuz beyan üretmiyor.
- **AllergenDetector.swift.** Bağımsız `glutensiz`, `gluten free`, `free from gluten` ve sınırlı gıda başlığı yapıları değerlendiriliyor. Gıda başlığı desteği açık gıda adları veya koordineli gıda niteleyicileriyle sınırlı. Kesik başlık OCR metninde olduğu gibi kalıyor. Kanıt yalnız gluten ifadesine ait. Buğday, arpa ve diğer tahıl üyeleri için ayrı yokluk kanıtı üretilmiyor.
- **AllergenDetection.swift.** Üyeye ait olumsuz kanıt grup özeti olarak yükseltilmiyor. `Laktoz içermez` laktoz üyesinin etiketteki beyanı olarak kalıyor. Süt varlığıyla birlikte görülmesi tek başına çelişki oluşturmuyor. Laktozsuz süt, uygunluk iddiası ve başka ürünlerle saklama talimatı süt ya da gluten yokluğu üretmiyor.
- **Tests/AllergenDetectorTests.swift.** Yeni regresyonlar sentetik girdiler ve gerçek OCR kayıtlarından alınmış tekrar girdileri içeriyor. Üretim düzeltmesinden önce ilk yeni Basmati kontrolü başarısızdı. Son kaynaklarda bütün regresyonlar geçti. Olumsuz etiket beyanı kanıt olarak saklanıyor. Ürün güvenliğiyle ilgili bir sonuç hesaplanmıyor.

## Kalan 314 doğrudan veya ihtiyati bağlam hatası

73 doğrudan ve 241 ihtiyati beklenti, ilgili görüntü modu için OCR, kanıt ve manuel metin tekrarıyla incelendi. Her kayıt başına bir baskın neden atandı. Yan nedenler hata dökümünde yer alıyor. Örneğin bozuk bir liste öğesi karakter hatası olarak sayılırken, aynı listedeki doğru okunmuş öğelerin kapsam dışında kalması ikincil kapsam sorunu olarak işaretlendi.

| Baskın neden | contains | mayContain | Toplam |
|---|---:|---:|---:|
| OCR kaybı | 20 | 45 | 65 |
| OCR karakter hatası | 24 | 141 | 165 |
| İçerik listesi kapsamı | 17 | 0 | 17 |
| İhtiyati beyan kapsamı | 0 | 21 | 21 |
| Noktalama hatası | 3 | 27 | 30 |
| Katalog veya dil kapsamı eksikliği | 1 | 4 | 5 |
| Terim sınırı | 5 | 3 | 8 |
| Bilinçli güvenlik amaçlı belirsizlik | 3 | 0 | 3 |
| Eksik veya hatalı ground truth | 0 | 0 | 0 |
| **Toplam** | **73** | **241** | **314** |

Ground truth eksikliği veya doğrulama ihtiyacı 78 puanlanmış vakada ikincil etken. Bunlarda OCR veya kapsam sorunu ayrıca gözlemlenebildi. IMG_7433 için türü belirtilmeyen “kuruyemiş kabuğu” üç modda puan dışı tutuldu. IMG_7421, IMG_7425, IMG_7427, IMG_7444, IMG_7450 ve IMG_7459 kısmi veya doğrulama gerektiren CSV notları taşıyor. Biscotti’de `doksit` yazımı manuel etikette de korunmuş ve sülfit miktarı bilinmiyor.

**Sonraki fazın önceliği** tam ve açık ihtiyati yüklem bulunan listelerde kesin okunan öğelerin kapsamını bozuk komşu öğelerden bağımsız doğrulamak. IMG_7424, IMG_7449 İyileştirilmiş ve IMG_7454 Orijinal bunun tekrar girdileri. İhtiyati kapsam 21 vakada baskın, 170 vakada ikincil etken. Kaç beyanın kazanılabileceği ayrı deneyle ölçülmeli. Eksik yüklemler, bozuk terimlerin kendisi ve sınırları doğrulanamayan listeler Belirsiz kalmalı. Bu kurallar Faz 3’te uygulanmadı.

## Test ve derleme

| Önceki grup | Exact doğru / yanlış aday / kaçan / yanlış kesin pozitif | Exact + Fuzzy doğru / yanlış aday / kaçan / yanlış kesin pozitif |
|---|---:|---:|
| 22 girdi, 24 beklenen terim | 10 / 0 / 14 / 0 | 19 / 1 / 5 / 0 |
| 8 girdi, 7 beklenen terim | 3 / 0 / 4 / 0 | 7 / 0 / 0 / 0 |

Her iki grubun sonuçları Faz 2 ile aynı. Temiz iOS Simulator derlemesi çıkış kodu 0 ile tamamlandı. Xcode genel Simulator hedefi için hedef metadata mesajları yazdı. UI, OCR, Core Image, TextPrep, katalog, Levenshtein eşikleri, profil ve risk değerlendirme kodu değişmedi.

Sonuçlar 30 fotoğraflık geliştirme veri setine ve mevcut CSV referansına aittir. Önceki [başlangıç](full-baseline-2026-12-14.json), [Faz 1](context-v2-phase1-2026-12-14.json) ve [Faz 2](context-v2-phase2-2026-12-14.json) kayıtları korundu.
