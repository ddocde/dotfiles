#!/usr/bin/env python3
"""Export sanitized personal skills privately; deploy extra skills with xdotter."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

NAME = re.compile(r"[a-z0-9][a-z0-9-]{0,63}\Z")
# Conservative: omit the entire line, including command examples with passwords.
SENSITIVE = re.compile(
    r"sshpass|password|passwd|密码|口令|_authToken|(?:api[_-]?key|token|secret)\s*[:=]|"
    r"(?:sk-|ghp_|github_pat_)[A-Za-z0-9_\-]{16,}|"
    r"https?://[^\s/]+:[^\s/]+@|-----BEGIN .*PRIVATE KEY", re.I
)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def outside_git(path):
    for parent in (path, *path.parents):
        if (parent / '.git').exists():
            raise ValueError('private bundles must be outside every Git worktree')


def manifest(names, files):
    lines = ['[links]']
    for name in names:
        lines.append(f'"skills/{name}" = "~/.codex/skills/{name}"')
        for path in sorted(files):
            if path.startswith(f'skills/{name}/'):
                lines.append(f'"{path}" = "~/.claude/{path}"')
    return '\n'.join(lines) + '\n'


def export_bundle(args, bundle, public):
    outside_git(bundle)
    if bundle.exists():
        raise ValueError('export destination already exists; choose a new directory')
    source = Path(os.environ.get('CODEX_HOME', str(Path.home() / '.codex'))) / 'skills'
    payload, redacted, names = {}, {}, []
    for skill in sorted(source.glob('*')):
        if not NAME.fullmatch(skill.name) or not (skill / 'SKILL.md').is_file():
            continue
        if skill.is_symlink():
            # Public managed links need no private duplicate.
            if skill.resolve() == (public / skill.name).resolve():
                continue
            raise ValueError(f'unmanaged symlink skill: {skill.name}')
        names.append(skill.name)
        for path in sorted(skill.rglob('*')):
            if path.is_symlink():
                raise ValueError(f'symlink inside skill: {skill.name}')
            if path.is_dir():
                continue
            if not path.is_file():
                raise ValueError('only regular skill files are supported')
            text = path.read_text(encoding='utf-8')
            if '\x00' in text:
                raise ValueError('binary resources require separate private transfer')
            lines, count, in_key = [], 0, False
            for line in text.splitlines(keepends=True):
                if re.search(r'-----BEGIN .*PRIVATE KEY', line):
                    in_key = True
                if in_key or SENSITIVE.search(line):
                    lines.append('[REDACTED: review locally before use]\n')
                    count += 1
                else:
                    lines.append(line)
                if re.search(r'-----END .*PRIVATE KEY', line):
                    in_key = False
            relative = 'skills/' + str(path.relative_to(source))
            if not re.fullmatch(r'[a-zA-Z0-9_./-]+', relative):
                raise ValueError('unsupported resource filename')
            payload[relative] = (''.join(lines).encode(), bool(path.stat().st_mode & 0o111))
            if count:
                redacted[relative] = count
    extra = sorted(set(names) - {p.name for p in public.iterdir() if p.is_dir()})
    payload['xdotter.toml'] = (manifest(extra, payload).encode(), False)
    report = {'schema': 1, 'skills': names, 'deploy': extra, 'redacted_lines': redacted,
              'files': {key: {'sha256': digest(data), 'executable': executable}
                        for key, (data, executable) in payload.items()}}
    print(f'Export: {len(names)} skill snapshots; {len(extra)} private deployments; '
          f'{sum(redacted.values())} redacted lines. No account/config files included.')
    if args.dry_run:
        return
    bundle.mkdir(parents=True, mode=0o700)
    try:
        for relative, (data, executable) in payload.items():
            path = bundle / relative
            path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
            path.write_bytes(data)
            path.chmod(0o700 if executable else 0o600)
        (bundle / 'manifest.json').write_text(json.dumps(report, indent=2) + '\n')
        (bundle / 'manifest.json').chmod(0o600)
        for directory in bundle.rglob('*'):
            if directory.is_dir():
                directory.chmod(0o700)
    except BaseException:
        shutil.rmtree(bundle)
        raise


def validate(bundle):
    outside_git(bundle)
    if bundle.is_symlink() or not bundle.is_dir():
        raise ValueError('bundle must be a regular directory')
    paths = list(bundle.rglob('*'))
    for path in [bundle, *paths]:
        if path.is_symlink() or path.stat().st_uid != os.getuid():
            raise ValueError('bundle must be owned by the current user with no symlinks')
        if path.stat().st_mode & 0o077:
            raise ValueError('bundle permissions must exclude group and other users')
        if not path.is_dir() and (not path.is_file() or path.stat().st_nlink != 1):
            raise ValueError('bundle requires regular files without hardlinks')
    report = json.loads((bundle / 'manifest.json').read_text())
    if report.get('schema') != 1:
        raise ValueError('unsupported bundle schema')
    for key in ('skills', 'deploy'):
        names = report[key]
        if not isinstance(names, list) or len(names) != len(set(names)) or any(
            not isinstance(n, str) or not NAME.fullmatch(n) for n in names
        ):
            raise ValueError('invalid skill names')
    if not set(report['deploy']) <= set(report['skills']):
        raise ValueError('deployment missing its snapshot')
    actual = {str(p.relative_to(bundle)) for p in paths if p.is_file()} - {'manifest.json'}
    if actual != set(report['files']):
        raise ValueError('unexpected or missing bundle files')
    for name, entry in report['files'].items():
        if not re.fullmatch(r'[a-zA-Z0-9_./-]+', name) or (
            name != 'xdotter.toml' and not any(
                name.startswith(f'skills/{n}/') for n in report['skills']
            )
        ):
            raise ValueError('unexpected payload path')
        path = bundle / name
        if '..' in Path(name).parts or Path(name).is_absolute():
            raise ValueError('invalid bundle path')
        if digest(path.read_bytes()) != entry['sha256']:
            raise ValueError('bundle checksum mismatch')
    for name in report['skills']:
        if f'skills/{name}/SKILL.md' not in actual:
            raise ValueError('missing skill entrypoint')
    if (bundle / 'xdotter.toml').read_text() != manifest(report['deploy'], actual):
        raise ValueError('unexpected deployment manifest')
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('export', 'plan', 'import'))
    parser.add_argument('bundle', type=Path)
    parser.add_argument('--xd', required=True)
    parser.add_argument('--public', type=Path, required=True)
    parser.add_argument('--dry-run', type=int, choices=(0, 1), default=0)
    args = parser.parse_args()
    # Reject a symlink before resolving it.
    if args.bundle.is_symlink():
        raise ValueError('bundle path must not be a symlink')
    bundle = args.bundle.resolve()
    if args.action == 'export':
        export_bundle(args, bundle, args.public)
        return
    report = validate(bundle)
    if any((args.public / n).exists() for n in report['deploy']):
        raise ValueError('private deployment conflicts with a public skill')
    # Preflight all targets before deploying either agent's links.
    for agent in ('codex', 'claude'):
        for name in report['deploy']:
            target = Path.home() / f'.{agent}' / 'skills' / name
            source = bundle / 'skills' / name
            if target.exists() or target.is_symlink():
                if agent == 'codex':
                    if not target.is_symlink() or target.resolve() != source.resolve():
                        raise ValueError(f'existing skill conflict: {agent}/{name}')
                else:
                    if target.is_symlink() or not target.is_dir():
                        raise ValueError(f'existing skill conflict: {agent}/{name}')
                    expected = {str(p.relative_to(source)): p for p in source.rglob('*') if p.is_file()}
                    actual = {str(p.relative_to(target)): p for p in target.rglob('*') if not p.is_dir() or p.is_symlink()}
                    if set(actual) != set(expected) or any(
                        not p.is_symlink() or p.resolve() != expected[n].resolve()
                        for n, p in actual.items()
                    ):
                        raise ValueError(f'existing skill conflict: {agent}/{name}')
    print('Private skills: ' + ', '.join(report['deploy']))
    print('Original public-skill snapshots are retained for reference only.')
    command = [args.xd, 'deploy']
    if args.action == 'plan' or args.dry_run:
        command.append('--dry-run')
    subprocess.run(command, cwd=bundle, check=True)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, subprocess.CalledProcessError) as exc:
        # File contents and credentials must never be printed in errors.
        print(f'migration failed: {type(exc).__name__}; inspect paths, permissions, '
              'checksums and existing skill directories', file=sys.stderr)
        sys.exit(1)
