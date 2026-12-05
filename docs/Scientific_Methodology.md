# SeismoPattern — Bilimsel Metodoloji

**Versiyon:** SeismoPattern v2  
**Son güncelleme:** Temmuz 2026

---

## 1. Amaç

SeismoPattern'in amacı, büyük depremlerden önce gözlenebilen
istatistiksel sismik örüntüleri tespit etmek ve bunları
segment ölçekli olasılıksal risk izlemesine dönüştürmektir.

Ana soru şudur:

Belirli segmentlerde, büyük depremlerden önce küçük ve orta büyüklükteki
depremlerin dağılımında tekrarlayan örüntüler var mı?

---

## 2. Genel yaklaşım

Sistem dört ana katmanda çalışır:

1. Tarihsel örüntü çıkarımı
2. Kısa vadeli sismik anomali modelleme
3. Uzun vadeli segment tehlikesi modelleme
4. Birleşik operasyonel risk ve horizon hazard üretimi

---

## 3. Veri kaynakları

### 3.1 GCMT

- 1976-2025
- 69944 olay
- tarihsel büyük deprem öncü pencereleri ve eğitim seti için kullanılır

### 3.2 ISC + USGS

- canlı / yakın gerçek zamanlı bölgesel sismisite
- ISC birincil kaynak
- USGS yedek / tamamlayıcı kaynak

### 3.3 GEM fay verisi

- 16195 aktif fay segmenti
- segment yakınlığı ve yapısal bağlam için kullanılır

### 3.4 MIDAS GPS

- 20168 istasyon
- yatay hız ve yaklaşık strain bilgisi üretir

---

## 4. Ön işleme

### 4.1 Declustering

Ham katalog artçılardan arındırılır.
Kullanılan yöntem: Gardner-Knopoff 1974

- ham katalog: 69944
- declustered katalog: 40729

### 4.2 Bölgesel normalizasyon

Farklı bölgelerin doğal arka plan sismisitesi farklı olduğu için
ham feature'lar z-skoru ve bağlamsal normalizasyon ile desteklenir.

---

## 5. Feature engineering

Model 3 yıllık pencere üzerinde çalışır:

- 0-1 yıl
- 1-2 yıl
- 2-3 yıl

Feature grupları:
- olay sayısı ve trend
- quiescence / aktivasyon metrikleri
- büyüklük istatistikleri
- b-değeri
- derinlik istatistikleri
- mekânsal odak ve göç
- normalize z-skor feature'ları

Toplam standard feature sayısı: 34 (debiased sürümde magnitude ağırlıklı feature'lar çıkarılır)

Debiased sürümde magnitude ağırlıklı 4 feature çıkarılır.

---

## 6. İki aşamalı model mimarisi

### 6.1 Aşama 1: tip sınıflandırması

Kural tabanlı ön sınıflandırma yapılır:

- TIP_A: aktivasyon örüntüsü
- TIP_B: sessizlik örüntüsü
- TIP_C: belirsiz örüntü

### 6.2 Aşama 2: tip bazlı risk modeli

Her tip için ayrı XGBoost modeli eğitilir.

Birleşik skor:
- yüzde 70 birincil tip modeli
- yüzde 30 ensemble katkısı

---

## 7. Kalibrasyon

Ham model olasılıkları isotonic regression ile kalibre edilir.

Ana ölçüler:
- ECE: 0.0181
- Brier Score: 0.1791

Bu, çıktıların operasyonel yorumlanabilirliğini artırır.

---

## 8. Debiased model yaklaşımı

Magnitude feature'larının bölgesel katalog imzası taşıdığı görülmüştür.
Bu nedenle ayrı bir debiased model geliştirilmiştir.

Çıkarılan feature'lar:
- w3_max_mw
- w1_max_mw
- w3_mean_mw
- w1_mean_mw

Sonuç:
- standard model benchmark AUC: 0.42
- debiased model benchmark AUC: 0.92

Bu nedenle kısa vadeli operasyonel anomali katmanında
debiased model önceliklidir.

---

## 9. Dual Risk Framework

### 9.1 Long-Term risk

Uzun vadeli segment riski şu bileşenlerden oluşur:
- slip deficit
- coupling
- recurrence phase
- unruptured segment ratio
- fay yakınlığı / karmaşıklığı
- GPS hız ve strain bilgisi

### 9.2 Short-Term risk

Kısa vadeli anomali riski:
- debiased model skoru
- quality penalty
- tectonic penalty

### 9.3 Combined risk

Operasyonel risk:
- LT + ST birleşimi
- gerektiğinde CFF boost
- gerektiğinde NLP boost

### 9.4 Hazard horizons

Üretilen horizon'lar:
- 30 gün
- 90 gün
- 1 yıl
- 5 yıl

---

## 10. Açıklanabilirlik

Sistem şu yorumlanabilirlik araçlarını kullanır:
- SHAP importance
- counterfactual analiz
- kalite düzeltilmiş risk ayrımı

Magnitude feature baskınlığı bu analizlerle tespit edilmiştir.

---

## 11. Prospective kayıt mantığı

15 Temmuz 2026 itibarıyla haftalık tahminler immutable şekilde kaydedilmektedir.

Her run için:
- archive JSON
- SHA-256 hash
- run hash chain
- SQLite trigger koruması

oluşturulur.

Bu yapı hindsight eleştirisini azaltmayı hedefler.

---

## 12. Bilimsel konum

SeismoPattern:
- deterministik deprem tahmini değildir
- fizik + veri hibrit risk izleme sistemidir
- olasılıksal segment izleme yaklaşımıdır
- prospective doğrulama ile değerlendirilecek araştırma yazılımıdır


## Fraktal boyut feature (fractal_dim_36m)

### Motivasyon
Büyük depremler öncesindeki episentral bölgede sismisitenin mekânsal
kümelenmesinde değişim olup olmadığı araştırılabilir. Box-counting fraktal
boyutu, katalog konumlarının çok ölçekli mekânsal dağılımını özetleyen
tamamlayıcı bir özelliktir. Tek başına fiziksel öncü veya deprem göstergesi
olarak yorumlanmaz.

### Hesaplama
- Son 36 aylık penceredeki olayların enlem/boylam konumları kullanılır.
- 2×2, 4×4, 8×8 ve 16×16 kutu ızgaraları uygulanır.
- Dolu kutu sayısının logaritması ile kutu ölçeğinin logaritması arasındaki
  eğim kestirilir.
- İdeal düzlemsel dağılım için teorik üst sınır 2'dir; seyrek örneklem ve
  katalog sınırları kestirimi etkiler.

### Veri gereksinimleri ve deneysel kayıt
- Mevcut deneyde 36 aylık pencerede en az 8 olay aranmıştır.
- REAL NaN oranı: 0.52; CTRL NaN oranı: 0.57.
- REAL medyanı: 0.638; CTRL medyanı: 0.598.
- Mann–Whitney p-değeri: 0.00356.
- Model etkisi: PR-AUC +0.0013; F1@0.30 +0.0081.

### Yorum ve sınırlar
İstatistiksel fark, modelin pratik tahmin gücüne anlamlı katkı yaptığı
anlamına gelmez. PR-AUC katkısının küçük olması nedeniyle feature,
bağımsız ve zamansal doğrulama yapılmadan güçlü bir öncü olarak
sunulmamalıdır. Katalog yoğunluğu, konum belirsizliği, örnek sayısı ve
kutu ölçeklerinin seçimi sonuçları etkileyebilir.

---

## 13. Katalog tamlığı ve ham olay verisi

Gutenberg–Richter b-değeri, katalog tamlık büyüklüğü Mc ve Mc üzerindeki
örnek sayısı birlikte yorumlanmalıdır. Mc'nin hatalı kestirimi b-değerini
yanlılaştırabilir; büyüklük ölçüm belirsizliği bu sorunu daha da artırabilir.
Bu nedenle tarihsel analiz arayüzü backend tarafından döndürülen Mc,
Mc üzerindeki olay sayısı ve b örnek kalitesini ayrı alanlar olarak gösterir.

Analiz ekranındaki ham katalog grafikleri, koordinat ve zaman penceresi
sorgusuyla USGS ComCat FDSN Event API'den alınan gözlenmiş olay kayıtlarına
dayanır. Bu kayıtlar model feature'ları veya tahmin değildir. Sorgudaki
minimum büyüklük eşiği Mc ile aynı değildir. Algılama kapasitesi ve katalog
eksikliği düzeltilmeden ham olay oranı doğrudan tehlike veya deprem
olasılığı olarak yorumlanamaz.

Ayrıntılı seçilmiş hakemli yayın sentezi için:
docs/Scientific_Literature_Review.md
