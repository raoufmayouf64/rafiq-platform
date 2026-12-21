#!/usr/bin/env python3
"""Write lib/build_info.dart from the version line in pubspec.yaml.

The build number the app reports about itself must be the build it was built
as: the update notice compares it with the published build, so a binary that
says 89 while it is 90 offers an update to itself on every launch. Build 66
shipped saying 65 and did exactly that.

So the number has one home: pubspec.yaml. This script copies it into Dart
before every test and every build, and the test in test/build_number_test.dart
still fails when the two disagree.
"""
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
pubspec = (root / 'pubspec.yaml').read_text(encoding='utf-8')
m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$', pubspec, re.MULTILINE)
if not m:
    sys.exit('pubspec.yaml has no version line of the form x.y.z+N')
name, build = m.group(1), int(m.group(2))

out = root / 'lib' / 'build_info.dart'
body = (
    '// GENERATED FILE - do not edit.\n'
    '// Written by tools/gen_build_info.py from the version line in pubspec.yaml.\n'
    '// The build number the app reports must be the build it was built as.\n'
    '\n'
    f"const int kGeneratedBuildNumber = {build};\n"
    f"const String kGeneratedVersionName = '{name}';\n"
)
if not out.exists() or out.read_text(encoding='utf-8') != body:
    out.write_text(body, encoding='utf-8')
    print(f'build_info.dart: version {name}, build {build}')
else:
    print(f'build_info.dart already says version {name}, build {build}')
