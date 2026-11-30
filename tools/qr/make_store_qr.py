"""Makes mobile/lib/looptap/widgets/store_qr_data.dart: the QR codes of the two
store pages of the HumTrack phone app, as rows of 0/1, for the PC program's
subscription window ("subscribe in the phone app").

No outside library: the encoder below follows ISO/IEC 18004 (byte mode, error
correction level M, versions 1-6). Before anything is written the result is
checked three ways:
  1. a published example (HELLO WORLD, version 1-M) gives the published
     data and error-correction codewords;
  2. each symbol is read back by a separate reader in this file (its own idea
     of where the fixed patterns are, format check, unmasking, de-interleaving,
     error-correction syndromes all zero, bytes == the address);
  3. PNG previews are written to artifacts/qr/ for a person to scan with a
     phone, which is the check that counts.

Run from the repo root:
    python tools/qr/make_store_qr.py
"""
import io
import os

APP_STORE = 'https://apps.apple.com/app/id6775845423'
PLAY_STORE = 'https://play.google.com/store/apps/details?id=com.humtrack.app'
OUT = 'mobile/lib/looptap/widgets/store_qr_data.dart'

# level M, versions 1..6: error-correction codewords per block, number of blocks
ECC_PER_BLOCK = {1: 10, 2: 16, 3: 26, 4: 18, 5: 24, 6: 16}
BLOCKS = {1: 1, 2: 1, 3: 1, 4: 2, 5: 2, 6: 4}
FORMAT_M = 0  # the two format bits of level M


def raw_codewords(version):
    bits = (16 * version + 128) * version + 64
    if version >= 2:
        align = version // 7 + 2
        bits -= (25 * align - 10) * align - 55
    return bits // 8


def data_codewords(version):
    return raw_codewords(version) - ECC_PER_BLOCK[version] * BLOCKS[version]


# ── Reed-Solomon over GF(256), polynomial 0x11D ──

def gf_mul(x, y):
    z = 0
    for i in range(7, -1, -1):
        z = (z << 1) ^ ((z >> 7) * 0x11D)
        z ^= ((y >> i) & 1) * x
    return z


def rs_divisor(degree):
    result = [0] * (degree - 1) + [1]
    root = 1
    for _ in range(degree):
        for j in range(degree):
            result[j] = gf_mul(result[j], root)
            if j + 1 < degree:
                result[j] ^= result[j + 1]
        root = gf_mul(root, 2)
    return result


def rs_remainder(data, divisor):
    result = [0] * len(divisor)
    for b in data:
        factor = b ^ result.pop(0)
        result.append(0)
        for i, coef in enumerate(divisor):
            result[i] ^= gf_mul(coef, factor)
    return result


# ── data → codewords ──

def pad_bits(bits, version):
    capacity = data_codewords(version) * 8
    assert len(bits) <= capacity, 'too long for this version'
    bits = bits + [0] * min(4, capacity - len(bits))
    bits = bits + [0] * (-len(bits) % 8)
    out = [int(''.join(map(str, bits[i:i + 8])), 2) for i in range(0, len(bits), 8)]
    pad = 0xEC
    while len(out) < capacity // 8:
        out.append(pad)
        pad ^= 0xEC ^ 0x11
    return out


def number_bits(value, width):
    return [(value >> i) & 1 for i in range(width - 1, -1, -1)]


def byte_mode(data, version):
    bits = number_bits(0b0100, 4) + number_bits(len(data), 8)
    for b in data:
        bits += number_bits(b, 8)
    return pad_bits(bits, version)


ALNUM = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:'


def alnum_mode(text, version):
    """Only for the published example below."""
    bits = number_bits(0b0010, 4) + number_bits(len(text), 9)
    for i in range(0, len(text) - 1, 2):
        bits += number_bits(ALNUM.index(text[i]) * 45 + ALNUM.index(text[i + 1]), 11)
    if len(text) % 2:
        bits += number_bits(ALNUM.index(text[-1]), 6)
    return pad_bits(bits, version)


def interleave(data, version):
    blocks_n, ecc_len, raw = BLOCKS[version], ECC_PER_BLOCK[version], raw_codewords(version)
    short_n = blocks_n - raw % blocks_n
    short_len = raw // blocks_n
    divisor = rs_divisor(ecc_len)
    blocks, k = [], 0
    for i in range(blocks_n):
        n = short_len - ecc_len + (0 if i < short_n else 1)
        dat = data[k:k + n]
        k += n
        ecc = rs_remainder(dat, divisor)
        if i < short_n:
            dat = dat + [0]
        blocks.append(dat + ecc)
    out = []
    for i in range(len(blocks[0])):
        for j, block in enumerate(blocks):
            if i != short_len - ecc_len or j >= short_n:
                out.append(block[i])
    assert len(out) == raw
    return out


# ── the symbol ──

class Symbol:
    def __init__(self, version):
        self.version = version
        self.size = size = version * 4 + 17
        self.dark = [[False] * size for _ in range(size)]
        self.fixed = [[False] * size for _ in range(size)]

    def put(self, x, y, dark):
        self.dark[y][x] = dark
        self.fixed[y][x] = True

    def fixed_patterns(self):
        size = self.size
        for i in range(size):
            self.put(6, i, i % 2 == 0)
            self.put(i, 6, i % 2 == 0)
        for cx, cy in ((3, 3), (size - 4, 3), (3, size - 4)):
            for dy in range(-4, 5):
                for dx in range(-4, 5):
                    x, y = cx + dx, cy + dy
                    if 0 <= x < size and 0 <= y < size:
                        self.put(x, y, max(abs(dx), abs(dy)) not in (2, 4))
        if self.version >= 2:
            c = size - 7
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    self.put(c + dx, c + dy, max(abs(dx), abs(dy)) != 1)
        self.format_bits(0)

    def format_bits(self, mask):
        size = self.size
        data = FORMAT_M << 3 | mask
        rem = data
        for _ in range(10):
            rem = (rem << 1) ^ ((rem >> 9) * 0x537)
        bits = (data << 10 | rem) ^ 0x5412

        def bit(i):
            return (bits >> i) & 1 != 0
        for i in range(6):
            self.put(8, i, bit(i))
        self.put(8, 7, bit(6))
        self.put(8, 8, bit(7))
        self.put(7, 8, bit(8))
        for i in range(9, 15):
            self.put(14 - i, 8, bit(i))
        for i in range(8):
            self.put(size - 1 - i, 8, bit(i))
        for i in range(8, 15):
            self.put(8, size - 15 + i, bit(i))
        self.put(8, size - 8, True)

    def codewords(self, data):
        size = self.size
        i = 0
        right = size - 1
        while right >= 1:
            if right == 6:
                right = 5
            for vert in range(size):
                for j in range(2):
                    x = right - j
                    upward = (right + 1) & 2 == 0
                    y = size - 1 - vert if upward else vert
                    if not self.fixed[y][x] and i < len(data) * 8:
                        self.dark[y][x] = (data[i >> 3] >> (7 - (i & 7))) & 1 != 0
                        i += 1
            right -= 2
        assert i == len(data) * 8

    def mask(self, n):
        for y in range(self.size):
            for x in range(self.size):
                if not self.fixed[y][x] and MASKS[n](x, y):
                    self.dark[y][x] = not self.dark[y][x]

    def penalty(self):
        size, m = self.size, self.dark
        total = 0
        lines = [row[:] for row in m] + [[m[y][x] for y in range(size)] for x in range(size)]
        for line in lines:
            run, colour = 0, None
            for cell in line:
                if cell == colour:
                    run += 1
                    if run == 5:
                        total += 3
                    elif run > 5:
                        total += 1
                else:
                    colour, run = cell, 1
            text = ''.join('1' if c else '0' for c in line)
            for pattern in ('10111010000', '00001011101'):
                at = text.find(pattern)
                while at >= 0:
                    total += 40
                    at = text.find(pattern, at + 1)
        for y in range(size - 1):
            for x in range(size - 1):
                if m[y][x] == m[y][x + 1] == m[y + 1][x] == m[y + 1][x + 1]:
                    total += 3
        dark = sum(c for row in m for c in row)
        total += (abs(dark * 20 - size * size * 10) + size * size - 1) // (size * size) * 10 - 10 if dark * 2 != size * size else 0
        return total


MASKS = [
    lambda x, y: (x + y) % 2 == 0,
    lambda x, y: y % 2 == 0,
    lambda x, y: x % 3 == 0,
    lambda x, y: (x + y) % 3 == 0,
    lambda x, y: (x // 3 + y // 2) % 2 == 0,
    lambda x, y: x * y % 2 + x * y % 3 == 0,
    lambda x, y: (x * y % 2 + x * y % 3) % 2 == 0,
    lambda x, y: ((x + y) % 2 + x * y % 3) % 2 == 0,
]


def encode(text, version):
    data = byte_mode(text.encode('ascii'), version)
    sym = Symbol(version)
    sym.fixed_patterns()
    sym.codewords(interleave(data, version))
    best = None
    for n in range(8):
        sym.mask(n)
        sym.format_bits(n)
        score = sym.penalty()
        if best is None or score < best[0]:
            best = (score, n)
        sym.mask(n)  # undo
    sym.mask(best[1])
    sym.format_bits(best[1])
    return sym.dark


# ── a separate reader (does not use Symbol) ──

def read(matrix):
    size = len(matrix)
    version = (size - 17) // 4
    assert size == version * 4 + 17 and 1 <= version <= 6

    def at(x, y):
        return 1 if matrix[y][x] else 0

    # format information, both copies (ISO/IEC 18004 figure 25)
    first = [(8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5), (8, 7), (8, 8), (7, 8),
             (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8)]
    second = [(size - 1 - i, 8) for i in range(8)] + [(8, size - 7 + i) for i in range(7)]
    values = []
    for places in (first, second):
        value = 0
        for i, (x, y) in enumerate(places):
            value |= at(x, y) << i
        value ^= 0x5412
        rem = value
        for i in range(14, 9, -1):
            if rem >> i & 1:
                rem ^= 0x537 << (i - 10)
        assert rem == 0, 'format information fails its check'
        values.append(value)
    assert values[0] == values[1], 'the two format copies differ'
    assert values[0] >> 13 == FORMAT_M, 'not level M'
    mask = values[0] >> 10 & 7
    assert at(8, size - 8) == 1, 'dark module missing'

    # where data cannot be: described by regions, not by drawing
    def reserved(x, y):
        if x == 6 or y == 6:
            return True
        if x <= 8 and y <= 8:
            return True
        if x >= size - 8 and y <= 8:
            return True
        if x <= 8 and y >= size - 8:
            return True
        if version >= 2 and abs(x - (size - 7)) <= 2 and abs(y - (size - 7)) <= 2:
            return True
        return False

    # finder patterns and timing as they must look
    for cx, cy in ((3, 3), (size - 4, 3), (3, size - 4)):
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                ring = max(abs(dx), abs(dy))
                assert at(cx + dx, cy + dy) == (0 if ring == 2 else 1), 'finder pattern'
    for i in range(8, size - 8):
        assert at(i, 6) == at(6, i) == (1 if i % 2 == 0 else 0), 'timing pattern'

    bits = []
    x = size - 1
    up = True
    while x > 0:
        if x == 6:
            x -= 1
        ys = range(size - 1, -1, -1) if up else range(size)
        for y in ys:
            for xx in (x, x - 1):
                if not reserved(xx, y):
                    bits.append(at(xx, y) ^ (1 if MASKS[mask](xx, y) else 0))
        up = not up
        x -= 2
    raw = raw_codewords(version)
    assert len(bits) // 8 == raw, (len(bits), raw)
    words = [int(''.join(map(str, bits[i * 8:i * 8 + 8])), 2) for i in range(raw)]

    blocks_n, ecc_len = BLOCKS[version], ECC_PER_BLOCK[version]
    short_len = raw // blocks_n
    short_n = blocks_n - raw % blocks_n
    data_lens = [short_len - ecc_len + (0 if i < short_n else 1) for i in range(blocks_n)]
    blocks = [[] for _ in range(blocks_n)]
    k = 0
    for i in range(max(data_lens)):
        for j in range(blocks_n):
            if i < data_lens[j]:
                blocks[j].append(words[k])
                k += 1
    for i in range(ecc_len):
        for j in range(blocks_n):
            blocks[j].append(words[k])
            k += 1
    data = []
    for j, block in enumerate(blocks):
        # every syndrome zero: the block is a codeword
        for power in range(ecc_len):
            root = 1
            for _ in range(power):
                root = gf_mul(root, 2)
            value = 0
            for b in block:
                value = gf_mul(value, root) ^ b
            assert value == 0, 'error-correction check fails in block %d' % j
        data += block[:data_lens[j]]
    stream = ''.join(format(b, '08b') for b in data)
    assert stream[:4] == '0100', 'not byte mode'
    count = int(stream[4:12], 2)
    return bytes(int(stream[12 + i * 8:20 + i * 8], 2) for i in range(count)).decode('ascii')


def self_test():
    data = alnum_mode('HELLO WORLD', 1)
    assert data == [32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17], data
    ecc = rs_remainder(data, rs_divisor(10))
    assert ecc == [196, 35, 39, 119, 235, 215, 231, 226, 93, 23], ecc
    # format information of level M, mask 0, as published
    sym = Symbol(1)
    sym.fixed_patterns()
    value = 0
    for i, (x, y) in enumerate([(8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5), (8, 7), (8, 8), (7, 8),
                                (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8)]):
        value |= (1 if sym.dark[y][x] else 0) << i
    assert format(value, '015b') == '101010000010010', format(value, '015b')
    for text in ('a', 'https://example.com/' + 'x' * 40, 'A' * 62):
        for version in range(1, 7):
            if len(text) + 2 <= data_codewords(version):
                assert read(encode(text, version)) == text, (text, version)


def png(matrix, path, scale=10, quiet=4):
    from PIL import Image
    size = len(matrix)
    img = Image.new('L', ((size + quiet * 2) * scale,) * 2, 255)
    for y in range(size):
        for x in range(size):
            if matrix[y][x]:
                for dy in range(scale):
                    for dx in range(scale):
                        img.putpixel(((x + quiet) * scale + dx, (y + quiet) * scale + dy), 0)
    img.save(path)


def main():
    self_test()
    # one version for both, so that the two codes are the same size on screen
    version = next(v for v in range(1, 7) if max(len(APP_STORE), len(PLAY_STORE)) + 2 <= data_codewords(v))
    out = ['// GENERATED by tools/qr/make_store_qr.py — do not edit by hand.',
           '// The QR codes of the HumTrack phone app\'s two store pages (version %d,' % version,
           '// error correction M): one string per row, \'1\' is a dark module.',
           '',
           "const kAppStoreUrl = '%s';" % APP_STORE,
           "const kPlayStoreUrl = '%s';" % PLAY_STORE,
           '']
    os.makedirs('artifacts/qr', exist_ok=True)
    for name, text in (('kAppStoreQr', APP_STORE), ('kPlayStoreQr', PLAY_STORE)):
        matrix = encode(text, version)
        assert read(matrix) == text
        out.append('const %s = <String>[' % name)
        for row in matrix:
            out.append("  '%s'," % ''.join('1' if c else '0' for c in row))
        out.append('];')
        out.append('')
        try:
            png(matrix, 'artifacts/qr/%s.png' % name)
        except ImportError:
            pass
    io.open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(out))
    print('made %s (version %d, %d x %d)' % (OUT, version, version * 4 + 17, version * 4 + 17))


main()
