"""Offline installer regression tests; run with python3 -m unittest discover -s tests."""
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest

INSTALLER = Path(__file__).resolve().parents[1] / 'scripts/install-okkama.sh'


class InstallerTests(unittest.TestCase):
    def install(self, version, corrupt=False, scenario=""):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            platform = 'linux-x86_64'
            build = '0.13.0-dev-nightly.20261221.abcdef0' if version == 'nightly' else version
            name = f'okkama-{build}-{platform}.tar.gz'
            archive = work / name
            installer = b'''#!/bin/bash
set -eu
[[ "$1" == --prefix ]]
mkdir -p "$2/bin"
printf '#!/bin/sh\\necho installed\\n' > "$2/bin/okkama"
chmod +x "$2/bin/okkama"
'''
            with tarfile.open(archive, 'w:gz') as tar:
                info = tarfile.TarInfo(name[:-len('.tar.gz')] + '/install.sh')
                info.size, info.mode = len(installer), 0o755
                tar.addfile(info, io.BytesIO(installer))
            checksum = '0' * 64 if corrupt else hashlib.sha256(archive.read_bytes()).hexdigest()
            (work / (name + '.sha256')).write_text(checksum + '  ' + name + '\n')
            asset = lambda n: {'name': n, 'browser_download_url': 'https://github.com/Okkama-lang/okkama/releases/download/okkama-nightly-2026-12-21/' + n}
            releases = [
                {'tag_name': 'v0.14.0', 'prerelease': False, 'draft': False},
                {'tag_name': 'okkama-nightly-2026-12-21', 'prerelease': True, 'draft': False,
                 'assets': [asset(name.replace('.tar.gz', '-symbols.tar.gz')), asset(name), asset(name + '.sha256')]},
                {'tag_name': 'okkama-nightly-2026-12-20', 'prerelease': True, 'draft': False, 'assets': []},
            ]
            if scenario == 'missing checksum':
                releases[1]['assets'].pop()
            if scenario == 'ambiguous assets':
                releases[1]['assets'].append(asset(name))
            if scenario == 'ambiguous checksum':
                releases[1]['assets'].append(asset(name + '.sha256'))
            if scenario == 'missing asset':
                releases[1]['assets'] = []
            if scenario in ('wrong origin', 'wrong checksum origin'):
                releases[1]['assets'][2 if scenario == 'wrong checksum origin' else 1]['browser_download_url'] = 'http://evil.test/' + name
            # Newest valid release is in the middle; higher malformed/draft tags
            # must not win. Older releases have no downloadable assets.
            releases = [releases[2],
                        {'tag_name': 'okkama-nightly-9999-12-31', 'prerelease': True, 'draft': True},
                        releases[1], releases[0]]
            for tag in ['okkama-nightly-test', 'okkama-nightly-9999-99-99',
                        'okkama-nightly-2026-12-22-extra', 'okkama-nightly-2026-1-22']:
                releases.append({'tag_name': tag, 'prerelease': True, 'draft': False})
            (work / 'releases.json').write_text(json.dumps(releases))
            fake = work / 'curl'
            fake.write_text('''#!/usr/bin/env python3
import os, pathlib, shutil, sys
root = pathlib.Path(os.environ['FIXTURE'])
if '-o' in sys.argv:
    if os.environ['SCENARIO'] == 'failed download':
        sys.exit(22)
    target = sys.argv[sys.argv.index('-o') + 1]
    tag = 'okkama-nightly-2026-12-21' if os.environ['VERSION'] == 'nightly' else 'v' + os.environ['VERSION']
    expected = 'https://github.com/Okkama-lang/okkama/releases/download/' + tag + '/'
    if not sys.argv[-1].startswith(expected):
        sys.exit('unexpected download origin: ' + sys.argv[-1])
    shutil.copyfile(root / sys.argv[-1].split('/')[-1], target)
else:
    sys.stdout.write((root / 'releases.json').read_text())
''')
            fake.chmod(0o755)
            prefix = 'tools' if scenario == 'relative prefix' else str(work / ('prefix;bad' if scenario == 'unsafe prefix' else 'prefix'))
            result = subprocess.run(['bash', str(INSTALLER), version, platform, prefix],
                                    env={**os.environ, 'PATH': str(work) + ':' + os.environ['PATH'], 'FIXTURE': str(work), 'VERSION': version, 'SCENARIO': scenario},
                                    cwd=work, text=True, capture_output=True)
            installed = (work / 'prefix/bin/okkama').exists()
            return result, installed

    def test_nightly_selects_platform_archive_and_verifies_checksum(self):
        result, installed = self.install('nightly')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(installed)
        self.assertIn('installed', result.stdout)

    def test_explicit_stable_version(self):
        result, installed = self.install('0.14.0')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(installed)

    def test_checksum_mismatch_refuses_installation(self):
        result, installed = self.install('nightly', corrupt=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('checksum mismatch', result.stderr)
        self.assertFalse(installed)

    def test_invalid_metadata_and_downloads_refuse_installation(self):
        for scenario, message in [
            ('missing checksum', 'expected one nightly checksum'),
            ('ambiguous checksum', 'expected one nightly checksum'),
            ('ambiguous assets', 'expected one nightly archive'),
            ('missing asset', 'expected one nightly archive'),
            ('wrong origin', 'invalid release download URL'),
            ('wrong checksum origin', 'invalid release download URL'),
            ('failed download', 'failed to download'),
            ('unsafe prefix', 'unsafe install prefix'),
            ('relative prefix', 'install prefix must be an absolute path'),
        ]:
            with self.subTest(scenario=scenario):
                result, installed = self.install('nightly', scenario=scenario)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(message, result.stderr)
                self.assertFalse(installed)

    def test_relative_prefix_is_refused_before_downloading(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            curl = work / 'curl'
            curl.write_text('#!/bin/sh\ntouch "$DOWNLOAD_MARKER"\nexit 1\n')
            curl.chmod(0o755)
            marker = work / 'downloaded'
            for prefix in ['tools', './tools', '../tools', '~user/tools']:
                with self.subTest(prefix=prefix):
                    result = subprocess.run(
                        ['bash', str(INSTALLER), 'nightly', 'linux-x86_64', prefix],
                        cwd=work,
                        env={**os.environ, 'PATH': str(work) + ':' + os.environ['PATH'],
                             'DOWNLOAD_MARKER': str(marker)},
                        text=True, capture_output=True)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn('install prefix must be an absolute path', result.stderr)
                    self.assertFalse(marker.exists())
