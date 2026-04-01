#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
# Step 1: Install Termux dependencies for MTGO VM
# ============================================================
# Run this script once after cloning the repository.
# It installs QEMU, cloud-init tools, and other dependencies.
# ============================================================
set -e

echo "=== MTGO on Android: Setting up Termux ==="
echo ""

# Update package list
echo "[1/4] Updating packages..."
pkg update -y

# Install QEMU (x86_64 system emulator)
echo "[2/4] Installing QEMU..."
pkg install -y qemu-system-x86_64

# Install utilities
echo "[3/4] Installing utilities..."
pkg install -y \
    openssh \
    wget \
    curl \
    cdrtools \
    python3

# Verify installation
echo "[4/4] Verifying installation..."
echo ""

if command -v qemu-system-x86_64 &>/dev/null; then
    echo "  qemu-system-x86_64 ... OK"
else
    echo "  qemu-system-x86_64 ... FAILED"
    exit 1
fi

if command -v mkisofs &>/dev/null; then
    echo "  mkisofs (cloud-init)... OK"
else
    echo "  mkisofs (cloud-init)... FAILED"
    exit 1
fi

if command -v python3 &>/dev/null; then
    echo "  python3 .............. OK"
else
    echo "  python3 .............. FAILED"
    exit 1
fi

echo ""
echo "=== Setup complete! ==="
echo "Next step: bash scripts/02-create-vm.sh"
