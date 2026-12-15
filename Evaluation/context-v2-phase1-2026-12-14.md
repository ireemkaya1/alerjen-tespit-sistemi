# Context Analysis V2 · Faz 1

Aynı 30 etiketli JPEG ve üç görüntü modu ile **90/90** koşu tamamlandı. Yeni [deney kaydı](context-v2-phase1-2026-12-14.json) ve önceki [başlangıç kaydı](full-baseline-2026-12-14.json) ayrı dosyalardır. Her koşuda ham ve normalize OCR metni öncekiyle bire bir eşleşti. Ölçüm iPhone 17 / iOS 27.2 Simulator üzerinde uygulamanın Vision, Core Image, TextPrep ve katalog akışıyla yapıldı.

## Sonuçlar

| CSV referansına göre ölçüt | Başlangıç | V2 Faz 1 |
|---|---:|---:|
| Terim yakalama | 498/585 (%85,1) | 504/585 (%86,2) |
| Doğru bağlam | 120/585 (%20,5) | 238/585 (%40,7) |
| Doğru `mayContain` | 55/414 (%13,3) | 173/414 (%41,8) |
| İhtiyati beyanda yalnızca Belirsiz | 300 | 188 |
| İhtiyati beyanda kanıt yok | 59 | 53 |
| Doğru `contains` | 65/165 | 65/165 |
| Doğru `negativeClaim` | 0/6 | 0/6 |
| Tüm beklentilerde yalnızca Belirsiz | 378 | 266 |
| Tüm beklentilerde kanıt yok | 87 | 81 |
| Yanlış kesin pozitif | 0 | 0 |
| Referans dışı belirsiz aday | 8 | 8 |
| `contains` / `mayContain` Precision | %100 | %100 |
| `contains` / `mayContain` Recall | %20,7 | %41,1 |
| `contains` / `mayContain` F1 | %34,3 | %58,3 |

118 ek doğru bağlamın tamamı ihtiyati beyan. 115 beyan Belirsiz’den doğru sınıfa, üçü kanıtsızdan doğru sınıfa geçti. Üç kanıtsız beyan da Belirsiz kanıt kazandı. Önceden doğru olan hiçbir CSV beyanı sınıf kaybetmedi. Chipotle sosun 18/18 ve Ranch sosun 15/15 aynı hat uyarısı doğru sınıfa geçti.

| Görüntü modu | Başlangıç doğru bağlam | V2 doğru bağlam | V2 Belirsiz | V2 kanıt yok |
|---|---:|---:|---:|---:|
| Orijinal | 38/195 | 81/195 | 92 | 22 |
| Gri Tonlama | 45/195 | 87/195 | 71 | 37 |
| İyileştirilmiş | 37/195 | 70/195 | 103 | 22 |

## Kök neden ve değişiklikler

- Önceki yüklem listesi yalnızca klasik içerik fiillerini tanıyordu. Aynı hat/tesis cümlesinde `iceren` bir sıfat-fiil ve `uretilmistir` mevcut listede yoktu. Tam `iceren urunlerle ayni hatta/tesiste uretilmistir` dizisi artık ihtiyati beyan yüklemi. Liste başı ve cümle sonu denetleniyor. Saklama cümlesi, eksik yüklem, başka ürüne açık atıf ve soru kesin sınıf üretmiyor.
- Liste denetimi eşleşen terimleri çıkardıktan sonra kalan sözcüklere bakıyordu. `sut urunu` veya `soya urunu` gibi adlarda tanınan kökün ardından kalan `urunu` tüm beyanı reddettiriyordu. İhtiyati beyan içinde, tanınan terime bitişik sınırlı ürün/türev ek ifadeleri liste doğrulamasına dahil edildi.
- Önceki satır köprüsü çoğunlukla iki tarafta exact terim ve bağlayıcı istiyordu. Şimdi terimin ortasındaki satır sonu, açık miktar ön eki ve takip eden yüklem, ya da bölünmüş tam üretim kalıbı da kapsam içinde kalabiliyor. Boş satır, cümle sınırı ve farklı dil bölüm başlığı kapsamı kesiyor. Kaynak OCR ve eşleşme aralıkları saklanıyor.
- Nokta veya virgül olmadan bir içerik yüklemini izleyen `eser/iz miktarda` yeni ihtiyati kapsam başlatıyor. Sonraki yüklemin eksikliği önceki tam beyanı silmiyor. Eksik ihtiyati ifade kendi başına kesin sınıf üretmiyor.
- Başlangıçta Belirsiz kalan 300 ihtiyati referansın 238’inin OCR metninde bir yerde tam `icerebilir` vardı. 33’ünde bu sözcük yoktu ve hat/tesis işareti vardı. 29’unda ikisi de yoktu. Bu sayılar belge düzeyinde işaretlerdir. Tek bir OCR içinde başka beyanların bulunabilmesi nedeniyle her hataya ayrı bir kök neden kanıtlamazlar.
- Üretim değişikliği `AllergenDetector.swift` içinde. Mevcut kanıt modeli, çelişki işareti ve fuzzy belirsizliği kullanılıyor. OCR, TextPrep, bilgi tabanı, Levenshtein eşikleri ve UI kaynakları aynı.

## Regresyon ve veri sınırları

İlk yeni regresyon üretim düzeltmesinden önce `sut urunu ve soya urunu` listesinde başarısız görüldü. Son durumda tüm eski ve yeni testler geçti. Yeni testler tam ve eksik beyanı, noktalama kaybını, çok satırlı listeyi, İngilizce başlığını, boş paragrafı, saklama ve pişirme metnini, tesis uyarısında fuzzy belirsizliğini ve karşıt kanıtı kapsıyor. Temiz iOS Simulator derlemesi başarılı.

| Önceki grup | Exact doğru / yanlış aday / kaçan / yanlış kesin pozitif | Exact + Fuzzy doğru / yanlış aday / kaçan / yanlış kesin pozitif |
|---|---:|---:|
| 22 girdi, 24 beklenen terim | 10 / 0 / 14 / 0 | 19 / 1 / 5 / 0 |
| 8 girdi, 7 beklenen terim | 3 / 0 / 4 / 0 | 7 / 0 / 0 / 0 |

İki grup aynı girdilerle tekrar çalıştırıldı. Exact ölçümde fuzzy dalı yalnızca değerlendirmeye akıtılan geçici Swift kopyasında kapatıldı. Tablodaki değerler önceki çalışmayla aynı. `somun → somon` belirsiz aday olarak sürüyor.

Bu 30 fotoğraf **geliştirme veri setidir**. Sonuçlar bağımsız test performansı olarak yorumlanamaz. CSV’de `IMG_7421`, `IMG_7425`, `IMG_7427`, `IMG_7444`, `IMG_7450` ve `IMG_7459` için kısmi veya doğrulama gerektiren referans notları var. `IMG_7433` kaydında türü belirsiz “kuruyemiş kabuğu” üç modda puan dışı. Bazı sülfit miktarları bilinmiyor. CSV’deki “Belirtilmemiş” yokluk beyanı sayılmadı.
