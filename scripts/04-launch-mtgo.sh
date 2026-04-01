#!/data/data/com.termux/files/usr/bin/bash
# ============================================================
# Step 4: Launch MTGO (one-click)
# ============================================================
# Starts the VM (if not running), waits for boot, sets up
# the display stack, and launches MTGO in Docker.
#
# Connect a VNC viewer to localhost:5901 to see MTGO.
# ============================================================
set -e

VM_DIR="$HOME/qemu-mtgo"
DISK="$VM_DIR/debian-cloud.qcow2"
SSH_KEY="$HOME/.ssh/vm_key"
SSH_OPTS="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
SSH_CMD="ssh -p 2223 $SSH_OPTS -i $SSH_KEY user@localhost"
VNC_PORT=5901

if [ ! -f "$DISK" ]; then
    echo "ERROR: VM not set up. Run the setup scripts first."
    exit 1
fi

echo "==============================="
echo "   MTGO Launcher for Android"
echo "==============================="
echo ""

# --- Step 1: Start VM if not running ---
if pgrep -f "qemu-system-x86_64.*debian-cloud" > /dev/null 2>&1; then
    echo "[1/4] VM already running."
else
    echo "[1/4] Starting VM (background)..."
    qemu-system-x86_64 \
        -machine q35,accel=tcg \
        -cpu qemu64 \
        -smp 4 \
        -m 3G \
        -drive file="$DISK",format=qcow2,if=virtio \
        -device virtio-net-pci,netdev=net0 \
        -netdev "user,id=net0,hostfwd=tcp::2223-:22,hostfwd=tcp::2375-:2375" \
        -display none \
        -serial file:"$VM_DIR/vm.log" \
        -device virtio-rng-pci \
        -daemonize
    echo "      VM started."
fi

# --- Step 2: Wait for SSH ---
echo "[2/4] Waiting for VM to boot..."
MAX_WAIT=300
ELAPSED=0
while [ $ELAPSED -lt $MAX_WAIT ]; do
    if $SSH_CMD "echo ok" > /dev/null 2>&1; then
        echo "      VM ready! (${ELAPSED}s)"
        break
    fi
    sleep 5
    ELAPSED=$((ELAPSED + 5))
    printf "\r      %ds..." $ELAPSED
done

if [ $ELAPSED -ge $MAX_WAIT ]; then
    echo ""
    echo "ERROR: VM did not boot in ${MAX_WAIT}s."
    echo "Check $VM_DIR/vm.log for details."
    exit 1
fi

# --- Step 3: Start X11 + VNC in VM ---
echo "[3/4] Setting up display..."

if ! $SSH_CMD "pgrep Xvfb" > /dev/null 2>&1; then
    $SSH_CMD "sudo bash -c '
        rm -f /tmp/.X0-lock /tmp/.X11-unix/X0 2>/dev/null
        Xvfb :1 -screen 0 1280x1024x24 -ac &
        sleep 2
        export DISPLAY=:1
        xfwm4 &
        x11vnc -display :1 -forever -nopw -rfbport 5900 -bg
    '" > /dev/null 2>&1
    echo "      X11 + VNC started in VM."
else
    echo "      X11 already running."
fi

# SSH tunnel for VNC
if ! pgrep -f "ssh.*2223.*5900" > /dev/null 2>&1; then
    ssh -p 2223 $SSH_OPTS -i "$SSH_KEY" \
        -L ${VNC_PORT}:localhost:5900 -N -f user@localhost 2>/dev/null
    echo "      VNC tunnel on port $VNC_PORT."
else
    echo "      VNC tunnel already active."
fi

# --- Step 4: Launch MTGO in Docker ---
echo "[4/4] Launching MTGO..."

$SSH_CMD "sudo systemctl is-active docker > /dev/null 2>&1 || sudo systemctl start docker" 2>/dev/null
$SSH_CMD "sudo docker rm -f mtgo 2>/dev/null" > /dev/null 2>&1

$SSH_CMD "sudo docker run -d \
    --name mtgo \
    -e DISPLAY=:1 \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    -v mtgo-wine:/home/wine/.wine \
    --ipc=host \
    --net=host \
    panard/mtgo" > /dev/null 2>&1

echo ""
echo "==============================="
echo "   MTGO is starting!"
echo ""
echo "   Open your VNC viewer and"
echo "   connect to: localhost:$VNC_PORT"
echo ""
echo "   Stop: bash scripts/stop.sh"
echo "==============================="
