# Ideenliste

Gesammelte Ideen für später – noch nicht umgesetzt.

---

## Kampf & Effekte

### Glasbruch beim Haltungsbruch
*Inspiration: Clair Obscur: Expedition 33*

Wenn die Haltung des Gegners bricht (Leiste erreicht 100, Gegner taumelt), zerspringt das Bild wie Glas.

- Aktuelles Bild einfrieren und auf vorbereitete Scherben legen (Voronoi-Muster oder fertige Scherben-Meshes)
- Scherben fliegen mit Drehung, Lichtreflexen und Glitzer-Partikeln auseinander, dazu kurze Zeitlupe und ein Kamera-Ruck
- Dahinter ist die Kampfszene sofort wieder zu sehen, der Gegner taumelt
- **Wo im Code:** Auslöser ist `_add_posture()` in `scripts/combat/battle.gd` (gibt `broke = true` zurück). Die Inszenierung des Todesstoßes in `scripts/combat/finisher_fx.gd` zeigt, wie Zeitlupe und Kamerafahrt schon gelöst sind.
- **Machbarkeit in Godot:** gut machbar

### Papierriss beim Kampfeinstieg statt Spirale
*Inspiration: Persona 5 Royal*

Statt des jetzigen Wirbels reißt das Bild der Welt auf wie ein Stück Papier. Durch die Risse und Schnipsel ist die Arena dahinter schon zu sehen.

- Ausgefranste Risskanten mit leicht hellem Papierrand und etwas Schatten, damit es nach Papier aussieht
- Schnipsel können sich einrollen oder wegfliegen, die Arena scheint durch die Lücken
- **Wo im Code:** `loading_screen/battle_transition.gd` mit den Shadern `encounter.gdshader` (jetziger Wirbel) und `encounter_reveal.gdshader` (Lichtkreis). Der Übergang friert schon jetzt das Weltbild ein und tauscht darunter die Szene. Für den Papierriss wird statt Wirbel → Licht → Lichtkreis das eingefrorene Bild direkt über der neuen Arena aufgerissen.
- **Machbarkeit in Godot:** gut machbar (ein Shader mit Rissmuster oder Papierstücke als einzelne Flächen)

---

## Welt & Grafik

### Wind-Shader für Pflanzen
Gras, Büsche, Farne und Baumkronen bewegen sich sanft im Wind, das Gras in Wellen wie bei einer Böe. Der Urwald würde dadurch deutlich lebendiger wirken.

- Selbst schreiben (wie `shaders/jungle_water.gdshader`) und auf die vorhandenen Modelle des Stylized Nature MegaKit legen
- Alternative: Source-Version des MegaKit (ab 14,99 $) enthält fertige Wind-Shader für Godot und die restlichen 48 Modelle

### Palmen für ein späteres Strand- oder Insel-Gebiet
Das *Ultimate Stylized Nature Pack* von Quaternius (gratis) hat Palmen. Vorher prüfen, ob sein älterer Stil zu den MegaKit-Modellen passt.

---

## Organisatorisches

- [ ] Repo auf privat stellen und vorher Deminus als Mitarbeiter einladen (Settings → Collaborators, dann Settings → General → Danger Zone → Change visibility). Grund: Die Lizenz der Quaternius-Assets verbietet das Weitergeben der rohen Dateien.
- [ ] Optional: Quaternius in den Credits nennen (nicht verpflichtend, aber nett)
