# Image specification

What must be true of every image. Each line has one test.

1. The OS is Ubuntu 24.04.
2. The machine boots with UEFI.
3. cloud-init finishes without errors.
4. No systemd service has failed.
5. SSH refuses password logins.
6. Only SSH accepts connections from outside the machine.
7. Automatic updates are off.
