"""Read-only Godot 4.6 PCK-v3 comparison; verifies every entry's bytes.

Usage: python review_p8_pck_compare.py FIRST.pck SECOND.pck RESULT.json
The result path must not exist. No source package is modified.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct


def parse(path):
    stream = path.open('rb')
    magic, version, major, minor, patch, flags, base, directory = struct.unpack('<4sIIIIIQQ', stream.read(40))
    if magic != b'GDPC' or version != 3 or flags & 1:
        raise ValueError('only unencrypted PCK v3 directories are supported')
    stream.seek(directory)
    count = struct.unpack('<I', stream.read(4))[0]
    entries, order = {}, []
    for _ in range(count):
        length = struct.unpack('<I', stream.read(4))[0]
        name = stream.read(length).rstrip(b'\0').decode('utf-8')
        offset, size = struct.unpack('<QQ', stream.read(16))
        digest = stream.read(16).hex()
        entry_flags = struct.unpack('<I', stream.read(4))[0]
        if name in entries or base + offset + size > directory or entry_flags:
            raise ValueError('duplicate, out-of-bounds, or unsupported entry flags')
        entries[name] = dict(offset=base + offset, size=size, md5=digest, flags=entry_flags)
        order.append(name)
    return stream, dict(version=version, engine=[major, minor, patch], flags=flags,
                        base=base, directory=directory, count=count,
                        index_end=stream.tell(), entries=entries, order=order)


def hash_entry(stream, entry):
    stream.seek(entry['offset'])
    remaining = entry['size']
    md5, sha = hashlib.md5(), hashlib.sha256()
    while remaining:
        data = stream.read(min(1024 * 1024, remaining))
        if not data:
            raise ValueError('truncated PCK entry')
        md5.update(data)
        sha.update(data)
        remaining -= len(data)
    return md5.hexdigest(), sha.hexdigest()


def compare(first, second):
    af, a = parse(first)
    bf, b = parse(second)
    try:
        left, right = set(a['entries']), set(b['entries'])
        changes, mismatches = [], []
        for name in sorted(left | right):
            record = {'path': name}
            for side, stream, pack in [('A', af, a), ('B', bf, b)]:
                if name not in pack['entries']:
                    continue
                entry = pack['entries'][name]
                md5, sha = hash_entry(stream, entry)
                if md5 != entry['md5']:
                    mismatches.append([side, name, md5, entry['md5']])
                record[side] = dict(**entry, sha256=sha)
            if 'A' not in record or 'B' not in record or record['A']['sha256'] != record['B']['sha256'] or record['A']['flags'] != record['B']['flags']:
                changes.append(record)
        af.seek(0); bf.seek(0)
        offset, ranges = 0, []
        while True:
            x, y = af.read(4 * 1024 * 1024), bf.read(4 * 1024 * 1024)
            if not x and not y:
                break
            if len(x) != len(y):
                raise ValueError('different package lengths')
            if x != y:
                for i, (xb, yb) in enumerate(zip(x, y)):
                    if xb == yb:
                        continue
                    at = offset + i
                    if not ranges or at > ranges[-1][1] + 1:
                        ranges.append([at, at, 1])
                    else:
                        ranges[-1][1] = at
                        ranges[-1][2] += 1
            offset += len(x)
        return dict(headers=[{k: v for k, v in p.items() if k not in ('entries', 'order')} for p in (a, b)],
                    only_a=sorted(left-right), only_b=sorted(right-left),
                    order_equal=a['order'] == b['order'],
                    offsets_different=sum(a['entries'][k]['offset'] != b['entries'][k]['offset'] for k in left & right),
                    changed=changes, md5_mismatches=mismatches, raw_differences=ranges)
    finally:
        af.close(); bf.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('first', type=Path); parser.add_argument('second', type=Path); parser.add_argument('result', type=Path)
    args = parser.parse_args()
    report = compare(args.first, args.second)
    with args.result.open('x', encoding='utf-8') as output:
        json.dump(report, output, ensure_ascii=False, indent=2); output.write('\n')
    print('entries', [h['count'] for h in report['headers']], 'changed', len(report['changed']),
          'bad_md5', len(report['md5_mismatches']), 'raw_ranges', report['raw_differences'])
