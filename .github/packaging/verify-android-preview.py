"""Preview APK identity gate. No signing keys or credentials are read here."""
import os
import re
import subprocess
import sys

PACKAGE = "com.asanstudio.asan_studio"
MAX_VERSION_CODE = 2100000000

def metadata(env):
    digest = env.get("ANDROID_RELEASE_CERT_SHA256", "").lower()
    floor = env.get("ANDROID_RELEASE_VERSION_FLOOR", "")
    if not re.fullmatch(r"[0-9a-f]{64}", digest):
        raise ValueError("Missing or invalid owner-approved Android certificate fingerprint")
    if not re.fullmatch(r"[1-9][0-9]{0,9}", floor) or int(floor) >= MAX_VERSION_CODE:
        raise ValueError("Missing or invalid maximum previously published Android versionCode")
    return digest, int(floor)

def build_identity(env):
    number = env.get("ANDROID_RELEASE_BUILD_NUMBER", "")
    name = env.get("ANDROID_RELEASE_BUILD_NAME", "")
    if not re.fullmatch(r"[1-9][0-9]{0,9}", number) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", name):
        raise ValueError("Invalid prepared Android version")
    # Flutter split APK versionCode adds 1000 * ABI_VERSION; ARM64 = 2.
    code = 2000 + int(number)
    if code > MAX_VERSION_CODE:
        raise ValueError("Prepared Android versionCode exceeds limit")
    return code, name

def check(signer_output, badging_output, digest, floor, expected_code, expected_name):
    certs = re.findall(r"^Signer #(\d+) certificate SHA-256 digest: ([0-9a-fA-F]{64})\s*$", signer_output, re.M)
    if len(certs) != 1 or certs[0][0] != "1" or certs[0][1].lower() != digest:
        raise ValueError("Android certificate does not match the owner-approved signer")
    records = re.findall(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'(?: |$)", badging_output, re.M)
    if len(records) != 1 or records[0][0] != PACKAGE:
        raise ValueError("Android APK application ID is missing, ambiguous or unexpected")
    code = int(records[0][1])
    if code != expected_code or records[0][2] != expected_name:
        raise ValueError("Android APK version does not match prepared ARM64 identity")
    if not floor < code <= MAX_VERSION_CODE:
        raise ValueError("Android APK versionCode must exceed the published high-water mark")
    return code

def read_tool(args):
    try:
        return subprocess.run(args, check=True, capture_output=True, text=True, timeout=60).stdout
    except (OSError, subprocess.SubprocessError, UnicodeError):
        raise ValueError("Android APK verification tool failed") from None

def main():
    try:
        digest, floor = metadata(os.environ)
        if len(sys.argv) == 2 and sys.argv[1] == "--preflight":
            print("Android release identity metadata configured")
            return
        if len(sys.argv) != 4:
            raise ValueError("Usage: verify-android-preview.py APK APKSIGNER AAPT2")
        apk, apksigner, aapt2 = sys.argv[1:]
        signer = read_tool([apksigner, "verify", "--verbose", "--print-certs", apk])
        badging = read_tool([aapt2, "dump", "badging", apk])
        code = check(signer, badging, digest, floor, *build_identity(os.environ))
        print(f"Android release identity verified: versionCode={code}")
    except ValueError as error:
        sys.exit(str(error))

if __name__ == "__main__":
    main()
