#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
# Step 2: Create the QEMU VM
# ============================================================
# Downloads the Debian 12 cloud image and creates the
# cloud-init seed ISO for automatic VM configuration.
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
VM_DIR="$HOME/qemu-mtgo"

echo "=== MTGO on Android: Creating VM ==="
echo "VM directory: $VM_DIR"
echo ""

mkdir -p "$VM_DIR"

# --- Download Debian cloud image ---
DEBIAN_URL="https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2"
DISK="$VM_DIR/debian-cloud.qcow2"

if [ -f "$DISK" ]; then
    echo "[1/3] Debian cloud image already exists, skipping download."
else
    echo "[1/3] Downloading Debian 12 cloud image (~700 MB)..."
    echo "      This may take a while on mobile data."
    wget -O "$DISK" "$DEBIAN_URL"
    echo "      Download complete."
fi

# Resize disk to 10GB (default is 2GB, not enough for Docker + MTGO)
echo "      Resizing disk to 10 GB..."
qemu-img resize "$DISK" 10G

# --- Create cloud-init seed ISO ---
echo "[2/3] Creating cloud-init seed ISO..."
SEED_DIR="$VM_DIR/seed"
mkdir -p "$SEED_DIR"

# Copy cloud-init files from project
cp "$PROJECT_DIR/vm/cloud-init/user-data" "$SEED_DIR/user-data"
cp "$PROJECT_DIR/vm/cloud-init/meta-data" "$SEED_DIR/meta-data"

# Generate SSH key for VM access (if not exists)
SSH_KEY="$HOME/.ssh/vm_key"
if [ ! -f "$SSH_KEY" ]; then
    echo "      Generating SSH key for VM access..."
    mkdir -p "$HOME/.ssh"
    ssh-keygen -t ed25519 -f "$SSH_KEY" -N "" -q
fi

# Inject SSH public key into cloud-init user-data
SSH_PUBKEY=$(cat "${SSH_KEY}.pub")
sed -i "s|ssh-ed25519 PLACEHOLDER_KEY|$SSH_PUBKEY|" "$SEED_DIR/user-data"

# Create ISO
mkisofs -output "$VM_DIR/seed.iso" \
    -volid cidata -joliet -rock \
    "$SEED_DIR/user-data" "$SEED_DIR/meta-data"

echo "      seed.iso created."

# --- Copy MTGO scripts into VM directory ---
echo "[3/3] Copying launcher scripts..."
cp "$PROJECT_DIR/wine/install-mtgo.sh" "$VM_DIR/"
cp "$PROJECT_DIR/wine/patch_mtgo.py" "$VM_DIR/"

echo ""
echo "=== VM created successfully! ==="
echo ""
echo "Contents of $VM_DIR:"
ls -lh "$VM_DIR"
echo ""
echo "Next step: bash scripts/03-first-boot.sh"
