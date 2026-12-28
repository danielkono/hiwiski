---
title: Kalender
url: /de/funktionen/kalender/
weight: 20
scene: calendar-week
lead: Liste, Woche und Monat, mehrere Kalender, Serien und ICS.
---

## Drei Ansichten

Liste, Woche und Monat. Die Woche zeigt nur die Stunden, in denen etwas los ist; lange leere Abschnitte werden übersprungen. Dadurch passt die ganze Woche auf einen Bildschirm.

{{< scene name="calendar-week" live=true height=560 >}}Die Woche der Beispielfamilie.{{< /scene >}}

## In der Woche planen

Tippe in eine freie Stunde, um dort einen Termin anzulegen. Ziehe ihn auf eine andere Zeit oder einen anderen Tag; auf das Band über den Stunden gezogen wird er ganztägig. Bei einer Serie fragt die App, ob nur dieser Termin, dieser und alle folgenden oder die ganze Serie gemeint ist.

## Mehrere Kalender

Einer pro Person oder Thema, jeder mit eigener Farbe, eigener Freigabe und auf Wunsch einer Standard-Erinnerung. Aufgaben mit Fälligkeit stehen an ihrem Tag mit im Kalender.

{{< scene name="calendar-month" height=520 >}}Der Monat mit Punkten pro Termin und Balken für mehrtägige.{{< /scene >}}

## Serien und Ferien

Wiederholungen von „alle zwei Wochen“ bis „am letzten Freitag im Monat“. Schulferien werden einmal als Band über der Liste angezeigt statt an jedem einzelnen Tag.

## Import und Export

Abonniere ICS-Kalender wie Schulferien oder die Müllabfuhr, importiere einmalig eine `.ics`-Datei oder gib eigene Kalender als ICS-Adresse frei, zum Beispiel für Omas Handy.

## So geht's

{{< steps id="woche-planen" title="Die Woche planen: Termine anlegen und verschieben" >}}
1. Öffne den Kalender und wähle oben im Ansichtsmenü **Woche**.
2. Tippe in eine freie Stunde: Dort entsteht ein Termin von 30 Minuten. Gib einen Titel ein und speichere.
3. Halte einen Termin gedrückt und ziehe ihn auf eine andere Zeit oder einen anderen Tag. Der Umriss zeigt, wo er landet.
4. Ziehst du ihn auf das Band über den Stunden, wird er ganztägig.

{{< scene name="calendar-week" live=true height=560 >}}Probier es aus: Verschieb einen Termin auf morgen.{{< /scene >}}

*Am Desktop* ziehst du direkt mit der Maus. Fährst du über einen Termin, klappt er zu einer Karte mit allen Details auf.
{{< /steps >}}

{{< steps id="kalender-abonnieren" title="Schulferien und Müllabfuhr abonnieren" >}}
*Du brauchst:* einen Server – er holt abonnierte Kalender regelmäßig, auch wenn kein Gerät online ist.

1. Öffne den Kalender und tippe auf das Zahnrad (**Kalender verwalten**).
2. Tippe unter **Abonnierte Kalender (ICS)** auf **Abo hinzufügen**.
3. Füge die ICS-Adresse ein, die Schule oder Gemeinde anbieten. Die Vorschau zeigt den Namen und die nächsten Termine.
4. Wähle Farbe, Aktualisierung und wer den Kalender sehen soll, dann **Speichern**.

{{< scene name="calendar-subscribe" height=520 >}}Ein neues Abonnement mit Vorschau.{{< /scene >}}
{{< /steps >}}

{{< steps id="kalender-fuer-oma" title="Oma den Familienkalender geben" >}}
Oma braucht kein Konto: Sie abonniert eine Adresse in ihrem eigenen Kalender.

1. Öffne **Kalender verwalten** und tippe unter **Eigene ICS-Links** auf **Link anlegen**.
2. Wähle die Kalender, die drin sein sollen, und ob Oma alles oder **Nur frei/belegt** sieht.
3. Kopiere die Adresse und richte sie auf Omas Handy als Kalender-Abonnement ein.
4. Den Link kannst du jederzeit widerrufen.

Ein Kalender, den jemand anderes mit dir teilt, kommt nur in deinen Link, wenn sein Besitzer es erlaubt: in den Einstellungen des Kalenders, **Mitglieder dürfen ihn als Link teilen**. Sonst ist er unter **Link anlegen** ausgegraut. Der Besitzer sieht dort, in wessen Links der Kalender steckt, und kann ihn aus jedem herausnehmen.

{{< scene name="ics-link" height=440 >}}Eigene ICS-Links.{{< /scene >}}

*Hinweis:* Omas Handy muss den Server dafür erreichen können.
{{< /steps >}}

## Gut zu wissen

- Erinnerungen sind lokale Benachrichtigungen der Apps; im Browser gibt es keine.
- Unter Android 14 und neuer kommt eine Erinnerung nur dann auf die Minute, wenn Hiwiski in den Einstellungen des Telefons **Wecker und Erinnerungen** erlaubt ist. Sonst darf Android sie bis zu einer Stunde später zustellen.
- Beim Abmelden verschwinden die Erinnerungen vom Gerät. Wer sie weiter bekommen möchte, bis sich wieder jemand anmeldet, stellt das unter **Konto → Anpassen** ein.
- Abonnierte Kalender sind schreibgeschützt.
- Abonnements, Importe und ICS-Links brauchen einen Server.
