#!/usr/bin/env python3
"""Read a CM97/98 .DB1 database: a header naming every field, then the records.

Numbers are base 128, high byte first; 255 in the last byte alone means "not set". Texts are fixed-width.

    python3 tools/db1.py cm9798-official/PLAYERS.DB1                 # the schema and the record count
    python3 tools/db1.py cm9798-official/PLAYERS.DB1 --find Shearer  # matching records, by field name
"""
import argparse
import struct
from pathlib import Path


def schema(data):
    """[(name, kind, size)] and the offset of the first record."""
    count = struct.unpack_from('<H', data, 0)[0]
    at, fields = 2, []
    for _ in range(count):
        n = data[at]
        name = data[at + 1:at + 1 + n].decode('cp437')
        kind, size, extra = struct.unpack_from('<BBH', data, at + 1 + n)
        fields.append((name, kind, size, extra))
        at += 1 + n + 4
    return fields, at


def number(data):
    if data[-1] == 255 and not any(data[:-1]):
        return None
    value = 0
    for byte in data:
        value = (value << 7) + byte
    return value


def records(data):
    """The records as {field name: number, None or text}."""
    fields, at = schema(data)
    count = number(data[at:at + 2])
    at += 6                                  # the count, and four bytes the game skips unless it wants the last ID
    for _ in range(count):
        record = {}
        for name, kind, size, _ in fields:
            value, at = data[at:at + size], at + size
            record[name] = value.split(b'\0')[0].decode('cp437').strip() if kind == 1 else number(value)
        yield record


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('path')
    p.add_argument('--find', help='print the records whose text fields contain this')
    a = p.parse_args()
    data = Path(a.path).read_bytes()
    fields, at = schema(data)
    rows = list(records(data))
    if a.find:
        for r in rows:
            if any(a.find.lower() in v.lower() for v in r.values() if isinstance(v, str)):
                print('  '.join(f'{k}: {v}' for k, v in r.items() if v not in (None, '')), '\n')
        return
    print(len(rows), 'records,', len(fields), 'fields (kind 0 number, 1 text / size):')
    print('  '.join(f'{n}:{k}/{s}' for n, k, s, _ in fields))


if __name__ == '__main__':
    main()
