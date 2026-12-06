"""Extract and CRC-check the Windows x64 entry from the official Godot TPZ."""
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import zlib

version, destination = sys.argv[1:]
if not re.fullmatch(r"[0-9]+\.[0-9]+(?:\.[0-9]+)?", version):
    raise ValueError("Expected a numeric stable Godot version")
url = (
    "https://godot-releases.nbg1.your-objectstorage.com/"
    f"{version}-stable/Godot_v{version}-stable_export_templates.tpz"
)
name = "windows_release_x86_64.exe"

with tempfile.TemporaryDirectory() as directory:
    tmp = Path(directory)
    def fetch(byte_range, maximum, suffix=""):
        headers, body = tmp / "headers", tmp / "body"
        subprocess.run(["curl", "-fsSL", "--retry", "2", "--max-time", "180",
                        "--range", byte_range, "--max-filesize", str(maximum),
                        "--dump-header", str(headers), "--output", str(body), url + suffix],
                       check=True)
        ranges = re.findall(r"content-range:\s*bytes (\d+)-(\d+)/(\d+)",
                            headers.read_text(), re.IGNORECASE)
        if not ranges:
            raise RuntimeError("The official server did not honor the range request")
        start, end, total = map(int, ranges[-1])
        data = body.read_bytes()
        if len(data) != end - start + 1:
            raise RuntimeError("Incomplete official template response")
        return data, start, total

    tail, start, total = fetch("-65557", 70000)
    end_header = tail.rfind(b"PK\x05\x06")
    if end_header < 0:
        raise RuntimeError("ZIP directory not found")
    _, _, _, _, _, cd_size, cd_offset, _ = struct.unpack_from("<4s4H2LH", tail, end_header)
    if cd_offset < start:
        tail, start, total = fetch(f"{cd_offset}-{cd_offset + cd_size - 1}", cd_size + 100)
    i = cd_offset - start
    while tail[i:i+4] == b"PK\x01\x02":
        values = struct.unpack_from("<4s6H3L5H2L", tail, i)
        n, extra, comment = values[10:13]
        entry = tail[i + 46:i + 46 + n].decode().rsplit("/", 1)[-1]
        if entry == name:
            crc, size, unpacked, offset = values[7], values[8], values[9], values[-1]
            raw, got, _ = fetch(f"{offset}-{min(offset + size + 700, total - 1)}",
                                size + 1000, "?entry=" + name)
            local = struct.unpack_from("<4s5H3L2H", raw)
            if got != offset or local[0] != b"PK\x03\x04" or local[3] != 8:
                raise RuntimeError("Unexpected ZIP entry")
            data_start = 30 + local[-2] + local[-1]
            exe = zlib.decompress(raw[data_start:data_start + size], -15)
            if len(exe) != unpacked or zlib.crc32(exe) != crc or not exe.startswith(b"MZ"):
                raise RuntimeError("Template integrity check failed")
            path = Path(destination)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(exe)
            print(f"Verified Godot {version} Windows x64 template ({len(exe)} bytes)")
            break
        i += 46 + n + extra + comment
    else:
        raise RuntimeError(f"No {name} in the official template")
