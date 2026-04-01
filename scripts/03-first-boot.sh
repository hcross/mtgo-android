#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
# Step 3: First boot — cloud-init provisioning
# ============================================================
# Boots the VM with the cloud-init seed ISO attached.
# cloud-init will automatically:
#   - Create user 'user' (password: mtgo)
#   - Install Docker, X11, VNC, XFCE
#   - Configure Docker for remote access
#   - Pull the MTGO Docker image
#
# This takes 10-20 minutes under QEMU TCG emulation.
# The VM runs in the foreground so you can watch progress.
# Press Ctrl+A X to quit QEMU when done.
# ============================================================
set -e

VM_DIR="$HOME/qemu-mtgo"
DISK="$VM_DIR/debian-cloud.qcow2"
SEED="$VM_DIR/seed.iso"
RAM="3G"
CPUS="4"

if [ ! -f "$DISK" ]; then
    echo "ERROR: VM disk not found at $DISK"
    echo "Run scripts/02-create-vm.sh first."
    exit 1
fi

if [ ! -f "$SEED" ]; then
    echo "ERROR: Seed ISO not found at $SEED"
    echo "Run scripts/02-create-vm.sh first."
    exit 1
fi

echo "=== MTGO on Android: First Boot (cloud-init) ==="
echo ""
echo "The VM will boot and auto-configure itself."
echo "This takes 10-20 minutes under software emulation."
echo ""
echo "  VNC:    localhost:5900 (connect with VNC viewer to watch)"
echo "  SSH:    ssh -p 2223 user@localhost (password: mtgo)"
echo "  Quit:   Ctrl+A X"
echo ""
echo "Wait until you see 'Cloud-init finished' in the console,"
echo "then quit with Ctrl+A X."
echo ""
echo "Starting VM..."
echo ""

qemu-system-x86_64 \
    -machine q35,accel=tcg \
    -cpu qemu64 \
    -smp "$CPUS" \
    -m "$RAM" \
    -drive file="$DISK",format=qcow2,if=virtio \
    -drive file="$SEED",format=raw,if=virtio,readonly=on \
    -device virtio-net-pci,netdev=net0 \
    -netdev user,id=net0,hostfwd=tcp::2223-:22,hostfwd=tcp::2375-:2375,hostfwd=tcp::5901-:5900 \
    -vnc :0 \
    -device virtio-vga \
    -serial mon:stdio \
    -device virtio-rng-pci

echo ""
echo "=== VM stopped ==="
echo "If cloud-init completed successfully, run:"
echo "  bash scripts/04-launch-mtgo.sh"
echo ""
echo "For subsequent boots (no cloud-init), the launcher script"
echo "will start the VM automatically."
