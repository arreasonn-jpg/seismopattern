import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Curated, peer-reviewed sources that explain the scientific limits and
/// interpretation of the quantities shown by SeismoPattern.
class ScientificLiteraturePanel extends StatelessWidget {
  const ScientificLiteraturePanel({super.key});

  static const _papers = <_LiteratureItem>[
    _LiteratureItem(
      title: 'Aftershock forecasts based on incomplete earthquake catalogues',
      authors: 'Hainzl et al. · 2024',
      journal: 'Geophysical Journal International',
      doi: '10.1093/gji/ggae006',
      url: 'https://doi.org/10.1093/gji/ggae006',
      finding:
          '2023 Güney Türkiye dizisi üzerinde ETASI yaklaşımı, ana şok sonrası katalog eksikliğini model parametreleriyle birlikte ele alıyor. İlk artçıların eksik gözlenmesi, kısa dönem oran ve büyüklük tahminlerini yanlılaştırabilir.',
      implication:
          'Artçı oranı yorumlanırken katalog tamlığı ve değişken b-değeri ayrıca raporlanmalı.',
    ),
    _LiteratureItem(
      title: 'A Normalized Distance Test for Co-Determining the Completeness Magnitude and b-Value of Earthquake Catalogs',
      authors: 'Lombardi · 2021',
      journal: 'Journal of Geophysical Research: Solid Earth',
      doi: '10.1029/2020JB021242',
      url: 'https://doi.org/10.1029/2020JB021242',
      finding:
          'Mc ve Gutenberg–Richter b-değeri birlikte değerlendirilmelidir. Mc tahminindeki hata b-değerinde ve dolayısıyla büyüklük dağılımı yorumunda sistematik sapma oluşturabilir.',
      implication:
          'SeismoPattern b-değerini Mc, örnek sayısı ve katalog kaynağından ayrı bir kesin gösterge gibi sunmamalı.',
    ),
    _LiteratureItem(
      title: 'Impact of magnitude uncertainties on seismic catalogue properties',
      authors: 'Leptokaropoulos et al. · 2018',
      journal: 'Geophysical Journal International',
      doi: '10.1093/gji/ggy023',
      url: 'https://doi.org/10.1093/gji/ggy023',
      finding:
          'Büyüklük ölçüm belirsizlikleri Mc ve b-değeri kestirimlerini bozabilir; bazı veri kümelerinde yalnızca daha yüksek bir eşik seçmek yanlılığı ortadan kaldırmaz.',
      implication:
          'Kataloglar arası büyüklük farkları ve ölçüm belirsizliği veri kalite katmanına dahil edilmeli.',
    ),
    _LiteratureItem(
      title: 'Statistics of Earthquake Activity: Models and Methods for Earthquake Predictability Studies',
      authors: 'Ogata · 2017',
      journal: 'Annual Review of Earth and Planetary Sciences',
      doi: '10.1146/annurev-earth-063016-015918',
      url: 'https://doi.org/10.1146/annurev-earth-063016-015918',
      finding:
          'Deprem etkinliği zaman, konum ve büyüklük uzayında stokastik nokta süreçleriyle modellenir. Öngörülebilirlik iddiaları uygun istatistiksel ölçütlerle sınanmalıdır.',
      implication:
          'Tekil deprem zamanı tahmini yerine olasılıksal oran/dağılım kestirimi ve geriye dönük + ileriye dönük test ayrımı korunmalı.',
    ),
    _LiteratureItem(
      title: 'Developing, Testing, and Communicating Earthquake Forecasts',
      authors: 'Mizrahi et al. · 2024',
      journal: 'Reviews of Geophysics',
      doi: '10.1029/2023RG000823',
      url: 'https://doi.org/10.1029/2023RG000823',
      finding:
          'Katalogların uzay ve zaman boyunca değişen algılama kapasitesi, tahmin modellerinin kalibrasyonunu ve performans karşılaştırmasını etkiler. Forecast değerlendirmesi açık deney tasarımı gerektirir.',
      implication:
          'Her skor deney kimliği, zaman penceresi, katalog sürümü ve doğrulama türüyle birlikte gösterilmeli.',
    ),
    _LiteratureItem(
      title: 'The GEM Global Active Faults Database',
      authors: 'Styron & Pagani · 2020',
      journal: 'Earthquake Spectra',
      doi: '10.1177/8755293020944182',
      url: 'https://doi.org/10.1177/8755293020944182',
      finding:
          'GEM küresel aktif fay derlemesi geometri, kinematik, kayma hızı ve kaynak referanslarını bir araya getirir; alanların mevcudiyeti ve kalitesi kaynak veri setine göre değişir.',
      implication:
          'Haritadaki çizgiler kaynak katalog geometrisi olarak etiketlenmeli; kesin yüzey izi veya tek başına tehlike sınırı olarak yorumlanmamalı.',
    ),
    _LiteratureItem(
      title: 'Capturing the Uncertainty of Seismicity Observations in Earthquake Rate Estimates: Implications for Probabilistic Seismic Hazard Analysis and the USGS National Seismic Hazard Model',
      authors: 'Michael & Llenos · 2026',
      journal: 'Bulletin of the Seismological Society of America',
      doi: '10.1785/0120240245',
      url: 'https://doi.org/10.1785/0120240245',
      finding:
          'Katalog dönemleri ve Mc değişimleri üzerinden deprem oranı belirsizliğini Monte Carlo yaklaşımıyla hesaplamak, tek bir nokta kestiriminden daha açıklayıcı olabilir.',
      implication:
          'Gelecek oran panellerinde katalog epochları, Mc ve oran güven aralıkları birlikte raporlanmalı.',
    ),
    _LiteratureItem(
      title: 'Unifying the Gutenberg–Richter Law with Probabilistic Catalog Completeness',
      authors: 'Li, Wang & Sornette · 2026',
      journal: 'Seismological Research Letters',
      doi: '10.1785/0220250289',
      url: 'https://doi.org/10.1785/0220250289',
      finding:
          'Keskin bir Mc eşiği yerine olasılıksal algılama geçişi, eşik altındaki kaçırılmış olayları ve eşik üstündeki eksik kayıtları daha gerçekçi temsil edebilir.',
      implication:
          'Gelecekte ikili tam/tam değil varsayımı yerine olasılıksal katalog algılama modeli değerlendirilmeli.',
    ),
    _LiteratureItem(
      title: 'Post Seismic Catalog Incompleteness and Aftershock Forecasting',
      authors: 'Lippiello et al. · 2019',
      journal: 'Geosciences',
      doi: '10.3390/geosciences9080355',
      url: 'https://doi.org/10.3390/geosciences9080355',
      finding:
          'Ana şok sonrası sinyal örtüşmesi ve veri işleme yükü küçük artçıların eksik kaydına yol açabilir; bu eksiklik Omori–Utsu ve ETAS kestirimlerini etkiler.',
      implication:
          'Omori–Utsu parametreleri için minimum olay sayısı, gözlem penceresi ve katalog eksikliği uyarıları görünür olmalı.',
    ),
  ];

  Future<void> _open(String url) async {
    await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.menu_book_outlined, color: theme.colorScheme.primary),
        title: Text(
          'Bilimsel literatür ve yöntem dayanakları',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${_papers.length} hakemli yayın · katalog tamlığı, b-değeri, artçılar ve fay geometrisi',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              'Bu kaynaklar modelin doğrulandığı anlamına gelmez. Yöntem seçimini, veri kalite uyarılarını ve sonuçların sınırlarını gerekçelendirmek için kullanılır.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final paper in _papers)
            ExpansionTile(
              title: Text(
                paper.title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text('${paper.authors} · ${paper.journal}'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(paper.finding),
                      const SizedBox(height: 8),
                      Text(
                        'SeismoPattern için anlamı: ${paper.implication}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('DOI: ${paper.doi}', style: theme.textTheme.labelSmall),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _open(paper.url),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Yayını aç'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LiteratureItem {
  final String title;
  final String authors;
  final String journal;
  final String doi;
  final String url;
  final String finding;
  final String implication;

  const _LiteratureItem({
    required this.title,
    required this.authors,
    required this.journal,
    required this.doi,
    required this.url,
    required this.finding,
    required this.implication,
  });
}
