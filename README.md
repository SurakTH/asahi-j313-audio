# asahi-j313-audio

macOS-inspired, hardware-safe PipeWire/WirePlumber speaker DSP enhancement for the **MacBook Air 13" M1 (`apple,j313`)** running **Asahi Linux** (tested on Fedora Linux Asahi Remix 44).

> [!CAUTION]
> **MacBook Air 13" M1 (`apple,j313`) ONLY.**
> Do **not** use these profiles on other Apple Silicon Macs (`j293`, `j314`, `j316`, `j413`, etc.) — `install.sh` enforces a device-tree check for `apple,j313` and verifies `speakersafetyd` is running before installing.

## Why?

Stock `asahi-audio` on the M1 MacBook Air (`j313`) aims for a conservative, flat, dual-mono studio response with a `-47.5 .. 0 dB` volume curve. Compared to macOS, many users notice:
- Quiet everyday volume (often needing 80–100% vs. 50–70% on macOS)
- Narrow dual-mono stereo image and thin perceived fullness
- Recessed midrange (`1 / 3 / 6 kHz` dips in the raw FIR balance)

`asahi-j313-audio` adds a **parallel, user-space PipeWire DSP sink** (`MacBook Air J313 Speakers (Enhanced)`) alongside untouched stock `asahi-audio` using **only LV2 plugins already shipped with Fedora Asahi Remix** (`lsp-plugins-lv2` + `lv2-bankstown`) — **0 extra packages**, **0 system file edits**, and **100% update-safe**.

## Key Features

- **Zero Bloat**: Uses `lsp-plugins-lv2` and `lv2-bankstown` already pre-installed by `asahi-audio` (no EasyEffects / Qt / KDE overhead).
- **100% Update-Safe**: Installs strictly under `~/.config/` and `~/.local/bin/`, referencing system `/usr/share/asahi-audio/j313/{44,48,96,192}.wav` so `dnf upgrade` of `asahi-audio`, `pipewire`, `wireplumber`, or `speakersafetyd` never conflicts.
- **1-Click A/B & Auto Headphone Switching**: Stock `MacBook Air J313 Speakers` stays available right next to `Enhanced` in your desktop sound menu, and plugging in headphones or connecting Bluetooth switches automatically (`priority.session: 900` vs. Headphones `1009`).
- **3 Switchable Presets**:
  - `macos` *(default)*: Balanced, lively macOS-like all-rounder — clear upfront vocals, natural drum/instrument punch (`40%` parallel GOTT dynamics), open stereo stage, surgical `6.2 kHz` de-harshing, and silky `11.5–12 kHz` air.
  - `bass`: Fuller psychoacoustic bass harmonics (`final_hp = 200 Hz` strictly preserved) and wider stage for music and movies.
  - `vocal`: Extra-clear centered speech articulation for YouTube, podcasts, and calls.

## Signal Chain & Hardware Safety

```text
Apps
 └─▶ 1. gott_compressor_stereo  (40% parallel wet, 28/24/18 ms attack — lively RMS fullness)
      └─▶ 2. para_equalizer_x16_ms  (M/S tonal balance, mono bass <230 Hz, surgical 6.2 kHz de-harsh, silky air)
           └─▶ 3. bassex (bankstown)  (psychoacoustic harmonics + STRICT 200 Hz excursion HPF)
                └─▶ 4. loud_comp_mono L/R  (ISO 226-2023 equal-loudness volume: -34.0 .. 0.0 dB)
                     └─▶ 5. convL / convR  (system /usr/share/asahi-audio/j313/*.wav, gain = 1.0)
                          └─▶ 6. woofer_bp  (<220 Hz excursion guard: al_0 = 0.65, cr_0 = 2.5)
                               └─▶ 7. final_lim  (true lookahead brickwall -1.0 dBFS, boost = 0)
                                    └─▶ RawSpeakers (hw:AppleJ313,1) + speakersafetyd (1.08 W / 120°C)
```

| Safety Layer | Stock `asahi-audio` 4.1 | `asahi-j313-audio` |
| :--- | :--- | :--- |
| Thermal protection (`speakersafetyd`) | Active (1.08 W / 120°C hardware V/I sense) | **100% untouched & required** |
| Sub-bass excursion HPF (`final_hp`) | `200.0 Hz` | **`200.0 Hz` strictly preserved** (placed *after* GOTT & EQ) |
| Convolver gain & max volume ceiling | `gain = 1.0`, `max = 0.0 dB` | **`gain = 1.0`, `max = 0.0 dB`** (identical ceiling) |
| Woofer excursion guard (`woofer_bp`) | `<200 Hz`, `al_0 = 0.725`, `cr_0 = 1.75` | **`<220 Hz`, `al_0 = 0.65`, `cr_0 = 2.5`** (tighter) |
| Final peak limiter | Soft `15:1` compressor at `0 dBFS` | **True lookahead brickwall `-1.0 dBFS`** (`boost = 0`, prevents high-volume clipping) |

## Requirements

- MacBook Air 13" M1 (`apple,j313`) running Asahi Linux (e.g., Fedora Linux Asahi Remix)
- Working stock audio stack: `asahi-audio`, `speakersafetyd` (active), `pipewire`, `wireplumber`, `lsp-plugins-lv2`, `lv2-bankstown`, `python3`

## Installation

```bash
git clone https://github.com/SurakTH/asahi-j313-audio.git
cd asahi-j313-audio
./install.sh
```

Or install with a specific initial preset (`macos`, `bass`, or `vocal`):

```bash
./install.sh bass
```

## Usage

```bash
j313-audio status         # Show active preset, default sink, volumes, links, and speakersafetyd
j313-audio preset macos   # Balanced macOS-like default
j313-audio preset bass    # Deeper bass & wider soundstage
j313-audio preset vocal   # Crisp centered speech for YouTube/podcasts
j313-audio stock          # Switch to 100% stock Asahi speakers (A/B compare)
j313-audio enhanced       # Switch back to Enhanced speakers
j313-audio uninstall      # Remove user WirePlumber config and restore 100% stock Asahi audio
```

You can also switch between **MacBook Air J313 Speakers (Enhanced)** and **MacBook Air J313 Speakers** directly from GNOME Quick Settings / KDE Audio Volume.

## Disclaimer

This project is an independent community DSP configuration and is not affiliated with or endorsed by the Asahi Linux project or Apple Inc. Always keep `speakersafetyd` enabled and running.

## License

[MIT](LICENSE)
