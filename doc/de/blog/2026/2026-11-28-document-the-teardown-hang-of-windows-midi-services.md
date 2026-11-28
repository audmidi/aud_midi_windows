<!--
@license
Copyright (c) audanika

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Den Hänger von Windows MIDI Services beim Abbau beschreiben

## Motivation

- Das README nannte microsoft/MIDI#1047 in einem Satz: Windows MIDI
  Services „kann beim Abbau eines virtuellen Geräts hängen“
- Es sagte nicht, was den Hänger auslöst, was solange sonst nicht geht, wie
  man herauskommt und wann Windows es behebt
- Offen war auch, ob eine andere Reihenfolge beim Abbau im Shim ihn
  vermeiden würde

## Strategie

- Das Issue, seine Duplikate und die Korrektur im Quelltext von Windows MIDI
  Services lesen
- Mit dem vergleichen, was andere fanden, die auf derselben API bauen
- Gegen ein hängendes `midisrv` unter Windows 11 25H2 prüfen
- Es in einem Abschnitt des README festhalten (en + de); keine Änderung am
  Code

## Umsetzung 1: Die Ursache

- Die Korrektur in microsoft/MIDI beschreibt den Hänger: Fährt die
  Geräte-Pipe eines virtuellen Geräts herunter, entfernt `midisrv` den
  Client-Endpunkt und fragt im selben Thread erneut nach der Sperre seines
  Client-Managers, die es schon exklusiv hält. SRW-Sperren sind nicht
  rekursiv, also wartet der Dienst ewig
- Die Geräteseite verschwindet bei jedem Abbau: ihre Verbindung schließen
  (`DisconnectEndpointConnection`), die Session schließen oder das Ende des
  Prozesses, bei dem der Dienst das Gerät selbst abbaut. Weder eine andere
  Reihenfolge im Shim noch das Gerät bis zum Prozessende stehen zu lassen
  vermeidet es also
- Andere fanden dasselbe: vor dem Entfernen warten oder die Verbindung vor
  dem Gerät schließen änderte nichts

## Umsetzung 2: Was ein Nutzer sieht und tut

- Solange `midisrv` hängt, schlägt das Anlegen eines virtuellen Geräts nach
  etwa 10 Sekunden mit `0x800705B4` fehl, oder das Öffnen einer Session
  kehrt nicht zurück; `amw_create` wartet auf die Erkennung der Features
  und hängt mit
- Auch das Öffnen von WinMM-Ports hängt, und `Restart-Service midisrv`
  bleibt in „Wird beendet“ stehen
- `MidiSrv.exe` als Administrator zu beenden löst es; der Dienst startet bei
  der nächsten Nutzung von selbst

## Umsetzung 3: Wann Windows es behebt

- Microsoft liefert die Korrektur hinter Servicing-Schaltern mit dem
  optionalen Update KB5132057 vom November 2026 (25H2 Build 26200.10075)
  aus und schaltet sie stufenweise binnen etwa 30 Tagen ein; alle anderen
  PCs bekommen sie ab etwa Mitte Januar 2027
- Auf einem PC mit Build 26200.9974 (`midisrv` 10.0.26100.9949) ist die
  Korrektur noch nicht da; der Hänger zeigte sich dort am 2026-11-28
  mehrmals
- Das README rät Apps, die virtuelle Geräte anlegen, ihren Start mit einer
  eigenen Frist zu begrenzen und dem Nutzer zu sagen, wie es weitergeht

## Offene Punkte

- Kein Weg gefunden, den Zustand der Servicing-Schalter zu lesen; das Paket
  kann also nicht sagen, ob die Korrektur auf einem PC aktiv ist
- Der Test der virtuellen Geräte bleibt optional
  (`AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES=1`), bis die Korrektur überall ist
