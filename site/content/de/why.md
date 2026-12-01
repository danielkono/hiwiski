---
title: Warum Hiwiski
url: /de/warum/
lead: Wofür Hiwiski gebaut ist – und wofür bewusst nicht.
---

## Wie es dazu kam

Mit der Geburt meines Sohnes wurde es nötig, unseren Alltag besser zu organisieren. Inspiriert von Immich wollte ich etwas Ähnliches selbst bauen. Da ich nicht viel freie Zeit habe, wollte ich herausfinden, wie weit ich mit KI komme, und das Projekt nutzen, um alle Bereiche einer solchen Software kennenzulernen: vom Hosting einer Website über einen VPS bis zur Veröffentlichung in den App Stores. Als Nebenprodukt haben wir jetzt zu Hause eine App, mit der wir im chaotischen Alltag weniger vergessen, den Einkauf vorausplanen und wichtige Informationen lokal statt in irgendeiner Cloud haben. Mein NAS ist nicht öffentlich erreichbar, deshalb konzentriere ich mich auf die Offline-Funktionalität.

— Daniel

## Grundsätze

**Offline nutzbar.** Die Apps sollen auch ohne den Server funktionieren. Abends sind alle zu Hause, dann synchronisieren sich alle Geräte.

**Plattformunabhängig.** Jede Plattform soll abgedeckt sein, damit alle Hiwiski nutzen können. Web-Version und App sind nahezu identisch. Auch unterschiedliche Versionen sollen weiterhin zusammen funktionieren.

**Einfachheit.** Ein einfaches Docker-Setup, alles andere wird in der App eingerichtet. Wenn du möchtest, kannst du die App auch ohne Server nutzen.

## Deine Daten bleiben bei dir

Keine Cloud, kein Konto bei einem Anbieter, keine Telemetrie. Die Protokolle bleiben auf deinem Server und verlassen ihn nur, wenn du sie selbst verschickst. Wie Backups und ein Umzug auf einen anderen Rechner funktionieren, steht unter [Einrichtung]({{< relref "setup" >}}).

## Was Hiwiski nicht ist

- **Keine Dateiablage.** Bilder an Rezepten und Seiten ja, ein Ordnerbaum für beliebige Dateien nein. Dafür gibt es bessere Projekte.
- **Keine Push-Nachrichten.** Keine zusätzlichen Dienste: Benachrichtigungen erzeugt die App selbst.
- **Eine Instanz pro Familie.** Der Server ist nicht mandantenfähig. Es ist ein Hobbyprojekt für Familien.
- **Keine Werbung und keine Pro-Version.**

## Häufige Fragen {#faq}

Die Fragen, die in der Self-Hosting-Community am häufigsten kommen – und meine Antworten darauf.

### Hast du Hiwiski mit KI programmiert?

Ja, das meiste ist „vibe-coded“ – mit der Prämisse, Agentic Engineering in allen Bereichen auszuprobieren. Die App habe ich teilweise selbst reviewt, der Server ist nahezu komplett von Claude geschrieben. Mit meiner begrenzten Zeit wäre das Projekt ohne KI nicht realisierbar. Ich habe mich trotzdem fest vorgenommen, Hiwiski weiter zu pflegen und meine Ideen darin zu verwirklichen.

### Warum nicht einfach Nextcloud, Home Assistant oder Mealie?

Viele Tools, die ich mir angesehen habe, konzentrieren sich auf ein einzelnes Gebiet. Aus meinem Entwickleralltag finde ich YouTrack interessant, und manche Idee von dort ist in das Projekt eingeflossen. Derzeit ist Hiwiski in der Findungsphase: Ich lege die Grundbausteine, die sich dann für weitere Ideen einfach nutzen lassen. Die erste dieser Ideen ist die [digitale Pinnwand]({{< relref "features/pinboard" >}}), auf der sich jedes Familienmitglied austoben kann.

### Muss mein Server aus dem Internet erreichbar sein?

Nein. Der Fokus liegt stark auf dem Offline-Modus der Apps. Gerade Menschen, die nicht technikaffin sind, wollen ihr NAS nicht unbedingt aus dem Internet erreichbar machen. Die App soll aber nicht nur zu Hause bedienbar sein – deshalb spiegelt sie die Daten weitgehend auf dem Gerät und synchronisiert, sobald sie den Server wieder erreicht. Soll der Server doch aus dem Internet erreichbar sein, schalte vor dem ersten Start den [Einrichtungscode]({{< relref "setup/installation#setup-code" >}}) ein.

### Läuft das auf meinem NAS oder einem Raspberry Pi?

Überall, wo Docker läuft, auf amd64 oder arm64 – also auf den meisten NAS und Mini-PCs. Auf einem Raspberry Pi habe ich Hiwiski noch nicht getestet; für die Zukunft plane ich aber ein minimales Setup zu Demonstrationszwecken.

### Gibt es Single Sign-on mit OIDC oder LDAP?

Nein. Neue Mitglieder kommen per Einladung dazu und melden sich mit ihrem eigenen Passwort an. Falls Single Sign-on gewünscht wird, kommt es auf die [Roadmap]({{< relref "whats-new/roadmap" >}}).

### Telefoniert Hiwiski nach Hause?

Es gibt kein „Zuhause“. Der Server, auf dem Hiwiski läuft, ist die einzige Adresse, die die App interessiert – selbst Bilder von fremden Servern in einem Text lädt sie nicht von sich aus, sie erscheinen als Link. Und der Server funkt nirgendwohin. Nur für einen Import und für abonnierte Kalender muss er natürlich auf die jeweilige Zieladresse zugreifen.

### Was passiert, wenn ein Update schiefgeht?

Vor jedem Update legt der Server selbst ein Backup an, und die Images haben feste Versionen: Zurück geht es mit der alten Version in der `.env` ([Updates]({{< relref "setup/updates" >}})). Ein Backup lässt sich jederzeit wiederherstellen – auf derselben oder einer neueren Version, auch auf einem frisch aufgesetzten Server. Außerdem ist es maschinenlesbar: Darin liegen die Tabellen als JSON-Zeilen und alle Bilder, verschlüsselt als Standard-[age](https://age-encryption.org)-Datei.

### Was passiert mit meinen Daten, wenn du aufhörst?

Ich sammle keine Daten – sie liegen auf deinem Server. Sollte ich aufhören, veröffentliche ich das Projekt unter der MIT-Lizenz, und vielleicht findet sich ein neuer Maintainer. Aufhören habe ich aber nicht vor: Unseren Anwendungsfall zu Hause gibt es erst seit Kurzem, und er wird noch lange bestehen.

### Was kostet das, und wie kann ich das Projekt unterstützen?

Der Server ist für die nicht-kommerzielle Nutzung kostenlos, und die Web-App bringt er gleich mit. Die Apps sind in den App Stores kostenpflichtig – wer das Projekt unterstützen will, kauft sie dort. Einmal gekauft, nutzt sie die ganze Familie: über die Familienfreigabe bei Apple und die Familienmediathek bei Google, jeweils auf der Plattform, auf der gekauft wurde. Geteilt wird dabei nur der Kauf – jeder installiert die App auf seinem eigenen Gerät und meldet sich mit seinem eigenen Konto an. Damit kann ich vielleicht die Nebenkosten decken, und das reicht mir; Spenden oder Sponsoren möchte ich nicht. Kostenlos gibt es die Apps als [Testversion]({{< relref "apps" >}}) über TestFlight und Google Play, oder du baust sie selbst. Hiwiski ist ein Projekt, um zu lernen und meine Ideen zu verwirklichen.

### Ist das Open Source?

Nein, nicht im Sinne der OSI: Hiwiski ist „source-available“. Wenn du Interesse hast, kannst du dir den Code auf [GitHub]({{< param "github" >}}) ansehen oder ihn von deinem Agenten reviewen lassen.

### Warum nimmst du keine Pull Requests an?

Hauptsächlich aus Zeitmangel, und weil das Projekt noch in der Findungsphase ist. Später wären Pull Requests mit einem Contributor License Agreement (CLA) möglich – dagegen habe ich nichts.

## Lizenz und Projekt

Hiwiski steht unter der [PolyForm Noncommercial License]({{< relref "license" >}}): frei für die private und nicht kommerzielle Nutzung. Pull Requests nehme ich derzeit nicht an. Alles zur Entwicklung – Fehler, Wünsche, Fragen – läuft über [GitHub]({{< param "github" >}}).
