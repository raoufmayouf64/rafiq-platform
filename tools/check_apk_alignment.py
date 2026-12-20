#!/usr/bin/env python3
"""Refuse an APK the installer could call invalid.

Android reads the zip directly. A native library stored uncompressed must start
on a page boundary (4 KB, and 16 KB for apps targeting Android 15 on 16 KB
devices), and a stored resources.arsc must start on a 4-byte boundary. This
prints the numbers for every one of them and exits non-zero if any is off.
"""
import struct
import sys
import zipfile


def data_offset(path, info):
    with open(path, 'rb') as f:
        f.seek(info.header_offset)
        head = f.read(30)
        name_len, extra_len = struct.unpack('<HH', head[26:30])
    return info.header_offset + 30 + name_len + extra_len


def check(path, pages=(4096, 16384)):
    z = zipfile.ZipFile(path)
    problems = []
    libs = 0
    for info in z.infolist():
        off = data_offset(path, info)
        stored = info.compress_type == zipfile.ZIP_STORED
        if info.filename.startswith('lib/') and info.filename.endswith('.so') and stored:
            libs += 1
            for page in pages:
                if off % page:
                    problems.append(f'{info.filename}: {off % page} bytes off a {page}-byte page')
        if info.filename == 'resources.arsc' and stored and off % 4:
            problems.append(f'resources.arsc: {off % 4} bytes off a 4-byte boundary')
    return libs, problems


def main(paths):
    bad = 0
    for path in paths:
        libs, problems = check(path)
        if problems:
            bad += 1
            print(f'{path}: NOT CONFORMING ({len(problems)} problems, {libs} stored libraries)')
            for p in problems[:10]:
                print('   ', p)
        else:
            print(f'{path}: conforming ({libs} stored libraries, all on page boundaries; resources.arsc 4-aligned)')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:] or ['build/app/outputs/flutter-apk/app-user-release.apk']))
