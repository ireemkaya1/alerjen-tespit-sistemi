# Context Analysis V3 - Phase 2

Tarih: 21.12.2026
Referans sürüm: v0.3.0 (bb973f6)

## Geliştirme

- Açık Türkçe bulunur beyanlarının kontrollü sınıflandırılması.
- İngilizce may contain traces of beyanlarının tanınması.
- Belirsiz ve koşullu ifadeler için koruyucu kontroller.
- Mevcut katalog ve fuzzy matching kuralları korundu.

## Birleşik geliştirme değerlendirmesi

108 fotoğraf, 324 koşu, 97 geçici ürün grubu.

| Dataset | Önceki | Yeni |
|---|---:|---:|
| V1 | 354/570 | 354/570 |
| V2 | 165/408 | 169/408 |
| V3 | 141/273 | 141/273 |
| Toplam | 660/1251 | 664/1251 |

Contains: 220/420.
MayContain: 428/810 -> 432/810.
NegativeClaim: 12/21.

Dört yeni doğru bağlam, P075 ürününün iki farklı
çekimindeki balık ihtiyati beyanından elde edildi.
Doğru bağlam kaybı gözlenmedi.

## Web metin pilotu

30 ürün tekrar değerlendirildi.
14 üründe 44 puanlanabilir referans atomu kullanıldı.
Ham metin: 17/44 -> 18/44.
Kontrollü düzenlenmiş metin: 34/44 -> 35/44.
Üç puanlanamayan kesin tahmin değişmedi.

## Doğrulama ve sınırlılıklar

- Swift regresyon ve aday kontrol testleri geçti.
- iOS Simulator uygulama derlemesi başarılı.
- Önceden kaydedilmiş OCR metinleri tekrar kullanıldı.
- Yeni OCR çalıştırılmadı.
- Precision yeniden hesaplanmadı.
- Bağımsız holdout kullanılmadı.
- Makine öğrenmesi eğitimi yapılmadı.
