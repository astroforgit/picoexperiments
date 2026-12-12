"""MegaCart 4MB cartridge image (Altirra/atari800 CAR type 63).

256 banks of 16 KB, all seen at $8000-$BFFF; writing a bank number to $D500
selects it.  Each bank ends with the same 16-byte stub so the cartridge
starts whatever bank is selected at power on:

    $BFF0  LDA #0 / STA $D500 / JMP $8000     select bank 0, run src/boot.asm
    $BFF8  RTS                                cartridge init vector target
    $BFFA  start = $BFF0, $00 (present), $04 (run), init = $BFF8

Data never crosses a bank: big items are split into chunks.
"""
import struct

BANKS = 256
BANK = 0x4000
DATA = 0x3F00            # data bytes per bank (whole pages: fast copies)
STUB = bytes([0xA9, 0x00, 0x8D, 0x00, 0xD5, 0x4C, 0x00, 0x80, 0x60, 0xEA,
              0xF0, 0xBF, 0x00, 0x04, 0xF8, 0xBF])
CAR_TYPE = 63


class Cart:
    def __init__(self):
        self.banks = [bytearray(b'\xff' * DATA) for _ in range(BANKS)]
        self.fill = [0] * BANKS

    def put_at(self, bank, data):
        """Place data at the start of a bank (bank 0: boot code)."""
        assert len(data) <= DATA and self.fill[bank] == 0
        self.banks[bank][:len(data)] = data
        self.fill[bank] = len(data)

    def add(self, data, first_bank=1, align=1):
        """Store data in chunks; returns [(bank, cpu_addr, length), ...].
        A chunk takes the rest of the current bank, so data is contiguous."""
        chunks = []
        pos = 0
        b = first_bank
        while pos < len(data) or not chunks:
            while b < BANKS and DATA - self._aligned(b, align) < 1:
                b += 1
            assert b < BANKS, 'cartridge full'
            start = self._aligned(b, align)
            n = min(DATA - start, len(data) - pos)
            self.banks[b][start:start + n] = data[pos:pos + n]
            self.fill[b] = start + n
            chunks.append((b, 0x8000 + start, n))
            pos += n
            if not n:
                break
        return chunks

    def reserve(self, n, first_bank=1):
        """Room for n bytes inside one bank -> (bank, cpu address)."""
        assert n <= DATA
        for b in range(first_bank, BANKS):
            if DATA - self.fill[b] >= n:
                a = self.fill[b]
                self.fill[b] = a + n
                return b, 0x8000 + a
        raise AssertionError('cartridge full')

    def fill_at(self, bank, addr, data):
        o = addr - 0x8000
        self.banks[bank][o:o + len(data)] = data

    def add_whole(self, data, first_bank=1):
        """Store data inside one bank -> (bank, cpu address)."""
        b, a = self.reserve(len(data), first_bank)
        self.fill_at(b, a, data)
        return b, a

    def stream_add(self, data, first_bank):
        """Store data as a stream: it runs to \$BF00 of a bank and goes on at
        \$8000 of the next one (fresh banks only).  -> (bank, cpu address).
        Readers wrap the same way (src/stream.asm)."""
        if getattr(self, 'sbank', None) is None:
            self.sbank = next(b for b in range(first_bank, BANKS) if self.fill[b] == 0)
            self.spos = 0
        start = (self.sbank, 0x8000 + self.spos)
        pos = 0
        while pos < len(data):
            b = self.sbank
            assert b < BANKS - 1, 'cartridge full: bank $FF is reserved for cartridge disable'
            assert self.fill[b] in (0, self.spos), 'stream bank in use'
            n = min(DATA - self.spos, len(data) - pos)
            self.banks[b][self.spos:self.spos + n] = data[pos:pos + n]
            pos += n
            self.spos += n
            self.fill[b] = self.spos
            if self.spos == DATA:
                self.sbank += 1
                self.spos = 0
        return start

    def _aligned(self, b, align):
        f = self.fill[b]
        return (f + align - 1) // align * align

    def used_banks(self):
        return sum(1 for f in self.fill if f)

    def image(self):
        pad = b'\xff' * (BANK - DATA - len(STUB))
        body = b''.join(bytes(b) + pad + STUB for b in self.banks)
        csum = sum(body) & 0xFFFFFFFF
        return b'CART' + struct.pack('>II', CAR_TYPE, csum) + b'\0' * 4 + body
