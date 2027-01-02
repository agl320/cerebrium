"""One test per line in SPEC.md."""
from pathlib import Path

# The build VM's machine ID and SSH host key, saved by Packer
BUILD = Path(__file__).parent.parent / "build/image"
import pytest


# Rule 1
def test_os_is_ubuntu_2404(host):
    assert host.system_info.distribution == "ubuntu"
    assert host.system_info.release == "24.04"


# Rule 2
def test_boots_with_uefi(host):
    # Linux creates this folder only when it was started by UEFI
    assert host.file("/sys/firmware/efi").is_directory


# Rule 3
def test_cloud_init_finished(host):
    # --wait: don't answer until cloud-init is done
    # Exit code 0 = no errors, 1 = failed, 2 = finished with some errors
    result = host.run("cloud-init status --wait --long")
    assert result.rc == 0, result.stdout


# Rule 4
def test_no_failed_services(host):
    assert host.check_output("systemctl --failed --no-legend --plain") == ""


# Rule 5
def test_ssh_refuses_passwords(host):
    # sshd -T prints the settings the SSH server really uses
    with host.sudo():
        settings = host.check_output("sshd -T").splitlines()
    assert "passwordauthentication no" in settings
    assert "kbdinteractiveauthentication no" in settings


# Rule 6
def test_only_ssh_is_reachable(host):
    # -H no header, -l listening, -t TCP, -n show port numbers
    lines = host.check_output("ss -Hltn").splitlines()
    addresses = [line.split()[3] for line in lines]
    # 127.x and ::1 can only be reached from inside the machine
    outside = [a for a in addresses if not a.startswith(("127.", "[::1]"))]
    ports = {a.rsplit(":", 1)[1] for a in outside}
    assert ports == {"22"}, outside


# Rule 7
def test_automatic_updates_are_off(host):
    config = host.check_output("apt-config dump")
    assert 'APT::Periodic::Unattended-Upgrade "1"' not in config
# Rule 8
def test_has_its_own_machine_id(host):
    machine_id = host.file("/etc/machine-id").content_string.strip()
    assert len(machine_id) == 32
    assert machine_id != (BUILD / "build-machine-id").read_text().strip()


# Rule 9
def test_has_its_own_ssh_host_key(host):
    key = host.file("/etc/ssh/ssh_host_ed25519_key.pub").content_string.split()[1]
    assert key != (BUILD / "build-host-key.pub").read_text().split()[1]


# Rule 10
def test_build_user_is_gone(host):
    assert not host.user("packer").exists
