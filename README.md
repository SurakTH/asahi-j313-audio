# asahi-j313-audio

[![Validate Config & DSP Guardrails](https://github.com/SurakTH/asahi-j313-audio/actions/workflows/ci.yml/badge.svg)](https://github.com/SurakTH/asahi-j313-audio/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

macOS-inspired, zero-restart PipeWire/WirePlumber speaker DSP presets and live tuning CLI for the **MacBook Air 13" M1 (`apple,j313`)** running **Asahi Linux** (tested on Fedora Linux Asahi Remix 44).

> [!CAUTION]
> **DISCLAIMER — USE AT YOUR OWN RISK (NO SAFETY GUARANTEE)**
> - **MacBook Air 13" M1 (`apple,j313`) ONLY.** Never use these profiles on other Apple Silicon Macs (`j293`, `j314`, `j316`, `j413`, etc.) — `install.sh` enforces a device-tree check for `apple,j313` and requires `speakersafetyd` to be active.
> - **Personal tuning, no warranty:** These presets were tuned by ear primarily for the author's own laptop and listening preferences. **No hardware safety guarantee is offered.**
> - **Mind your own hardware condition:** Every M1 MacBook Air's speakers age and wear differently (surround fatigue, dust, prior mechanical/thermal stress, room acoustics).
> - **Higher average RMS loudness:** Although conservative DSP guardrails are kept in place (documented below with verifiable numbers), multiband upward dynamics (`gott_compressor_stereo`) and a steeper `-34..0 dB` slider curve raise average speaker workload at a given slider percentage.
> - **Start at low volume (`30–40%`)** when first testing. If you hear any rattling, buzzing, or distortion on your unit, lower the volume immediately and switch back to stock `MacBook Air J313 Speakers` or run `./uninstall.sh`.

---

## Why?

Stock `asahi-audio` on the M1 MacBook Air (`j313`) intentionally targets a conservative, neutral, dual-mono response with a `-47.5 .. 0 dB` volume curve. Compared to macOS, many users notice:
- Low everyday loudness (needing 80–100% vs. 50–70% on macOS)
- Narrow dual-mono stereo image and flat dynamics
- Measured midrange dips in the raw FIR (`-3.8 dB @ 1 kHz`, `-2.2 dB @ 3 kHz`, `-4.3 dB @ 6 kHz`)

`asahi-j313-audio` adds a **parallel, user-space PipeWire DSP sink** (`MacBook Air J313 Speakers (Enhanced)`) alongside untouched stock `asahi-audio` using **only LV2 plugins already shipped with Fedora Asahi Remix** (`lsp-plugins-lv2` + `lv2-bankstown`) — **0 extra packages**, **0 system file edits**, and **clean survival across Fedora Asahi updates**.

---

## Features

- **Zero-Restart Live Preset Switching (<30 ms)**: All 5 presets share one unified PipeWire filter-chain graph (`graph/base.json`) and switch instantly via `pw-cli set-param` with zero audio dropout.
- **Live Real-Time Tuning (`j313-audio tune`)**: Tweak `--bass`, `--vocal`, `--treble`, `--width`, and `--xtc` while music is playing and `--save` your own custom preset.
- **5 Built-In Presets**:

| Preset | Character | XTC (3D Width) | Best For |
| :--- | :--- | :---: | :--- |
| **`macos`** *(default)* | Balanced, lively 40% parallel dynamics, upfront vocals, surgical `6.2 kHz` de-harsh, silky `11.5–12 kHz` air | Off (0%) | Everyday all-rounder (music, YouTube, web) |
| **`spatial`** | `macos` base + band-limited Acoustic Crosstalk Cancellation (`0.12 ms`, `350–4500 Hz`) | **On (30%)** | Wider-than-chassis soundstage for music & movies |
| **`night`** | Tighter 72% dynamic leveling, clear dialogue, tamed bass & sudden loud peaks | Off (0%) | Late-night movies & YouTube at 25–35% volume |
| **`bass`** | Deeper psychoacoustic bass harmonics (`200 Hz` HPF preserved) & wider stereo | Off (0%) | EDM, hip-hop, pop, action movies |
| **`vocal`** | Extra-forward, crisp centered speech with reduced lower-mid mud | Off (0%) | Podcasts, lectures, YouTube commentary, calls |

- **1-Click Fallback & Auto Headphone Switching**: Stock `MacBook Air J313 Speakers` remains selectable right next to `Enhanced` in GNOME/KDE sound menus, and headphones/Bluetooth auto-switch without any speaker DSP (`priority.session: 900` vs. Headphones `1009`).
- **Keyboard Shortcut Friendly**: `j313-audio cycle` rotates through all 5 presets instantaneously with a GNOME `notify-send` toast.

---

## Signal Chain

```mermaid
flowchart LR
    Apps["Apps"] --> GOTT["1. gott_compressor_stereo\n3-Band Parallel Dynamics"]
    GOTT --> EQ["2. para_equalizer_x16_ms\nM/S EQ, Mono Bass <230Hz, 6.2kHz De-Harsh, Air"]
    EQ --> Mix["3. XTC Mix (L/R)\nGain 1 = Direct, Gain 2 = 0.0 (OFF) or 0.30 (Spatial)"]
    EQ -. "Crossfeed (350–4500 Hz)\n0.12ms comp_delay_mono (phase=1, ramp=1)" .-> Mix
    Mix --> Bass["4. bassex (bankstown)\nPsychoacoustic Bass + 200Hz HPF"]
    Bass --> Vol["5. loud_comp_mono (L/R)\nISO 226-2023 Volume (-34..0 dB)"]
    Vol --> Conv["6. convL / convR\nSystem /usr/share/asahi-audio/j313/*.wav (gain=1.0)"]
    Conv --> BP["7. woofer_bp\n<220 Hz Excursion Guard (al_0=0.65, cr_0=2.5)"]
    BP --> Lim["8. final_lim\nLookahead Brickwall -1.0 dBFS (boost=0)"]
    Lim --> Raw["RawSpeakers + speakersafetyd (1.08 W / 120°C)"]
```

---

## Design Rationale & Verifiable Evidence

Rather than promising safety blindly, here are the exact engineering guardrails built into `graph/base.json` compared directly against stock `/usr/share/asahi-audio/j313/graph.json` and `/usr/share/speakersafetyd/apple/j313.conf`, so you can evaluate the risk yourself:

| Mechanism | Stock `asahi-audio` 4.1 (`j313`) | `asahi-j313-audio` | Notes |
| :--- | :--- | :--- | :--- |
| **Thermal protection (`speakersafetyd`)** | Hardware V/I sense (`1.08 W` / `120°C` coil limit, ducks amp down to `-11.79 dB`) | **Untouched & required** | Runs below PipeWire at ALSA/hardware layer |
| **Sub-200 Hz excursion HPF (`bassex:final_hp`)** | `200.0 Hz` | **`200.0 Hz` strictly enforced** (checked by CI) | Placed *downstream* of GOTT, EQ, and XTC so no sub-200 Hz boost leaks past |
| **FIR Convolver gain (`convL`/`convR`)** | `1.0` | **`1.0`** | Uses system `/usr/share/asahi-audio/j313/{44,48,96,192}.wav` directly |
| **Max volume ceiling (`capture.volumes`)** | `0.0 dB` (range `-47.5..0.0 dB`) | **`0.0 dB`** (range `-34.0..0.0 dB`) | Louder at 50–70% slider; identical `0.0 dB` ceiling at 100% |
| **Low-freq excursion guard (`woofer_bp`)** | `<200 Hz`, `al_0 = 0.725`, `cr_0 = 1.75` | **`<220 Hz`, `al_0 = 0.65`, `cr_0 = 2.5`** | Tighter low-band threshold & ratio than stock |
| **Final peak limiter (`final_lim`)** | Soft `15:1` compressor at `0.0 dBFS` | **True `5 ms` lookahead brickwall at `-1.0 dBFS` (`th = 0.891`, `boost = 0`)** | Hard-caps peak voltage below stock `0 dBFS` to reduce clipping |
| **What increases workload?** | Lower RMS average | **Higher average RMS loudness** (via GOTT upward lift + `-34..0 dB` curve) | Speakers carry higher average energy at a given slider %; `speakersafetyd` will duck amp gain if sustained coil temperature rises |

### Inspect & Verify Live Parameters Yourself

After installing, you can independently audit every live parameter and daemon on your machine:

```bash
systemctl status speakersafetyd
j313-audio status
pw-dump | python3 -c "
import sys, json
for o in json.load(sys.stdin):
    if o.get('info',{}).get('props',{}).get('node.name') == 'audio_effect.j313-enhanced':
        p = o['info']['params']['Props'][1]['params']
        d = dict(zip(p[0::2], p[1::2]))
        for k in ['bassex:final_hp','woofer_bp:sf_1','woofer_bp:al_0','woofer_bp:cr_0','final_lim:th','final_lim:boost','xtc_mix_l:Gain 2']:
            print(f'{k:20s} = {d.get(k)}')
"
```

---

## Requirements

- MacBook Air 13" M1 (`apple,j313`) running Asahi Linux (e.g., Fedora Linux Asahi Remix)
- Working stock audio stack: `asahi-audio`, `speakersafetyd` (active), `pipewire`, `wireplumber`, `lsp-plugins-lv2`, `lv2-bankstown`, `python3`

---

## Installation

```bash
git clone https://github.com/SurakTH/asahi-j313-audio.git
cd asahi-j313-audio
./install.sh
```

You will be shown the hardware disclaimer and asked to confirm (`[y/N]`). To specify a preset or skip the prompt in automated setups:

```bash
./install.sh spatial --yes
```

---

## Usage

### Instant Zero-Restart Preset Switching
```bash
j313-audio list            # List all presets
j313-audio preset macos    # Balanced macOS-like default
j313-audio preset spatial  # 3D wide soundstage (band-limited XTC)
j313-audio preset night    # Late-night movie & YouTube leveling
j313-audio preset bass     # Punchier bass & wider stage
j313-audio preset vocal    # Crisp centered speech
j313-audio cycle           # Cycle through presets with GNOME toast notification
```

### Live Real-Time Tuning (While Music Plays)
```bash
j313-audio tune --xtc 25 --bass +1.5          # Adjust live with zero audio interruption
j313-audio tune --vocal +1 --treble -1        # Fine-tune vocals & air live
j313-audio tune --width 1.6                   # Adjust stereo width (0.8 - 1.9)
j313-audio tune --save myprofile              # Save live settings as a persistent preset
j313-audio tune --reset                       # Revert live tweaks back to preset defaults
```

### Bind a GNOME Keyboard Shortcut (Optional)
In **GNOME Settings → Keyboard → View and Customize Shortcuts → Custom Shortcuts**, add:
- **Name:** `Cycle J313 Audio Preset`
- **Command:** `/home/<your-user>/.local/bin/j313-audio cycle`
- **Shortcut:** e.g. `Super + F12`

### Stock A/B Compare & Uninstall
```bash
j313-audio stock           # Switch to stock Asahi speakers
j313-audio enhanced        # Switch back to Enhanced speakers
j313-audio status          # Show active preset, volumes, XTC state, links, and speakersafetyd
./uninstall.sh             # Remove CLI & WirePlumber config, restore stock Asahi audio
./uninstall.sh --purge     # Also delete ~/.config/j313-audio
```

---

## Disclaimer & Affiliation

This project is an independent, personal community configuration and is **not affiliated with or endorsed by the Asahi Linux project or Apple Inc.** Provided "AS IS", without warranty of any kind — see [LICENSE](LICENSE). Always keep `speakersafetyd` enabled and active.

## License

[MIT](LICENSE)
