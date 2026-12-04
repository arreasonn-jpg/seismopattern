# SeismoPattern — Teknik Devir Raporu v6.1

**Tarih:** 29 Temmuz 2026
**Versiyon:** SeismoPattern v4.6 (production canli)
**Son commit:** 95dc596 → main branch, GitLab push edilmis
**Live URL:** https://seismopattern.onrender.com

> **Arşiv notu:** Bu rapor, proje **GitHub** deposuna
> (`arreasonn-jpg/seismopattern`) taşınmadan önceki GitLab dönemine aittir.
> Commit/şube bilgileri ve geliştirme talimatları tarihseldir; güncel kaynak için
> `README.md` ve GitHub `main` dalı esas alınmalıdır. Bu dosya arşiv amaçlıdır.

---

## 0. YENI SOHBETTE ILK ADIM

Yeni sohbete basladiginda Claude'a bu raporu ver ve sunu soyle:

> "Bu raporda SeismoPattern projesinin tum teknik detaylari var. Kaldigimiz yerden devam edecegiz. Yapilacaklar listesinde siradaki is ile baslayalim."

---

## 1. v6.0 → v6.1 Sohbetinde Eklenen Yenilikler

### A. Zone Karsilastirma Ekrani (yeni)
- Dosya: mobile_app/lib/screens/zone_compare_screen.dart
- Giris noktalari:
  - Zones sekmesi > "Karsilastir" butonu
  - Home ekrani > "En Riskli Iki Bolge Karsilastirmasi" karti
- Ozellikler:
  - Iki zone dropdown, swap butonu
  - 7 metrik bolumu yan yana
  - Delta ozet karti (hangisi daha riskli, kac puan fark)
  - Zone A mavi, Zone B turuncu accent, A/B tag'ler
  - 4 hizli preset chip
  - Karanlik tema
- Backend: Mevcut /api/dual_risk kullanir, yeni endpoint yok
- Cache: parallel Future.wait ile iki zone

### B. Home Mini Karsilastirma Widget (yeni)
- Dosya: home_screen.dart icinde _TopCompareCard
- Konum: _CriticalZones altinda
- En riskli 2 zone otomatik (riskSortKey)
- Swap ikonu + fark yuzdesi
- Tiklama → ZoneCompareScreen acilir, initialZoneA set edilir

### C. Omori Analyze Entegrasyonu (yeni)
- Dosya: analyze_screen.dart icinde _buildOmoriSection
- Ana sok tarihi picker (Material showDatePicker)
- Tarih secilince OmoriPanel render edilir
- Tarih temizleme butonu

### D. SHAP Panel (yeni)
- Dosya: widgets/shap_panel.dart
- Top 10 feature bar chart
- Deep purple progress bar'lar
- Backend: /api/shap (GET)
- Dosya yolu: output/shap_analysis/shap_importance.csv

### E. Debiased Panel (yeni)
- Dosya: widgets/debiased_panel.dart
- Level badge + skor + progress bar
- mainScore parametresi verilirse Karsilastirma kutusu render edilir
- Ana skor (mavi) vs Debiased (mor)
- Backend: /api/debiased_predict?lat=&lon= (GET)
- analyze ekraninda _result['mean'] mainScore olarak geciliyor

### F. Legacy Endpoint Fixleri (backend)
- /api/shap: Dosya deploy'a dahil edildi (.gitignore guncellendi)
- /api/debiased_predict: debiased_features.json force add
- _DEBIASED_ERROR global degiskeni eklendi
- /api/historical: Bug yoktu, parametre eksikliginden 400

### G. api_service.dart Yeni Metotlar
- fetchShap()
- fetchDebiased(lat, lon)

---

## 2. Guncellenmis Dosya Listesi

Yeni:
- mobile_app/lib/screens/zone_compare_screen.dart
- mobile_app/lib/widgets/shap_panel.dart
- mobile_app/lib/widgets/debiased_panel.dart

Guncellenen:
- mobile_app/lib/screens/home_screen.dart
- mobile_app/lib/screens/zones_screen.dart
- mobile_app/lib/screens/analyze_screen.dart
- mobile_app/lib/services/api_service.dart
- app.py
- .gitignore
- output/counterfactual/debiased_features.json (force add)
- output/shap_analysis/shap_importance.csv (force add)
- output/shap_analysis/analysis_report.json (force add)

---

## 3. Commit Sirasi (v6.0 sonrasi)

575f9eb  Add zone comparison screen
6b207ec  Fix zone compare extractors
3f629f4  Zone Compare v2: delta summary, presets, A/B colors
fb65d4b  Add Omori section to Analyze
40690d0  Fix debiased_predict and shap endpoints
3022ddc  Add top-2 zone comparison card to home
efd24bc  Add SHAP and Debiased panels to Analyze
95dc596  Pass main score to Debiased panel

---

## 4. Kritik PowerShell Ipuclari (v6.0'a Eklenenler)

### 1. Dart named parameter tuzagi
fetchDualRisk gibi metotlar named parameter bekler. Positional gecilirse error.
Duzeltme: ApiService().fetchDualRisk(lat: x, lon: y)

### 2. State class icine metod ekleme tuzagi
Python patch script'i State class'inin son } karakterinden once eklemeli.
_HistoryChips gibi baska class'lar varsa marker ayarla.
Yanlis konumdaysa "undefined_method" hatasi.

### 3. .gitignore allow list tuzagi
Parent klasor ignore edilmisse istisnalar yetersiz olabilir.
Cozum: git add -f ile force add

### 4. Docker .dockerignore
Sadece .png'leri filtreliyor. Ama git'te olmayan dosya Docker image'ina girmez.

### 5. Get-Content Turkce karakter tuzagi
Gercek dosya icerigi icin Python heredoc + read_text(encoding="utf-8") kullan.

---

## 5. Guncellenmis Yapilacaklar Listesi

### Yuksek Oncelik
1. Zone Detail'e SHAP + Debiased entegrasyonu (~20 dk)

### Orta Oncelik
2. Zone Compare v3: PDF Export (~1 saat)
3. Legacy endpoint iyilestirmeleri

### Dusuk Oncelik
4. APK Build (Metaspace)
5. Favori Zones
6. Harita katmanlari
7. Zone arama iyilestirme

### Uzun Vadeli
8. Omori → ETAS Modeli
9. CSEP Testleri
10. Makale Taslagi

---

## 6. Test Suite (v6.1 sonrasi)

Toplam: 44 test, hepsi PASS

tests/
- test_omori_utsu.py (25 test)
- test_api_omori.py (7 test)
- test_*.py (12 eski test)

Not: Zone Compare, SHAP, Debiased Flutter widget'lari icin unit test yazilmadi.

---

## 7. Performans (Guncel)

Endpoint | Cold | Warm
uncertainty | 1.21 sn | 0.05 sn
dual_risk | 60 sn | 0.09 sn
omori | 13.8 sn | 0.0 sn
shap | ~0.1 sn | -
debiased_predict | 1-3 sn | -
pdf | 80-120 sn | 5 sn

---

## 8. Bilinen Buglar

### CALIBRATED feature mismatch
/api/historical cagrisinda CALIBRATED alaninda:
"Feature names unseen at fit time..."
Ana sonuc TIP_A/B/C uzerinden hesaplandigi icin critical degil.

### Harita etiketleri
Zone marker'larinda Unknown fay isimleri.

### PowerShell Set-Content BOM
Hala mevcut. [System.IO.File]::WriteAllText kullan.

---

## 9. Hizli Komutlar (Degismedi)

cd C:\\SeismoPattern
.\\ven\\Scripts\\Activate.ps1
python app.py

cd C:\\SeismoPattern\\mobile_app
flutter build web --release

cd C:\\SeismoPattern
git add .
git commit -m "mesaj"
git push origin main

python -m pytest -q

---

## 10. v6.1 Sonrasi Onemli Notlar

1. Zone Compare uc yerden acilir: Zones butonu, Home karti.
2. Analyze ekraninda 3 ExpansionTile: Omori, Debiased, SHAP. Hepsi lazy load.
3. Debiased mainScore = _result['mean'] = bootstrap uncertainty ortalamasi.
4. SHAP dosyasi git'te, 791 byte. Retrain sonrasi guncellemmeli.
5. Debiased model git'te 1.5 MB. Bolge imzasi azaltilmis.
6. GitLab origin, GitHub askida. Deploz zinciri: git push origin main → GitLab → Render.

---

Bu rapor v6.1 tam icerigidir. Yeni sohbete kopyala, sohbet tam bilgi ile baslasin.
