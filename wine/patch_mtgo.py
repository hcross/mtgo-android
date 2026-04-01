#!/usr/bin/env python3
"""
Patch MTGO.exe for Wine compatibility.

Creates a patched MTGO.exe from MTGO.exe.bak (original backup).
The patches NOP out specific .NET IL instructions that cause crashes
or timeouts under Wine emulation.

Patches applied:
  1. Skip SystemEvents.add_PowerModeChanged (App.ctor)
     → Crashes with "Failed to create system events window thread"
       under Wine + FEX emulation.

  2. Skip Log.StartSession in OnStartup
     → Serilog initialization causes the app to exit after ~16-20s
       due to async timeout.

  3. Skip VisualResourceManager registration in ResolveComponents
     → VRM resource download times out and causes delayed exit.

Usage:
    python3 patch_mtgo.py [--mtgo-dir /path/to/MTGO]

If --mtgo-dir is not specified, uses the default Wine prefix location.
"""
import sys
import os
import argparse


def patch(src_path, dst_path):
    if not os.path.exists(src_path):
        print(f"ERROR: Backup not found at {src_path}")
        print("Copy the original MTGO.exe to MTGO.exe.bak first.")
        sys.exit(1)

    data = bytearray(open(src_path, "rb").read())
    print(f"Read {len(data)} bytes from {src_path}")

    # Patch 1: NOP PowerModeChanged in App.ctor (IL_00c4-00d4, 17 bytes)
    # App.ctor IL body starts at file offset 0x384
    ctor_il = 0x384
    for off in range(0xC4, 0xD5):
        data[ctor_il + off] = 0x00
    print("[1/3] Patched: Skip SystemEvents.add_PowerModeChanged")

    # Patch 2: NOP logging calls in OnStartup (IL_0015-0064)
    # OnStartup IL body starts at file offset 0x60c
    ons_il = 0x60C
    for off in range(0x15, 0x65):
        data[ons_il + off] = 0x00
    print("[2/3] Patched: Skip Log.StartSession + related logging")

    # Patch 3: NOP VisualResourceManager in ResolveComponents (IL_0024-002f, 12 bytes)
    # ResolveComponents IL body starts at file offset 0x1498
    rc_il = 0x1498
    for off in range(0x24, 0x30):
        data[rc_il + off] = 0x00
    print("[3/3] Patched: Skip VisualResourceManager.get_Instance()")

    open(dst_path, "wb").write(data)
    print(f"\nPatched MTGO.exe written to {dst_path}")
    print(f"Original backup at {src_path}")


def main():
    parser = argparse.ArgumentParser(description="Patch MTGO.exe for Wine compatibility")
    parser.add_argument(
        "--mtgo-dir",
        default=None,
        help="Path to the MTGO directory containing MTGO.exe.bak",
    )
    args = parser.parse_args()

    if args.mtgo_dir:
        mtgo_dir = args.mtgo_dir
    else:
        # Default: look in Wine prefix
        wineprefix = os.environ.get("WINEPREFIX", os.path.expanduser("~/.wine"))
        mtgo_dir = os.path.join(
            wineprefix, "drive_c", "Program Files (x86)", "MTGO"
        )

    src = os.path.join(mtgo_dir, "MTGO.exe.bak")
    dst = os.path.join(mtgo_dir, "MTGO.exe")
    patch(src, dst)


if __name__ == "__main__":
    main()
