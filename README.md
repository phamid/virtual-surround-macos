# VirtualSurround (macOS)

A native macOS app that upmixes audio into a **virtual 3D surround scene** — an
Atmos-style immersive listen over headphones or speakers — using Apple's
`AVAudioEnvironmentNode` HRTF renderer.

## How it works

1. **Decode** — the source is decoded to PCM.
   - Common formats (WAV / AIFF / FLAC / ALAC / AAC) load natively via `AVAudioFile`.
   - **DTS / DTS:X / Dolby Atmos (TrueHD, E-AC-3 JOC) / MKV** containers are decoded
     with **ffmpeg** (its `dca`, `eac3`, `truehd` decoders) to a PCM WAV first.
     DTS:X decodes to 7.1.4 (height channels included); Atmos decodes its bed.
2. **Spatialise** — each decoded channel becomes one positioned **mono** "virtual
   speaker" around the listener and is rendered with HRTF (`AVAudioEnvironmentNode`,
   `HRTFHQ`). `AVAudioEnvironmentNode` only spatialises mono sources, so the engine
   de-interleaves the decoded file into per-channel mono sources. 5.1 / 7.1 / height
   layouts map to 3D positions; the **Immersion** slider spreads the virtual ring and
   repositions live.

Listener convention: origin, facing −Z; +X right, +Y up.

## Build & run

```bash
scripts/run-app.sh          # swift build -c release, then launches the app
# or manually:
swift build -c release
.build/release/VirtualSurround
```

Requires Xcode 15+ / macOS 14+ SDK (built/tested on Xcode 27.3, Swift 6.4, arm64).

## Codecs for DTS:X and Dolby Atmos

- **ffmpeg** (`brew install ffmpeg`) — the in-app decode front-end. Its `dca` decoder
  handles DTS / DTS-HD / **DTS:X** (→ 7.1.4); `eac3` / `truehd` handle the Atmos bed.
- **harletty** (`scripts/build-harletty.sh`) — a clean-room offline decoder for
  TrueHD / E-AC-3 JOC / **DTS / DTS:X** / Auro-3D that writes Dolby Atmos master
  files (`.atmos`, `.atmos.metadata`, `.atmos.audio`) or PCM. Built locally from the
  public repo; **not vendored** here (it is GPL-3.0-or-later). Use it when you want
  object-level Atmos/DTS:X decoding rather than the bed-only ffmpeg path.

```bash
scripts/build-harletty.sh   # clones + trims workspace + builds the harletty CLI
```

## Licensing & attribution

- This app: **MIT** (see `LICENSE`).
- `harletty`: **GPL-3.0-or-later**, © its authors — referenced and built separately,
  never bundled in this repo.
- Official **Dolby Atmos** and **DTS:X** codecs/renderers are proprietary and
  licensed; this project uses open-source clean-room decoders and contains **no
  Dolby/DTS binaries, keys, or templates**.

## Known limits (honest status)

- The realtime path spatialises the **decoded bed/height channels**. True
  object-based Atmos rendering (per-object OAMD positions) is available through
  harletty as an advanced/offline path, not wired into the realtime engine yet.
- Verified: the app **compiles and launches**; ffmpeg's DTS/E-AC-3/TrueHD decoders
  are present; harletty builds. **Not** verified here: actual DTS:X/Atmos playback
  (needs real content) and subjective audio quality (needs headphones + listening).