"""Visual layer of the dashboard: design-token CSS, the hero card and the sidebar brand.

Colours, radii and shadows are the tokens of ``docs/UX_SPEC.md`` §3, shared with the mobile
app. The base theme (font, colours, alert tones) lives in ``.streamlit/config.toml``; this
module adds what the theme options cannot express: white cards on the canvas, pill tabs and the
gradient hero. Every string placed in HTML is escaped.
"""

from __future__ import annotations

from dataclasses import dataclass
from html import escape

BRAND = "#B93815"
BRAND_GRADIENT_END = "#CF4A0C"
BRAND_GLOW = "#F38744"
BRAND_SUBTLE = "#FEF6EE"
INK = "#101828"
INK_SECONDARY = "#475467"
BORDER_SUBTLE = "#EAECF0"

# Keys of bordered containers that render as white cards (Streamlit adds `st-key-<key>`).
CARD_KEY_PREFIX = "card_"

CSS = f"""
<style>
:root {{
  --rp-brand: {BRAND};
  --rp-gradient: linear-gradient(135deg, {BRAND} 0%, {BRAND_GRADIENT_END} 100%);
  --rp-shadow-card: 0 1px 2px rgba(16, 24, 40, 0.04), 0 8px 24px -6px rgba(16, 24, 40, 0.06);
  --rp-shadow-brand: 0 12px 24px -8px rgba(185, 56, 21, 0.30);
}}
.block-container {{ padding-top: 4rem; max-width: 1360px; }}

/* Cards: keyed bordered containers and KPI metrics are white, rounded and softly lifted. */
[class*="st-key-{CARD_KEY_PREFIX}"] {{
  background: #FFFFFF;
  border: none !important;
  border-radius: 20px !important;
  box-shadow: var(--rp-shadow-card);
  padding: 20px 20px 12px 20px !important;
}}
[data-testid="stMetric"] {{
  background: #FFFFFF;
  border-radius: 20px;
  box-shadow: var(--rp-shadow-card);
  padding: 18px 20px;
  height: 100%;
}}
[data-testid="stMetricLabel"] p {{ color: {INK_SECONDARY}; font-weight: 600; }}
[data-testid="stMetricLabel"] div,
[data-testid="stMetricLabel"] p {{
  white-space: normal !important;
  overflow: visible !important;
  text-overflow: clip !important;
}}
[class*="st-key-{CARD_KEY_PREFIX}"] h3 {{
  font-size: 1.125rem;
  line-height: 1.4;
  padding-top: 4px;
}}
[data-testid="stMetricValue"] {{ font-variant-numeric: tabular-nums; }}

/* Responsive grids: KPI tiles and side-by-side chart cards wrap instead of squeezing. */
[class*="st-key-grid_kpi"], [class*="st-key-grid_pair"] {{
  display: grid !important;
  gap: 16px;
  align-items: stretch;
}}
[class*="st-key-grid_kpi"] {{
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 180px), 1fr));
}}
[class*="st-key-grid_pair"] {{
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 440px), 1fr));
}}
[class*="st-key-grid_"] > * {{ width: 100% !important; min-width: 0; height: 100%; }}

/* Tabs: a white pill track, the selected tab a brand-gradient pill (like the mobile app). */
[data-testid="stTabs"] [role="tablist"] {{
  background: #FFFFFF;
  border-radius: 999px;
  padding: 4px;
  gap: 4px;
  width: fit-content;
  max-width: 100%;
  box-shadow: var(--rp-shadow-card);
  margin-bottom: 12px;
}}
[data-testid="stTab"] {{
  border-radius: 999px;
  padding: 8px 18px;
  min-height: 40px;
}}
[data-testid="stTab"] p {{ font-weight: 600; color: {INK_SECONDARY}; }}
[data-testid="stTab"][aria-selected="true"] {{
  background: var(--rp-gradient);
  box-shadow: var(--rp-shadow-brand);
}}
[data-testid="stTab"][aria-selected="true"] p {{ color: #FFFFFF; font-weight: 700; }}
[data-testid="stTab"] > div:not([data-testid]) {{ display: none; }}
[data-testid="stTab"]:focus-visible {{ outline: 2px solid {BRAND}; outline-offset: 2px; }}
[data-testid="stTabs"] [role="tablist"]::after {{ display: none; }}

/* Hero card. */
.rp-hero {{
  position: relative;
  overflow: hidden;
  display: flex;
  flex-wrap: wrap;
  gap: 24px 40px;
  justify-content: space-between;
  align-items: flex-end;
  padding: 28px 32px;
  border-radius: 28px;
  background: var(--rp-gradient);
  box-shadow: var(--rp-shadow-brand);
  color: #FFFFFF;
  font-family: inherit;
}}
.rp-hero__glow {{
  position: absolute;
  top: -120px;
  right: -80px;
  width: 300px;
  height: 300px;
  border-radius: 50%;
  background: radial-gradient(circle, {BRAND_GLOW}99 0%, {BRAND_GLOW}00 70%);
  pointer-events: none;
}}
.rp-hero__main, .rp-hero__figure {{ position: relative; min-width: 0; }}
.rp-hero__main {{ flex: 1 1 420px; }}
.rp-hero__figure {{ flex: 0 1 380px; }}
.rp-hero h1 {{
  color: #FFFFFF;
  font-size: 2rem;
  line-height: 1.25;
  font-weight: 700;
  margin: 0 0 6px 0;
  padding: 0;
}}
.rp-hero p {{ color: #FFFFFF; margin: 0; font-size: 1rem; line-height: 1.5; }}
.rp-hero__label {{ font-weight: 600; font-size: 0.95rem; }}
.rp-hero__value {{
  font-size: 2.75rem;
  line-height: 1.15;
  font-weight: 700;
  font-variant-numeric: tabular-nums;
  margin: 4px 0;
}}
.rp-chips {{ display: flex; flex-wrap: wrap; gap: 8px; margin-top: 16px; }}
.rp-chip {{
  display: inline-flex;
  align-items: center;
  gap: 6px;
  background: #FFFFFF;
  color: {BRAND};
  border-radius: 999px;
  padding: 4px 12px;
  font-size: 0.85rem;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}}
.rp-sr {{
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip: rect(0 0 0 0);
  white-space: nowrap;
}}

/* Sidebar brand. */
.rp-brand {{ display: flex; align-items: center; gap: 12px; margin: 4px 0 8px 0; }}
.rp-brand__mark {{
  width: 40px;
  height: 40px;
  border-radius: 12px;
  background: var(--rp-gradient);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  box-shadow: var(--rp-shadow-brand);
}}
.rp-brand__name {{ font-weight: 700; font-size: 1.05rem; color: {INK}; line-height: 1.2; }}
.rp-brand__tag {{ font-size: 0.8rem; color: {INK_SECONDARY}; }}
</style>
"""

# The app mark (a box with a lid), served from dashboard/static/: st.html strips inline SVG.
_MARK = '<img src="app/static/mark.svg" width="22" height="22" alt="">'


@dataclass(frozen=True)
class HeroFigure:
    """The one big number on the hero card."""

    label: str
    value: str
    full_value: str
    caption: str


def css() -> str:
    return CSS


def sidebar_brand_html(name: str, tagline: str) -> str:
    return (
        '<div class="rp-brand">'
        f'<span class="rp-brand__mark">{_MARK}</span>'
        f'<span><div class="rp-brand__name">{escape(name)}</div>'
        f'<div class="rp-brand__tag">{escape(tagline)}</div></span></div>'
    )


def hero_html(title: str, subtitle: str, chips: list[str], figure: HeroFigure | None = None) -> str:
    """Gradient hero: title, subtitle and provenance chips; optionally one big number.

    The compact number is hidden from screen readers and the full value is read instead.
    """
    chip_html = "".join(f'<span class="rp-chip">{escape(chip)}</span>' for chip in chips)
    figure_html = ""
    if figure is not None:
        figure_html = (
            '<div class="rp-hero__figure">'
            f'<div class="rp-hero__label">{escape(figure.label)}</div>'
            f'<div class="rp-hero__value"><span aria-hidden="true">{escape(figure.value)}</span>'
            f'<span class="rp-sr">{escape(figure.full_value)}</span></div>'
            f"<p>{escape(figure.caption)}</p></div>"
        )
    return (
        f'<section class="rp-hero" aria-label="{escape(title)}">'
        '<div class="rp-hero__glow"></div>'
        f'<div class="rp-hero__main"><h1>{escape(title)}</h1><p>{escape(subtitle)}</p>'
        f'<div class="rp-chips">{chip_html}</div></div>'
        f"{figure_html}</section>"
    )
