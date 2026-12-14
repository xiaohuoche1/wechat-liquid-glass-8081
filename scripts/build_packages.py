#!/usr/bin/env python3
"""Build and inspect both WeChat packages with Xcode, ldid and dpkg."""
import plistlib
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
NAME = 'WXLiquidGlass'
LIB = 'Library/MobileSubstrate/DynamicLibraries'
SCHEMES = {
    'rootless': ('iphoneos-arm64', 'var/jb/' + LIB, '@rpath'),
    'roothide': ('iphoneos-arm64e', LIB, '@loader_path/.jbroot/' + LIB),
}


def run(*args):
    print('+', *args, flush=True)
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, text=True).stdout.strip()


def build(work, scheme, sdk, control, metadata, filter_path):
    arch, folder, prefix = SCHEMES[scheme]
    stage = work / 'stage'
    dest = stage / folder
    dest.mkdir(parents=True)
    dylib = dest / (NAME + '.dylib')
    slices = []
    for cpu in ('arm64', 'arm64e'):
        out = work / (cpu + '.dylib')
        run('xcrun', '--sdk', 'iphoneos', 'clang', '-target', cpu + '-apple-ios15.0',
            '-isysroot', sdk, '-dynamiclib', '-install_name', prefix + '/' + dylib.name,
            '-Os', '-fobjc-arc', '-fblocks', '-Wall', '-Wextra', '-Wno-deprecated-declarations',
            ROOT / 'Sources/Tweak.m', '-framework', 'UIKit', '-framework', 'Foundation',
            '-framework', 'QuartzCore', '-framework', 'CoreGraphics', '-lobjc', '-o', out)
        slices.append(out)
    run('xcrun', 'lipo', '-create', *slices, '-output', dylib)
    run('ldid', '-S', dylib)
    dylib.chmod(0o755)
    shutil.copyfile(filter_path, dest / filter_path.name)
    (stage / 'DEBIAN').mkdir()
    (stage / 'DEBIAN/control').write_text(control + '\nArchitecture: ' + arch + '\n', encoding='utf8')
    filename = f"{metadata['Package']}_{metadata['Version']}_{arch}.deb"
    deb = work / filename
    run('dpkg-deb', '--root-owner-group', '-Zgzip', '-z9', '-b', stage, deb)
    for field, expected in [('Architecture', arch), ('Package', metadata['Package']), ('Version', metadata['Version'])]:
        if run('dpkg-deb', '-f', deb, field) != expected:
            raise ValueError('Incorrect ' + field)
    check = work / 'check'
    run('dpkg-deb', '-x', deb, check)
    payload = {p.relative_to(check) for p in check.rglob('*') if p.is_file()}
    if payload != {Path(folder) / n for n in (dylib.name, filter_path.name)}:
        raise ValueError(f'Unexpected files: {payload}')
    for rel in payload:
        if (check / rel).read_bytes() != (stage / rel).read_bytes():
            raise ValueError(f'Payload mismatch: {rel}')
    run('xcrun', 'lipo', check / folder / dylib.name, '-verify_arch', 'arm64', 'arm64e')
    print('Verified', scheme, filename, folder, deb.stat().st_size, 'bytes', flush=True)
    return deb


def main():
    control = (ROOT / 'control').read_text(encoding='utf8').strip()
    metadata = dict(line.split(': ', 1) for line in control.splitlines() if not line.startswith(' '))
    filter_path = ROOT / (NAME + '.plist')
    if plistlib.loads(filter_path.read_bytes()) != {'Filter': {'Bundles': ['com.tencent.xin']}}:
        raise ValueError('Expected WeChat only')
    sdk = run('xcrun', '--sdk', 'iphoneos', '--show-sdk-path')
    packages = ROOT / 'packages'
    packages.mkdir(exist_ok=True)
    with TemporaryDirectory() as temp:
        built = [build(Path(temp) / key, key, sdk, control, metadata, filter_path) for key in SCHEMES]
        for deb in built:
            shutil.copyfile(deb, packages / deb.name)


if __name__ == '__main__':
    main()
