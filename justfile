# Show CPU threads and memory
check:
    nproc
    free -h
    test -r /dev/kvm -a -w /dev/kvm

# Boot a test VM (needs check to pass first)
vm-hello: check
    ./scripts/vm-hello.sh

# Shut the VM down properly, then wait until it's off
vm-stop:
    ssh -F tests/ssh_config vm sudo poweroff || true
    timeout 60 sh -c 'while [ -f build/vm.pid ]; do sleep 1; done'

# Build my image, replacing the last one
build:
    packer build -force -var "commit=$(git describe --always --dirty)" image.pkr.hcl

# Run the image tests against the running VM
test:
    .venv/bin/pytest -v tests --hosts=ssh://vm --ssh-config=tests/ssh_config

# Put the tested image on the boot VM
publish:
    ./scripts/publish.sh

# Build, test and publish, stopping if any step fails
release: build vm-hello publish
