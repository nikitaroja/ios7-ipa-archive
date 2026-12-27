#!/usr/bin/env python3
import argparse
import gzip
import io
from pathlib import Path
import tarfile
import tempfile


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


def build_package(layout, control, output):
    with tempfile.TemporaryDirectory(prefix="no-more-popups-deb-") as temporary:
        root = Path(temporary)
        control_copy = root / "control"
        control_copy.write_bytes(control.read_bytes())
        control_copy.chmod(0o644)
        control_tar = tar_gzip([(control_copy, "./control")])
        data_members = [
            (path, "./" + path.relative_to(layout).as_posix())
            for path in sorted(layout.rglob("*"))
        ]
        data_tar = tar_gzip(data_members)
        output.parent.mkdir(parents=True, exist_ok=True)
        with output.open("wb") as package:
            package.write(b"!<arch>\n")
            package.write(ar_member("debian-binary", b"2.0\n"))
            package.write(ar_member("control.tar.gz", control_tar))
            package.write(ar_member("data.tar.gz", data_tar))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--layout", required=True, type=Path)
    parser.add_argument("--control", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    arguments = parser.parse_args()
    build_package(arguments.layout, arguments.control, arguments.output)
    print("Created", arguments.output)


if __name__ == "__main__":
    main()
