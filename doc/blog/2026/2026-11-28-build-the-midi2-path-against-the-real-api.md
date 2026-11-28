<!--
@license
Copyright (c) audanika

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Build the Midi2 path against the real API

## Motivation

- The path of Windows MIDI Services (Midi2) brings UMP endpoints,
  scheduling and virtual devices, but it had never been compiled against
  the real `Windows.Devices.Midi2` headers, only against stand-ins
- Turning it on meant fetching a NuGet package and generating a
  projection by hand; the README sent apps to nuget.org, where the
  package is not
- Windows 11 25H2 ships the MIDI service, so the path should now be easy
  to turn on and proven to build

## Strategy

- Take the API surface lock of Windows MIDI Services,
  `Windows.Devices.Midi2` 0.99.92-preview.11, from the releases of
  microsoft/MIDI
- Generate the C++/WinRT projection with the `cppwinrt.exe` of the
  Windows SDK and compile the shim against it
- Bring the projection with the package, so that `midi2: true` is enough
- Run the whole test suite on Windows with Midi2 built in
- Write down what is verified and what is not

## Implementation 1: The bundled projection

- `third_party/midi2` holds the 18 headers the shim includes (1.2 MB),
  with their source, the generator version and the MIT license
- The hook compiles the Midi2 path against them when an app sets
  `midi2: true`; `midi2_include` still points at a projection of one's own
- The headers need C++/WinRT 2.0.250303.5, the one of Windows SDK
  10.0.26100; another SDK takes its own projection
- When the newest Windows SDK of the PC brings another C++/WinRT, the hook
  stops before the build and asks to update Windows and to install Windows
  SDK 10.0.26100; a `static_assert` with the same words catches the rest
- The `Windows.Devices.Midi2.dll` itself is not bundled: Windows registers
  the API, or the app places the DLL next to its executable

## Implementation 2: Verified on Windows

- The shim compiles with MSVC 19.51 and `/W4` against the real headers,
  with and without `AUD_MIDI_WITH_MIDI2`: no mismatch with the API
- The `pubspec.yaml` of the package turns Midi2 on, so its tests always
  build that path
- On Windows 11 25H2: context and clock, every port opened and closed, a
  note on the Microsoft GS Wavetable Synth, DNS-SD registration
- With Midi2 built in and the API missing, the backend falls back to byte
  ports; the first port enumeration after a restart of Windows waits
  about 10 seconds until `midisrv` runs

## Implementation 3: New tests

- `test/hook/build_test.dart` builds the shim with Midi2 and the bundled
  projection
- `test/shim/windows_midi_virtual_device_test.dart` creates a virtual
  device, finds it as a MIDI 1.0 input of another backend, plays a note
  through it and checks that the input goes away with the device; it
  skips without virtual devices

## Implementation 4: Documentation

- README and README.de: how to turn Midi2 on, where the SDK package
  really lies, what the bundled projection needs
- The status names what is verified on Windows and what is not
- `index.jsonc` names the bundled projection and the `midi2` user-define

## Open Points

- The Midi2 API at runtime is not run yet: UMP endpoints, scheduling and
  virtual devices; the PC had no `Windows.Devices.Midi2` API registered
- BLE pairing and a loopMIDI-style driver are not tested on Windows
- A newer API than the lock needs a new projection
