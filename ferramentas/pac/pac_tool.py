#!/usr/bin/env python3
"""
MailOS Gerenciador PAC - empacotador/validador (ferramenta de desenvolvimento)
Formato .pac (MPAC v1) - formato proprio do MailOS.

Uso:
  python3 ferramentas/pac/pac_tool.py build --spec ferramentas/pac/pacotes.json --out pacotes/gerados --manifest pacotes/manifesto.json
  python3 ferramentas/pac/pac_tool.py verify --file pacote.pac
  python3 ferramentas/pac/pac_tool.py manifest --spec ferramentas/pac/pacotes.json --manifest pacotes/manifesto.json --print

Observacao: ferramenta de desenvolvimento/CI. O MailOS (runtime) tera seu proprio
interpretador em Assembly NASM (nucleo/pacman.asm).
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import struct
import sys
from pathlib import Path
from typing import Dict, List, Tuple

MAGIC = b"MPAC"
FORMAT_VERSION = 1
HEADER_SIZE = 128
PKG_TYPE_FULL = 1
PKG_TYPE_COMPONENT = 2


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def canon_json(obj) -> bytes:
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(',', ':')).encode('utf-8')


def load_json(path: Path):
    return json.loads(path.read_text(encoding='utf-8'))


def save_json(path: Path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def now_utc_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace('+00:00', 'Z')


def normalize_rel(path: str) -> str:
    return path.replace('\\', '/').lstrip('/')


def collect_files(root: Path, patterns: List[str]) -> List[Path]:
    # patterns are relative paths or directories; directories are expanded recursively.
    out: List[Path] = []
    seen = set()
    for pat in patterns:
        p = root / pat
        if p.is_dir():
            for child in sorted(p.rglob('*')):
                if child.is_file():
                    rel = child.relative_to(root).as_posix()
                    if rel not in seen:
                        seen.add(rel)
                        out.append(child)
        elif p.is_file():
            rel = p.relative_to(root).as_posix()
            if rel not in seen:
                seen.add(rel)
                out.append(p)
        else:
            # allow glob patterns relative to root
            matches = sorted(root.glob(pat))
            if not matches:
                print(f"[PAC] AVISO: padrao/arquivo ausente, ignorado: {pat}")
                continue
            for child in matches:
                if child.is_file():
                    rel = child.relative_to(root).as_posix()
                    if rel not in seen:
                        seen.add(rel)
                        out.append(child)
    return out


def build_metadata(pkg: dict, files_meta: List[dict], payload_hash: str, source_commit: str) -> bytes:
    deps = pkg.get('dependencies', [])
    if isinstance(deps, list):
        deps_str = ','.join(deps)
    else:
        deps_str = str(deps)
    lines = [
        f"id={pkg['id']}",
        f"name={pkg['name']}",
        f"version={pkg['version']}",
        f"release={pkg.get('release', pkg['version'])}",
        f"type={pkg.get('type', 'full')}",
        f"description={pkg.get('description', '')}",
        f"compatibility={pkg.get('compatibility', 'MailOS Beta x86_64')}",
        f"dependencies={deps_str}",
        f"source={pkg.get('source', 'https://github.com/mai22sus/Mailos')}",
        f"release_url={pkg.get('release_url', 'https://github.com/mai22sus/Mailos/releases')}",
        f"source_commit={source_commit}",
        f"file_count={len(files_meta)}",
        f"payload_sha256={payload_hash}",
        f"created_utc={now_utc_iso()}",
        f"format=MPACv1",
    ]
    # keep simple ASCII-safe key=value lines; values may contain UTF-8
    text = '\n'.join(lines) + '\n'
    return text.encode('utf-8')


def build_filetable(files_meta: List[dict]) -> bytes:
    # line format: path|size|sha256|offset
    lines = ["path|size|sha256|offset"]
    for e in files_meta:
        lines.append(f"{e['path']}|{e['size']}|{e['sha256']}|{e['offset']}")
    return ('\n'.join(lines) + '\n').encode('utf-8')


def build_pac(root: Path, pkg: dict, source_commit: str) -> Tuple[bytes, dict]:
    files = collect_files(root, pkg['files'])
    payload = bytearray()
    files_meta: List[dict] = []
    for f in files:
        data = f.read_bytes()
        rel = f.relative_to(root).as_posix()
        files_meta.append({
            'path': rel,
            'size': len(data),
            'sha256': sha256_bytes(data),
            'offset': len(payload),
        })
        payload += data
    payload_bytes = bytes(payload)
    payload_hash = sha256_bytes(payload_bytes)

    metadata = build_metadata(pkg, files_meta, payload_hash, source_commit)
    filetable = build_filetable(files_meta)

    meta_off = HEADER_SIZE
    meta_size = len(metadata)
    table_off = meta_off + meta_size
    table_size = len(filetable)
    payload_off = table_off + table_size
    payload_size = len(payload_bytes)
    sig_off = 0
    sig_size = 0

    integrity_hash = sha256_bytes(metadata + filetable).encode('ascii')
    payload_hash_b = payload_hash.encode('ascii')

    header = bytearray(HEADER_SIZE)
    header[0:4] = MAGIC
    struct.pack_into('<H', header, 0x04, FORMAT_VERSION)
    struct.pack_into('<H', header, 0x06, HEADER_SIZE)
    struct.pack_into('<I', header, 0x08, 0)  # flags
    ptype = PKG_TYPE_FULL if pkg.get('type', 'full') == 'full' else PKG_TYPE_COMPONENT
    struct.pack_into('<I', header, 0x0C, ptype)
    struct.pack_into('<Q', header, 0x10, int(dt.datetime.now(dt.timezone.utc).timestamp()))
    struct.pack_into('<I', header, 0x18, meta_off)
    struct.pack_into('<I', header, 0x1C, meta_size)
    struct.pack_into('<I', header, 0x20, table_off)
    struct.pack_into('<I', header, 0x24, table_size)
    struct.pack_into('<I', header, 0x28, payload_off)
    struct.pack_into('<I', header, 0x2C, payload_size)
    struct.pack_into('<I', header, 0x30, sig_off)
    struct.pack_into('<I', header, 0x34, sig_size)
    header[0x38:0x58] = bytes.fromhex(payload_hash)  # 32 bytes
    header[0x58:0x78] = hashlib.sha256(metadata + filetable).digest()  # 32 bytes

    blob = bytes(header) + metadata + filetable + payload_bytes
    pkg_hash = sha256_bytes(blob)

    info = {
        'id': pkg['id'],
        'name': pkg['name'],
        'version': pkg['version'],
        'release': pkg.get('release', pkg['version']),
        'type': pkg.get('type', 'full'),
        'description': pkg.get('description', ''),
        'compatibility': pkg.get('compatibility', 'MailOS Beta x86_64'),
        'dependencies': pkg.get('dependencies', []),
        'source': pkg.get('source', 'https://github.com/mai22sus/Mailos'),
        'release_url': pkg.get('release_url', 'https://github.com/mai22sus/Mailos/releases'),
        'source_commit': source_commit,
        'file_count': len(files_meta),
        'payload_sha256': payload_hash,
        'metadata_sha256': sha256_bytes(metadata),
        'filetable_sha256': sha256_bytes(filetable),
        'package_sha256': pkg_hash,
        'size': len(blob),
        'format': 'MPACv1',
        'filename': f"{pkg['id']}-{pkg['version']}.pac",
    }
    return blob, info

def read_pac(path: Path) -> dict:
    data = path.read_bytes()
    if len(data) < HEADER_SIZE or data[0:4] != MAGIC:
        raise ValueError('Arquivo PAC invalido (magic/header)')
    fmt_ver = struct.unpack_from('<H', data, 0x04)[0]
    hdr_size = struct.unpack_from('<H', data, 0x06)[0]
    if fmt_ver != FORMAT_VERSION or hdr_size != HEADER_SIZE:
        raise ValueError(f'Versao/header PAC nao suportado: fmt={fmt_ver} hdr={hdr_size}')
    meta_off = struct.unpack_from('<I', data, 0x18)[0]
    meta_size = struct.unpack_from('<I', data, 0x1C)[0]
    table_off = struct.unpack_from('<I', data, 0x20)[0]
    table_size = struct.unpack_from('<I', data, 0x24)[0]
    payload_off = struct.unpack_from('<I', data, 0x28)[0]
    payload_size = struct.unpack_from('<I', data, 0x2C)[0]
    sig_off = struct.unpack_from('<I', data, 0x30)[0]
    sig_size = struct.unpack_from('<I', data, 0x34)[0]
    payload_hash_hdr = data[0x38:0x58].hex()
    integrity_hdr = data[0x58:0x78].hex()

    meta = data[meta_off:meta_off + meta_size]
    table = data[table_off:table_off + table_size]
    payload = data[payload_off:payload_off + payload_size]
    sig = data[sig_off:sig_off + sig_size] if sig_size else b''

    ok_payload = sha256_bytes(payload) == payload_hash_hdr
    ok_integrity = hashlib.sha256(meta + table).hexdigest() == integrity_hdr
    ok_pkg = True  # whole file hash is informational

    # parse metadata
    meta_dict: Dict[str, str] = {}
    for line in meta.decode('utf-8', errors='replace').splitlines():
        if not line or '=' not in line:
            continue
        k, v = line.split('=', 1)
        meta_dict[k.strip()] = v.strip()

    return {
        'valid_magic': True,
        'format_version': fmt_ver,
        'meta': meta_dict,
        'payload_sha256': payload_hash_hdr,
        'integrity_sha256': integrity_hdr,
        'package_sha256': sha256_bytes(data),
        'size': len(data),
        'ok_payload': ok_payload,
        'ok_integrity': ok_integrity,
        'signature_present': sig_size > 0,
        'signature_size': sig_size,
    }


def cmd_build(args):
    root = Path(args.root).resolve()
    spec = load_json(Path(args.spec))
    manifest_path = Path(args.manifest)
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    source_commit = args.source_commit or os.environ.get('GITHUB_SHA', 'local')

    old_manifest = load_json(manifest_path) if manifest_path.exists() else {'format': 'mailos-pac-manifest-v1', 'packages': []}
    old_by_id = {p['id']: p for p in old_manifest.get('packages', [])}

    selected = spec.get('packages', [])
    if args.package_id:
        selected = [p for p in selected if p['id'] == args.package_id]
        if not selected:
            raise SystemExit(f"Pacote nao encontrado no spec: {args.package_id}")

    new_entries = []
    changed = []
    unchanged = []
    for pkg in selected:
        blob, info = build_pac(root, pkg, source_commit)
        out_path = out_dir / info['filename']
        old = old_by_id.get(info['id'])
        # Compare by payload hash + metadata-relevant identity (not timestamp) to avoid republishing unchanged packages.
        old_cmp = None
        if old:
            old_cmp = (old.get('payload_sha256'), old.get('file_count'), old.get('version'), old.get('name'), old.get('dependencies'))
        new_cmp = (info['payload_sha256'], info['file_count'], info['version'], info['name'], info['dependencies'])
        info['changed'] = (old_cmp != new_cmp)
        info['generated_utc'] = now_utc_iso()
        if info['changed'] or args.force:
            out_path.write_bytes(blob)
            changed.append(info)
            print(f"[PAC] GERADO: {info['filename']} ({info['size']} bytes) sha256={info['package_sha256']}")
        else:
            # Keep existing file if present; do not rewrite unnecessarily.
            unchanged.append(info)
            print(f"[PAC] SEM ALTERACAO: {info['id']} (payload igual) - nao republicar")
        new_entries.append(info)

    # Merge manifest: update selected packages, preserve others
    merged_by_id = {p['id']: p for p in old_manifest.get('packages', [])}
    for info in new_entries:
        # store manifest entry without volatile 'changed' flag
        entry = {k: v for k, v in info.items() if k not in ('changed',)}
        merged_by_id[info['id']] = entry

    manifest = {
        'format': 'mailos-pac-manifest-v1',
        'project': spec.get('project', {'name': 'MailOS', 'release_url': 'https://github.com/mai22sus/Mailos/releases'}),
        'updated_utc': now_utc_iso(),
        'source_commit': source_commit,
        'packages': sorted(merged_by_id.values(), key=lambda x: x['id']),
    }
    save_json(manifest_path, manifest)

    # Write build report for CI
    report = {
        'updated_utc': now_utc_iso(),
        'source_commit': source_commit,
        'changed': [{k: v for k, v in i.items() if k != 'changed'} for i in changed],
        'unchanged': [{k: v for k, v in i.items() if k != 'changed'} for i in unchanged],
    }
    report_path = out_dir / 'build-report.json'
    save_json(report_path, report)
    print(f"[PAC] Manifesto atualizado: {manifest_path}")
    print(f"[PAC] Relatorio: {report_path}")
    print(f"[PAC] Alterados: {len(changed)} | Inalterados: {len(unchanged)}")


def cmd_verify(args):
    info = read_pac(Path(args.file))
    print(json.dumps(info, ensure_ascii=False, indent=2))
    if not info['ok_payload'] or not info['ok_integrity']:
        raise SystemExit(2)


def cmd_manifest(args):
    spec = load_json(Path(args.spec))
    # Dry-run style manifest preview (no files written)
    root = Path(args.root).resolve()
    source_commit = args.source_commit or os.environ.get('GITHUB_SHA', 'local')
    items = []
    for pkg in spec.get('packages', []):
        _, info = build_pac(root, pkg, source_commit)
        items.append(info)
    out = {'format': 'mailos-pac-manifest-v1', 'packages': items}
    if args.manifest:
        save_json(Path(args.manifest), out)
        print(f"Manifesto salvo em {args.manifest}")
    if args.print:
        print(json.dumps(out, ensure_ascii=False, indent=2))


def main():
    ap = argparse.ArgumentParser(description='MailOS Gerenciador PAC - ferramenta de pacote')
    sub = ap.add_subparsers(dest='cmd', required=True)

    b = sub.add_parser('build', help='Gera pacotes .pac a partir do spec')
    b.add_argument('--root', default='.')
    b.add_argument('--spec', default='ferramentas/pac/pacotes.json')
    b.add_argument('--out', default='pacotes/gerados')
    b.add_argument('--manifest', default='pacotes/manifesto.json')
    b.add_argument('--source-commit', default='')
    b.add_argument('--package-id', default='')
    b.add_argument('--force', action='store_true')
    b.set_defaults(func=cmd_build)

    v = sub.add_parser('verify', help='Verifica um arquivo .pac')
    v.add_argument('--file', required=True)
    v.set_defaults(func=cmd_verify)

    m = sub.add_parser('manifest', help='Gera/mostra manifesto')
    m.add_argument('--root', default='.')
    m.add_argument('--spec', default='ferramentas/pac/pacotes.json')
    m.add_argument('--manifest', default='')
    m.add_argument('--source-commit', default='')
    m.add_argument('--print', action='store_true')
    m.set_defaults(func=cmd_manifest)

    args = ap.parse_args()
    args.func(args)


if __name__ == '__main__':
    main()
