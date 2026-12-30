"""One test per line in SPEC.md."""


# Rule 1
def test_os_is_ubuntu_2404(host):
    assert host.system_info.distribution == "ubuntu"
    assert host.system_info.release == "24.04"
