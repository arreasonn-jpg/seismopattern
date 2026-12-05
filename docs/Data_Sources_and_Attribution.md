# Veri Kaynakları ve Atıf

**Güncelleme:** 5 Aralık 2026

Bu belge, uygulamada kullanılan katalogların, fay geometrilerinin ve harita altlığının kökenini açıklar. Bir veri kaynağının mevcut olması, her bölgede aynı çözünürlükte veya aynı kalite düzeyinde olduğu anlamına gelmez.

## USGS ComCat

- Kullanım: Ham olay kataloğu ve koordinat-zaman filtreli sismisite grafikleri.
- Servis: https://earthquake.usgs.gov/fdsnws/event/1/
- API: /api/catalog
- Uygulama, kaynak alanını USGS ComCat FDSN Event API olarak döndürür.
- Olay zamanı, büyüklük, büyüklük türü, koordinat, derinlik ve yer tanımı mevcutsa saklanır.
- Sorgu parametreleri ve zaman penceresi yanıtta korunur.

USGS kataloğundaki olay kayıtları gözlemdir. Bunlar SeismoPattern modelinin tahmini veya doğrulanmış bir öncü değildir. Katalog eşiği olan min_mag, katalog tamlık büyüklüğü Mc ile eş anlamlı değildir.

## ISC

- Kullanım: Model feature pipeline içindeki birincil katalog kaynaklarından biri.
- Servis: https://www.isc.ac.uk/iscbulletin/
- ISC ve USGS kayıtları aynı olayı farklı kimlik, zaman, büyüklük veya konumla temsil edebilir. Birleştirme ve duplikat giderme süreci veri kaynağı metadatasıyla birlikte değerlendirilmelidir.

## GEM Global Active Faults Database

- Makale: Styron, R. & Pagani, M. (2020), *The GEM Global Active Faults Database*, Seismological Research Letters.
- DOI: https://doi.org/10.1177/8755293020944182
- Veri deposu: https://github.com/GEMScienceTools/gem-global-active-faults
- Lisans: CC BY-SA 4.0 (atıf ve aynı lisansla paylaşım koşullarına uyulmalıdır).
- Yerel dosya: data/faults/gem_active_faults.geojson
- API: /api/faults

GEM veri tabanı farklı bölgesel kataloglardan derlenmiştir. Fay geometrisi, kinematik tür, kayma hızı ve kalite alanlarının bulunabilirliği kaynak veriye göre değişir. Bazı değerler üçlü aralık metni olarak saklanır. Uygulama ham değeri korur ve harita için yalnızca kaynak çizgisinin geometrisini kullanır. Haritadaki çizgiler kesin yüzey kırığı, güncel aktivite ölçümü veya tehlike sınırı olarak yorumlanmamalıdır.

## Harita altlığı: CARTO ve OpenStreetMap

- Açık tema: CARTO Voyager raster tiles.
- Koyu tema: CARTO Dark Matter raster tiles.
- Harita verisi ve coğrafi taban için OpenStreetMap katkıcılarına atıf yapılmalıdır.
- CARTO ve OpenStreetMap atfı harita üzerinde görünür olmalıdır.

Harita altlığı yalnızca görsel coğrafi bağlam sağlar; sismik risk katmanlarının veri kaynağı değildir.

## Kaynak gösterimi için uygulama kuralları

1. API yanıtlarında veri kaynağı ve sorgu penceresi mümkün olduğunca korunur.
2. Eksik metadata sıfır veya varsayılan bir kalite değeriyle doldurulmaz.
3. Fay geometrileri, katalog adı ve epistemik kalite alanı varsa bunlarla birlikte sunulur.
4. Ham olay kataloğu ile model feature çıktısı birbirinden ayrı tutulur.
5. Veri lisansı, atıf ve türev veri koşulları dağıtım paketinde korunur.
