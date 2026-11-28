<!--
@license
Copyright (c) audanika

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Die installierte Laufzeit von Windows MIDI Services finden

## Motivation

- Windows 11 25H2 bringt den MIDI-Dienst mit, aber nicht die App-API
  `Windows.Devices.Midi2`; Nutzer bekommen sie vom offiziellen
  Installationsprogramm von Windows MIDI Services,
  [aka.ms/midi](https://aka.ms/midi)
- Dieses Programm legt `Windows.Devices.Midi2.dll` und ihre `.pri` nach
  `C:\Program Files\Windows MIDI Services\Tools` und registriert keine
  WinRT-Klasse
- C++/WinRT sucht die Bibliothek einer nicht registrierten Klasse nur neben
  der ausführbaren Datei und in System32, nicht über `PATH`. Darum meldete
  der Shim nur Byte-Ports, obwohl Windows MIDI Services installiert war
- Apps sollen UMP-Endpunkte und virtuelle Geräte bekommen, sobald der
  Nutzer Windows MIDI Services installiert hat, ohne die DLL selbst
  mitzuliefern

## Strategie

- Jeden Ort, der heute funktioniert, zuerst behalten: eine registrierte
  Klasse, eine DLL neben der ausführbaren Datei, System32, eine vorher von
  der App geladene DLL
- Erst wenn diese scheitern, im Ordner der Installation suchen
- Diesen Ordner aus dem nehmen, was das Installationsprogramm einträgt,
  nicht aus einem festen Pfad
- Die DLL einmal über ihren vollen Pfad laden und C++/WinRT sie für jede
  weitere Klasse unter den geladenen Modulen finden lassen
- Die Pfadlogik in den portablen Kern legen, wo sie auf jeder Plattform
  testbar ist

## Realisierung 1: Der Ordner der Installation

- Das Installationsprogramm trägt seine Programme unter
  `HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows MIDI Services\Desktop App SDK Runtime`
  ein; `MidiDiag` und `MidiConsole` enthalten volle Pfade von Programmen
  im Ordner der DLL
- `FindInstalledMidi2Library` in `aud_midi_windows_core.h` versucht
  `MidiDiag`, dann `MidiConsole`, und liefert die DLL des ersten Ordners,
  der sowohl `Windows.Devices.Midi2.dll` als auch
  `Windows.Devices.Midi2.pri` enthält
- `FolderOfProgram` nimmt den Ordner eines Programmpfads und entfernt
  umschließende Anführungszeichen. Es nimmt nur absolute Pfade auf einem
  Laufwerk an, sodass nie relativ zum Arbeitsverzeichnis oder auf einer
  Netzwerkfreigabe gesucht wird
- `HKEY_LOCAL_MACHINE` und `Program Files` sind nur für Administratoren
  beschreibbar

## Realisierung 2: Die Laufzeit laden

```mermaid
flowchart TD
  A["try_get_activation_factory&lt;MidiApi&gt;"] -->|gefunden| S[Midi2-Sitzung]
  A -->|nicht gefunden| F[FindInstalledMidi2Library]
  F -->|DLL und .pri| L["LoadLibraryExW(voller Pfad)"]
  L --> B["try_get_activation_factory&lt;MidiApi&gt;"]
  B --> S
  F -->|nichts| P[nur Byte-Ports]
```

- `DetectMidi2` fragt `MidiApi` wie bisher ab; erst wenn das scheitert,
  liest `LoadInstalledMidi2Library` die Registry, prüft die Dateien und
  lädt die DLL mit `LoadLibraryExW`
- Die DLL bleibt für die Lebenszeit des Prozesses geladen. C++/WinRT sucht
  die Bibliothek von `MidiSession`, `MidiVirtualDeviceManager` und den
  Watchern über ihren Namen, und der Loader liefert das geladene Modul
- Nicht gewählt: `AddDllDirectory`, das die DLL-Suche des ganzen Prozesses
  erweitert, und `winrt_activation_handler`, das die Aktivierung jeder
  Klasse im Shim ersetzt

## Realisierung 3: Tests und Prüfung

- Der native Kerntest deckt den Ordner eines Programms ab
  (Anführungszeichen, Schrägstriche, relative Pfade, Freigaben, kaputte
  Werte) und die Suche (nichts installiert, DLL fehlt, `.pri` fehlt,
  `MidiConsole`, wenn `MidiDiag` unbrauchbar ist); mit MSVC 19.51 und
  `/W4 /WX`: 221 Prüfungen, 0 Fehler
- Die Compile-Prüfung gegen die Stand-in-Header kennt die neuen
  Win32-Aufrufe; sie besteht mit und ohne Midi2
- Der Hook baut und linkt den Shim mit MSVC, mit und ohne Midi2
- Unter Windows 11 25H2 mit installierten Tools von Windows MIDI Services
  (Preview 14) und ohne DLL neben der ausführbaren Datei lädt eine App die
  DLL aus dem Tools-Ordner, öffnet eine Midi2-Sitzung und legt ein
  virtuelles Gerät an, das als UMP-Endpunkt und als MIDI-1-Port erscheint.
  Liegt die DLL neben der ausführbaren Datei, wird diese geladen
- Die Windows-Tests finden die installierte Laufzeit ebenfalls, also
  überspringt der Test des virtuellen Geräts auf so einem PC nicht mehr.
  Das Entfernen seines Geräts ließ `midisrv` hängen, und jeder spätere
  Test von Windows MIDI Services hing mit. Der Test läuft jetzt nur mit
  `AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES=1`

## Offene Punkte

- Nicht gelaufen: der Kerntest mit clang und den Sanitizern unter macOS
  oder Linux
- Nicht ausprobiert: arm64 und Installationen, die weder `MidiDiag` noch
  `MidiConsole` eintragen
- Keine Signaturprüfung der geladenen DLL
- Wo der Fix von microsoft/MIDI#1047 noch nicht aktiv ist, lässt das
  Entfernen eines virtuellen Geräts `midisrv` hängen, bis er als
  Administrator neu gestartet wird; neue Sitzungen öffnen sich so lange
  nicht. Das ist Sache von Windows MIDI Services, nicht der Suche. Den
  Test des virtuellen Geräts wieder standardmäßig einschalten, sobald der
  Fix überall ist
