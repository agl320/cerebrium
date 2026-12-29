# Show CPU threads and memory
check:
    nproc
    free -h

# Boot a test VM (needs check to pass first)
vm-hello: check
    ./scripts/vm-hello.sh
