#!/usr/bin/env python3
"""Explicit, dependency-free build commands. Never install or launch the HUD."""
import argparse
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'build' / 'aster'
FRAMEWORKS = ('Cocoa', 'IOKit', 'CoreAudio', 'Quartz', 'Carbon', 'ServiceManagement',
              'Metal', 'MetalKit', 'Security', 'PDFKit', 'JavaScriptCore')


def run(arguments):
    """Use argument arrays; paths and configuration never become shell code."""
    subprocess.run([str(arg) for arg in arguments], cwd=ROOT, check=True)


def stage_music_helper(app):
    """Compile the vendored helper locally; include its original BSD license."""
    vendor = ROOT / 'ThirdParty' / 'MediaRemoteAdapter'
    framework = app / 'Contents' / 'Frameworks' / 'MediaRemoteAdapter.framework'
    framework.mkdir(parents=True, exist_ok=True)
    sources = sorted(path for path in (vendor / 'src').rglob('*.m')
                     if 'test' not in path.parts and path.name != 'test.m')
    command = ['xcrun', 'clang', '-dynamiclib', '-O2', '-Werror', '-fobjc-arc', '-fblocks',
               '-I', vendor / 'include', '-I', vendor / 'src',
               '-framework', 'AppKit', '-framework', 'ImageIO',
               '-framework', 'CoreServices', '-weak_framework', 'UniformTypeIdentifiers',
               '-install_name', '@rpath/MediaRemoteAdapter.framework/MediaRemoteAdapter',
               '-mmacosx-version-min=' + ('11.0' if platform.machine() == 'arm64' else '10.15.4')]
    run(command + sources + ['-o', framework / 'MediaRemoteAdapter'])
    with (framework / 'Info.plist').open('wb') as destination:
        plistlib.dump({'CFBundleIdentifier': 'local.asterhud.MediaRemoteAdapter',
                      'CFBundleExecutable': 'MediaRemoteAdapter',
                      'CFBundlePackageType': 'FMWK'}, destination)
    shutil.copy2(vendor / 'LICENSE', framework / 'LICENSE')
    launcher = app / 'Contents' / 'Resources' / 'NowPlaying'
    launcher.mkdir(parents=True, exist_ok=True)
    shutil.copy2(vendor / 'bin' / 'mediaremote-adapter.pl', launcher)
    run(['codesign', '--force', '--sign', '-', framework])


def macos(mode):
    if platform.system() != 'Darwin':
        raise SystemExit('This target requires macOS and Xcode command line tools.')
    OUTPUT.mkdir(parents=True, exist_ok=True)
    sources = sorted((ROOT / 'Sources').glob('*.swift'))
    # Diagnostic entry points live behind flags and are not enabled here.
    deployment = '11.0' if platform.machine() == 'arm64' else '10.15.4'
    target = f'{platform.machine()}-apple-macos{deployment}'
    command = ['xcrun', 'swiftc', '-target', target, '-swift-version', '5',
               '-warnings-as-errors', '-D', 'HUD_RELEASE']
    command += ['-module-cache-path', ROOT / '.build' / 'aster' / 'module-cache']
    for framework in FRAMEWORKS:
        command += ['-framework', framework]
    command += ['-lsqlite3', '-lz']
    if mode == 'typecheck':
        run(command + ['-typecheck', '-whole-module-optimization'] + sources)
        return
    app = OUTPUT / mode / 'Aster.app'
    # Recreate this managed output so removed resources cannot survive an update.
    if app.is_symlink() or app.parent.is_symlink() or OUTPUT.is_symlink():
        raise SystemExit('Refusing a symlinked build output.')
    if app.exists():
        shutil.rmtree(app)
    executable = app / 'Contents' / 'MacOS' / 'Aster'
    executable.parent.mkdir(parents=True, exist_ok=True)
    options = ['-O', '-whole-module-optimization'] if mode == 'release' else ['-Onone', '-g']
    run(command + options + sources + ['-o', executable])
    resources = app / 'Contents' / 'Resources'
    # Only first-party packaging code runs. No remote SDKs or dependencies download.
    shutil.copytree(ROOT / 'Resources', resources, dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns('WatchSource', '*.lproj', 'Info.plist', '*.entitlements'))
    run([sys.executable, ROOT / 'scripts' / 'package-watch-resources.py', 'stage',
         ROOT / 'Resources' / 'WatchSource', resources / 'WatchSource'])
    with (ROOT / 'Resources' / 'Info.plist').open('rb') as source:
        info = plistlib.load(source)
    with (app / 'Contents' / 'Info.plist').open('wb') as destination:
        plistlib.dump(info, destination, sort_keys=False)
    shutil.copy2(ROOT / 'LICENSE', resources / 'LICENSE.txt')
    shutil.copy2(ROOT / 'NOTICE.md', resources / 'NOTICE.md')
    stage_music_helper(app)
    # Local ad-hoc signature, never notarization, upload or installation.
    run(['codesign', '--force', '--sign', '-', '--entitlements',
         ROOT / 'Resources' / 'EndfieldHUD.entitlements', app])
    print(f'Built {app.relative_to(ROOT)}; not launched or installed.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('help', 'release', 'debug', 'typecheck',
                                         'windows', 'windows-test', 'test', 'clean'))
    action = parser.parse_args().action
    if OUTPUT.is_symlink() or OUTPUT.parent.is_symlink():
        raise SystemExit('Refusing to use a symlinked build directory.')
    if action == 'help':
        print('make test           Test the source guard and macOS kernel policy\n'
              'make check          Static local-only and metadata checks\n'
              'make build          Optimized macOS app in build/aster/release/\n'
              'make debug          Debug macOS app in build/aster/debug/\n'
              'make typecheck      Check Swift sources without producing an app\n'
              'make windows        Build Windows port with installed CMake/toolchain\n'
              'make windows-test   Run existing Windows suites\n'
              'make clean          Remove build/aster only\n\n'
              'No target installs or launches Aster, downloads dependencies or publishes.')
    elif action in ('release', 'debug', 'typecheck'):
        macos(action)
    elif action == 'test':
        run([sys.executable, ROOT / 'tools' / 'test_local_only.py'])
        if platform.system() == 'Darwin':
            OUTPUT.mkdir(parents=True, exist_ok=True)
            probe = OUTPUT / 'verify-policy'
            run(['xcrun', 'swiftc', ROOT / 'Sources/LocalOnlyPolicy.swift',
                 ROOT / 'tools/verify_policy.swift', '-o', probe])
            run([probe])
            scaling = OUTPUT / 'verify-scaling'
            run(['xcrun', 'swiftc', ROOT / 'Sources/HUDDisplayScaling.swift',
                 ROOT / 'tools/verify_scaling.swift', '-warnings-as-errors', '-o', scaling])
            run([scaling])
            media = OUTPUT / 'verify-media'
            run(['xcrun', 'swiftc', '-target', 'arm64-apple-macos11.0' if platform.machine() == 'arm64'
                 else 'x86_64-apple-macos10.15.4', '-warnings-as-errors',
                 ROOT / 'Sources/LocalOnlyPolicy.swift', ROOT / 'Sources/MediaAssetAccess.swift',
                 ROOT / 'tools/verify_media.swift', '-o', media])
            run([media, ROOT / 'windows/tests/fixtures/notes-owned-silent.mp4'])
            appearance = OUTPUT / 'verify-wallpaper-location'
            run(['xcrun', 'swiftc', '-warnings-as-errors',
                 ROOT / 'Sources/LocalOnlyPolicy.swift', ROOT / 'Sources/HUDBackgroundViews.swift',
                 ROOT / 'Sources/HUDWallpaperBackdrop.swift', ROOT / 'Sources/OfflineMapLocation.swift',
                 ROOT / 'Sources/WorldMapStore.swift',
                 ROOT / 'tools/verify_wallpaper_location.swift', '-o', appearance])
            run([appearance])
            optimization = OUTPUT / 'verify-storage-optimization'
            run(['xcrun', 'swiftc', '-swift-version', '5', '-warnings-as-errors',
                 ROOT / 'Sources/LocalOnlyPolicy.swift',
                 ROOT / 'Sources/StorageOptimizationModel.swift',
                 *sorted((ROOT / 'Sources').glob('StorageFile*.swift')),
                 ROOT / 'Sources/StorageKeepList.swift', ROOT / 'Sources/StorageReadOnlyTools.swift',
                 ROOT / 'Sources/StorageOptimizationTools.swift',
                 ROOT / 'Sources/StorageAppDataFinding.swift',
                 ROOT / 'Sources/StorageOptimizationFileSystem.swift',
                 ROOT / 'Sources/StorageOptimizationScanner.swift',
                 ROOT / 'Sources/StorageOptimizationTrash.swift',
                 ROOT / 'Sources/StorageOptimizationController.swift',
                 ROOT / 'tools/verify_storage_optimization.swift', '-o', optimization])
            run([optimization])
            storage_tools = OUTPUT / 'verify-storage-tools'
            run(['xcrun', 'swiftc', '-swift-version', '5', '-warnings-as-errors',
                 ROOT / 'Sources/LocalOnlyPolicy.swift', ROOT / 'Sources/StorageOptimizationModel.swift',
                 *sorted((ROOT / 'Sources').glob('StorageFile*.swift')),
                 ROOT / 'Sources/StorageKeepList.swift', ROOT / 'Sources/StorageReadOnlyTools.swift', ROOT / 'Sources/StorageOptimizationTools.swift',
                 ROOT / 'Sources/StorageAppDataFinding.swift', ROOT / 'Sources/StorageOptimizationFileSystem.swift',
                 ROOT / 'Sources/StorageOptimizationScanner.swift', ROOT / 'Sources/StorageOptimizationTrash.swift',
                 ROOT / 'Sources/StorageOptimizationController.swift', ROOT / 'tools/verify_storage_tools.swift', '-o', storage_tools])
            run([storage_tools])
            display = OUTPUT / 'verify-display'
            run(['xcrun', 'clang++', '-std=c++20', '-O2', '-Werror', '-Wl,-dead_strip',
                 '-I', ROOT / 'windows', ROOT / 'tools/verify_display.cpp',
                 ROOT / 'windows/native/desktop_backdrop.cpp',
                 ROOT / 'windows/core/source_desktop_chrome.cpp', '-o', display])
            run([display])
            lifecycle = OUTPUT / 'verify-lifecycle'
            run(['xcrun', 'swiftc', '-warnings-as-errors', ROOT / 'Sources/SystemOverlayState.swift',
                 ROOT / 'tools/verify_lifecycle.swift', '-o', lifecycle])
            run([lifecycle])
    elif action == 'windows':
        if platform.system() != 'Windows':
            raise SystemExit('Use this target on Windows with CMake and the Windows SDK installed.')
        run(['cmake', '-S', 'windows', '-B', OUTPUT / 'windows', '-A', 'x64',
             '-DBUILD_TESTING=ON', '-DEHUD_RELEASE_ALLOW_INCOMPLETE=ON'])
        run(['cmake', '--build', OUTPUT / 'windows', '--config', 'Release', '--parallel', '4'])
    elif action == 'windows-test':
        run(['ctest', '--test-dir', OUTPUT / 'windows', '-C', 'Release', '--output-on-failure'])
    elif action == 'clean':
        if OUTPUT.is_symlink():
            raise SystemExit('Refusing to clean a symlinked build directory.')
        if OUTPUT.exists():
            shutil.rmtree(OUTPUT)


if __name__ == '__main__':
    try:
        main()
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"Build/check command failed with exit status {error.returncode}.") from None
