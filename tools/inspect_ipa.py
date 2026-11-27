"""检查构建出来的 IPA：包名、版本、最低系统、架构、签名、体积。

用法：python tools/inspect_ipa.py path/to/QingZhang.ipa
"""
from __future__ import annotations

import plistlib
import struct
import sys
import zipfile
from pathlib import Path

CPU_ARM64 = 0x0100000C
LC_CODE_SIGNATURE = 0x1D
LC_BUILD_VERSION = 0x32
LC_VERSION_MIN_IPHONEOS = 0x25


def decode_version(packed: int) -> str:
    major = (packed >> 16) & 0xFFFF
    minor = (packed >> 8) & 0xFF
    patch = packed & 0xFF
    return f"{major}.{minor}.{patch}" if patch else f"{major}.{minor}"


def macho_info(data: bytes) -> dict:
    magic = struct.unpack("<I", data[:4])[0]
    if magic not in (0xFEEDFACF, 0xCFFAEDFE):
        return {"error": f"not a thin 64-bit Mach-O (magic={magic:#x})"}

    cputype = struct.unpack("<i", data[4:8])[0]
    ncmds = struct.unpack("<I", data[16:20])[0]
    offset = 32
    minos = None
    sdk = None
    signed = False

    for _ in range(ncmds):
        if offset + 8 > len(data):
            break
        cmd, cmdsize = struct.unpack("<II", data[offset:offset + 8])
        if cmd == LC_BUILD_VERSION:
            platform, minos_raw, sdk_raw = struct.unpack("<III", data[offset + 8:offset + 20])
            minos = decode_version(minos_raw)
            sdk = decode_version(sdk_raw)
        elif cmd == LC_VERSION_MIN_IPHONEOS:
            minos_raw, sdk_raw = struct.unpack("<II", data[offset + 8:offset + 16])
            minos = decode_version(minos_raw)
            sdk = decode_version(sdk_raw)
        elif cmd == LC_CODE_SIGNATURE:
            signed = True
        offset += cmdsize

    return {
        "arch": "arm64" if cputype == CPU_ARM64 else f"cputype={cputype:#x}",
        "minos": minos,
        "sdk": sdk,
        "has_code_signature": signed,
    }


def main(path_arg: str) -> int:
    path = Path(path_arg)
    if not path.exists():
        print(f"missing {path}")
        return 2

    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        apps = sorted({n.split("/")[1] for n in names if n.startswith("Payload/") and n.count("/") >= 2})
        if not apps:
            print("no Payload/*.app in ipa")
            return 1
        app = apps[0]

        info = plistlib.loads(archive.read(f"Payload/{app}/Info.plist"))
        binary = f"Payload/{app}/{info.get('CFBundleExecutable', app[:-4])}"
        data = archive.read(binary)

        print(f"ipa            : {path.name}  ({path.stat().st_size / 1024 / 1024:.2f} MB)")
        print(f"bundle         : {info.get('CFBundleIdentifier')}")
        print(f"display name   : {info.get('CFBundleDisplayName')}")
        print(f"version        : {info.get('CFBundleShortVersionString')} (build {info.get('CFBundleVersion')})")
        print(f"minimum iOS    : {info.get('MinimumOSVersion')}")
        print(f"device family  : {info.get('UIDeviceFamily')}")
        print(f"orientations   : {info.get('UISupportedInterfaceOrientations')}")
        print(f"git stamp      : {info.get('GitCommitInfo')}")
        print(f"launch screen  : {info.get('UILaunchScreen')}")
        print(f"face id usage  : {'yes' if info.get('NSFaceIDUsageDescription') else 'no'}")
        print(f"encryption     : {info.get('ITSAppUsesNonExemptEncryption')}")

        macho = macho_info(data)
        print(f"macho          : {macho}")

        icons = [n for n in names if n.startswith(f"Payload/{app}/AppIcon") or "AppIcon" in n]
        print(f"icon files     : {len(icons)}")

        embedded_mobileprovision = [n for n in names if n.endswith("embedded.mobileprovision")]
        print(f"provisioning   : {'yes' if embedded_mobileprovision else 'none (expected for fakesign)'}")

    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else ""))
