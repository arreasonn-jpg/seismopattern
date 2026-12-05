# SeismoPattern: Deprem Bilimi Literatür Taraması

**Hazırlanma tarihi:** 5 Aralık 2026  
**Kapsam:** Katalog tamlığı, Gutenberg–Richter b-değeri, büyüklük belirsizliği, artçı dizileri, olasılıksal deprem tahminleri ve aktif fay veri tabanları.

Bu belge, SeismoPattern'in yöntem seçimini ve arayüzdeki bilimsel uyarıları desteklemek için seçilmiş hakemli yayınların kısa sentezidir. Dünya üzerindeki bütün dergi ve yayınların eksiksiz tarandığı iddiası değildir. Yayınların tam metinleri telif koşullarına uygun olarak yeniden yayımlanmaz; DOI bağlantıları üzerinden asıl kaynaklara gidilir.

## 1. Katalog tamlığı ve b-değeri

### Lombardi (2021), Journal of Geophysical Research: Solid Earth
**A Normalized Distance Test for Co-Determining the Completeness Magnitude and b-Value of Earthquake Catalogs**  
DOI: https://doi.org/10.1029/2020JB021242

- Katalog tamlık büyüklüğü (Mc) ve Gutenberg–Richter b-değeri birbirinden bağımsız yorumlanmamalıdır.
- Mc'nin hatalı belirlenmesi b-değerini ve b-değerindeki zamansal/mekânsal değişim iddialarını yanlılaştırabilir.
- Tek bir evrensel Mc kestirim yönteminin her katalog ve örneklem büyüklüğünde en iyi olduğu varsayılmamalıdır.

**SeismoPattern karşılığı:** Tarihsel özellik panelinde b-değerleri artık Mc, Mc üzerindeki olay sayısı ve b örnek kalitesiyle birlikte gösterilir. Gelecek model sürümlerinde Mc'nin zaman ve mekâna göre değişimi ayrıca sınanmalıdır.

### 2018, Geophysical Journal International
**Impact of magnitude uncertainties on seismic catalogue properties**  
DOI: https://doi.org/10.1093/gji/ggy023

- Büyüklük ölçüm belirsizlikleri katalog parametrelerini, özellikle Mc ve b-değeri kestirimlerini bozabilir.
- Bazı durumlarda yalnızca daha yüksek bir büyüklük eşiği seçmek bu yanlılığı ortadan kaldırmaz.
- ISC, USGS ve tarihsel katalogların büyüklük ölçekleri ve ölçüm süreçleri homojen kabul edilmemelidir.

**SeismoPattern karşılığı:** Kaynak ve katalog dönemi bilgisi sonuçla birlikte tutulmalı; farklı kaynaklardan gelen olayların büyüklükleri tek bir kusursuz ölçüm gibi değerlendirilmemelidir.

### Li, Wang & Sornette (2026), Seismological Research Letters
**Unifying the Gutenberg–Richter Law with Probabilistic Catalog Completeness**  
DOI: https://doi.org/10.1785/0220250289

- Keskin bir Mc eşiği yerine olasılıksal algılama fonksiyonu, küçük olayların kaçırılmasını ve eşik üstündeki bazı olayların da eksik kalabilmesini temsil edebilir.
- Bu yaklaşım katalog algılama sürecini daha gerçekçi bir istatistiksel bileşen olarak ele alır.

**SeismoPattern karşılığı:** Bu yöntem mevcut uygulama değildir. Olasılıksal tamlık modeli, veri ve test altyapısı hazırlandıktan sonra araştırma dalında değerlendirilecek bir geliştirmedir.

## 2. Artçı dizileri, Omori–Utsu ve ETAS

### Hainzl et al. (2024), Geophysical Journal International
**Aftershock forecasts based on incomplete earthquake catalogues: ETASI model application to the 2023 SE Türkiye earthquake sequence**  
DOI: https://doi.org/10.1093/gji/ggae006

- 6 Şubat 2023 Güney Türkiye dizisi üzerinde katalog eksikliği hesaba katılarak ETAS parametrelerinin kestirilebileceği gösterilir.
- Ana şoktan hemen sonra küçük artçıların bir bölümü sinyal örtüşmesi nedeniyle kayda girmeyebilir.
- Çalışmada değişken b-değerinin ertesi günün en büyük artçı büyüklüğü tahminini bozabildiği; bölgesel tarihsel b-değerinin bazı deneylerde daha iyi sonuç verdiği raporlanır.

**SeismoPattern karşılığı:** Omori–Utsu paneli bir artçı dizisi için kestirim sunarken olay sayısı, gözlem penceresi, minimum büyüklük ve katalog tamlığı görünür olmalıdır. Kısa dönem artçı oranı, ana şok öncesi büyük deprem tahminiyle karıştırılmamalıdır.

### Lippiello et al. (2019), Geosciences
**Post Seismic Catalog Incompleteness and Aftershock Forecasting**  
DOI: https://doi.org/10.3390/geosciences9080355

- Ana şok sonrası kayıt eksikliği, küçük artçıların sinyal örtüşmesi ve veri işleme kapasitesi gibi nedenlerle artabilir.
- Bu eksiklik Omori–Utsu ve ETAS gibi modellerin parametrelerini etkiler.
- Kısa dönem artçı tahmini ile yıllar/onyıllar ölçeğindeki uzun dönem tehlike değerlendirmesi farklı problemlerdir.

**SeismoPattern karşılığı:** Omori–Utsu sonuçları kendi gözlem penceresi ve olay eşiğiyle raporlanmalı; model çıktısı kesin olay tahmini olarak sunulmamalıdır.

## 3. Olasılıksal tahmin ve doğrulama

### Ogata (2017), Annual Review of Earth and Planetary Sciences
**Statistics of Earthquake Activity: Models and Methods for Earthquake Predictability Studies**  
DOI: https://doi.org/10.1146/annurev-earth-063016-015918

- Deprem etkinliği zaman, konum ve büyüklük uzayında stokastik nokta süreçleriyle modellenebilir.
- Öngörülebilirlik iddiaları, belirsizlikleri ve uygun istatistiksel ölçütleri içeren testlerle değerlendirilmelidir.
- Anormal görünen bir sinyalin büyük deprem öncülü olduğu sonucu yalnızca gözlemsel birliktelikten çıkarılamaz.

### Mizrahi et al. (2024), Reviews of Geophysics
**Developing, Testing, and Communicating Earthquake Forecasts: Current Practices and Future Directions**  
DOI: https://doi.org/10.1029/2023RG000823

- Katalog algılama kapasitesi bölgeye ve zamana göre değişebilir.
- Katalog tamlığı, büyüklük tanımı, doğrulama tasarımı ve sonuçların kamuya nasıl aktarıldığı tahmin değerlendirmesini doğrudan etkiler.
- Geçmiş veride başarılı görünen bir model, ileriye dönük ve bağımsız sınama olmadan operasyonel olarak güvenilir kabul edilmemelidir.

### Michael & Llenos (2026), Bulletin of the Seismological Society of America
**Capturing the Uncertainty of Seismicity Observations in Earthquake Rate Estimates: Implications for Probabilistic Seismic Hazard Analysis and the USGS National Seismic Hazard Model**  
DOI: https://doi.org/10.1785/0120240245

- Deprem oranı kestirimi, katalog dönemleri ve dönemsel Mc değişimleri dikkate alınarak Monte Carlo yaklaşımıyla bir dağılım olarak hesaplanabilir.
- b-değeri ve olay sayısındaki belirsizlik, tek bir oran sayısına indirgenmemelidir.

**SeismoPattern karşılığı:** Performans ve tehlike ekranları deney kimliği, katalog sürümü, doğrulama yöntemi ve belirsizlik ölçülerini ayırmalıdır. Prospective kayıtlar retrospective metriklerle birleştirilerek tek bir başarı yüzdesi oluşturulmamalıdır.

## 4. Fay geometrisi ve kaynak kalitesi

### Styron & Pagani (2020), Earthquake Spectra
**The GEM Global Active Faults Database**  
DOI: https://doi.org/10.1177/8755293020944182  
Veri deposu: https://github.com/GEMScienceTools/gem-global-active-faults

- GEM Global Active Faults Database küresel ölçekte farklı bölgesel kaynaklardan derlenmiş fay geometrileri ve mevcut olduğu ölçüde kinematik, kayma hızı ve referans bilgileri sağlar.
- Birleşik veritabanındaki alanların bulunabilirliği ve niteliği kaynak kataloglara göre değişir.
- Harita geometrisi, tek başına kesin bir yüzey kırığı veya deprem tehlike sınırı anlamına gelmez.

**SeismoPattern karşılığı:** data/faults/gem_active_faults.geojson içindeki kaynak çizgileri API üzerinden geometri ve katalog metadatasıyla sunulur. Haritada yalnızca seçilen bölgeye en yakın kaynak çizgileri, isteğe bağlı katman olarak gösterilir. Kaynak adı ve epistemik kalite alanı mümkün olduğunda korunur.

## 5. Uygulama ilkeleri

Bu literatür taramasından çıkan geliştirme ilkeleri:

1. **Mc ve b birlikte:** b-değerinin yanında Mc, Mc üzerindeki olay sayısı ve örnek kalitesi gösterilir.
2. **Katalog heterojenliği:** Kaynak, referans tarihi, büyüklük eşiği ve veri penceresi saklanır.
3. **Belirsizlik görünür olmalı:** Eksik veri sıfıra çevrilmez; kestirim belirsizliği ile gözlem eksikliği birbirine karıştırılmaz.
4. **Artçı tahmini ayrı tutulmalı:** Omori–Utsu/ETAS çıktısı, ana şok öncesi deprem tahmini değildir.
5. **Fay geometrisinin kökeni:** Her çizgi kaynak katalog geometrisidir; kesin veya eksiksiz fay izi olarak sunulmaz.
6. **Retrospective ≠ prospective:** Geriye dönük AUC veya kalibrasyon sonucu, ileriye dönük performans kanıtı değildir.
7. **Araştırma iddiası ölçülü olmalı:** Literatürdeki bir bulgu, SeismoPattern modelinin aynı etkiyi doğruladığını göstermez. Uygulama iddiası için ayrıca bağımsız deney gerekir.

## 6. Mevcut sınırlar ve sonraki araştırma işleri

- Mevcut tarihsel panel katalogdan türetilen özellik pencerelerini gösterir; ham olay-zaman serisi değildir.
- Mevcut b-değeri alanları için her sorguda bootstrap güven aralığı üretilmiyorsa, arayüzde güven aralığı varmış gibi gösterilmemelidir.
- GEM geometri çizgilerinin doğruluğu ve güncelliği ilgili kaynak kataloğun kapsamına bağlıdır.
- 2026 tarihli olasılıksal tamlık ve oran belirsizliği yaklaşımları literatür dayanağıdır; SeismoPattern'e entegre edilmiş veya doğrulanmış yöntemler değildir.
- Operasyonel tahmin iddiaları için zaman-kilitli prospective skor arşivi, uygun baseline modeller, kalibrasyon ve bağımsız değerlendirme gerekir.
