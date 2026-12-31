"""Turn pytest's results.xml into a short results.json."""

import json
import sys
import xml.etree.ElementTree as ET

image_sha256, boot_seconds = sys.argv[1:]

tests = {}
for case in ET.parse("results.xml").iter("testcase"):
    name = case.get("name").split("[")[0]
    if case.find("failure") is not None or case.find("error") is not None:
        tests[name] = "failed"
    elif case.find("skipped") is not None:
        # pytest also files expected failures under "skipped"
        tests[name] = case.find("skipped").get("type").removeprefix("pytest.")
    else:
        tests[name] = "passed"

results = {
    "image_sha256": image_sha256,
    "boot_to_ssh_seconds": int(boot_seconds),
    "tests": tests,
}
with open("results.json", "w") as f:
    json.dump(results, f, indent=2)
    f.write("\n")
