# Windows.Devices.Midi2 projection

The C++/WinRT headers of the `Windows.Devices.Midi2` namespaces that
`src/aud_midi_windows.cpp` includes, nothing else.

- Source: `ref/native/Windows.Devices.Midi2.winmd` of the NuGet package
  `Windows.Devices.Midi2` 0.99.92-preview.11, the API surface lock of
  Windows MIDI Services, from the release `inbox-preview-11` of
  [microsoft/MIDI](https://github.com/microsoft/MIDI/releases); MIT, see
  [LICENSE](LICENSE)
- Generator: `cppwinrt.exe` 2.0.250303.5 of Windows SDK 10.0.26100; the
  headers need the C++/WinRT of that SDK

Regenerate them from the unzipped package:

```powershell
cppwinrt -input Windows.Devices.Midi2\ref\native\Windows.Devices.Midi2.winmd `
  -reference sdk -output <folder>
```

Then copy the headers the shim includes; `cl /showIncludes` lists them.
