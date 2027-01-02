#!/usr/bin/env bash
# Publish the tested image to the boot VM, named by its hash.

# Stop at the first error, unset variable or failed pipe
set -euo pipefail
cd "$(dirname "$0")/../build"

server=${SERVER:-vboxuser@192.168.2.12}
folder=/var/www/html/images
url=${URL:-http://192.168.2.12/images}

# Only publish the exact image that passed every test
python3 - "$(sha256sum image/cerebrium.qcow2 | cut -d' ' -f1)" <<'PY'
import json, sys
results = json.load(open("results.json"))
if results["image_sha256"] != sys.argv[1]:
    sys.exit("This image hasn't been tested: run just vm-hello first")
if set(results["tests"].values()) != {"passed"}:
    sys.exit("This image failed a test, so it won't be published")
PY

# Start with an empty folder, and delete it at the end
rm -rf publish
mkdir publish
trap 'rm -rf publish' EXIT

# qcow2 to raw, then compress (-T0: use every CPU thread, --rm: delete the raw file after)
qemu-img convert -O raw image/cerebrium.qcow2 publish/image.raw
zstd -q -T0 --rm publish/image.raw

# Name the image by the hash of its contents
hash=$(sha256sum publish/image.raw.zst | cut -d' ' -f1)
name=sha256-$hash
mv publish/image.raw.zst "publish/$name.raw.zst"

# Save the test results next to it
cp results.json "publish/$name.json"
cp image/image-commit "publish/$name.commit"
cp image/image-packages "publish/$name.packages"

# Copy both to the boot VM
rsync -e "ssh -i ~/.ssh/vm_key" --chmod=F644 --progress publish/* "$server:$folder/"

# Download it again and check that nothing changed on the way
echo "$hash  -" > publish/check
curl -fsS "$url/$name.raw.zst" | sha256sum -c publish/check
echo "Published $url/$name.raw.zst"
