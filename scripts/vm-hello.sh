#!/usr/bin/env bash
# Boot a fresh Ubuntu VM with KVM, prove SSH works, then stop it.

# Stop at the first error, unset variable or failed pipe
set -euo pipefail

# Work in build/, wherever the script is called from
cd "$(dirname "$0")/.."
mkdir -p build
cd build

base=ubuntu-24.04-server-cloudimg-amd64.img
image=${IMAGE:-image/cerebrium.qcow2}
url=https://cloud-images.ubuntu.com/releases/noble/release
key=$HOME/.ssh/vm_key
port=2222

# 1. Download the image once, and check it every time
if [ ! -f "$base" ]; then
  curl -fLO "$url/$base"
  curl -fLO "$url/SHA256SUMS"
fi
sha256sum -c --ignore-missing SHA256SUMS

# 2. Create the test key if it's missing
if [ ! -f "$key" ]; then
  mkdir -p "$HOME/.ssh"
  ssh-keygen -q -t ed25519 -N "" -f "$key"
fi

# 3. Start from a clean disk
rm -f vm.qcow2 console.log journal.log results.xml results.json
cp /usr/share/OVMF/OVMF_VARS_4M.fd uefi-vars.fd
qemu-img create -q -f qcow2 -b "$image" -F qcow2 vm.qcow2 10G

# 4. Write the first-boot settings
cat > user-data <<EOF
#cloud-config
hostname: vm-hello
users:
  - name: lab
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - $(cat "$key.pub")
EOF
# BREAK=1 adds a service that fails, to prove the tests catch it
if [ "${BREAK:-0}" = 1 ]; then
  cat >> user-data <<'EOF'
runcmd:
  - systemd-run --unit=broken sh -c 'echo "broken on purpose"; exit 1'
EOF
fi
echo "instance-id: vm-hello" > meta-data
cloud-localds seed.img user-data meta-data

# 5. Start the VM, and stop it whenever this script ends
SECONDS=0
qemu-system-x86_64 \
  -enable-kvm -cpu host -smp 2 -m 2048 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=uefi-vars.fd \
  -drive file=vm.qcow2,if=virtio \
  -drive file=seed.img,format=raw,if=virtio \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$port-:22 \
  -display none -serial file:console.log \
  -daemonize -pidfile vm.pid
trap 'kill "$(cat vm.pid)"' EXIT

# 6. Try SSH every 2 seconds, up to 60 times
# Every VM has a new host key, so don't check or remember it
vm_ssh() {
  ssh -i "$key" -p "$port" -o BatchMode=yes -o ConnectTimeout=3 \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR lab@127.0.0.1 "$@"
}
for try in $(seq 60); do
  if vm_ssh true 2>/dev/null; then
    boot_seconds=$SECONDS
    echo "SSH works after about $boot_seconds seconds"

    # Run the tests, but remember a failure instead of stopping here
    status=0
    ../.venv/bin/pytest -v ../tests --hosts=ssh://vm --ssh-config=../tests/ssh_config \
      --junitxml=results.xml || status=$?

    # Save the evidence, then pass on the tests' result
    vm_ssh 'sudo journalctl -b --no-pager' > journal.log
    python3 ../scripts/write_results.py "$(sha256sum "$image" | cut -d' ' -f1)" "$boot_seconds"
    exit "$status"
  fi
  sleep 2
done

echo "SSH never came up. Last console lines:"
tail -n 20 console.log
exit 1
