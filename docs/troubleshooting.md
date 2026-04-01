# Troubleshooting

## Common Issues

### VM won't boot / takes forever

**Symptom:** QEMU starts but nothing happens for a very long time.

**Cause:** TCG software emulation is inherently slow on ARM64.

**Solution:**
- First boot (with cloud-init) genuinely takes 10-20 minutes. Be patient.
- Subsequent boots are faster (~3-5 minutes).
- Connect via VNC (port 5900) to watch boot progress.
- Check `~/qemu-mtgo/vm.log` for serial console output.
- Ensure you have at least 3 GB of free RAM on the phone.

### Can't SSH into the VM

**Symptom:** `ssh -p 2223 user@localhost` fails.

**Solutions:**
- Wait longer — SSH starts late in the boot process.
- Check if QEMU is running: `pgrep -f qemu-system`
- Verify port forwarding: the VM must be started with
  `-netdev user,...,hostfwd=tcp::2223-:22`
- Default credentials: user `user`, password `mtgo`

### Docker daemon not accessible

**Symptom:** `docker` commands fail inside the VM.

**Solutions:**
- `sudo systemctl start docker`
- Check if user is in docker group: `groups` (should show `docker`)
- If cloud-init hasn't finished, wait and retry.

### VNC shows nothing / black screen

**Symptom:** VNC viewer connects but shows a black screen.

**Solutions:**
- Ensure Xvfb is running in the VM: `pgrep Xvfb`
- Ensure x11vnc is running: `pgrep x11vnc`
- Start the display manually:
  ```bash
  ssh -p 2223 user@localhost
  sudo Xvfb :1 -screen 0 1280x1024x24 -ac &
  sudo x11vnc -display :1 -forever -nopw -bg
  ```

### "Disk full" errors

**Symptom:** Package installation or Docker pull fails with ENOSPC.

**Solutions:**
- The Debian cloud image defaults to 2 GB. The setup script resizes it
  to 10 GB, but `growpart` / `resize2fs` must run inside the VM.
- Manually resize: `sudo growpart /dev/vda 1 && sudo resize2fs /dev/vda1`
- Check disk: `df -h /`

---

## MTGO-Specific Issues

### MTGO.exe crashes immediately

**Symptom:** Wine exits right after launching MTGO.exe.

**Cause:** Unpatched MTGO.exe contains code paths that crash under Wine.

**Solution:** Run `patch_mtgo.py` to apply the three compatibility patches:
```bash
python3 patch_mtgo.py --mtgo-dir "/path/to/MTGO"
```

Make sure `MTGO.exe.bak` (the original unmodified binary) exists.

### Patch 1: PowerModeChanged crash

**Error:** `ExternalException: Failed to create system events window thread`

**Root cause:** `App.ctor` calls `SystemEvents.add_PowerModeChanged`, which
tries to create a Win32 message-only window. Wine's implementation of this
API is incomplete, especially under emulation.

**Fix:** NOP the IL instructions at App.ctor offset 0xC4-0xD4 (17 bytes).
This skips the PowerModeChanged event subscription entirely. MTGO doesn't
need power management notifications.

### Patch 2: Log.StartSession timeout

**Error:** App exits silently after ~16-20 seconds.

**Root cause:** `OnStartup` calls `Log.StartSession`, which initializes
Serilog with file sinks. Under emulation, this triggers an async timeout
in the logging pipeline that eventually calls `Environment.Exit()`.

**Fix:** NOP the IL instructions at OnStartup offset 0x15-0x64. This skips
all logging initialization. MTGO runs fine without Serilog.

### Patch 3: VisualResourceManager timeout

**Error:** App exits silently after ~16-20 seconds (same symptom as above).

**Root cause:** `ResolveComponents` registers the VisualResourceManager,
which tries to download visual theme resources from a CDN. The download
times out under emulation and triggers app exit.

**Fix:** NOP the IL instructions at ResolveComponents offset 0x24-0x2F.
This skips the VRM registration. MTGO falls back to built-in resources.

### WPF renders black frames

**Symptom:** MTGO window appears but content is entirely black.

**Status:** This is the current unsolved blocker.

**What's happening:**
- D3D9 initializes (Direct3DCreate9Ex, GetAdapterCount, CheckDeviceType)
- But no `CreateDevice` call occurs
- The WPF rendering thread (MilCore / wpfgfx_v0400.dll) produces no output
- `UpdateLayeredWindow` receives 100% black pixel data

**Possible causes:**
1. `wpfgfx_v0400.dll` (native C++ MilCore) crashes silently in the
   rendering thread
2. D3D9 tier check returns tier 0 and software fallback fails
3. XAML theme resources fail to load
4. The rendering thread never starts

**Things that have been tried:**
- `DisableHWAcceleration=1` in registry → same result (black frames)
- `MaxPixelShaderInstructionSlots=0` → no effect
- DPI registry switches → causes XamlParseException, reverted

**Investigation leads:**
- Trace wpfgfx with `WINEDEBUG=+d3d9` to check rendering thread
- Verify `MilCore::CComposition::ProcessComposition` is called
- Test with a simple WPF "Hello World" app to isolate the issue

### MTGO.exe.config assembly binding errors

**Symptom:** FileLoadException for Serilog or other assemblies.

**Solution:** Ensure `MTGO.exe.config` is placed next to `MTGO.exe` with
the correct assembly binding redirects. The config file in this repository
(`wine/MTGO.exe.config`) has all necessary redirects.

---

## Performance Tips

- **Close other apps** on your phone while running the VM.
- **Use headless mode** (`-display none`) when VNC isn't needed for
  debugging — saves QEMU resources.
- **Don't run cloud-init twice** — after first boot, use `noseed` mode.
- **Allocate less RAM** if your phone has < 6 GB: change RAM from `3G`
  to `2G` in the launch script (Docker and MTGO may run out of memory).
