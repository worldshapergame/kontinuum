"""The key that signs test builds. Android only installs an APK over another one when both have the same key, so every computer must have the same one.
It is calculated from a fixed sentence and is no secret: anybody can make it. A release for everyone will need a real, secret key. Taken from Agon."""
import hashlib


def make():
    """(private key, certificate) as DER: an RSA key of 2048 bits, always the same one."""
    state, sentence = [0], b'Kontinuum test key, known to everyone'

    def number(bits):
        out = b''
        while len(out) * 8 < bits:
            out += hashlib.sha256(sentence + state[0].to_bytes(8, 'big')).digest()
            state[0] += 1
        return int.from_bytes(out[:bits // 8], 'big')

    def prime():
        small = [n for n in range(3, 2000, 2) if all(n % k for k in range(3, int(n ** 0.5) + 1, 2))]
        while True:
            n = number(1024) | 3 << 1022 | 1
            if any(n % s == 0 for s in small) or (n - 1) % 65537 == 0:
                continue
            d, r = n - 1, 0
            while d % 2 == 0:
                d, r = d // 2, r + 1
            for _ in range(24):                              # Miller-Rabin
                x = pow(number(1016) + 2, d, n)
                if x in (1, n - 1):
                    continue
                for _ in range(r - 1):
                    x = x * x % n
                    if x == n - 1:
                        break
                else:
                    break
            else:
                return n

    def der(tag, *parts):
        data = b''.join(parts)
        size = len(data)
        head = bytes([size]) if size < 128 else bytes([128 + (size.bit_length() + 7) // 8]) + size.to_bytes((size.bit_length() + 7) // 8, 'big')
        return bytes([tag]) + head + data

    def whole(n):
        return der(2, n.to_bytes(n.bit_length() // 8 + 1, 'big'))

    p, q = prime(), prime()
    n, e = p * q, 65537
    d = pow(e, -1, (p - 1) * (q - 1))
    rsa = der(0x30, bytes.fromhex('06092a864886f70d010101'), b'\x05\x00')
    sha = der(0x30, bytes.fromhex('06092a864886f70d01010b'), b'\x05\x00')
    private = der(0x30, whole(0), rsa, der(4, der(0x30, *(whole(v) for v in (0, n, e, d, p, q, d % (p - 1), d % (q - 1), pow(q, -1, p))))))
    name = der(0x30, der(0x31, der(0x30, bytes.fromhex('0603550403'), der(0x0c, b'Kontinuum test'))))
    public = der(0x30, rsa, der(3, b'\0', der(0x30, whole(n), whole(e))))
    body = der(0x30, der(0xa0, whole(2)), whole(1), sha, name, der(0x30, der(0x17, b'260101000000Z'), der(0x18, b'20760101000000Z')), name, public)
    digest = bytes.fromhex('3031300d060960864801650304020105000420') + hashlib.sha256(body).digest()
    size = (n.bit_length() + 7) // 8
    signed = pow(int.from_bytes(b'\0\1' + b'\xff' * (size - len(digest) - 3) + b'\0' + digest, 'big'), d, n).to_bytes(size, 'big')
    return private, der(0x30, body, sha, der(3, b'\0', signed))
