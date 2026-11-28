<!--
@license
Copyright (c) audanika

Use of this source code is governed by terms that can be
found in the LICENSE file in the root of this package.
-->

# Document the teardown hang of Windows MIDI Services

## Motivation

- The README named microsoft/MIDI#1047 in one sentence: Windows MIDI
  Services "can hang when a virtual device is torn down"
- It did not say what triggers the hang, what else stops working
  meanwhile, how to get out of it, or when Windows repairs it
- Open was also whether another order of teardown in the shim would avoid
  it

## Strategy

- Read the issue, its duplicates and the fix in the source of Windows MIDI
  Services
- Compare with what others who build on the same API found
- Check against a hanging `midisrv` on Windows 11 25H2
- Write it down in a section of the README (en + de); no code changes

## Implementation 1: The cause

- The fix in microsoft/MIDI describes the hang: when the device pipe of a
  virtual device shuts down, `midisrv` removes the client endpoint and, on
  the same thread, asks again for the lock of its client manager, which it
  already holds exclusively. SRW locks are not recursive, so the service
  waits forever
- The device side goes away on every teardown: closing its connection
  (`DisconnectEndpointConnection`), closing the session, or the end of the
  process, where the service tears the device down itself. So neither
  another order of teardown in the shim nor leaving the device to the end
  of the process avoids it
- Others found the same: waiting before the removal, or closing the
  connection before releasing the device, made no difference

## Implementation 2: What a user sees and does

- While `midisrv` hangs, creating a virtual device fails after about 10
  seconds with `0x800705B4`, or opening a session does not return;
  `amw_create` waits for the detection of the features and hangs with it
- Opening WinMM ports hangs too, and `Restart-Service midisrv` stays in
  "Stop pending"
- Ending `MidiSrv.exe` as administrator recovers it; the service starts
  again on its next use

## Implementation 3: When Windows repairs it

- Microsoft ships the fix behind servicing switches with the optional
  update KB5132057 of November 2026 (25H2 build 26200.10075) and switches
  it on in stages within about 30 days; every other PC gets it from about
  mid January 2027
- On a PC with build 26200.9974 (`midisrv` 10.0.26100.9949) the fix is not
  there yet; the hang showed there several times on 2026-11-28
- The README advises apps that create virtual devices to bound their start
  with a timeout of their own and to tell the user how to recover

## Open Points

- No way found to read the state of the servicing switches, so the
  package cannot tell whether the fix is active on a PC
- The virtual device test stays opt-in
  (`AUD_MIDI_WINDOWS_TEST_VIRTUAL_DEVICES=1`) until the fix is everywhere
