// @license
// Copyright (c) Audanika
//
// Use of this source code is governed by terms that can be
// found in the LICENSE file in the root of this package.

// Integration test of the virtual devices of Windows MIDI Services against
// the real shim. It needs Windows with the Windows.Devices.Midi2 API: in
// the box, `Windows.Devices.Midi2.dll` next to the executable or loaded
// before the backend starts, or an installed Windows MIDI Services runtime,
// see the README. Without virtual devices the test skips.
//
// It runs only with AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES=1: where the fix
// of microsoft/MIDI#1047 is not active yet, removing a virtual device leaves
// midisrv hanging until it is restarted, and every later test of Windows
// MIDI Services hangs with it.
@TestOn('windows')
library;

import 'dart:async';
import 'dart:io';

import 'package:aud_midi_core/aud_midi_core.dart';
import 'package:aud_midi_standard/aud_midi_standard.dart';
import 'package:aud_midi_windows/aud_midi_windows.dart';
import 'package:test/test.dart';

// #############################################################################
/// Records what a backend reports.
final class _Host implements MidiBackendHost {
  @override
  final MidiClock clock = const MidiSystemClock();

  final StreamController<(MidiPortId, MidiPacket)> packets =
      StreamController.broadcast();
  final StreamController<List<MidiPortEvent>> changes =
      StreamController.broadcast();

  @override
  void portsChanged(List<MidiPortEvent> events) => changes.add(events);

  @override
  void received(MidiPortId port, MidiPacket packet) =>
      packets.add((port, packet));

  @override
  void diagnostic(MidiDiagnostic diagnostic) {}

  Future<void> close() async {
    await packets.close();
    await changes.close();
  }
}

/// The variable that turns this test on.
const _optIn = 'AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES';

final _skip = Platform.environment[_optIn] == '1'
    ? null
    : 'removing a virtual device can leave midisrv hanging; '
          'set $_optIn=1 to run it';

void main() {
  group('A virtual device of Windows MIDI Services', skip: _skip, () {
    late WindowsMidiBackend owner;
    late _Host ownerHost;
    late WindowsMidiBackend listener;
    late _Host listenerHost;

    setUp(() async {
      owner = WindowsMidiBackend(api: WindowsMidiApi.auto);
      ownerHost = _Host();
      await owner.start(ownerHost);
      listener = WindowsMidiBackend(api: WindowsMidiApi.midi1);
      listenerHost = _Host();
    });

    tearDown(() async {
      await listener.stop();
      await owner.stop();
      await listenerHost.close();
      await ownerHost.close();
    });

    // Waits until [find] returns a port of [backend], up to 10 seconds.
    Future<MidiPortInfo?> waitFor(
      WindowsMidiBackend backend,
      _Host host,
      MidiPortInfo? Function() find,
    ) async {
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(deadline)) {
        final port = find();
        if (port != null) return port;
        await host.changes.stream.first
            .timeout(const Duration(milliseconds: 500))
            .catchError((Object _) => <MidiPortEvent>[]);
      }
      return find();
    }

    test('is a MIDI 1.0 input for other apps, plays and goes away', () async {
      final virtualPorts = owner.virtualPorts;
      if (virtualPorts == null) {
        markTestSkipped('Windows MIDI Services offers no virtual devices');
        return;
      }
      final name = 'aud_midi_windows test ${DateTime.now().millisecond}';
      final source = await virtualPorts.create(
        MidiVirtualPortSpec(name: name, direction: MidiDirection.output),
      );
      expect(source.isOwn, isTrue);

      // An app on the MIDI 1.0 API sees the device as an input.
      await listener.start(listenerHost);
      MidiPortInfo? input() {
        for (final port in listener.ports) {
          if (port.isInput && port.name.contains(name)) return port;
        }
        return null;
      }

      final port = await waitFor(listener, listenerHost, input);
      expect(port, isNotNull, reason: 'no MIDI 1.0 input named "$name"');

      // A note sent to the device arrives at the input.
      await listener.openPort(port!.id);
      await owner.openPort(source.id);
      final received = listenerHost.packets.stream
          .firstWhere((entry) => entry.$1 == port.id)
          .timeout(const Duration(seconds: 2));
      await owner.send(
        source.id,
        MidiBytesPacket(
          bytes: MidiBytes(const [0x90, 60, 100]),
          time: ownerHost.clock.now(),
        ),
      );
      final packet = (await received).$2;
      expect(packet, isA<MidiBytesPacket>());
      expect(
        (packet as MidiBytesPacket).bytes,
        MidiBytes(const [0x90, 60, 100]),
      );

      // Removing the device removes the input.
      await virtualPorts.remove(source.id);
      final gone = await waitFor(
        listener,
        listenerHost,
        () => input() == null ? port : null,
      );
      expect(gone, isNotNull, reason: 'the input "$name" stays');
    }, timeout: const Timeout(Duration(minutes: 1)));
  });
}
