#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
# Stop MTGO and the VM
# ============================================================
set -e

SSH_KEY="$HOME/.ssh/vm_key"
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
SSH_CMD="ssh -p 2223 $SSH_OPTS -i $SSH_KEY user@localhost"

echo "[*] Stopping MTGO container..."
$SSH_CMD "sudo docker stop mtgo 2>/dev/null; sudo docker rm mtgo 2>/dev/null" 2>/dev/null || true

echo "[*] Killing VNC tunnel..."
pkill -f "ssh.*2223.*5900" 2>/dev/null || true

echo "[*] Shutting down VM..."
$SSH_CMD "sudo poweroff" 2>/dev/null || true

# Wait for QEMU to exit
sleep 3
if pgrep -f "qemu-system-x86_64.*debian-cloud" > /dev/null 2>&1; then
    echo "[*] Force-killing QEMU..."
    pkill -f "qemu-system-x86_64.*debian-cloud" 2>/dev/null || true
fi

echo "[*] Done. Everything stopped."
