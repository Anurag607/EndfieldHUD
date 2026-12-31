#!/usr/bin/env python3
"""Regression guard for outbound runtime APIs. This is not a proof of security."""
from pathlib import Path
import plistlib
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
RUNTIME_ROOTS = ('Sources', 'windows/app', 'windows/native', 'windows/modules',
                 'windows/core', 'windows/packaging')
# Match calls rather than compatibility names or comments documenting removals.
FORBIDDEN = re.compile(
    r'\b(?:URLSession|WKWebView|HttpClient|NWConnection|NWListener)\s*\('
    r'|\b(?:WinHttp(?:Open|OpenRequest|Connect|SendRequest|WriteData|ReceiveResponse)|InternetOpen\w*|URLDownloadToFile\w*|'
    r'CreateCoreWebView2Environment\w*|curl_easy_perform|socket|sendto)\s*\('
    r'|\.(?:dataTask|downloadTask|uploadTask|webSocketTask)\s*\('
)
EXTENSIONS = {'.swift', '.cpp', '.hpp', '.h', '.m', '.mm'}


def check():
    failures = []
    count = 0
    for folder in RUNTIME_ROOTS:
        for path in (ROOT / folder).rglob('*'):
            if path.suffix not in EXTENSIONS or 'tests' in path.parts:
                continue
            count += 1
            text = path.read_text()
            for line_number, line in enumerate(text.splitlines(), 1):
                if line.lstrip().startswith(('//', '*')):
                    continue
                if FORBIDDEN.search(line):
                    failures.append(f'{path.relative_to(ROOT)}:{line_number}: network API call')
    info = plistlib.loads((ROOT / 'Resources/Info.plist').read_bytes())
    if any(key.startswith('SU') for key in info):
        failures.append('Info.plist: updater configuration must be absent')
    if info.get('CFBundleLocalizations') != ['en']:
        failures.append('Info.plist: only English may be advertised')
    if info.get('CFBundleExecutable') != 'Aster':
        failures.append('Info.plist: executable name does not match the build script')
    entry = (ROOT / 'Sources/main.swift').read_text()
    if entry.index('LocalOnlyPolicy.enforce()') > entry.index('NSApplication.shared'):
        failures.append('Local-only policy must precede application startup')
    if '(deny network*)' not in (ROOT / 'Sources/LocalOnlyPolicy.swift').read_text():
        failures.append('Kernel network-deny policy is missing')
    if 'Account Linking' in (ROOT / 'Sources/HUDModule.swift').read_text():
        failures.append('Retired Account Linking module must not be available')
    if list((ROOT / 'Sources').glob('Hypergryph*.swift')) or list((ROOT / 'Sources').glob('HUDAccount*.swift')):
        failures.append('Retired account services must not be compiled into the macOS app')
    # Saved compatibility choices must not grow back into a translated UI.
    models = (ROOT / 'Sources/Models.swift').read_text()
    choices = re.search(r'enum AppLanguage[^\{]*\{(.*?)\n\}', models, re.S)
    if not choices or set(re.findall(r'\bcase (\w+)', choices[1])) != {'system', 'english'}:
        failures.append('macOS interface language choices must remain English-only')
    windows = (ROOT / 'windows/core/localization.hpp').read_text()
    choices = re.search(r'enum class Language\s*\{([^}]+)\}', windows)
    if not choices or set(re.findall(r'\w+', choices[1])) != {'system', 'english'}:
        failures.append('Windows interface language choices must remain English-only')
    for name in ('REMOVED_FEATURES.md', 'docs/feature-catalog.md', 'docs/security-review.md'):
        if not (ROOT / name).is_file():
            failures.append(f'Missing required documentation: {name}')
    if failures:
        print('\n'.join(failures), file=sys.stderr)
        return 1
    print(f'Local-only source checks passed ({count} runtime files).')
    return 0


if __name__ == '__main__':
    sys.exit(check())
