<!--
@license
Copyright (c) audanika

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Find the installed Windows MIDI Services runtime

## Motivation

- Windows 11 25H2 ships the MIDI service, but not the app API
  `Windows.Devices.Midi2`; users get it from the official installer of
  Windows MIDI Services, [aka.ms/midi](https://aka.ms/midi)
- That installer puts `Windows.Devices.Midi2.dll` and its `.pri` into
  `C:\Program Files\Windows MIDI Services\Tools` and registers no WinRT
  class
- C++/WinRT looks for the library of an unregistered class only next to
  the executable and in System32, not on `PATH`. So the shim reported
  byte ports only, although Windows MIDI Services was installed
- Apps should get UMP endpoints and virtual devices once the user has
  installed Windows MIDI Services, without shipping the DLL themselves

## Strategy

- Keep every place that works today first: a registered class, a DLL next
  to the executable, System32, a DLL the app loaded before
- Only when those fail, look into the folder of the install
- Take that folder from what the installer records, not from a fixed path
- Load the DLL once by its full path and let C++/WinRT find it among the
  loaded modules for every further class
- Put the path logic into the portable core, where it can be tested on
  any platform

## Implementation 1: The folder of the install

- The installer records its programs under
  `HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows MIDI Services\Desktop App SDK Runtime`;
  `MidiDiag` and `MidiConsole` hold full paths of programs in the folder
  of the DLL
- `FindInstalledMidi2Library` in `aud_midi_windows_core.h` tries
  `MidiDiag`, then `MidiConsole`, and returns the DLL of the first folder
  that holds both `Windows.Devices.Midi2.dll` and
  `Windows.Devices.Midi2.pri`
- `FolderOfProgram` takes the folder of a program path and drops
  surrounding quotes. It accepts absolute paths on a drive only, so
  nothing is ever looked up relative to the working directory or on a
  network share
- `HKEY_LOCAL_MACHINE` and `Program Files` are writable by administrators
  only

## Implementation 2: Loading the runtime

```mermaid
flowchart TD
  A["try_get_activation_factory&lt;MidiApi&gt;"] -->|found| S[Midi2 session]
  A -->|not found| F[FindInstalledMidi2Library]
  F -->|DLL and .pri| L["LoadLibraryExW(full path)"]
  L --> B["try_get_activation_factory&lt;MidiApi&gt;"]
  B --> S
  F -->|nothing| P[byte ports only]
```

- `DetectMidi2` asks for `MidiApi` as before; only when that fails,
  `LoadInstalledMidi2Library` reads the registry, checks the files and
  loads the DLL with `LoadLibraryExW`
- The DLL stays loaded for the life of the process. C++/WinRT looks for
  the library of `MidiSession`, `MidiVirtualDeviceManager` and the
  watchers by its name, and the loader returns the loaded module
- Not chosen: `AddDllDirectory`, which widens the DLL search of the whole
  process, and `winrt_activation_handler`, which replaces the activation
  of every class in the shim

## Implementation 3: Tests and verification

- The native core test covers the folder of a program (quotes, slashes,
  relative paths, shares, malformed values) and the lookup (nothing
  installed, missing DLL, missing `.pri`, `MidiConsole` when `MidiDiag`
  is unusable); with MSVC 19.51 and `/W4 /WX`: 221 checks, 0 failures
- The compile check against the stand-in headers knows the new Win32
  calls; it passes with and without Midi2
- The hook builds and links the shim with MSVC, with and without Midi2
- On Windows 11 25H2 with the Tools of Windows MIDI Services (Preview 14)
  installed and no DLL next to the executable, an app loads the DLL from
  the Tools folder, opens a Midi2 session and creates a virtual device
  that shows up as UMP endpoint and as MIDI 1 port. With the DLL next to
  the executable, that one is loaded
- The Windows tests find the installed runtime as well, so the virtual
  device test no longer skips on such a PC. Removing its device left
  `midisrv` hanging, and every later test of Windows MIDI Services hung
  with it. The test now runs only with
  `AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES=1`

## Open Points

- Not run: the core test with clang and the sanitizers on macOS or Linux
- Not tried: arm64, and installs that record neither `MidiDiag` nor
  `MidiConsole`
- No signature check of the loaded DLL
- Where the fix of microsoft/MIDI#1047 is not active yet, removing a
  virtual device leaves `midisrv` hanging until it is restarted as
  administrator; new sessions do not open meanwhile. That is a matter of
  Windows MIDI Services, not of the lookup. Turn the virtual device test
  back on by default once the fix is everywhere
