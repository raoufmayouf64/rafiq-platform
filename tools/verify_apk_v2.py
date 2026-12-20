#!/usr/bin/env python3
"""Check that an APK's v2 signature actually covers the file.

A matching certificate only proves the key. This recomputes the content digests
the signature is made over, exactly as the APK Signature Scheme v2 defines them,
and compares them with the digests inside the signed data.
"""
import hashlib
import struct
import sys

CHUNK = 1024 * 1024
V2_ID = 0x7109871a
ALGS = {
    0x0101: hashlib.sha256, 0x0102: hashlib.sha512,
    0x0103: hashlib.sha256, 0x0104: hashlib.sha512,
    0x0201: hashlib.sha256, 0x0202: hashlib.sha512,
    0x0301: hashlib.sha256,
    0x0421: hashlib.sha256, 0x0423: hashlib.sha512,
}


def u32(b, i):
    return struct.unpack('<I', b[i:i + 4])[0]


def find_signing_block(d):
    i = d.rfind(b'APK Sig Block 42')
    if i < 0:
        return None
    size = struct.unpack('<Q', d[i - 8:i])[0]
    start = i + 16 - size - 8
    return start, i + 16


def pairs(block):
    out = {}
    i = 8
    end = len(block) - 24
    while i < end:
        ln = struct.unpack('<Q', block[i:i + 8])[0]
        pid = u32(block, i + 8)
        out[pid] = block[i + 12:i + 8 + ln]
        i += 8 + ln
    return out


def content_digest(path, block_start, cd_offset, cd_size, eocd_offset, algo):
    with open(path, 'rb') as f:
        f.seek(0)
        entries = f.read(block_start)
        f.seek(cd_offset)
        cd = f.read(cd_size)
        f.seek(eocd_offset)
        eocd = bytearray(f.read())
    eocd[16:20] = struct.pack('<I', block_start)
    data = entries + cd + bytes(eocd)
    chunks = [data[i:i + CHUNK] for i in range(0, len(data), CHUNK)]
    top = algo()
    top.update(b'\x5a' + struct.pack('<I', len(chunks)))
    for c in chunks:
        ch = algo()
        ch.update(b'\xa5' + struct.pack('<I', len(c)))
        ch.update(c)
        top.update(ch.digest())
    return top.digest()


def verify(path):
    d = open(path, 'rb').read()
    found = find_signing_block(d)
    if not found:
        return 'no APK Signing Block: not signed with v2 or v3'
    block_start, block_end = found
    eocd = d.rfind(b'PK\x05\x06')
    cd_size = u32(d, eocd + 12)
    cd_offset = u32(d, eocd + 16)
    blk = pairs(d[block_start:block_end])
    v2 = blk.get(V2_ID)
    schemes = ', '.join(hex(k) for k in blk)
    if v2 is None:
        return 'no v2 block; schemes present: ' + schemes
    signed_len = u32(v2, 4)
    signed = v2[8:8 + signed_len]
    digests_len = u32(signed, 0)
    j = 4
    end = 4 + digests_len
    out = []
    while j < end:
        ln = u32(signed, j)
        rec = signed[j + 4:j + 4 + ln]
        algo_id = u32(rec, 0)
        want = rec[4:]
        fn = ALGS.get(algo_id)
        if fn is None:
            out.append((hex(algo_id), 'unknown algorithm'))
        else:
            got = content_digest(path, block_start, cd_offset, cd_size, eocd, fn)
            out.append((hex(algo_id), 'MATCH' if got == want else 'MISMATCH'))
        j += 4 + ln
    return out, schemes


if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p)
        r = verify(p)
        if isinstance(r, str):
            print('  ', r)
            continue
        rows, schemes = r
        print('   blocks:', schemes)
        for algo, verdict in rows:
            print(f'   algo {algo}: {verdict}')
