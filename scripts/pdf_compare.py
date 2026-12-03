
"""
SeismoPattern - Zone Compare PDF Reporter

Iki zone icin yan yana karsilastirmali PDF rapor.
Senkron uretim, disk cache.
"""

from pathlib import Path
import re as _re

from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.platypus import (SimpleDocTemplate, Paragraph, Table, TableStyle,
    Spacer)

COLORS = {
    "KRITIK": colors.HexColor("#D80000"),
    "YUKSEK": colors.HexColor("#F28711"),
    "ORTA":   colors.HexColor("#F2C611"),
    "DIKKAT": colors.HexColor("#ADC711"),
    "DUSUK":  colors.HexColor("#2CB673"),
}

ZONE_A_COLOR = colors.HexColor("#4A90E2")
ZONE_B_COLOR = colors.HexColor("#F5A623")


def _level_color(level):
    return COLORS.get((level or "").upper(), colors.grey)


def _pct(x):
    if x is None:
        return "-"
    try:
        return f"{float(x) * 100:.1f}%"
    except Exception:
        return str(x)


def _safe(d, *keys, default=None):
    cur = d
    for k in keys:
        if not isinstance(cur, dict):
            return default
        cur = cur.get(k)
    return cur if cur is not None else default


def _get_styles():
    styles = getSampleStyleSheet()
    styles.add(ParagraphStyle(name="Ztitle", parent=styles["Title"],
        fontName="Helvetica-Bold", fontSize=16, spaceAfter=6,
        textColor=colors.HexColor("#1A1A2E")))
    styles.add(ParagraphStyle(name="ZSection", parent=styles["Heading2"],
        fontName="Helvetica-Bold", fontSize=11, spaceBefore=8, spaceAfter=4,
        textColor=colors.HexColor("#1A1A2E")))
    styles.add(ParagraphStyle(name="ZText", parent=styles["Normal"],
        fontName="Helvetica", fontSize=9, leading=12))
    return styles


def _zone_header_cell(data, accent):
    styles = _get_styles()
    combined = _safe(data, "dual_risk", "combined", default={}) or {}
    score = combined.get("score")
    level = (combined.get("level") or "-").upper()

    zone_name = _safe(data, "zone", "name", default=f"{data.get('lat')}, {data.get('lon')}")

    html = (
        f'<font color="#FFFFFF"><b>{zone_name}</b></font><br/>'
        f'<font color="#FFFFFF" size="8">{level} | {_pct(score)}</font>'
    )
    return Paragraph(html, styles["ZText"])


def _extract_metrics(data):
    dr = data.get("dual_risk", {}) or {}
    combined = dr.get("combined", {}) or {}
    lt = dr.get("long_term", {}) or {}
    st = dr.get("short_term", {}) or {}
    hz = dr.get("horizons", {}) or {}
    gps = dr.get("gps", {}) or {}
    faults_block = dr.get("faults", {}) or {}
    nearest_faults = faults_block.get("nearest_faults", []) or []
    nlp_summary = (dr.get("nlp", {}) or {}).get("summary", {}) or {}

    fault = nearest_faults[0] if nearest_faults else {}

    def _hz(key):
        v = hz.get(key)
        return f"{float(v):.2f}%" if v is not None else "-"

    prec_types = nlp_summary.get("precursor_types") or []
    prec_str = ", ".join(str(t) for t in prec_types[:3]) if prec_types else "-"

    fay_mesafe = "-"
    if fault.get("distance_km") is not None:
        fay_mesafe = f"{fault.get('distance_km')} km"

    return {
        "nihai_skor": _pct(combined.get("score")),
        "nihai_seviye": combined.get("level", "-"),
        "lt_skor": _pct(lt.get("score")),
        "lt_seviye": lt.get("level", "-"),
        "st_ham": _pct(st.get("st_raw")),
        "st_ayarli": _pct(st.get("st_adjusted")),
        "st_seviye": st.get("st_adjusted_level", "-"),
        "hz_30d": _hz("30d"),
        "hz_90d": _hz("90d"),
        "hz_1y": _hz("1y"),
        "hz_5y": _hz("5y"),
        "fay_ad": fault.get("name", "-"),
        "fay_mesafe": fay_mesafe,
        "fay_tip": fault.get("slip_type", "-"),
        "n_stasyon": str(gps.get("gps_n_stations", "-")),
        "ort_hiz": f"{gps.get('gps_mean_vh_mm_yr', '-')} mm/yr",
        "strain": str(gps.get("gps_strain_rate", "-")),
        "n_prec": str(nlp_summary.get("n_historical", 0)),
        "prec_tip": prec_str,
    }


def _norm(s):
    return _re.sub(r'[^\w\-]', '_', str(s))


def get_compare_cache_path(lat_a, lon_a, lat_b, lon_b):
    cache_dir = Path("output/reports")
    cache_dir.mkdir(parents=True, exist_ok=True)
    fn = f"SeismoPattern_compare_{_norm(lat_a)}_{_norm(lon_a)}_vs_{_norm(lat_b)}_{_norm(lon_b)}.pdf"
    return cache_dir / fn


def _metric_row(label, val_a, val_b):
    styles = _get_styles()
    return [
        Paragraph(f'<font size="8" color="#666666">{label}</font>', styles["ZText"]),
        Paragraph(f'<font size="8"><b>{val_a}</b></font>', styles["ZText"]),
        Paragraph(f'<font size="8"><b>{val_b}</b></font>', styles["ZText"]),
    ]


def generate_compare_pdf(data_a, data_b, output_path):
    styles = _get_styles()
    doc = SimpleDocTemplate(str(output_path), pagesize=landscape(A4),
        rightMargin=1*cm, leftMargin=1*cm,
        topMargin=1*cm, bottomMargin=1*cm)

    story = []

    zone_a_name = _safe(data_a, "zone", "name", default="Zone A")
    zone_b_name = _safe(data_b, "zone", "name", default="Zone B")

    story.append(Paragraph("Zone Karsilastirma Raporu", styles["Ztitle"]))
    story.append(Paragraph(
        f'{zone_a_name} <font color="#999999">vs</font> {zone_b_name}',
        styles["ZText"]))
    story.append(Spacer(1, 0.3 * cm))

    header_a = _zone_header_cell(data_a, ZONE_A_COLOR)
    header_b = _zone_header_cell(data_b, ZONE_B_COLOR)

    header_table = Table([["", header_a, header_b]],
        colWidths=[3 * cm, 12 * cm, 12 * cm])
    header_table.setStyle(TableStyle([
        ("BACKGROUND", (1, 0), (1, 0), ZONE_A_COLOR),
        ("BACKGROUND", (2, 0), (2, 0), ZONE_B_COLOR),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 8),
        ("TOPPADDING", (0, 0), (-1, -1), 6),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
    ]))
    story.append(header_table)
    story.append(Spacer(1, 0.3 * cm))

    m_a = _extract_metrics(data_a)
    m_b = _extract_metrics(data_b)

    sections = [
        ("NIHAI OPERASYONEL RISK", [
            ("Skor", "nihai_skor"), ("Seviye", "nihai_seviye")]),
        ("UZUN VADE SEGMENT", [
            ("Skor", "lt_skor"), ("Seviye", "lt_seviye")]),
        ("KISA VADE ANOMALI", [
            ("Ham Skor", "st_ham"), ("Ayarlanmis", "st_ayarli"),
            ("Seviye", "st_seviye")]),
        ("POISSON HAZARD", [
            ("30 gun", "hz_30d"), ("90 gun", "hz_90d"),
            ("1 yil", "hz_1y"), ("5 yil", "hz_5y")]),
        ("EN YAKIN FAY", [
            ("Ad", "fay_ad"), ("Mesafe", "fay_mesafe"),
            ("Tip", "fay_tip")]),
        ("GPS DEFORMASYON", [
            ("Istasyon", "n_stasyon"), ("Ort. hiz", "ort_hiz"),
            ("Strain rate", "strain")]),
        ("TARIHSEL ONCULER", [
            ("Tipler", "prec_tip"), ("Tarihsel", "n_prec")]),
    ]

    for title, rows in sections:
        story.append(Paragraph(title, styles["ZSection"]))
        table_rows = [
            [Paragraph('<font size="7" color="#999999">METRIK</font>', styles["ZText"]),
             Paragraph('<font size="7" color="#999999"><b>ZONE A</b></font>', styles["ZText"]),
             Paragraph('<font size="7" color="#999999"><b>ZONE B</b></font>', styles["ZText"])]
        ]
        for label, key in rows:
            table_rows.append(_metric_row(label, m_a.get(key, "-"), m_b.get(key, "-")))
        tbl = Table(table_rows, colWidths=[6 * cm, 10.5 * cm, 10.5 * cm])
        tbl.setStyle(TableStyle([
            ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#DDDDDD")),
            ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#EEEEEE")),
            ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#F5F5F5")),
            ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
            ("LEFTPADDING", (0, 0), (-1, -1), 6),
            ("RIGHTPADDING", (0, 0), (-1, -1), 6),
            ("TOPPADDING", (0, 0), (-1, -1), 3),
            ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
        ]))
        story.append(tbl)
        story.append(Spacer(1, 0.2 * cm))

    story.append(Spacer(1, 0.3 * cm))
    story.append(Paragraph(
        '<font size="7" color="#999999">NOT: Bu rapor deterministik deprem tahmini degildir. '
        'Arastirma amacli olasiliksal risk gostergesidir.</font>',
        styles["ZText"]))

    doc.build(story)
    return str(output_path)

