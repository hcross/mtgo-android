# Alternative: Native Wine on Termux (No QEMU)

Instead of running a full x86_64 VM, you can run MTGO directly on ARM64
using **Hangover Wine** with the **FEX** WoW64 emulation backend.

This approach is significantly faster (no QEMU overhead) but requires more
manual setup and has its own set of compatibility challenges.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│  Layer 5:  MTGO.exe (.NET 4.8.1 / WPF)                    │
│  Layer 4:  .NET CLR (JIT compilation, x86 → ARM64 via FEX)│
│  Layer 3:  Hangover Wine 11.0 (WoW64 mode)                │
│  Layer 2:  FEX-Emu (x86 → ARM64 dynamic translation)      │
│  Layer 1:  Termux + fix_wx.so (Android workarounds)        │
│  Layer 0:  Android (ARM64)                                 │
└─────────────────────────────────────────────────────────────┘
```

## Prerequisites

- [Termux](https://f-droid.org/packages/com.termux/) from F-Droid
- [Termux:X11](https://github.com/nickyonge/termux-x11/releases) for display
- Hangover Wine (pre-built ARM64 package)
- Python 3 (for patching MTGO.exe)

## Key Components

### Hangover Wine

[Hangover](https://github.com/AndreRH/hangover) is a fork of Wine that
adds WoW64 (Windows-on-Windows 64-bit) support for ARM64. It can run
32-bit x86 Windows applications on ARM64 Linux by integrating an x86
emulation backend.

**Installation path:** `$PREFIX/opt/hangover-wine/`

### FEX-Emu (WoW64 Backend)

[FEX-Emu](https://github.com/FEX-Emu/FEX) provides x86/x86-64 CPU
emulation on ARM64. In Hangover Wine, it's used as the WoW64 backend
that translates x86 instructions to ARM64.

**Critical step:** Replace the default `wowbox64.dll` with FEX's
`libwow64fex.dll`:

```bash
cd $PREFIX/opt/hangover-wine/lib/wine/aarch64-windows/
cp wowbox64.dll wowbox64.dll.orig
cp libwow64fex.dll wowbox64.dll
```

**Why?** The default WowBox64 backend has a fatal bug: .NET CLR's
Structured Exception Handling (SEH) triggers an infinite `NtContinue`
loop that freezes the process. FEX handles SEH correctly.

### fix_wx.so

A custom shared library (`LD_PRELOAD`) that works around 4 Android-specific
issues:

1. **W^X memory protection**: Android prohibits RWX memory mappings.
   fix_wx.so intercepts `mprotect()` calls to manage Wine's JIT code
   regions.

2. **noexec /data/data**: Android's app data partition is mounted noexec.
   fix_wx.so tricks the linker into loading Wine's PE binaries.

3. **wine-preloader emulation**: Wine normally uses a preloader to set up
   the address space. fix_wx.so emulates this on Android where the
   preloader can't run.

4. **/proc/self/exe fix**: Wine reads `/proc/self/exe` to find itself.
   fix_wx.so intercepts this to return the correct Wine binary path.

### .NET Framework 4.8.1

MTGO requires .NET Framework 4.8. Wine's Mono implementation is
insufficient — you need the actual Windows .NET runtime installed in the
Wine prefix.

**Important:** Use .NET 4.8**.1**, not 4.8 RTM (2019). The RTM version
throws `Arg_ResourceFileUnsupportedVersion` with MTGO's 2026 assemblies.

### Termux:X11

The display server. Must be launched with the `-legacy-drawing` flag:

```bash
# In base Termux (not proot):
termux-x11 :0 -legacy-drawing
```

**Why `-legacy-drawing`?** Without it, depth-32 (ARGB) and depth-24
windows are invisible. The flag forces software rendering (no
AHardwareBuffers), which Wine's X11 driver requires.

## Setup Steps

### 1. Install Termux packages

```bash
pkg install x11-repo
pkg install termux-x11-nightly
pkg install python3
```

### 2. Install Hangover Wine

Follow the [Hangover build instructions](https://github.com/AndreRH/hangover)
or find a pre-built ARM64 package for Termux.

### 3. Apply FEX backend fix

```bash
cd $PREFIX/opt/hangover-wine/lib/wine/aarch64-windows/
cp wowbox64.dll wowbox64.dll.orig
cp libwow64fex.dll wowbox64.dll

# Also in the Wine prefix:
cd ~/.mtgo/drive_c/windows/system32/
cp wowbox64.dll wowbox64.dll.orig
cp libwow64fex.dll wowbox64.dll
```

### 4. Initialize Wine prefix

```bash
export LD_PRELOAD="$PREFIX/lib/fix_wx.so"
export WINE=$PREFIX/opt/hangover-wine/bin/wine
export WINEPREFIX=$HOME/.mtgo
export DISPLAY=:0

$WINE wineboot --init
```

### 5. Install .NET 4.8.1

Download the .NET 4.8.1 offline installer and run it through Wine, or
manually extract the framework files into the Wine prefix.

### 6. Disable NGEN service

The .NET NGEN (Native Image Generator) service crashes FEX:

```bash
cd "$WINEPREFIX/drive_c/windows/Microsoft.NET/Framework/v4.0.30319/"
mv mscorsvw.exe mscorsvw.exe.disabled

cd "$WINEPREFIX/drive_c/windows/Microsoft.NET/Framework64/v4.0.30319/"
mv mscorsvw.exe mscorsvw.exe.disabled
```

### 7. Download and patch MTGO

```bash
bash wine/install-mtgo.sh
python3 wine/patch_mtgo.py
```

### 8. Launch

```bash
# Terminal 1 (base Termux): Start display
termux-x11 :0 -legacy-drawing

# Terminal 2: Launch MTGO
export LD_PRELOAD="$PREFIX/lib/fix_wx.so"
export WINE=$PREFIX/opt/hangover-wine/bin/wine
export WINEDLLPATH=$PREFIX/opt/hangover-wine/lib/wine
export WINELOADER=$WINE
export WINESERVER=$PREFIX/opt/hangover-wine/bin/wineserver
export WINEPREFIX=$HOME/.mtgo
export DISPLAY=:0
export WINEDEBUG=-all
export WINEDLLOVERRIDES="mscoree=n"
export COMPlus_JITMinOpts=1
export COMPlus_TieredCompilation=0
export COMPlus_gcConcurrent=0

$WINE explorer /desktop=mtgo,1080x2160 \
    "$WINEPREFIX/drive_c/Program Files (x86)/MTGO/MTGO.exe"
```

## Environment Variables Reference

| Variable | Value | Purpose |
|----------|-------|---------|
| `LD_PRELOAD` | `$PREFIX/lib/fix_wx.so` | Android W^X workarounds |
| `WINE` | `$PREFIX/opt/hangover-wine/bin/wine` | Wine binary |
| `WINEPREFIX` | `$HOME/.mtgo` | Wine configuration directory |
| `WINEDEBUG` | `-all` | Suppress Wine debug output |
| `WINEDLLOVERRIDES` | `mscoree=n` | Use native .NET, not Mono |
| `COMPlus_JITMinOpts` | `1` | Minimal JIT — prevents SEH loops |
| `COMPlus_TieredCompilation` | `0` | Disable tiered compilation |
| `COMPlus_gcConcurrent` | `0` | Disable concurrent GC |

## Wine Registry Settings

Apply via `regedit` or edit `system.reg` / `user.reg` directly:

```reg
[Software\Wine\X11 Driver]
"ClientSideGraphics"="Y"
"ClientSideWithRender"="Y"
"ScreenDepth"="24"
```

## Current Status

**What works:**
- Wine boots and initializes ✓
- .NET 4.8.1 CLR loads ✓
- JIT compilation works ✓
- MTGO.exe Main() executes ✓
- WPF Dispatcher processes messages ✓
- Network connectivity works ✓
- Wine virtual desktop visible ✓
- MTGO windows appear (with decorations) ✓

**Current blocker:**
- WPF rendering produces black frames (same issue as QEMU approach)
- wpfgfx_v0400.dll (MilCore) doesn't produce visible output
- D3D9 initializes but CreateDevice is never called

## Alternative: Box64 + Wine Staging

Another variant uses [Box64](https://github.com/ptitSeb/box64) as the
x86 emulator instead of Hangover's built-in FEX:

```bash
# Via xow64 script (https://github.com/ar37-rs/xow64-wine)
export BOX64_MMAP32=1
export BOX64_X11THREADS=1
export BOX64_DYNAREC_SAFEFLAGS=2
export WINEESYNC_TERMUX=1
```

This approach was abandoned because Box64's WowBox64 backend cannot
handle .NET CLR's SEH, causing infinite NtContinue loops. FEX is the
only working backend for .NET applications.
