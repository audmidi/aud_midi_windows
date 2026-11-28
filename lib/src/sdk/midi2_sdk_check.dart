// @license
// Copyright (c) Audanika
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

// #############################################################################
/// Checks before a build that the Windows SDK of the MSVC environment
/// brings the C++/WinRT the bundled `Windows.Devices.Midi2` projection was
/// generated with.
///
/// `vcvars64.bat` takes the newest Windows SDK installed, so the check looks
/// at the newest version folder in `Include` of the Windows Kits.
final class Midi2SdkCheck {
  /// Creates a check of the Windows Kits in [kitsRoot], e.g.
  /// `C:\Program Files (x86)\Windows Kits\10`.
  const Midi2SdkCheck({required this.kitsRoot});

  /// Creates a check of the Windows Kits at their usual place.
  ///
  /// - [environment] the environment variables; the platform's by default
  factory Midi2SdkCheck.platform({Map<String, String>? environment}) {
    final env = environment ?? Platform.environment;
    final programFiles = env['ProgramFiles(x86)'] ?? r'C:\Program Files (x86)';
    return Midi2SdkCheck(
      kitsRoot: Directory('$programFiles\\Windows Kits\\10'),
    );
  }

  /// Creates a check of an empty folder for tests and docs.
  factory Midi2SdkCheck.example({Directory? kitsRoot}) =>
      Midi2SdkCheck(kitsRoot: kitsRoot ?? Directory.systemTemp);

  // ...........................................................................
  /// The C++/WinRT version the bundled projection needs.
  static const cppWinRtVersion = '2.0.250303.5';

  /// The Windows SDK that brings [cppWinRtVersion].
  static const sdkVersion = '10.0.26100';

  /// What to do when the check fails.
  static const remedy =
      'Update Windows to Windows 11 25H2 or later and install the Windows '
      '11 SDK ($sdkVersion) with the Visual Studio Installer (Individual '
      'components). With another Windows SDK, generate the projection with '
      'its cppwinrt.exe and set midi2_include, see the README of '
      'aud_midi_windows.';

  /// The folder of the Windows Kits.
  final Directory kitsRoot;

  // ...........................................................................
  /// Returns why the bundled projection does not fit the newest Windows SDK
  /// with its remedy; null when it fits.
  ///
  /// Without an `Include` folder in [kitsRoot] the Windows Kits may lie
  /// elsewhere; the check then finds no problem and leaves the verdict to
  /// the compiler.
  String? problem() {
    if (!_include.existsSync()) return null;
    final sdk = newestSdk();
    if (sdk == null) {
      return 'aud_midi_windows: Windows MIDI Services (midi2: true) needs '
          'the Windows SDK, but none is installed in ${kitsRoot.path}. '
          '$remedy';
    }
    final version = cppWinRtVersionOf(sdk);
    if (version == cppWinRtVersion) return null;
    final found = version == null ? 'no C++/WinRT' : 'C++/WinRT $version';
    return 'aud_midi_windows: Windows MIDI Services (midi2: true) needs '
        'C++/WinRT $cppWinRtVersion of Windows SDK $sdkVersion, but the '
        'newest Windows SDK here, ${_name(sdk)}, has $found. $remedy';
  }

  /// Throws a [StateError] with [problem] when there is one.
  void check() {
    final problem = this.problem();
    if (problem != null) throw StateError(problem);
  }

  /// The `Include/<version>` folder of the newest Windows SDK with
  /// `um/Windows.h`; null without one.
  Directory? newestSdk() {
    if (!_include.existsSync()) return null;
    final sdks = [
      for (final entry in _include.listSync())
        if (entry is Directory && _version(entry) != null && _hasHeaders(entry))
          entry,
    ]..sort((a, b) => _compare(_version(a)!, _version(b)!));
    return sdks.isEmpty ? null : sdks.last;
  }

  /// The `CPPWINRT_VERSION` of the C++/WinRT headers in [sdk]; null when
  /// it has none.
  static String? cppWinRtVersionOf(Directory sdk) {
    final sep = Platform.pathSeparator;
    final base = File('${sdk.path}${sep}cppwinrt${sep}winrt${sep}base.h');
    if (!base.existsSync()) return null;
    final match = RegExp(r'#define CPPWINRT_VERSION "([^"]+)"')
        .firstMatch(base.readAsStringSync());
    return match?.group(1);
  }

  // ######################
  // Private
  // ######################

  Directory get _include =>
      Directory('${kitsRoot.path}${Platform.pathSeparator}Include');

  static String _name(Directory folder) =>
      folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty);

  static List<int>? _version(Directory folder) {
    final match = RegExp(r'^10\.0\.(\d+)\.(\d+)$').firstMatch(_name(folder));
    if (match == null) return null;
    return [int.parse(match.group(1)!), int.parse(match.group(2)!)];
  }

  static bool _hasHeaders(Directory sdk) {
    final sep = Platform.pathSeparator;
    return File('${sdk.path}${sep}um${sep}Windows.h').existsSync();
  }

  static int _compare(List<int> a, List<int> b) =>
      a[0] != b[0] ? a[0].compareTo(b[0]) : a[1].compareTo(b[1]);
}
