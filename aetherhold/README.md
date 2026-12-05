# Aetherwake – Aetherhold (Main-Hub-Prototyp)

Begehbarer Prototyp des Main Hubs **Aetherhold** für Godot 4.7, getestet mit Godot 4.7.2.
Die Gebäude, Anker, Bäume und Kleinteile stammen aus dem **Blender-Baukasten**
(`aetherwake_hub_kit.py`) und liegen als .glb in `assets/models/`. Platz, Brücken, Treppe,
Himmel, Strahlen und Effekte sind in Godot gebaut.

## Starten

1. Godot 4.7 öffnen und im Projektmanager auf **Importieren** klicken.
2. Diesen Ordner wählen, genauer gesagt die Datei `project.godot`.
3. Mit **F5** starten. Beim ersten Start kompiliert Godot die Shader, das kann ein paar Sekunden dauern.

## Steuerung

| Taste | Aktion |
| --- | --- |
| WASD / Pfeiltasten | laufen |
| Maus | umsehen |
| Leertaste | springen |
| Shift | rennen |
| E | benutzen (Anker, Shard-Tor, Hallen, Markt …) |
| U | nächsten Shard freischalten (Demo, nach dem letzten wieder zurücksetzen) |
| K | Angriff in Akt 3 an/aus: Der Leerenriss öffnet sich |
| H | Hilfe ein-/ausblenden |
| Esc | Maus freigeben (Klick fängt sie wieder) |

## Was drin ist

- **Hauptplatz** mit poliertem Marmorboden, Goldringen, Wasserkanal und Balustrade
- **Aether-Pfeiler** mit Kern, drehenden Ringen, Halo und Strahl hinauf zum **Siegel des Leerenriss**
- **Shard-Tor** vor dem Pfeiler: Für jeden befreiten Shard leuchtet ein Edelstein
- **Sechs Shard-Anker**, also die Teleporter. Befreit: Farbe, Portal, Lichtstrahl zur schwebenden Insel. Gesperrt: grau, die Insel ist farblos
- **Sechs schwebende Shards** am Himmel: Ashen Frontier, Frostschleier, Sturmspitzen, Wilder Hain, Versunkenes Archiv, Totenmark
- **Ratssaal**, fünf **Ordenshallen** (Elementalist, Spellblade, Arcanist, Mystic, Invoker), **Markt & Schmiede**, **Archiv**, **Arena der Echos** mit Lichtbrücke, **Wake-Quartier** (als Platzhalter)
- **Aufstieg** mit Treppe und Ankunftsbalkon (Spawn), Lavendelbäume, aufwärts fließende **Aether-Fälle**, Wolkenmeer, Funken in der Luft
- Goldene-Stunde-Himmel als eigener Shader, im Angriffsmodus kippt er nach Magenta

## Aufbau

```
scenes/aetherhold.tscn   Hauptszene (alles sichtbar und editierbar im Editor)
scenes/player.tscn       Spielfigur mit Kamera
scripts/hub.gd           Fortschritt, Angriffsmodus, Reisen
scripts/anchor.gd        ein Shard-Anker (Teleporter)
scripts/player.gd        Third-Person-Steuerung inkl. automatischem Stufensteigen
scripts/ui.gd            Hinweise, Prompts, Titel, Blende
scripts/info_zone.gd     Bereiche mit E-Info (Hallen, Markt …)
scripts/shard_gate.gd    Edelsteine im Shard-Tor
scripts/spin.gd, bob.gd, flicker.gd   kleine Animationen
shaders/                 Himmel, Wolkenmeer, Strahlen, Portale, Nordlicht, Boden
```

## Modelle aus dem Blender-Baukasten

27 Modelle in `assets/models/`: sechs Shard-Anker, Aether-Pfeiler, Shard-Tor, fünf Ordenshallen,
Ratssaal, Archiv, Schmiede, drei Marktstände, Arena der Echos, Balustrade, Laterne, Bannermast,
zwei Lavendelbäume und zwei Inselfelsen.

**Neu exportieren:** Im Blender-Skript `EXPORT_DIR` auf den Ordner `assets/models/` dieses Projekts setzen
und das Skript ausführen. Godot lädt die geänderten Modelle beim nächsten Fokus automatisch neu.

**Namen, auf die die Godot-Skripte achten** (beim Umbauen in Blender bitte beibehalten):

| Name im Modell | Wofür |
| --- | --- |
| `Portal` | bekommt in Godot den Portal-Shader |
| `Kristall`, `Kristall_Splitter` | drehen sich im Anker, Ursprung in der Kristallmitte |
| `Gimbal_A`, `Gimbal_B` | Messingringe am Archiv-Anker, drehen sich |
| `Gem_<shard>` | Edelsteine im Shard-Tor, leuchten bei Fortschritt |
| `Kern_RingA`, `Kern_RingB`, `Echo_Kristall` | drehen sich im Pfeiler und in der Arena |
| Endung `-col` (z. B. `Sitzreihen-col`) | Godot erzeugt daraus automatisch Kollisionen |

Alles mit Leucht-Material im Anker erlischt automatisch, solange der Shard gesperrt ist.

## Anpassen

- **Startfortschritt:** Knoten `Aetherhold` anklicken und im Inspector `Unlocked` ändern.
- **Echtes Gebiet anbinden:** Einen Anker unter `Anchors` wählen und bei `Target Scene` die Gebietsszene eintragen,
  z. B. `res://scenes/ashen_frontier.tscn`. Dann lädt die Reise diese Szene statt des Platzhalters.
- **Farben eines Shards:** `Shard Color` am jeweiligen Anker. Strahl und Portal haben eigene Shader-Materialien.
- **Modelle ersetzen:** Die Grundformen sind normale `MeshInstance3D`-Knoten. Ihr könnt eure Meshy-Modelle (.glb)
  daneben einfügen und die Platzhalter löschen.
- **Schwächere Rechner:** Im Knoten `WorldEnvironment` SSR und SSAO ausschalten oder unter
  Projekt › Projekteinstellungen › Rendering auf „Mobile“ umstellen.
