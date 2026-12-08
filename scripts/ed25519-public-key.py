#!/usr/bin/env python3
"""由 Sparkle 私鑰（generate_keys -x 匯出的 base64，32 byte seed）算出公鑰（base64）。
照 RFC 8032 的參考實作，只用標準函式庫；CI 上沒有鑰匙圈可以呼叫 generate_keys -p，靠這個比對 SUPublicEDKey。
用法：ed25519-public-key.py <私鑰檔>（只印公鑰到 stdout）
"""
import base64
import hashlib
import sys

P = 2**255 - 19
D = -121665 * pow(121666, P - 2, P) % P
Q = 2**252 + 27742317777372353535851937790883648493
I = pow(2, (P - 1) // 4, P)


def _x_from_y(y: int, sign: int) -> int:
    x2 = (y * y - 1) * pow(D * y * y + 1, P - 2, P) % P
    x = pow(x2, (P + 3) // 8, P)
    if (x * x - x2) % P:
        x = x * I % P
    return P - x if x & 1 != sign else x


_BY = 4 * pow(5, P - 2, P) % P
BASE = (_x_from_y(_BY, 0), _BY, 1, _x_from_y(_BY, 0) * _BY % P)


def _add(a, b):
    A, B = (a[1] - a[0]) * (b[1] - b[0]) % P, (a[1] + a[0]) * (b[1] + b[0]) % P
    C, Dd = 2 * a[3] * b[3] * D % P, 2 * a[2] * b[2] % P
    E, F, G, H = B - A, Dd - C, Dd + C, B + A
    return (E * F % P, G * H % P, F * G % P, E * H % P)


def _mul(s: int, pt):
    r = (0, 1, 1, 0)
    while s:
        if s & 1:
            r = _add(r, pt)
        pt = _add(pt, pt)
        s >>= 1
    return r


def public_key(seed: bytes) -> bytes:
    h = bytearray(hashlib.sha512(seed).digest()[:32])
    h[0] &= 248
    h[31] &= 127
    h[31] |= 64
    x, y, z, _ = _mul(int.from_bytes(h, "little"), BASE)
    zi = pow(z, P - 2, P)
    x, y = x * zi % P, y * zi % P
    return (y | ((x & 1) << 255)).to_bytes(32, "little")


if __name__ == "__main__":
    seed = base64.b64decode(open(sys.argv[1]).read().strip())
    if len(seed) != 32:
        sys.exit(f"私鑰長度是 {len(seed)} byte，預期 32 byte（generate_keys -x 的輸出）")
    print(base64.b64encode(public_key(seed)).decode())
