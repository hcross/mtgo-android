# Architecture: The 7-Layer Emulation Stack

This document explains how MTGO runs on an Android phone through 7 layers
of emulation, from the physical hardware to the application.

## Overview

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│  Layer 7:  MTGO.exe                                        │
│            .NET 4.8 / WPF application                      │
│            Patched for Wine compatibility                   │
│                                                             │
│  Layer 6:  Wine                                            │
│            Windows API → Linux syscall translation          │
│            Runs inside Docker (panard/mtgo image)           │
│                                                             │
│  Layer 5:  Docker                                          │
│            Containerized Wine + display stack               │
│            Xvfb + x11vnc for remote display                │
│                                                             │
│  Layer 4:  Debian 12 (Guest OS)                            │
│            x86_64 Linux, auto-provisioned via cloud-init   │
│            Runs Docker daemon exposed on TCP                │
│                                                             │
│  Layer 3:  QEMU (TCG software emulation)                   │
│            Emulates full x86_64 PC on ARM64                │
│            q35 machine type, 4 vCPUs, 3 GB RAM             │
│                                                             │
│  Layer 2:  Termux                                          │
│            Linux terminal environment on Android            │
│            Provides QEMU, SSH, networking                   │
│                                                             │
│  Layer 1:  Android (ARM64)                                 │
│            Physical phone hardware                          │
│            Provides storage, networking, display            │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Layer 1: Android (ARM64)

The physical phone. Any modern Android phone with an ARM64 SoC will work.

**Requirements:**
- ARM64 processor (Snapdragon, Dimensity, Exynos, Tensor, etc.)
- At least 4 GB RAM (6+ GB recommended)
- ~15 GB free storage
- Android 7+ (for Termux compatibility)

**What it provides:**
- Hardware resources (CPU, RAM, storage)
- Network connectivity
- VNC viewer app for display

## Layer 2: Termux

[Termux](https://termux.dev/) is a terminal emulator and Linux environment
for Android. It runs without root access.

**Must be installed from F-Droid** (the Play Store version is outdated and
broken).

**What it provides:**
- Full Linux userspace (bash, apt/pkg, SSH, Python, etc.)
- QEMU system emulator (`qemu-system-x86_64`)
- Networking (port forwarding from QEMU guest to Android)
- File system for VM disk images

**Key packages:**
```bash
pkg install qemu-system-x86_64 openssh wget curl cdrtools python3
```

## Layer 3: QEMU (TCG)

QEMU emulates a complete x86_64 PC using software-based CPU translation
(TCG — Tiny Code Generator). This is the core of the emulation stack:
it translates every x86_64 instruction into ARM64 instructions at runtime.

**Configuration:**
- Machine type: `q35` (modern Intel chipset emulation)
- CPU: `qemu64` (generic x86_64)
- vCPUs: 4
- RAM: 3 GB
- Disk: `debian-cloud.qcow2` (virtio, 10 GB)
- Network: user-mode with port forwarding
- Display: VNC (port 5900) or headless

**Port forwarding:**
| Host port | Guest port | Service |
|-----------|-----------|---------|
| 2223      | 22        | SSH     |
| 2375      | 2375      | Docker  |
| 5901      | 5900      | VNC     |

**Performance note:** TCG is pure software emulation — no hardware
acceleration (KVM) is available because the host is ARM64 and the guest
is x86_64. This makes everything ~10-50x slower than native. First boot
takes 10-20 minutes.

## Layer 4: Debian 12 (Guest OS)

The QEMU VM runs Debian 12 "Bookworm" using an official cloud image.
The first boot is automated via **cloud-init**, which:

1. Creates user `user` with password `mtgo` and sudo access
2. Installs Docker, X11, VNC, and XFCE desktop
3. Exposes the Docker daemon on TCP port 2375
4. Expands the disk partition to use the full 10 GB
5. Pre-pulls the MTGO Docker image

**Cloud-init configuration** is stored in `vm/cloud-init/user-data` and
baked into `seed.iso` (a small ISO image attached to the VM on first boot).

After first boot, `seed.iso` is no longer needed and the VM boots
normally from the qcow2 disk.

## Layer 5: Docker

Docker runs inside the VM and provides an isolated environment for Wine
and the display stack. We use the [panard/mtgo](https://github.com/pmusic/docker-mtgo)
Docker image, which bundles:

- Wine (pre-configured for MTGO)
- Xvfb (virtual X11 framebuffer)
- x11vnc (VNC server)

**Why Docker?** It simplifies the Wine setup enormously. Instead of manually
installing Wine, Mono, fonts, and configuring the prefix, the Docker image
handles all of this. It also makes the setup reproducible and easy to reset.

**Container configuration:**
```bash
docker run -d \
    --name mtgo \
    -e DISPLAY=:1 \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    -v mtgo-wine:/home/wine/.wine \
    --ipc=host \
    --net=host \
    panard/mtgo
```

## Layer 6: Wine

Wine translates Windows API calls into Linux system calls, allowing
Windows applications to run on Linux. Inside the Docker container,
Wine provides:

- Windows filesystem (C: drive mapped to the Linux filesystem)
- Windows registry
- DirectX → OpenGL/Vulkan translation (wined3d)
- GDI/USER32 window management → X11
- .NET Framework (via Mono or native .NET)

**MTGO-specific configuration:**
- Assembly binding redirects in `MTGO.exe.config`
- WPF display switches for headless rendering
- `EnableOptimizedVisuals=0` to reduce GPU requirements

## Layer 7: MTGO.exe

Magic: The Gathering Online is a .NET 4.8 / WPF application built by
Daybreak Games (formerly Wizards of the Coast / Hasbro).

**Technology stack:**
- .NET Framework 4.8.1
- WPF (Windows Presentation Foundation) for UI
- Direct3D 9 for rendering
- Entity Framework + SQLite for local data
- Serilog for logging
- Telerik UI controls

**Binary patches** are required to prevent crashes under Wine. The
`patch_mtgo.py` script NOPs out three problematic code paths:

1. **PowerModeChanged**: Crashes with "Failed to create system events
   window thread" — a Win32 API not fully implemented in Wine.

2. **Log.StartSession**: Serilog initialization triggers an async timeout
   that kills the app after ~16-20 seconds.

3. **VisualResourceManager**: Attempts to download visual resources from
   a CDN, times out, and kills the app.

See [troubleshooting.md](troubleshooting.md) for details on these patches.

## Display Pipeline

The visual output travels through several layers:

```
MTGO (WPF/D3D9) → Wine (wined3d) → X11 (Xvfb) → x11vnc → VNC
    ↓ (inside Docker, inside VM)
VNC server on guest port 5900
    ↓ (QEMU port forwarding)
Host port 5901
    ↓ (Termux localhost)
VNC viewer app on Android
```

## Network Architecture

```
Internet ← Android WiFi/LTE
    ↓
Termux (localhost ports: 2223, 2375, 5901)
    ↓ (QEMU user-mode NAT)
Debian VM (ports: 22, 2375, 5900)
    ↓ (Docker --net=host)
Wine container → MTGO connects to game servers
```

MTGO's network traffic flows through this entire chain to reach the
Daybreak Games servers. Latency is minimal since the QEMU NAT and
Docker networking add negligible overhead compared to the emulation cost.
