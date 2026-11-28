// @license
// Copyright (c) Audanika
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

import 'dart:io';

import 'package:aud_midi_windows/src/sdk/midi2_sdk_check.dart';
import 'package:test/test.dart';

void main() {
  group('Midi2SdkCheck', () {
    late Directory kits;
    final sep = Platform.pathSeparator;

    setUp(() => kits = Directory.systemTemp.createTempSync('kits'));
    tearDown(() => kits.deleteSync(recursive: true));

    // Adds the SDK [version] with C++/WinRT [cppWinRt]; without
    // [windowsH] it lacks um/Windows.h, without [cppWinRt] C++/WinRT.
    void sdk(String version, {String? cppWinRt, bool windowsH = true}) {
      final root = '${kits.path}${sep}Include$sep$version';
      if (windowsH) {
        File('$root${sep}um${sep}Windows.h').createSync(recursive: true);
      } else {
        Directory(root).createSync(recursive: true);
      }
      if (cppWinRt != null) {
        File('$root${sep}cppwinrt${sep}winrt${sep}base.h')
          ..createSync(recursive: true)
          ..writeAsStringSync(
            '#pragma once\n#define CPPWINRT_VERSION "$cppWinRt"\n',
          );
      }
    }

    Midi2SdkCheck check() => Midi2SdkCheck(kitsRoot: kits);

    test('passes with C++/WinRT 2.0.250303.5 in the newest SDK', () {
      sdk('10.0.22621.0', cppWinRt: '2.0.220110.5');
      sdk('10.0.26100.0', cppWinRt: Midi2SdkCheck.cppWinRtVersion);
      expect(check().problem(), isNull);
      check().check();
    });

    test('asks to update Windows and install the SDK when it is older', () {
      sdk('10.0.22621.0', cppWinRt: '2.0.220110.5');
      final problem = check().problem()!;
      expect(problem, contains('10.0.22621.0, has C++/WinRT 2.0.220110.5'));
      expect(problem, contains('Update Windows to Windows 11 25H2'));
      expect(problem, contains('install the Windows 11 SDK (10.0.26100)'));
      expect(problem, contains('midi2_include'));
      expect(check().check, throwsA(isA<StateError>()));
    });

    test('looks at the newest SDK only', () {
      sdk('10.0.26100.0', cppWinRt: Midi2SdkCheck.cppWinRtVersion);
      sdk('10.0.27000.1', cppWinRt: '2.0.260101.1');
      sdk('10.0.27000.0', cppWinRt: Midi2SdkCheck.cppWinRtVersion);
      expect(check().newestSdk()!.path, endsWith('10.0.27000.1'));
      expect(check().problem(), contains('C++/WinRT 2.0.260101.1'));
    });

    test('skips folders that are no SDK', () {
      sdk('10.0.26100.0', cppWinRt: Midi2SdkCheck.cppWinRtVersion);
      sdk('10.0.28000.0', cppWinRt: '2.0.0.0', windowsH: false);
      sdk('wdf', cppWinRt: '2.0.0.0');
      File('${kits.path}${sep}Include${sep}10.0.29000.0').createSync();
      expect(check().problem(), isNull);
    });

    test('reports an SDK without C++/WinRT', () {
      sdk('10.0.26100.0');
      expect(check().problem(), contains('has no C++/WinRT'));
      sdk('10.0.26200.0', cppWinRt: '');
      File(
        '${kits.path}${sep}Include${sep}10.0.26200.0${sep}cppwinrt$sep'
        'winrt${sep}base.h',
      ).writeAsStringSync('#pragma once\n');
      expect(check().problem(), contains('10.0.26200.0, has no C++/WinRT'));
    });

    test('leaves Windows Kits elsewhere to the compiler', () {
      expect(check().problem(), isNull);
      expect(check().newestSdk(), isNull);
    });

    test('reports Windows Kits without an SDK', () {
      sdk('10.0.19041.0', windowsH: false);
      expect(check().problem(), contains('none is installed in ${kits.path}'));
    });

    test('platform() looks in Program Files (x86)', () {
      expect(
        Midi2SdkCheck.platform(
          environment: {'ProgramFiles(x86)': r'D:\Programs'},
        ).kitsRoot.path,
        r'D:\Programs\Windows Kits\10',
      );
      expect(
        Midi2SdkCheck.platform(environment: {}).kitsRoot.path,
        r'C:\Program Files (x86)\Windows Kits\10',
      );
      expect(Midi2SdkCheck.platform().kitsRoot.path, endsWith('Kits\\10'));
    });

    test('example() checks the temporary folder', () {
      expect(Midi2SdkCheck.example().kitsRoot.path, Directory.systemTemp.path);
      expect(Midi2SdkCheck.example(kitsRoot: kits).kitsRoot, kits);
    });
  });
}
