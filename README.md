# MTGO on Android — The 7-Layer Emulation Stack

Run **Magic: The Gathering Online** on an Android phone through 7 layers of emulation.

```
┌─────────────────────────────────────────────┐
│  Layer 7:  MTGO.exe (.NET 4.8 / WPF)       │
│  Layer 6:  Wine (Windows API translation)   │
│  Layer 5:  Docker container                 │
│  Layer 4:  Debian 12 (guest OS)             │
│  Layer 3:  QEMU x86_64 (CPU emulation)     │
│  Layer 2:  Termux (Linux on Android)        │
│  Layer 1:  Android (ARM64 phone)            │
└─────────────────────────────────────────────┘
```

> **Status:** MTGO launches, .NET CLR loads, WPF initializes, but rendering
> produces black frames. This is a documentation of the experiment — not a
> turnkey solution (yet).

## How it works

An Android phone runs **Termux**, which provides a Linux environment.
Inside Termux, **QEMU** emulates an entire x86_64 PC in software (TCG).
The virtual machine runs **Debian 12**, configured automatically via **cloud-init**.
Inside Debian, a **Docker** container (based on [pauleve/docker-mtgo](https://github.com/pauleve/docker-mtgo))
provides **Wine** with an X11 display stack (Xvfb + x11vnc).
Wine runs **MTGO.exe**, a .NET 4.8 / WPF application.

You view the result through a **VNC client** on your phone.

## Requirements

- Android phone (ARM64) with **~15 GB free space**
- [Termux](https://f-droid.org/packages/com.termux/) from F-Droid (not Play Store)
- A VNC viewer app (e.g., [AVNC](https://f-droid.org/packages/com.gaurav.avnc/))
- Patience — first boot takes 10-20 minutes under software emulation

## Quick Start

```bash
# 1. Install Termux from F-Droid, open it, then:
pkg update && pkg install git
git clone https://github.com/<YOUR_USERNAME>/mtgo-android.git
cd mtgo-android

# 2. Install dependencies
bash scripts/01-setup-termux.sh

# 3. Create the VM (downloads ~700MB Debian cloud image)
bash scripts/02-create-vm.sh

# 4. First boot — cloud-init configures everything (~10-20 min)
bash scripts/03-first-boot.sh

# 5. Launch MTGO
bash scripts/04-launch-mtgo.sh
# Then open your VNC viewer → localhost:5901
```

## Repository Structure

```
mtgo-android/
├── README.md                  # This file
├── scripts/
│   ├── 01-setup-termux.sh     # Install Termux packages (QEMU, etc.)
│   ├── 02-create-vm.sh        # Download Debian image + create cloud-init ISO
│   ├── 03-first-boot.sh       # First VM boot with cloud-init provisioning
│   ├── 04-launch-mtgo.sh      # One-click MTGO launcher
│   └── stop.sh                # Stop everything
├── vm/
│   └── cloud-init/
│       ├── user-data           # VM auto-configuration
│       └── meta-data           # Instance metadata
├── wine/
│   ├── install-mtgo.sh         # Download MTGO files from CDN
│   ├── patch_mtgo.py           # Binary patcher for Wine compatibility
│   ├── launch_mtgo.sh          # Wine launcher inside Docker
│   └── MTGO.exe.config         # .NET assembly binding configuration
├── docs/
│   ├── architecture.md         # Deep dive into the 7-layer stack
│   ├── troubleshooting.md      # Known issues and solutions
│   └── native-wine.md          # Alternative: Hangover Wine (no QEMU)
└── LICENSE
```

## Documentation

- **[Architecture](docs/architecture.md)** — Detailed explanation of each emulation layer
- **[Troubleshooting](docs/troubleshooting.md)** — Known issues, patches, and workarounds
- **[Native Wine approach](docs/native-wine.md)** — Alternative using Hangover Wine + FEX (no QEMU)

## Alternative Approach: Native Wine on Termux

Instead of running a full x86_64 VM, you can use **Hangover Wine** with the
**FEX** WoW64 backend to run MTGO directly on ARM64. This is faster but
requires more manual setup. See [docs/native-wine.md](docs/native-wine.md).

## Known Limitations

- **Performance**: QEMU TCG (software emulation) is very slow. First boot
  takes 10-20 minutes. MTGO itself is barely interactive.
- **WPF Rendering**: WPF produces black frames — the rendering pipeline
  (wpfgfx_v0400.dll / MilCore) doesn't produce visible output yet.
- **Storage**: The full setup uses ~10-12 GB of disk space.
- **No GPU acceleration**: QEMU TCG cannot pass through the phone's GPU.

## Credits

- [pauleve/docker-mtgo](https://github.com/pauleve/docker-mtgo) — Docker image for MTGO on Linux
- [Hangover Wine](https://github.com/AndreRH/hangover) — Wine with WoW64 x86 emulation on ARM64
- [FEX-Emu](https://github.com/FEX-Emu/FEX) — x86/x86-64 emulator for ARM64
- [Termux](https://termux.dev/) — Linux terminal emulator for Android

## License

MIT — See [LICENSE](LICENSE).
