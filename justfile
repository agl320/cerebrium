# Show CPU threads and memory
check:
    nproc
    free -h
    test -r /dev/kvm -a -w /dev/kvm

# Boot a test VM (needs check to pass first)
vm-hello: check
    ./scripts/vm-hello.sh
