<img src="assets/icon.png" width="128" height="128" alt="">

# Dante

A native macOS Discord **voice & video** client written in **pure Blood** (`v0.0.26`) — living in the macOS menu bar & MacBook notch with a Liquid Glass slide-down stage, zero chat clutter, and zero custom `.c`/`.m` shims.

<img src="assets/screenshots/notch-hover-stage.png" alt="A video call in Dante, hanging from the MacBook notch: two people on camera, one on voice, and the call controls below">

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/notch-launcher.png" alt="The launcher, listing live channels first, then servers and commands"></td>
    <td width="50%"><img src="assets/screenshots/notch-settings-audio.png" alt="Audio settings with a live sensitivity meter, microphone and speaker choice, and echo cancellation"></td>
  </tr>
  <tr>
    <td align="center">Type to join a channel or run a command</td>
    <td align="center">Tune your mic against a live meter</td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/notch-share.png" alt="Screen sharing, with displays, windows and quality options"></td>
    <td width="50%"><img src="assets/screenshots/notch-hover-floating.png" alt="A call floating in its own small window, with controls over the picture"></td>
  </tr>
  <tr>
    <td align="center">Share a display or a single window, up to 1080p 60 or source quality</td>
    <td align="center">Float the call while you work</td>
  </tr>
</table>

## Features

- **One panel that reshapes itself (`pkg/ui`, `pkg/mac`)**:
  - With a notch, Dante grows out of the camera housing as a single black shape. Without one, it is an island in the menu bar that opens just below it, so your menus stay usable.
  - The panel is only as large as what it shows. People on camera get true 16:9 tiles, people on voice get avatars, and the window springs to the new size as they come and go.
  - Idle, it is a launcher: type a channel, server or command, then Return. In a call, `⌘K` brings the same list up over the call.
  - Resting the pointer on the notch peeks and closes again when you leave. A click holds the panel open until `Esc`.
  - Colour only carries state: mint is live, red is muted or ending, amber is a weak connection.
  - Click a picture to focus it, point at a person to change their volume, or float the call in a corner.
  - Native `NSStatusItem` with a call badge, hidden Dock icon (`LSUIElement`), and a setting that keeps Dante out of recordings.
- **Full-Featured Voice (`pkg/audio`)**:
  - Apple `VoiceProcessingIO` AudioUnit (hardware AEC, noise suppression, AGC) with lock-free atomic SPSC PCM ring buffers.
  - CoreAudio input/output device enumeration & selection.
  - 48 kHz stereo `libopus` encode/decode with in-band FEC, PLC, and Discord 5-frame silence tails.
  - Multi-participant mixer with per-user volume (`0–200%`), local mute, cubic soft limiter, live VU meter, VAD with threshold & hangover, and Carbon Push-to-Talk (`Option+Space` press+release).
  - Synthesized Discord-style call chimes via `pkg/audio/sfx` (join, leave, mute, unmute, deafen, undeafen, ring).
- **Full-Featured Video & Go Live (`pkg/video`)**:
  - `AVFoundation` camera discovery & live capture via pure-Blood dynamic ObjC delegates (`vendor/objc`).
  - `ScreenCaptureKit` display/window discovery & capture (`720p/1080p/Source`, `30/60fps`, pause/resume).
  - Apple Silicon hardware `VideoToolbox` H.264 real-time encode & decode.
  - Zero-copy `CVPixelBuffer` (`32BGRA`) -> `IOSurface` -> `MTLTexture` binding via `ui.ImageId.external`, plus animated Local Studio fallback preview.
- **Discord Voice, Video & DAVE Protocol Stack (`pkg/auth`, `pkg/gateway`, `pkg/voice`, `pkg/rtp`, `pkg/mls`, `pkg/dave`)**:
  - **Discord QR Code Remote Auth v2** (`wss://remote-auth-gateway.discord.gg/?v=2` + `Security.framework` RSA-2048 OAEP-SHA256 + pure-Blood ISO/IEC 18004 QR encoder rendered live on Metal) so you can scan with Discord mobile instead of copying tokens, plus optional manual token sign-in.
  - macOS Keychain credential storage (`ui.desktop.CredentialHost` + `std.Redacted`), REST v10 (`@me`, guilds, voice/stage/DM channels), and Main Gateway v10 (`OP 4` Voice State Update, `OP 18/19/20/22` Go Live).
  - Voice Gateway v8 (`seq_ack`, resume guard, SSRC maps), 74-byte UDP IP Discovery, RTP/RTCP (PLI/FIR/NACK/RR), RFC 6184 H.264 packetizer/depacketizer, AVCC <-> Annex-B, and adaptive jitter buffer.
  - Transport AEAD (`aead_aes256_gcm_rtpsize` & `aead_xchacha20_poly1305_rtpsize`) + DAVE E2EE OPs 21–31 state machine, `HashRatchet`, Opus silence bypass, and H.264 start-code-emulation-safe frame encryption.
- **Local Studio**: Run **Local Studio** from the launcher to test live camera preview, microphone + Opus loopback, VU/VAD meters, layouts, and call sounds without an account.

## Install

Download `Dante.zip` from the latest release, unzip it and move Dante to Applications. The app isn't notarized by Apple, so macOS blocks the first launch: allow it under System Settings, Privacy & Security, Open Anyway. That is needed once.

From then on Dante updates itself. It looks for a release every four hours, downloads it in the background and installs it when you quit, or when you press Restart in Settings.

## Build & Run (macOS Apple Silicon)

Requires Blood `0.0.26` (`~/.blood/bin/blood`), Xcode Command Line Tools, and Homebrew `opus` + `libsodium`:

  - MLS (RFC 9420) for DAVE's key agreement in pure Blood (`pkg/mls`): cipher suite 2 with HPKE over P-256, the ratchet tree, joining from a welcome, and making and applying commits. It is checked against the MLS working group's interoperability test vectors.
```sh
./scripts/build.sh            # Builds self-contained, signed build/Dante.app
open build/Dante.app          # Launches Dante in the macOS menu bar / notch
build/Dante.app/Contents/MacOS/Dante --smoke  # Headless Metal + media verification
```

Working on the interface? Neither of these touches the Keychain or Discord:

```sh
build/Dante.app/Contents/MacOS/Dante --demo [state]           # The live panel on sample data
build/Dante.app/Contents/MacOS/Dante --screenshots DIR [1x]   # Every state, with and without a notch
```

States are listed in `PROOFS` in `app/proofs.blood`, for example `stage`, `room` or `launcher-search`.

The pictures in this README are `--screenshots` output on sample data. To refresh them, copy the files of the same name into `assets/screenshots`.

Run the full check & test suite:

```sh
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk blood check
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk blood test app pkg/model pkg/control pkg/auth pkg/gateway pkg/rtp pkg/voice pkg/mls pkg/dave pkg/audio pkg/video pkg/mac pkg/ui pkg/update
```

## Releases

Every push to `main` is tested, built, signed and published as a GitHub release by `.github/workflows/release.yml`. The version is the major and minor from `assets/Info.plist` plus the workflow's run number.

- **Once per repository**, run `./scripts/create_signing_identity.sh owner/repo`. It creates the signing certificate and stores it as Actions secrets, with a copy in your login keychain. Keep that copy: installed apps only accept updates signed with it.
- An update has to meet the running app's own signing requirement, and has to start and report the right version, before it replaces anything (`pkg/update`).
- `./scripts/test_update.sh` updates a real bundle from a local server, including forged, mislabelled and damaged releases. It needs `build/Dante.app`, and runs before every release.
- Builds from source are ad-hoc signed and never update themselves.

> **Note on DAVE:** the MLS group that DAVE's media keys come from is implemented in `pkg/mls` and driven the way Discord's `libdave` drives it (`pkg/dave/session.blood`). The test vectors show that it agrees with other MLS implementations. It has not yet been run against Discord's voice gateway, so a call with official clients is untested. The cryptography underneath is Blood's, which is unaudited.
