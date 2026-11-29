"""Wiederverwendbare Anzeigebausteine: Tierkarten, Score-Anzeige, Begruendungen, Tabellen."""

from __future__ import annotations

import html
import re
from typing import Any, Sequence

import pandas as pd
import streamlit as st

import labels
import queries

# Farbsystem (siehe .streamlit/config.toml fuer die Streamlit-eigenen Theme-Farben):
# Terrakotta als warme Hauptakzentfarbe (Marke, primaere Handlungsaufforderungen) -
# erinnert an gebrannten Ton/Napf statt an ein generisches Tech-Blau oder -Lila. Dazu ein
# tieferes Moosgruen als zweite, von der Marke unabhaengige Bedeutungsfarbe fuer "geeignet"/
# hohe Uebereinstimmung (das Gruen bleibt intuitiv positiv, ohne mit dem Terrakotta der
# Buttons zu konkurrieren), Honiggelb fuer "mittel"-Score und ein gedaempftes warmes Taupe
# fuer "niedrig"-Score (keine Ampelfarbe - niedrige Uebereinstimmung ist keine
# Fehlermeldung). Ein zusaetzliches gedaempftes Rot fuer "kritisch"/"ausgeschlossen" gibt es
# nur in admin_auswertung.py (Diagrammfarbe FARBE_KRITISCH), nicht bei den Score-Badges
# hier. Alle Toene liegen auf einer warmen Creme-/Sandbasis statt auf reinem Weiss/Grau, das
# traegt den "Tierheim"-Charakter auch in die Flaechenfarben.
CSS = """
<style>
@import url('https://fonts.googleapis.com/css2?family=Fraunces:ital,opsz,wght@0,9..144,500;0,9..144,600;0,9..144,700;1,9..144,500&family=Nunito+Sans:wght@400;600;700;800&display=swap');

:root {
    --pm-primary: #C1623A;       /* Terrakotta: Marke, primaere Handlungsaufforderungen */
    --pm-primary-dark: #9C4E2E;
    --pm-primary-tint: #F6E2D2;
    --pm-secondary: #4F6F4F;     /* Moosgruen: "geeignet" / hohe Uebereinstimmung */
    --pm-secondary-dark: #3B5538;
    --pm-tertiary: #C9872E;      /* Honig: "mittel"-Score */
    --pm-muted-score: #8C8171;   /* warmes Taupe: "niedrig"-Score, keine Ampelfarbe */
    --pm-ink: #2B2420;
    --pm-muted: #7A6F5C;
    --pm-surface: #FFFEFB;
    --pm-surface-alt: #F4ECDD;
    --pm-border: #E8DCC3;
    --pm-shadow: 0 10px 28px rgba(60, 40, 20, .10);
    --pm-shadow-hover: 0 16px 34px rgba(60, 40, 20, .16);
}

@keyframes pm-fade-up {
    from { opacity: 0; transform: translateY(16px); }
    to { opacity: 1; transform: translateY(0); }
}
@media (prefers-reduced-motion: reduce) {
    .pm-held, .pm-held h1, .pm-held p, .pm-karte, .pm-schritt, .pm-cta, .pm-leitsatz {
        animation: none !important;
    }
}

.stApp { color: var(--pm-ink); }
.stApp h1, .stApp h2, .stApp h3, .stApp h4 {
    font-family: "Fraunces", Georgia, serif; letter-spacing: -.01em;
}

.block-container { padding-top: 2.2rem; max-width: 1180px; }

.pm-held {
    position: relative; overflow: hidden;
    background: linear-gradient(135deg, var(--pm-primary) 0%, var(--pm-tertiary) 100%);
    color: #FFF8EF; border-radius: 26px; padding: 3rem 2.6rem; margin-bottom: 1.8rem;
    box-shadow: var(--pm-shadow);
}
.pm-held::before, .pm-held::after {
    content: ""; position: absolute; background-repeat: no-repeat; background-size: contain;
    pointer-events: none;
}
.pm-held::before {
    top: -26px; right: -18px; width: 170px; height: 170px; transform: rotate(14deg);
    background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Ccircle cx='4.5' cy='9.5' r='2.2' fill='%23ffffff' fill-opacity='.18'/%3E%3Ccircle cx='9.3' cy='6.2' r='2.2' fill='%23ffffff' fill-opacity='.18'/%3E%3Ccircle cx='14.7' cy='6.2' r='2.2' fill='%23ffffff' fill-opacity='.18'/%3E%3Ccircle cx='19.5' cy='9.5' r='2.2' fill='%23ffffff' fill-opacity='.18'/%3E%3Cpath d='M12 11.2c-3.4 0-7 2.6-7 5.9 0 1.9 1.6 3.1 3.5 2.5 1.1-.3 2.2-.7 3.5-.7s2.4.4 3.5.7c1.9.6 3.5-.6 3.5-2.5 0-3.3-3.6-5.9-7-5.9z' fill='%23ffffff' fill-opacity='.18'/%3E%3C/svg%3E");
}
.pm-held::after {
    bottom: -34px; left: 36%; width: 120px; height: 120px; transform: rotate(-20deg);
    background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Ccircle cx='4.5' cy='9.5' r='2.2' fill='%23ffffff' fill-opacity='.12'/%3E%3Ccircle cx='9.3' cy='6.2' r='2.2' fill='%23ffffff' fill-opacity='.12'/%3E%3Ccircle cx='14.7' cy='6.2' r='2.2' fill='%23ffffff' fill-opacity='.12'/%3E%3Ccircle cx='19.5' cy='9.5' r='2.2' fill='%23ffffff' fill-opacity='.12'/%3E%3Cpath d='M12 11.2c-3.4 0-7 2.6-7 5.9 0 1.9 1.6 3.1 3.5 2.5 1.1-.3 2.2-.7 3.5-.7s2.4.4 3.5.7c1.9.6 3.5-.6 3.5-2.5 0-3.3-3.6-5.9-7-5.9z' fill='%23ffffff' fill-opacity='.12'/%3E%3C/svg%3E");
}
.pm-held h1 {
    color: #FFF8EF; font-size: 2.75rem; margin: 0 0 .7rem 0; line-height: 1.15;
    animation: pm-fade-up .7s ease both;
}
.pm-held p {
    font-size: 1.14rem; margin: 0; max-width: 46rem; opacity: .97;
    animation: pm-fade-up .7s ease .12s both;
}

.pm-leitsatz {
    background: var(--pm-surface); border-left: 5px solid var(--pm-secondary);
    border-radius: 4px 16px 16px 4px; padding: 1.3rem 1.6rem; margin: .6rem 0 1.6rem 0;
    box-shadow: var(--pm-shadow); font-size: 1.05rem; animation: pm-fade-up .5s ease both;
}

.pm-karte {
    background: var(--pm-surface); border: 1px solid var(--pm-border); border-radius: 18px;
    padding: 1.15rem 1.25rem; margin-bottom: .9rem; height: 100%;
    box-shadow: var(--pm-shadow);
    transition: transform .22s ease, box-shadow .22s ease;
    animation: pm-fade-up .5s ease both;
}
.pm-karte:hover { transform: translateY(-4px); box-shadow: var(--pm-shadow-hover); }
.pm-karte h4 { margin: 0 0 .25rem 0; font-size: 1.2rem; }
.pm-karte .pm-unterzeile { color: var(--pm-muted); font-size: .9rem; margin-bottom: .5rem; }
.pm-karte p { margin: .25rem 0; font-size: .94rem; }

.pm-schritt {
    background: var(--pm-surface); border: 1px solid var(--pm-border); border-radius: 18px;
    padding: 1.3rem 1.3rem; height: 100%;
    box-shadow: var(--pm-shadow);
    transition: transform .22s ease, box-shadow .22s ease;
    animation: pm-fade-up .6s ease both;
}
.pm-schritt:hover { transform: translateY(-4px); box-shadow: var(--pm-shadow-hover); }
.pm-schritt h4 { font-size: 1.1rem; margin: .2rem 0 .4rem 0; }
.pm-schritt .pm-nummer {
    display: inline-flex; align-items: center; justify-content: center;
    width: 2.2rem; height: 2.2rem; border-radius: 50%;
    background: linear-gradient(135deg, var(--pm-primary), var(--pm-tertiary));
    color: #fff; font-weight: 700; margin-bottom: .6rem; font-family: "Fraunces", serif;
    box-shadow: 0 4px 10px rgba(193, 98, 58, .35);
}

.pm-cta {
    position: relative; overflow: hidden; text-align: center;
    background: linear-gradient(135deg, var(--pm-secondary) 0%, #6C8F63 100%);
    color: #F7F5EA; border-radius: 26px; padding: 2.4rem 2.4rem; margin: 2rem 0 1.4rem 0;
    box-shadow: var(--pm-shadow); animation: pm-fade-up .6s ease both;
}
.pm-cta h3 { color: #FFFFFF; margin: 0 0 .5rem 0; font-size: 1.6rem; }
.pm-cta p { margin: 0 auto 1.2rem auto; max-width: 38rem; opacity: .95; }

.pm-score {
    display: inline-block; border-radius: 999px; padding: .2rem .85rem;
    font-weight: 700; font-size: 1rem; background: var(--pm-secondary); color: #fff;
    box-shadow: 0 2px 8px rgba(0,0,0,.08);
}
.pm-score-mittel { background: var(--pm-tertiary); }
.pm-score-niedrig { background: var(--pm-muted-score); }

.pm-marke {
    display: inline-block; border-radius: 999px; padding: .12rem .65rem;
    font-size: .8rem; background: var(--pm-primary-tint); color: var(--pm-primary-dark);
    margin-right: .3rem; font-weight: 600;
}
.pm-foto-wrap {
    position: relative;
    width: 100%; height: 170px; border-radius: 14px; margin-bottom: .6rem; overflow: hidden;
}
.pm-foto {
    width: 100%; height: 170px; object-fit: cover; display: block;
    transition: transform .4s ease;
}
.pm-foto-wrap:hover .pm-foto { transform: scale(1.06); }
.pm-foto-ki {
    position: absolute; right: .5rem; bottom: .5rem; z-index: 1;
    background: rgba(43, 36, 32, .6); color: #FFF8EF;
    font-size: .66rem; font-weight: 600; letter-spacing: .01em; line-height: 1.3;
    padding: .18rem .55rem; border-radius: 999px;
}
.pm-foto-leer {
    width: 100%; height: 170px; border-radius: 14px; margin-bottom: .6rem;
    background: var(--pm-surface-alt); display: flex; align-items: center; justify-content: center;
}
.pm-foto-leer svg { width: 44px; height: 44px; fill: var(--pm-muted-score); }

/* Streamlit-eigene Elemente behutsam an die Palette angleichen, ohne deren Struktur
   anzufassen - ausschliesslich stabile, von Streamlit selbst als Hooks vorgesehene
   Selektoren (data-testid bzw. dokumentierte Klassen), keine generierten/gehashten
   Klassennamen. */
.stButton > button {
    border-radius: 12px; transition: transform .16s ease, box-shadow .16s ease;
}
.stButton > button:hover { transform: translateY(-1px); box-shadow: 0 6px 16px rgba(60,40,20,.15); }

div[data-testid="stMetric"] {
    background: var(--pm-surface); border: 1px solid var(--pm-border); border-radius: 14px;
    padding: .8rem 1rem; box-shadow: var(--pm-shadow);
    transition: transform .2s ease, box-shadow .2s ease;
}
div[data-testid="stMetric"]:hover { transform: translateY(-2px); box-shadow: var(--pm-shadow-hover); }

div[data-testid="stExpander"] { border-radius: 14px; border: 1px solid var(--pm-border); }

section[data-testid="stSidebar"] {
    background: var(--pm-surface-alt); border-right: 1px solid var(--pm-border);
}

/* Manuell gerenderter Teil der Seitenleiste (Branding, Rollen-/Login-Status, DB-Status) -
   seitenleiste() in app.py fuellt [data-testid="stSidebarUserContent"] ueber bausteine.py. */
.pm-sidebar-marke { display: flex; align-items: center; gap: .7rem; margin-bottom: 1rem; }
.pm-sidebar-marke-icon {
    display: flex; align-items: center; justify-content: center; flex-shrink: 0;
    width: 2.5rem; height: 2.5rem; border-radius: 13px;
    background: linear-gradient(135deg, var(--pm-primary), var(--pm-tertiary));
    box-shadow: 0 4px 10px rgba(193, 98, 58, .35);
}
.pm-sidebar-marke-icon svg { width: 1.4rem; height: 1.4rem; fill: #FFF8EF; }
.pm-sidebar-marke-text h2 {
    font-family: "Fraunces", Georgia, serif; font-size: 1.2rem; margin: 0; line-height: 1.15;
    color: var(--pm-ink);
}
.pm-sidebar-marke-text span {
    font-size: .74rem; color: var(--pm-muted); letter-spacing: .02em;
}

.pm-sidebar-status {
    background: var(--pm-surface); border: 1px solid var(--pm-border);
    border-left: 4px solid var(--pm-muted-score); border-radius: 4px 14px 14px 4px;
    padding: .6rem .85rem; margin-bottom: .7rem; box-shadow: var(--pm-shadow);
}
.pm-sidebar-status--interessent { border-left-color: var(--pm-primary); }
.pm-sidebar-status--mitarbeiter { border-left-color: var(--pm-secondary); }
.pm-sidebar-status--admin { border-left-color: var(--pm-tertiary); }
.pm-sidebar-rolle {
    font-size: .7rem; font-weight: 700; text-transform: uppercase; letter-spacing: .04em;
    color: var(--pm-muted); margin-bottom: .1rem;
}
.pm-sidebar-name { font-weight: 600; font-size: .94rem; color: var(--pm-ink); word-break: break-word; }
.pm-sidebar-sub { font-size: .78rem; color: var(--pm-muted); margin-top: .15rem; }

.pm-sidebar-db {
    display: flex; align-items: center; gap: .45rem; font-size: .82rem; color: var(--pm-muted);
}
.pm-sidebar-db-punkt {
    width: .5rem; height: .5rem; border-radius: 50%; flex-shrink: 0;
    background: var(--pm-secondary); box-shadow: 0 0 0 3px rgba(79, 111, 79, .15);
}

/* Von st.navigation() selbst gerenderte Navigation: nur stabile, dokumentierte
   data-testid-/aria-Selektoren (gegengeprueft im installierten Streamlit-Bundle, siehe
   ui/requirements.txt fuer die Mindestversion) - keine gehashten styled-components-
   Klassennamen, da diese sich zwischen Versionen aendern koennen. */
section[data-testid="stSidebar"] [data-testid="stSidebarNavLink"] {
    border-radius: 10px; margin: .1rem .5rem; transition: background-color .15s ease;
}
section[data-testid="stSidebar"] [data-testid="stSidebarNavLink"]:hover {
    background: var(--pm-primary-tint);
}
section[data-testid="stSidebar"] [data-testid="stSidebarNavLink"][aria-current="page"] {
    background: var(--pm-primary); box-shadow: 0 3px 10px rgba(193, 98, 58, .28);
}
section[data-testid="stSidebar"] [data-testid="stSidebarNavLink"][aria-current="page"] * {
    color: #FFF8EF !important;
}
</style>
"""

# Klassisches Platzhalter-Symbol (Pfotenabdruck als Inline-SVG, kein Emoji) fuer Tiere ohne
# hinterlegtes Foto. Bewusst ein einziges, tierartunabhaengiges Symbol statt einer Emoji-Tabelle
# je Tierart (AP1, Meeting-Vorgabe "alle Emojis entfernen") - die Tierart selbst steht bereits
# als Text in tier_merkmale() daneben, es geht keine Information verloren.
_PFOTEN_SVG = (
    '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">'
    '<circle cx="4.5" cy="9.5" r="2.2"/><circle cx="9.3" cy="6.2" r="2.2"/>'
    '<circle cx="14.7" cy="6.2" r="2.2"/><circle cx="19.5" cy="9.5" r="2.2"/>'
    '<path d="M12 11.2c-3.4 0-7 2.6-7 5.9 0 1.9 1.6 3.1 3.5 2.5 1.1-.3 2.2-.7 3.5-.7'
    's2.4.4 3.5.7c1.9.6 3.5-.6 3.5-2.5 0-3.3-3.6-5.9-7-5.9z"/></svg>'
)

# Bekannte Bildendungen fuer die Plausibilitaetspruefung von foto_url (siehe
# foto_url_gueltig). Reine UI-Vorsichtsmassnahme gegen gespeicherten XSS - keine Fachregel.
BILD_ENDUNGEN = (".jpg", ".jpeg", ".png", ".gif", ".webp", ".avif", ".bmp", ".svg")
_FOTO_URL_MUSTER = re.compile(r"^https?://[^\s<>\"']+$", re.IGNORECASE)

# Zusaetzlich zu http(s)-URLs erlaubtes, eng gefasstes lokales Schema fuer die 25
# KI-generierten Demo-Tierfotos (siehe paws_and_match/03_demo_daten/01_demo_profile.sql,
# Abschnitt "Demo-Tierfotos"): Streamlit liefert Dateien aus ui/static/ unter
# /app/static/... aus (enableStaticServing in .streamlit/config.toml). Genau dieses eine
# Praefix ist erlaubt, kein beliebiger lokaler Pfad - die Zeichenklasse laesst weder "/"
# noch ".." im Dateinamen zu, Pfad-Traversal ist damit ausgeschlossen, ohne die
# Sicherheitsabsicht von foto_url_gueltig (keine Attributumgehung, keine beliebigen URLs)
# aufzuweichen.
_FOTO_URL_LOKAL_MUSTER = re.compile(r"^/app/static/tierfotos/[A-Za-z0-9._-]+$")


_EMAIL_MUSTER = re.compile(r"^[^\s@]+@[^\s@]+\.[^\s@]+$")


def email_gueltig(email: str | None) -> bool:
    """Grobe clientseitige Vorabpruefung, passend zum DB-Muster `%_@_%._%`
    (ck_interessent_email/ck_mitarbeiter_email/ck_benutzerkonto_email).

    Verlangt: nicht leer, genau ein '@', mindestens ein Zeichen davor und danach, mindestens
    ein '.' nach dem '@' mit mindestens einem Zeichen danach, keine Leerzeichen. Dies ist reine
    Oberflaechen-Validierung fuer eine freundlichere Fehlermeldung vor dem Speichern - die
    eigentliche Durchsetzung bleibt der CHECK-Constraint in der Datenbank.
    """
    if not email or not email.strip():
        return False
    return bool(_EMAIL_MUSTER.match(email.strip()))


def foto_url_gueltig(url: str | None) -> bool:
    """Grobe Plausibilitaetspruefung fuer Bild-Adressen.

    Erlaubt zwei Formen, beide muessen zusaetzlich auf eine bekannte Bildendung enden
    (BILD_ENDUNGEN):
    - http(s)-URLs ohne Leerzeichen/Anfuehrungszeichen/Winkelklammern (die fuer einen
      Angriff auf das umgebende HTML-Attribut noetig waeren); ein Query-String oder
      Textanker danach ist hier erlaubt.
    - das eine, fest definierte lokale Praefix /app/static/tierfotos/<dateiname> fuer die
      per enableStaticServing ausgelieferten Demo-Tierfotos (siehe
      _FOTO_URL_LOKAL_MUSTER). Kein Query-String/Anker, kein "/" oder ".." im Dateinamen -
      Pfad-Traversal oder ein Sprung auf ein anderes Verzeichnis ist damit ausgeschlossen.

    Ein leerer Wert gilt als gueltig (kein Foto). Dies ist reine Oberflaechen-Validierung,
    keine Fachregel - es gibt dafuer keinen CHECK-Constraint in der Datenbank.
    """
    if not url or not url.strip():
        return True
    url = url.strip()
    if _FOTO_URL_MUSTER.match(url):
        pfad = url.split("?", 1)[0].split("#", 1)[0]
        return pfad.lower().endswith(BILD_ENDUNGEN)
    if _FOTO_URL_LOKAL_MUSTER.match(url) and ".." not in url:
        return url.lower().endswith(BILD_ENDUNGEN)
    return False


def stil_laden() -> None:
    st.markdown(CSS, unsafe_allow_html=True)


def symbol(tierart: str | None) -> str:
    """Platzhalter-Symbol fuer ein Tier ohne Foto (tierartunabhaengig, siehe _PFOTEN_SVG)."""
    del tierart  # Parameter bewusst beibehalten (Aufrufstelle uebergibt die Tierart weiterhin).
    return _PFOTEN_SVG


def sidebar_marke() -> None:
    """Branding-Kopf der Seitenleiste (Icon-Badge + Name) statt nacktem Markdown-Header."""
    st.markdown(
        '<div class="pm-sidebar-marke">'
        f'<span class="pm-sidebar-marke-icon">{_PFOTEN_SVG}</span>'
        '<div class="pm-sidebar-marke-text"><h2>Paws &amp; Match</h2>'
        "<span>Tierheim-Matching</span></div>"
        "</div>",
        unsafe_allow_html=True,
    )


def sidebar_status(rolle_label: str, name: str, unterzeile: str | None = None,
                    ton: str = "") -> None:
    """Rollen-/Login-Status der Seitenleiste als kleine Karte statt st.success/st.caption.

    `name`/`unterzeile` koennen aus Datenbank bzw. Sitzung stammen (E-Mail,
    Mitarbeitername, Standort) und werden deshalb escaped, bevor sie in rohes HTML
    eingebettet werden (gleiches Muster wie tier_kopf()). `ton` waehlt nur die Akzentfarbe
    der Karte (siehe pm-sidebar-status--* in der CSS), keine Fachbedeutung.
    """
    klasse = f"pm-sidebar-status pm-sidebar-status--{ton}" if ton else "pm-sidebar-status"
    unterzeile_html = (
        f'<div class="pm-sidebar-sub">{html.escape(unterzeile)}</div>' if unterzeile else ""
    )
    st.markdown(
        f'<div class="{html.escape(klasse, quote=True)}">'
        f'<div class="pm-sidebar-rolle">{html.escape(rolle_label)}</div>'
        f'<div class="pm-sidebar-name">{html.escape(name)}</div>'
        f"{unterzeile_html}"
        "</div>",
        unsafe_allow_html=True,
    )


def sidebar_db_status(erreichbar: bool, meldung: str) -> None:
    """Datenbankstatus der Seitenleiste: verbunden als dezente Zeile mit Punkt, Fehler
    bleibt ein st.error (bewusst auffaellig, damit ein Verbindungsproblem nicht untergeht).
    """
    if erreichbar:
        st.markdown(
            '<div class="pm-sidebar-db"><span class="pm-sidebar-db-punkt"></span>'
            "Datenbank verbunden</div>",
            unsafe_allow_html=True,
        )
    else:
        st.error(meldung)


def score_klasse(wert: float | None) -> str:
    if wert is None:
        return "pm-score pm-score-niedrig"
    if wert >= 80:
        return "pm-score"
    if wert >= 60:
        return "pm-score pm-score-mittel"
    return "pm-score pm-score-niedrig"


def alter_text(zeile: dict[str, Any]) -> str:
    jahre = zeile.get("alter_jahre")
    if jahre is None:
        return "Alter unbekannt"
    etwa = "ca. " if zeile.get("geburt_geschaetzt") else ""
    return f"{etwa}{jahre} Jahr" + ("e" if jahre != 1 else "")


def tier_kopf(zeile: dict[str, Any]) -> None:
    """Foto bzw. Platzhalter, Name und Kurzangaben eines Tieres.

    Sicherheitshinweis: foto_url_gueltig() wird hier zusaetzlich zur Pruefung beim Speichern
    (mitarbeiter_tiere.py) erneut angewendet, und der Wert wird escaped, bevor er in rohes
    HTML eingebettet wird. So bleibt die Anzeige auch dann sicher, wenn bereits ungueltige
    Werte in der Datenbank stehen (Altdaten, direkte DB-Aenderung o. Ae.) - gespeicherter XSS
    ueber foto_url ist damit an zwei Stellen abgedeckt, nicht nur beim Speichern (gilt
    gleichermassen fuer http(s)- wie fuer lokale /app/static/-Pfade, siehe
    foto_url_gueltig()).

    KI-Kennzeichnung: alle derzeit hinterlegten Demo-Fotos sind KI-generiert (siehe
    paws_and_match/03_demo_daten/01_demo_profile.sql) - deshalb bekommt jedes tatsaechlich
    angezeigte Foto pauschal das Badge "KI-generiertes Bild", statt das je Tier in der DB zu
    unterscheiden. Kaemen spaeter echte Fotos hinzu, bräuchte es dafuer eine eigene Spalte
    (z. B. tier.foto_ist_ki) und eine Fallunterscheidung hier - aktuell nicht erforderlich.
    """
    foto = zeile.get("foto_url")
    if foto and foto_url_gueltig(foto):
        st.markdown(
            f'<div class="pm-foto-wrap"><img class="pm-foto" '
            f'src="{html.escape(foto.strip(), quote=True)}">'
            '<span class="pm-foto-ki">KI-generiertes Bild</span></div>',
            unsafe_allow_html=True,
        )
    else:
        st.markdown(
            f'<div class="pm-foto-leer">{symbol(zeile.get("tierart"))}</div>',
            unsafe_allow_html=True,
        )


def tier_merkmale(zeile: dict[str, Any]) -> str:
    teile = [zeile.get("tierart"), zeile.get("rasse"), zeile.get("groesse"), alter_text(zeile)]
    return " · ".join(labels.mit_umlauten(str(t)) for t in teile if t)


def gruende_anzeigen(zeile: dict[str, Any]) -> None:
    """Ausschlussgruende und offene Pruefungen im Klartext."""
    for grund in labels.gruende_als_liste(zeile.get("ausschlussgruende")):
        st.markdown(f":material/cancel: {grund}")
    for grund in labels.gruende_als_liste(zeile.get("offene_pruefungen")):
        st.markdown(f":material/help: {grund}")


def kriterien_anzeigen(zeilen: Sequence[dict[str, Any]]) -> None:
    """Die gewichteten Teilpassungen als Balken - das ist die Begruendung des Scores."""
    if not zeilen:
        st.info("Für dieses Paar gibt es keine Teilpassungen (kein Score berechnet).")
        return
    for zeile in zeilen:
        name = labels.KATEGORIE.get(zeile["kriterium"], zeile["kriterium"])
        passung = zeile["passung"]
        gewicht = float(zeile["gewicht"]) if zeile["gewicht"] is not None else 0.0
        spalte_text, spalte_balken, spalte_wert = st.columns([3, 5, 2])
        with spalte_text:
            st.markdown(
                f"**{name}**  \n<span style='color:var(--pm-muted);font-size:.8rem'>"
                f"{labels.KATEGORIE_ERKLAERUNG.get(zeile['kriterium'], '')}</span>",
                unsafe_allow_html=True,
            )
        with spalte_balken:
            if passung is None:
                st.markdown(
                    "<span style='color:var(--pm-muted-score)'>keine Angaben – "
                    "zählt mit 0 Punkten</span>",
                    unsafe_allow_html=True,
                )
            else:
                st.progress(min(1.0, max(0.0, float(passung))))
        with spalte_wert:
            punkte = float(zeile["punkte"]) if zeile.get("punkte") is not None else 0.0
            st.markdown(f"**{punkte:.1f}** / {gewicht:.0f}")


def begruendung_anzeigen(profil_id: int, tier_id: int) -> None:
    """Teilpassungen, Datenabdeckung und - falls vorhanden - die Gruende im Klartext.

    Gemeinsam genutzt von "Meine Matches" und der Tierdetailseite, damit die Begruendung
    ueberall gleich aussieht.
    """
    paar = queries.paar(tier_id, profil_id) or {}
    if paar.get("eignung") != "geeignet":
        st.markdown(
            f"**Eignung:** {labels.EIGNUNG_AMPEL.get(paar.get('eignung'), '')} "
            f"{labels.anzeige(paar.get('eignung'), labels.EIGNUNG)}"
        )
        gruende_anzeigen(paar)
        if paar.get("eignung") == "ausgeschlossen":
            st.caption(
                "Harte Kriterien lassen sich nicht durch gute Werte an anderer Stelle "
                "ausgleichen – deshalb gibt es hier keinen Score."
            )
            return

    st.markdown("**So setzt sich der Wert zusammen** (Punkte je Kategorie / mögliches Gewicht)")
    kriterien_anzeigen(queries.kriterien(tier_id, profil_id))
    abdeckung = paar.get("datenabdeckung_prozent")
    if abdeckung is not None and float(abdeckung) < 100:
        st.caption(
            f"Datenabdeckung {float(abdeckung):.0f} %: Für die fehlenden "
            f"{100 - float(abdeckung):.0f} Gewichtspunkte liegen keine Angaben vor – sie "
            "zählen mit 0 Punkten. Ergänzen Sie Ihr Profil, kann der Wert steigen."
        )


# Vorsilben, mit denen sp_vermitteln / sp_vermittlung_beenden automatisch erzeugte
# Textbausteine an eine Notiz anhaengen (CONCAT_WS mit ' | ').
_SYSTEM_NOTIZ_PRAEFIXE = ("automatisch", "beendet:")


def notiz_anzeigen(notiz: str | None, eigene_vorsilbe: str = "Notiz") -> None:
    """Freitext getrennt vom automatisch angehaengten Systemtext anzeigen.

    sp_vermitteln und sp_vermittlung_beenden haengen Systemtexte (z. B. 'Automatisch
    abgelehnt: ...', 'Beendet: rueckgabe') mit ' | ' an eine vorhandene Notiz an
    (CONCAT_WS). Ungetrennt angezeigt liest sich das wie ein einziger, verwirrender Satz -
    deshalb hier aufgeteilt in eigenen Text und Systemhinweis.
    """
    if not notiz:
        return
    teile = [t.strip() for t in notiz.split(" | ") if t.strip()]
    ist_system = lambda t: t.lower().startswith(_SYSTEM_NOTIZ_PRAEFIXE)  # noqa: E731
    system_hinweise = [t for t in teile if ist_system(t)]
    eigene = [t for t in teile if not ist_system(t)]
    if eigene:
        st.caption(f":material/chat_bubble: {eigene_vorsilbe}: {labels.mit_umlauten(' '.join(eigene))}")
    for hinweis in system_hinweise:
        st.caption(f":material/settings: {labels.mit_umlauten(hinweis)}")


def tabelle(zeilen: Sequence[dict[str, Any]], spalten: Sequence[str] | None = None) -> None:
    """Eine Ergebnisliste als Tabelle mit deutschen Spaltenueberschriften."""
    if not zeilen:
        st.info("Keine Einträge.")
        return
    daten = pd.DataFrame(zeilen)
    if spalten:
        daten = daten[[s for s in spalten if s in daten.columns]]
    for spalte, zuordnung in (
        ("eignung", labels.EIGNUNG), ("tierstatus", labels.TIERSTATUS),
        ("status", labels.TIERSTATUS), ("art", labels.TERMINART),
        ("geschlecht", labels.GESCHLECHT), ("beendigungsgrund", labels.BEENDIGUNGSGRUND),
    ):
        if spalte in daten.columns:
            daten[spalte] = daten[spalte].map(lambda w, z=zuordnung: labels.anzeige(w, z))
    # Jede Textspalte durch die Umlaut-Korrektur schicken (kein fest verdrahteter Spaltenname
    # noetig: bei Spalten ohne ASCII-Umlaute aendert sich schlicht nichts). Kennungen wie
    # E-Mail-Adressen oder URLs werden ausgenommen - sie koennten zufaellig ein Wort aus dem
    # Woerterbuch enthalten und duerfen nicht veraendert werden.
    _KEINE_UMLAUTKORREKTUR = {"email", "foto_url", "website", "ags", "schluessel", "suchname"}
    for spalte in daten.columns:
        # pandas >= 3 gibt reinen Text als eigenen "str"-Dtyp zurueck, nicht mehr "object" -
        # pd.api.types.is_string_dtype erkennt beide Faelle.
        if (
            pd.api.types.is_string_dtype(daten[spalte])
            and spalte not in _KEINE_UMLAUTKORREKTUR
        ):
            daten[spalte] = daten[spalte].map(
                lambda w: labels.mit_umlauten(w) if isinstance(w, str) else w
            )
    daten = daten.rename(columns=labels.spalten_umbenennen(list(daten.columns)))
    st.dataframe(daten, use_container_width=True, hide_index=True)


def fehler_anzeigen(fehler: Exception) -> None:
    """Datenbankmeldungen (auch die aus den Prozeduren) verstaendlich ausgeben."""
    nachricht = getattr(fehler, "nachricht", str(fehler))
    st.error(labels.mit_umlauten(nachricht))


_FLASH_SCHLUESSEL = "_flash_global"


def flash_setzen(text: str, art: str = "erfolg") -> None:
    """Eine Melung fuer den naechsten Durchlauf merken.

    st.success()/st.warning() unmittelbar vor st.rerun() bzw. vor einem Seitenwechsel
    (zur_seite, st.switch_page) wuerde nie sichtbar gerendert - der Rerun bricht den aktuellen
    Durchlauf sofort ab. Dieses Muster stammt urspruenglich aus mitarbeiter_tiere.py (dort
    seitenlokal); hier seitenuebergreifend, weil z. B. das Profilformular nach dem Speichern auf
    eine andere Seite wechselt. app.py liest die Meldung einmalig aus (siehe flash_zeigen) und
    zeigt sie an, bevor die Zielseite aufgebaut wird.

    `art`: "erfolg" (Standard, gruen) oder "warnung" (z. B. automatische Abmeldung nach
    Inaktivitaet, AP10) - Farbe ist hier nur begleitend, der Text sagt immer, was passiert ist.
    """
    st.session_state[_FLASH_SCHLUESSEL] = (text, art)


def flash_zeigen() -> None:
    """Die mit flash_setzen gemerkte Meldung einmalig anzeigen und wieder entfernen.

    Wird von app.py vor jedem Seitenaufbau aufgerufen - nicht von den einzelnen Seiten.
    """
    eintrag = st.session_state.pop(_FLASH_SCHLUESSEL, None)
    if not eintrag:
        return
    text, art = eintrag
    if art == "warnung":
        st.warning(text)
    else:
        st.success(text)


def kennzahl(spalte: Any, wert: Any, text: str, nachsatz: str = "") -> None:
    with spalte:
        st.metric(text, wert if wert is not None else "–", nachsatz or None)


def zu_tier(tier_id: int) -> None:
    """Zur Detailseite eines bestimmten Tieres springen (Merkliste, Galerie, Matches)."""
    st.session_state["detail_tier_id"] = tier_id
    zur_seite("tierdetail")


def zur_seite(url_pfad: str) -> None:
    """Zu einer anderen Seite wechseln (app.py legt die Zuordnung in der Sitzung ab).

    Nach einer Anmeldung gibt es die Zielseite in der aktuellen Navigation noch gar nicht
    (sie wurde fuer die alte Rolle aufgebaut). Dann wird das Ziel gemerkt und die App neu
    aufgebaut; app.py springt anschliessend dorthin.
    """
    seite = st.session_state.get("seiten", {}).get(url_pfad)
    if seite is not None:
        st.switch_page(seite)
    st.session_state["ziel"] = url_pfad
    st.rerun()
