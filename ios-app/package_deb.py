#!/usr/bin/env python3
import argparse
import gzip
import io
from pathlib import Path
import shutil
import tarfile
import tempfile


CONTROL = """Package: ru.nikita.ipa-archive
Name: iOS 7 iPA Nikita's Archive
Version: 0.0.6
Architecture: iphoneos-arm
Description: Browse, queue, and install apps from Nikita's IPA archive.
Maintainer: Nikita Roja
Section: Applications
Depends: firmware (>= 7.0), ai.akemi.appsyncunified, com.autopear.installipa
Icon: https://nikitaroja.github.io/nikitas-repo/ipa-archive.png
Conflicts: org.nikita.ipa-archive
Replaces: org.nikita.ipa-archive
"""


def root_owned(member):
    member.uid = 0
    member.gid = 0
    member.uname = "root"
    member.gname = "root"
    return member


def tar_gzip(members):
    output = io.BytesIO()
    with gzip.GzipFile(fileobj=output, mode="wb", mtime=0) as compressed:
        with tarfile.open(fileobj=compressed, mode="w", format=tarfile.USTAR_FORMAT) as archive:
            for path, archive_name in members:
                archive.add(path, arcname=archive_name, recursive=False, filter=root_owned)
    return output.getvalue()


def ar_member(name, payload):
    fields = (
        (name + "/").ljust(16)[:16]
        + "0".ljust(12)
        + "0".ljust(6)
        + "0".ljust(6)
        + "100644".ljust(8)
        + str(len(payload)).ljust(10)
        + "`\n"
    )
    header = fields.encode("ascii")
    if len(header) != 60:
        raise ValueError("Invalid ar header for " + name)
    return header + payload + (b"\n" if len(payload) % 2 else b"")


def build_package(app, installer, output):
    script_root = Path(__file__).resolve().parent
    layout = script_root / "layout"
    with tempfile.TemporaryDirectory(prefix="ipa-archive-deb-") as temporary:
        staging = Path(temporary) / "data"
        app_path = staging / "Applications" / "IPAArchive.app"
        installer_path = staging / "usr" / "libexec" / "ipa-archive-installer"
        daemon_path = staging / "Library" / "LaunchDaemons" / "ru.nikita.ipa-archive-installer.plist"
        shutil.copytree(app, app_path)
        installer_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(installer, installer_path)
        installer_path.chmod(0o755)
        daemon_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(layout / "Library" / "LaunchDaemons" / daemon_path.name, daemon_path)
        shutil.copy2(layout / "Applications" / "IPAArchive.app" / "bridge.token",
                     app_path / "bridge.token")

        data_members = [
            (path, "./" + path.relative_to(staging).as_posix())
            for path in sorted(staging.rglob("*"))
        ]
        data_tar = tar_gzip(data_members)

        control_root = Path(temporary) / "control"
        control_root.mkdir()
        control_path = control_root / "control"
        control_path.write_text(CONTROL, encoding="utf-8")
        control_path.chmod(0o644)
        for script_name in ("postinst", "prerm", "postrm"):
            shutil.copy2(script_root / script_name, control_root / script_name)
            (control_root / script_name).chmod(0o755)
        control_members = [
            (path, "./" + path.name)
            for path in sorted(control_root.iterdir())
        ]
        control_tar = tar_gzip(control_members)

        output.parent.mkdir(parents=True, exist_ok=True)
        with output.open("wb") as package:
            package.write(b"!<arch>\n")
            package.write(ar_member("debian-binary", b"2.0\n"))
            package.write(ar_member("control.tar.gz", control_tar))
            package.write(ar_member("data.tar.gz", data_tar))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", required=True, type=Path)
    parser.add_argument("--installer", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    arguments = parser.parse_args()
    build_package(arguments.app, arguments.installer, arguments.output)
    print("Created", arguments.output)


if __name__ == "__main__":
    main()
