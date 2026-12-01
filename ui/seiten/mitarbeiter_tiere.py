"""Tiere verwalten: anlegen, bearbeiten und passende Menschen finden."""

from __future__ import annotations

import datetime as dt
import io
import uuid
from typing import Any

import streamlit as st
from PIL import Image

import auth
import bausteine
import bildspeicher
import db
import formulare
import labels
import queries

_FLASH_KEY = "_flash_tiere"

# --- Fotovalidierung (P9, siehe docs/image-management-plan.md Abschnitt 5) ---------------
# Groessenlimit VOR dem Dekodieren (keine teure Bildoperation auf riesigen Dateien), danach
# echte Inhaltspruefung statt nur der Dateiendung zu vertrauen: Image.open(...).verify() +
# erneutes Oeffnen zur Format-/Massfeststellung, enge Whitelist nur JPEG/PNG/WEBP (keine SVG -
# SVG kann aktives Markup enthalten). MAX_IMAGE_PIXELS begrenzt den Dekomprimierungsaufwand
# gegen Dekompressionsbomben (kleine Datei, riesige entpackte Pixelzahl).
_BILD_GROESSE_LIMIT_BYTES = 5 * 1024 * 1024  # 5 MB
_ERLAUBTE_BILDFORMATE = {"JPEG": "image/jpeg", "PNG": "image/png", "WEBP": "image/webp"}
Image.MAX_IMAGE_PIXELS = 40_000_000


def _vor_jahren(jahre: int) -> dt.date:
    """Datum vor `jahre` Jahren - fuer die tierartabhaengige Geburtsdatum-Untergrenze (AP7).

    Reine Anzeige-/Vorab-Hilfe, keine Fachlogik: die verbindliche Pruefung liegt im Trigger auf
    `tier` (siehe queries.grenzwerte). Faengt den 29. Februar ab, falls das Zieljahr diesen Tag
    nicht kennt.
    """
    heute = dt.date.today()
    try:
        return heute.replace(year=heute.year - jahre)
    except ValueError:
        return heute.replace(month=2, day=28, year=heute.year - jahre)


def _bild_validieren(datei: Any) -> tuple[bytes, str] | None:
    """Prueft ein hochgeladenes Foto wirklich inhaltlich. Gibt (inhalt, content_type) zurueck,
    wenn gueltig - zeigt sonst selbst einen st.error und gibt None zurueck. Reine
    Oberflaechen-/Sicherheitsvalidierung, keine Fachlogik."""
    inhalt = datei.getvalue()
    if len(inhalt) > _BILD_GROESSE_LIMIT_BYTES:
        st.error("Das Bild ist zu groß (maximal 5 MB).")
        return None
    try:
        with Image.open(io.BytesIO(inhalt)) as pruefbild:
            pruefbild.verify()
        # verify() macht das Bildobjekt unbrauchbar fuer alles Weitere (Pillow-Doku) - fuer die
        # tatsaechliche Format-/Dekodierpruefung deshalb ein frischer, zweiter Open-Aufruf.
        with Image.open(io.BytesIO(inhalt)) as bild:
            bild.load()
            format_name = bild.format
    except Exception:
        st.error("Diese Datei ist kein gültiges Bild.")
        return None
    content_type = _ERLAUBTE_BILDFORMATE.get(format_name or "")
    if not content_type:
        st.error("Nur JPEG-, PNG- oder WEBP-Bilder sind erlaubt.")
        return None
    return inhalt, content_type


def _foto_verarbeiten(
    tier_id: int,
    tierart_id: int | None,
    tierarten: list[dict[str, Any]],
    datei: Any,
    entfernen: bool,
    mitarbeiter_id: int | None,
    ist_admin: bool,
) -> None:
    """Fotoentfernen/-ersetzen NACH dem Speichern des Steckbriefs selbst.

    Reihenfolge wie in docs/image-management-plan.md Abschnitt 4 festgelegt: neue Datei immer
    vor der DB-Referenz hochladen, alte Datei immer erst NACH dem DB-Commit loeschen - die
    neuen Prozeduren sp_tier_foto_setzen/sp_tier_foto_loeschen committen selbst (wie
    sp_reservieren & co., siehe db.py), die Reihenfolge unten haelt sich daran.

    Ein Fehler hier laesst die bereits gespeicherten Steckbriefdaten unangetastet - nur das
    Foto selbst bleibt dann unveraendert, mit einer eigenen Fehlermeldung.

    Wichtig seit P9 (siehe context/ENTWICKLUNG.md Abschnitt 8f): mehrere Demo-Tiere koennen
    denselben speicher_schluessel teilen (keine Eindeutigkeit mehr auf dieser Spalte) - vor dem
    physischen Loeschen wird deshalb erst geprueft, ob noch ein anderes Tier denselben
    Schluessel nutzt (queries.tier_bild_schluessel_in_benutzung), sonst wuerde ein geteiltes
    Demo-Foto fuer alle anderen Tiere mitverschwinden. Ein frisch von hier hochgeladener,
    UUID-basierter Schluessel kann dagegen nie geteilt sein - fuer dessen Aufraeumen bei einem
    DB-Fehler (siehe unten) ist die Pruefung deshalb nicht noetig.
    """
    speicher = bildspeicher.speicher()
    if entfernen:
        try:
            alter_schluessel = queries.tier_foto_loeschen(tier_id, mitarbeiter_id, ist_admin)
        except db.DatenbankFehler as fehler:
            bausteine.fehler_anzeigen(fehler)
            return
        if alter_schluessel and not queries.tier_bild_schluessel_in_benutzung(alter_schluessel):
            speicher.loeschen(alter_schluessel)
        return

    if datei is None:
        return

    geprueft = _bild_validieren(datei)
    if geprueft is None:
        return
    inhalt, content_type = geprueft

    tierart_name = next((t["name"] for t in tierarten if t["id"] == tierart_id), None)
    if tierart_name is None:
        st.error("Foto konnte nicht gespeichert werden: Tierart unbekannt.")
        return
    try:
        ordner = bildspeicher.tierart_ordner(tierart_name)
    except ValueError as fehler:
        st.error(str(fehler))
        return

    try:
        neuer_schluessel = speicher.hochladen(ordner, tier_id, inhalt, content_type)
    except Exception as fehler:  # z. B. Azure-SDK-/Netzwerkfehler, siehe ui/bildspeicher.py
        st.error(f"Foto konnte nicht gespeichert werden: {fehler}")
        return
    try:
        alter_schluessel = queries.tier_foto_setzen(
            tier_id, neuer_schluessel, content_type, len(inhalt),
            ist_ki_generiert=False, mitarbeiter_id=mitarbeiter_id, ist_admin=ist_admin,
        )
    except db.DatenbankFehler as fehler:
        # Die neue Datei ist bereits geschrieben, aber nie referenziert worden - verwaist sie
        # entsteht kein Korrektheitsproblem, nur verschwendeter Speicher (siehe Plan
        # Abschnitt 4). Bestmoeglicher Aufraeumversuch, ohne einen zweiten Fehler zu riskieren.
        try:
            speicher.loeschen(neuer_schluessel)
        except Exception:
            pass
        bausteine.fehler_anzeigen(fehler)
        return
    if alter_schluessel and not queries.tier_bild_schluessel_in_benutzung(alter_schluessel):
        speicher.loeschen(alter_schluessel)


def zeige() -> None:
    auth.require(auth.MITARBEITER)
    standort_id = auth.standort_id()

    st.title("Tiere verwalten")

    # Flash-Pattern: st.success() unmittelbar vor st.rerun() wuerde nie sichtbar gerendert
    # werden (der Rerun bricht den aktuellen Durchlauf sofort ab). Die Meldung wird deshalb
    # beim Speichern/Loeschen nur in session_state abgelegt und hier, am Anfang des naechsten
    # Durchlaufs, einmalig ausgelesen, angezeigt und wieder entfernt.
    flash = st.session_state.pop(_FLASH_KEY, None)
    if flash:
        st.success(flash)

    reiter_liste, reiter_neu = st.tabs(["Tiere am Standort", "Neues Tier aufnehmen"])

    with reiter_liste:
        _liste(standort_id)
    with reiter_neu:
        _formular(None, standort_id)


def _liste(standort_id: int | None) -> None:
    status = st.selectbox(
        "Status",
        [None, "verfuegbar", "reserviert", "vermittelt", "nicht_vermittelbar", "verstorben"],
        format_func=lambda w: "Alle" if w is None else labels.TIERSTATUS[w],
    )
    try:
        tiere = queries.tiere(nur_verfuegbar=False, standort_id=standort_id, status=status)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    if not tiere:
        st.info("Keine Tiere gefunden.")
        return

    auswahl = st.selectbox(
        "Tier auswählen",
        [t["id"] for t in tiere],
        format_func=lambda i: next(
            f"{t['tiername']} ({t['tierart']}) – {labels.anzeige(t['status'], labels.TIERSTATUS)}"
            for t in tiere if t["id"] == i
        ),
    )
    bausteine.tabelle(
        tiere, ["id", "tiername", "tierart", "rasse", "groesse", "status", "alter_jahre"]
    )

    if auswahl is None:
        return
    st.divider()
    _detail(auswahl)


def _detail(tier_id: int) -> None:
    tier = queries.tier(tier_id)
    if tier is None:
        return

    kopf, rest = st.columns([1, 3])
    with kopf:
        bausteine.tier_kopf(tier)
    with rest:
        st.markdown(f"### {tier['tiername']}")
        st.caption(bausteine.tier_merkmale(tier))
        st.markdown(
            f"**Status:** {labels.anzeige(tier['status'], labels.TIERSTATUS)} · "
            f"**Standort:** {tier['standort']} · "
            f"**Geschlecht:** {labels.anzeige(tier['geschlecht'], labels.GESCHLECHT)}"
        )
        if tier.get("beschreibung"):
            st.write(tier["beschreibung"])

    merkmale = st.columns(3)
    with merkmale[0]:
        st.markdown("**Charakter**")
        for eintrag in queries.tier_charakter(tier_id):
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])}")
    with merkmale[1]:
        st.markdown("**Bedürfnisse**")
        for eintrag in queries.tier_beduerfnisse(tier_id):
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])}")
    with merkmale[2]:
        st.markdown("**Gesundheit**")
        for eintrag in queries.tier_gesundheit(tier_id):
            zusatz = "bestätigt" if eintrag["bestaetigt"] else "nicht bestätigt"
            belastend = " · belastend" if eintrag["belastend"] else ""
            st.markdown(f"- {labels.mit_umlauten(eintrag['name'])} ({zusatz}{belastend})")

    with st.expander("Passende Menschen zu diesem Tier"):
        try:
            vorschlaege = queries.vorschlaege_fuer_tier(tier_id)
        except db.DatenbankFehler as fehler:
            bausteine.fehler_anzeigen(fehler)
            vorschlaege = []
        if not vorschlaege:
            st.caption("Keine Vorschläge – das Tier ist nicht verfügbar oder niemand passt.")
        for vorschlag in vorschlaege:
            score = float(vorschlag["match_prozent"])
            with st.container(border=True):
                oben, wert = st.columns([4, 1])
                with oben:
                    st.markdown(f"**{vorschlag['pseudonym']}** (Profil {vorschlag['interessent_id']})")
                    st.caption(
                        f"Wohnbezirk: {vorschlag.get('interessenten_bezirk') or 'unbekannt'}"
                        + (f" · rund {float(vorschlag['entfernung_km']):.0f} km"
                           if vorschlag.get("entfernung_km") is not None else "")
                    )
                with wert:
                    st.markdown(
                        f'<span class="{bausteine.score_klasse(score)}">{score:.1f} %</span>',
                        unsafe_allow_html=True,
                    )
                bausteine.kriterien_anzeigen(
                    queries.kriterien(tier_id, vorschlag["interessent_id"])
                )

    with st.expander("Tier bearbeiten"):
        _formular(tier_id, tier["standort_id"])

    with st.expander("Tier löschen"):
        st.write(
            "Ohne vorhandene Bewerbungshistorie wird das Tier vollständig gelöscht. Gab es "
            "schon mindestens eine Bewerbung, wird es stattdessen archiviert und bleibt in "
            "der Vorgeschichte beim Tierheim erhalten – eine vollständige Löschung ist dann "
            "nicht mehr möglich."
        )
        sicher = st.checkbox(
            "Ich bin sicher, dass dieses Tier gelöscht werden soll.",
            key=f"loeschen_sicher_{tier_id}",
        )
        if st.button(
            "Tier endgültig löschen", disabled=not sicher, key=f"loeschen_btn_{tier_id}"
        ):
            try:
                with st.spinner("Wird gelöscht …"):
                    ergebnis = queries.tier_loeschen(
                        tier_id, auth.mitarbeiter_id(), auth.rolle() == auth.ADMIN
                    )
            except db.DatenbankFehler as fehler:
                bausteine.fehler_anzeigen(fehler)
            else:
                st.session_state[_FLASH_KEY] = (
                    "Tier wurde gelöscht." if ergebnis == "geloescht"
                    else "Tier wurde archiviert, die Vorgeschichte bleibt beim Tierheim erhalten."
                )
                st.rerun()


def _formular(tier_id: int | None, standort_id: int | None) -> None:
    ist_admin = auth.rolle() == auth.ADMIN
    mitarbeiter_id = auth.mitarbeiter_id()

    # Idempotenz-Token fuer das Neuanlegen (tier_id is None): pro Formularinstanz einmal
    # erzeugt und ueber Reruns hinweg wiederverwendet (session_state uebersteht einen
    # st.rerun()), damit ein zweiter Klick/ein haengender Request kein zweites Tier anlegt -
    # siehe queries.tier_speichern/_token_reservieren fuer die eigentliche serverseitige
    # Sperre (tier_anlage_token, PK-Eindeutigkeit als Mutex). Bearbeiten bestehender Tiere
    # braucht keinen Token (UPDATE ist bereits idempotent).
    token_schluessel = f"tier_token_{tier_id or 'neu'}"
    if tier_id is None and token_schluessel not in st.session_state:
        st.session_state[token_schluessel] = uuid.uuid4().hex

    # Katalog-/Stammdaten, die nicht von der gewaehlten Tierart abhaengen, vor dem Formular
    # laden, damit ein DB-Fehler hier verstaendlich abgefangen werden kann, statt das Formular
    # halb aufgebaut abstuerzen zu lassen.
    try:
        rohdaten: dict[str, Any] = queries.tier_rohdaten(tier_id) if tier_id else {}
        tierarten = queries.tierarten()
        groessen = queries.groessen()
        pflegeaufwaende = queries.pflegeaufwaende()
        standorte = queries.standorte()
        charakterzuege = queries.charakterzuege()
        beduerfnisse = queries.beduerfnisse()
        tier_charakter_ids = (
            [e["id"] for e in queries.tier_charakter(tier_id)] if tier_id else []
        )
        tier_beduerfnis_ids = (
            [e["id"] for e in queries.tier_beduerfnisse(tier_id)] if tier_id else []
        )
        tier_gesundheit_ids = (
            [e["id"] for e in queries.tier_gesundheit(tier_id) if e["bestaetigt"]]
            if tier_id else []
        )
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return

    # Tierart bewusst AUSSERHALB des Formulars (AP6/AP7): st.form wertet alle Felder erst beim
    # Absenden aus - eine Tierart-Aenderung koennte die Rasse-/Gesundheitsmerkmal-Liste oder die
    # Gewichts-/Altersgrenzen unten sonst nie im selben Durchlauf filtern. Hier, ausserhalb des
    # Formulars, loest jede Auswahl sofort einen Rerun aus, der neue Wert steht direkt im
    # selben Durchlauf zur Verfuegung.
    tierart_key = f"tierart_{tier_id}"
    tierart_vorher_key = f"{tierart_key}_vorher"
    vorherige_tierart_id = st.session_state.get(tierart_vorher_key, rohdaten.get("tierart_id"))
    gewaehlte_tierart_id = formulare.auswahl(
        "Tierart", tierarten, rohdaten.get("tierart_id"), leer_text="Bitte wählen",
        hilfe="Bestimmt unten die wählbare Rasse sowie die Gewichts-/Altersgrenzen.",
        key=tierart_key,
    )
    if gewaehlte_tierart_id != vorherige_tierart_id:
        # Tierart gewechselt: eine zuvor gewaehlte Rasse bzw. bereits bestaetigte
        # Gesundheitsmerkmale koennten zur neuen Tierart nicht mehr passen (die gefilterte
        # Liste veraendert sich) - beide Widgets starten deshalb mit der neuen Liste frisch,
        # statt eine jetzt moeglicherweise gar nicht mehr angebotene alte Auswahl stehen zu
        # lassen.
        st.session_state.pop(f"rasse_{tier_id}", None)
        st.session_state.pop(f"ge_{tier_id}", None)
    st.session_state[tierart_vorher_key] = gewaehlte_tierart_id
    tierart_name = next((t["name"] for t in tierarten if t["id"] == gewaehlte_tierart_id), None)

    try:
        alle_rassen_roh = (
            queries.rassen(gewaehlte_tierart_id) if gewaehlte_tierart_id else queries.rassen()
        )
        gesundheitsmerkmale = queries.gesundheitsmerkmale(gewaehlte_tierart_id)
        grenzwerte = queries.grenzwerte(gewaehlte_tierart_id)
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return
    alle_rassen = (
        [{"id": r["id"], "name": r["name"]} for r in alle_rassen_roh]
        if gewaehlte_tierart_id
        else [{"id": r["id"], "name": f"{r['tierart']}: {r['name']}"} for r in alle_rassen_roh]
    )
    # Grenzwerte (AP7, tierartabhaengige Plausibilitaet): reine Vorab-Anzeige, die verbindliche
    # Pruefung liegt im Trigger auf `tier`. Ohne gewaehlte Tierart oder ohne hinterlegte Zeile
    # (z. B. waehrend einer noch nicht abgeschlossenen Migration) gelten unveraendert die
    # bisherigen, grosszuegigen Vorgaben als Fallback.
    gewicht_maximum = (
        float(grenzwerte["max_gewicht_kg"])
        if grenzwerte and grenzwerte.get("max_gewicht_kg") is not None
        else 200.0
    )
    geburtsdatum_minimum = (
        _vor_jahren(int(grenzwerte["max_alter_jahre"]))
        if grenzwerte and grenzwerte.get("max_alter_jahre") is not None
        else dt.date(1990, 1, 1)
    )
    # Verteidigung gegen Bestandsdaten ausserhalb der neuen, engeren Grenze (z. B. ein vor
    # Einfuehrung der Grenzwerttabelle gespeichertes Tier): st.date_input/number_input werfen
    # sonst eine Ausnahme, wenn der gespeicherte Wert ausserhalb von min_value/max_value liegt -
    # das darf ein bestehendes Bearbeiten-Formular nie zum Absturz bringen.
    vorhandenes_geburtsdatum = rohdaten.get("geburtsdatum")
    if vorhandenes_geburtsdatum and vorhandenes_geburtsdatum < geburtsdatum_minimum:
        geburtsdatum_minimum = vorhandenes_geburtsdatum
    vorhandenes_gewicht = rohdaten.get("gewicht_kg")
    if vorhandenes_gewicht is not None and float(vorhandenes_gewicht) > gewicht_maximum:
        gewicht_maximum = float(vorhandenes_gewicht)

    daten: dict[str, Any] = {}

    with st.form(f"tier_{tier_id or 'neu'}"):
        reiter = st.tabs(["Steckbrief", "Anforderungen", "Charakter & Bedürfnisse", "Gesundheit"])

        with reiter[0]:
            spalte_a, spalte_b = st.columns(2)
            with spalte_a:
                daten["name"] = st.text_input("Name", value=rohdaten.get("name") or "")
                daten["tierart_id"] = gewaehlte_tierart_id
                st.caption(
                    f"Tierart: {labels.mit_umlauten(tierart_name)}" if tierart_name
                    else "Tierart: oben auswählen"
                )
                # Rasse-Liste folgt oben live der gewaehlten Tierart (AP6/AP7 - siehe Auswahl
                # vor dem Formular). Die Datenbank prueft zusaetzlich, dass beides zusammenpasst
                # (zusammengesetzter Fremdschluessel fk_tier_rasse).
                # Pflichtfeld (AP7, tier.rasse_id ist NOT NULL) - "Mischling"/"unbekannte Art"
                # steht als Katalogeintrag je Tierart zur Verfuegung, wenn keine genaue Rasse
                # bekannt ist; es gibt also immer eine fachlich passende Auswahl.
                daten["rasse_id"] = formulare.auswahl(
                    "Rasse", alle_rassen, rohdaten.get("rasse_id"), leer_text="Bitte wählen",
                    key=f"rasse_{tier_id}")
                daten["groesse_id"] = formulare.auswahl(
                    "Größe", groessen, rohdaten.get("groesse_id"))
                daten["pflegeaufwand_id"] = formulare.auswahl(
                    "Pflegeaufwand", pflegeaufwaende, rohdaten.get("pflegeaufwand_id"))
            with spalte_b:
                # Standortberechtigung: normale Mitarbeitende duerfen nur am eigenen Standort
                # anlegen/bearbeiten - das Dropdown zeigt ihnen deshalb gar nicht erst eine
                # Auswahl ueber alle Standorte. Die eigentliche Durchsetzung liegt serverseitig
                # im DB-Trigger (tier_speichern setzt @pm_mitarbeiter_id/@pm_ist_admin); dies
                # hier ist nur die passende UI dazu, keine zusaetzliche Sicherheitsgrenze.
                eigener_standort_id = rohdaten.get("standort_id") or standort_id
                if ist_admin:
                    daten["standort_id"] = formulare.auswahl(
                        "Standort", standorte, eigener_standort_id, leer_text="Bitte wählen")
                else:
                    eigener_name = next(
                        (s["name"] for s in standorte if s["id"] == eigener_standort_id),
                        "unbekannt",
                    )
                    st.text_input(
                        "Standort", value=eigener_name, disabled=True,
                        help="Mitarbeitende können Tiere nur am eigenen Standort anlegen "
                             "oder bearbeiten.",
                    )
                    daten["standort_id"] = eigener_standort_id
                daten["geburtsdatum"] = st.date_input(
                    "Geburtsdatum", value=rohdaten.get("geburtsdatum"),
                    min_value=geburtsdatum_minimum, max_value=dt.date.today(), format="DD.MM.YYYY",
                    help="Die früheste zulässige Angabe richtet sich nach der oben gewählten "
                         "Tierart.")
                daten["geburt_geschaetzt"] = 1 if st.checkbox(
                    "Geburtsdatum geschätzt", value=bool(rohdaten.get("geburt_geschaetzt"))) else 0
                daten["geschlecht"] = st.selectbox(
                    "Geschlecht", ["weiblich", "maennlich", "unbekannt"],
                    index=["weiblich", "maennlich", "unbekannt"].index(
                        rohdaten.get("geschlecht") or "unbekannt"),
                    format_func=lambda w: labels.GESCHLECHT[w])
                daten["gewicht_kg"] = formulare.zahl(
                    "Gewicht in kg", rohdaten.get("gewicht_kg"), maximum=gewicht_maximum,
                    schritt=0.5,
                    hilfe="Die Obergrenze richtet sich nach der oben gewählten Tierart.")
            daten["beschreibung"] = st.text_area(
                "Beschreibung", value=rohdaten.get("beschreibung") or "")

            st.markdown("**Foto**")
            if tier_id is None:
                st.caption(
                    "Ein Foto kann ergänzt werden, sobald das Tier gespeichert ist – "
                    "dafür anschließend „Tier bearbeiten“ öffnen."
                )
                foto_datei = None
                foto_entfernen = False
            else:
                bild_info = queries.tier_bild_fuer(tier_id)
                if bild_info and bild_info.get("speicher_schluessel"):
                    try:
                        aktuelle_url = bildspeicher.speicher().url_fuer(
                            bild_info["speicher_schluessel"]
                        )
                    except Exception:
                        # Erzeugen der Adresse fehlgeschlagen (z. B. Azure-Verbindungsfehler) -
                        # wie ein fehlendes Foto behandeln statt das Bearbeitungsformular
                        # abstuerzen zu lassen.
                        aktuelle_url = None
                    if aktuelle_url:
                        st.image(aktuelle_url, width=200)
                    foto_entfernen = st.checkbox(
                        "Aktuelles Foto entfernen", key=f"foto_entfernen_{tier_id}",
                        help="Hat Vorrang vor einem gleichzeitig ausgewählten neuen Foto.",
                    )
                else:
                    st.caption("Noch kein Foto hinterlegt.")
                    foto_entfernen = False
                foto_datei = st.file_uploader(
                    "Neues Foto hochladen (ersetzt ein vorhandenes)",
                    type=["jpg", "jpeg", "png", "webp"], key=f"foto_upload_{tier_id}",
                )

        with reiter[1]:
            spalte_a, spalte_b = st.columns(2)
            with spalte_a:
                daten["aktivitaet"] = formulare.stufe(
                    "Aktivitätslevel", rohdaten.get("aktivitaet"), minimum=1, maximum=5)
                daten["min_wohnflaeche"] = formulare.zahl(
                    "Mindestwohnfläche in m²", rohdaten.get("min_wohnflaeche"), maximum=500.0,
                    schritt=5.0)
                daten["min_zeit"] = formulare.zahl(
                    "Mindestbetreuung in Stunden/Tag", rohdaten.get("min_zeit"), maximum=24.0,
                    schritt=0.5)
                daten["max_allein"] = formulare.zahl(
                    "Höchstens allein in Stunden/Tag", rohdaten.get("max_allein"), maximum=24.0,
                    schritt=0.5)
                daten["min_erfahrung"] = formulare.erfahrung(
                    "Nötige Erfahrung mit dieser Tierart", rohdaten.get("min_erfahrung"),
                    hilfe="Bei Tieren ohne besondere Anforderung „Keine Erfahrung“ wählen – "
                         "dann blockiert fehlende Angabe beim Interessenten kein Matching.")
                daten["monatskosten"] = formulare.zahl(
                    "Erwartete Kosten pro Monat in €", rohdaten.get("monatskosten"),
                    maximum=3000.0, schritt=10.0)
            with spalte_b:
                daten["garten_noetig"] = formulare.ja_nein(
                    "Garten nötig?", rohdaten.get("garten_noetig"), key=f"g_{tier_id}")
                daten["treppen_vermeiden"] = formulare.ja_nein(
                    "Treppen vermeiden?", rohdaten.get("treppen_vermeiden"), key=f"t_{tier_id}")
                daten["medizin_noetig"] = formulare.ja_nein(
                    "Medizinische Versorgung nötig?", rohdaten.get("medizin_noetig"),
                    key=f"m_{tier_id}")
            st.markdown("**Verträglichkeit**")
            vertraeglich = st.columns(4)
            with vertraeglich[0]:
                daten["kinder_ok"] = formulare.ja_nein("Kinder", rohdaten.get("kinder_ok"),
                                                       key=f"ki_{tier_id}")
            with vertraeglich[1]:
                daten["hund_ok"] = formulare.ja_nein("Hunde", rohdaten.get("hund_ok"),
                                                     key=f"hu_{tier_id}")
            with vertraeglich[2]:
                daten["katze_ok"] = formulare.ja_nein("Katzen", rohdaten.get("katze_ok"),
                                                      key=f"ka_{tier_id}")
            with vertraeglich[3]:
                daten["kleintiere_ok"] = formulare.ja_nein(
                    "Kleintiere", rohdaten.get("kleintiere_ok"), key=f"kl_{tier_id}")

        with reiter[2]:
            charakter_ids = formulare.mehrfachauswahl(
                "Charakterzüge", charakterzuege, tier_charakter_ids, key=f"ch_{tier_id}")
            beduerfnis_ids = formulare.mehrfachauswahl(
                "Verbindliche Bedürfnisse", beduerfnisse, tier_beduerfnis_ids,
                key=f"be_{tier_id}",
                hilfe="Diese Bedürfnisse müssen Interessenten ausdrücklich bestätigen.")

        with reiter[3]:
            st.caption(
                "Nur Merkmale, die zur gewählten Tierart passen, stehen hier zur Auswahl "
                "(allgemeine Merkmale wie Medikamentengabe gelten für jede Tierart)."
            )
            gesundheit_ids = formulare.mehrfachauswahl(
                "Bestätigte Gesundheitsmerkmale", gesundheitsmerkmale, tier_gesundheit_ids,
                key=f"ge_{tier_id}",
                hilfe="Was hier ausgewählt ist, gilt als vom Tierheim bestätigt zutreffend.")

        gespeichert = st.form_submit_button(
            "Änderungen speichern" if tier_id else "Tier aufnehmen", type="primary")

    if not gespeichert:
        return
    if not daten["name"].strip() or not daten["tierart_id"] or not daten["standort_id"]:
        st.error("Name, Tierart und Standort werden gebraucht.")
        return
    if not daten["rasse_id"]:
        st.error(
            "Bitte eine Rasse auswählen – ist sie unbekannt, bitte „Mischling“ bzw. "
            "„unbekannte Art“ der jeweiligen Tierart wählen."
        )
        return
    # Clientseitige Vorwegnahme von ck_tier_tagesstunden (analog fragebogen.py) - erspart
    # eine Runde zur Datenbank, wenn beides zusammen schon offensichtlich zu viel ist.
    if (
        daten["min_zeit"] is not None
        and daten["max_allein"] is not None
        and daten["min_zeit"] + daten["max_allein"] > 24
    ):
        st.error(
            "Mindestbetreuung und Alleinzeit dürfen zusammen höchstens 24 Stunden ergeben."
        )
        return

    anlage_token = st.session_state.get(token_schluessel) if tier_id is None else None
    try:
        with st.spinner("Wird gespeichert …"):
            neue_id = queries.tier_speichern(
                daten, charakter_ids, beduerfnis_ids, tier_id,
                mitarbeiter_id=mitarbeiter_id, ist_admin=ist_admin, anlage_token=anlage_token,
                gesundheit_ids=gesundheit_ids,
            )
    except db.DatenbankFehler as fehler:
        bausteine.fehler_anzeigen(fehler)
        return
    # Fotoverarbeitung NACH dem erfolgreichen Speichern des Steckbriefs selbst, siehe
    # _foto_verarbeiten-Docstring fuer die Reihenfolge-Begruendung. Beim Neuanlegen
    # (tier_id war None) sind foto_datei/foto_entfernen oben bewusst leer geblieben - hier
    # unten dann einfach nichts zu tun, mit der neuen `neue_id` waere es aber moeglich.
    if foto_datei is not None or foto_entfernen:
        with st.spinner("Foto wird verarbeitet …"):
            _foto_verarbeiten(
                neue_id, daten["tierart_id"], tierarten, foto_datei, foto_entfernen,
                mitarbeiter_id, ist_admin,
            )
    if tier_id is None:
        # Verbrauchten Token entfernen, damit das naechste "Neues Tier aufnehmen" einen neuen
        # bekommt - sonst wuerde ein zweites, tatsaechlich neues Tier wegen desselben Tokens
        # faelschlich als Duplikat der Idempotenzsperre behandelt.
        st.session_state.pop(token_schluessel, None)
    # Flash-Pattern statt st.success() direkt vor st.rerun() (siehe zeige()) - sonst wird die
    # Meldung durch den sofortigen Rerun nie sichtbar gerendert.
    st.session_state[_FLASH_KEY] = f"Gespeichert (Tier-Nr. {neue_id})."
    st.rerun()
