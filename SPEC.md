# Image specification

What must be true of every image. Each line has one test.

1. The OS is Ubuntu 24.04.
2. The machine boots with UEFI.
3. cloud-init finishes without errors.
4. No systemd service has failed.
5. SSH refuses password logins.
6. Only SSH accepts connections from outside the machine.
7. Automatic updates are off.
8. The machine has its own machine ID, not the build VM's.
9. The machine has its own SSH host key, not the build VM's.
10. The build user is gone.

