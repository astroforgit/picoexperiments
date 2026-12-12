// Minimal NMOS 6502 interpreter (documented opcodes only), used to run small
// game routines (e.g. the H.E.R.O. room builder) inside the editor.
(function (root) {
  'use strict';

  class Cpu6502 {
    constructor(mem) {
      this.m = mem || new Uint8Array(65536);
      this.a = 0; this.x = 0; this.y = 0; this.s = 0xFD; this.pc = 0;
      this.c = 0; this.z = 0; this.i = 1; this.d = 0; this.v = 0; this.n = 0;
    }
    rd(a) { return this.m[a & 0xFFFF]; }
    wr(a, v) { this.m[a & 0xFFFF] = v & 255; }
    rw(a) { return this.rd(a) | this.rd(a + 1) << 8; }
    rwz(a) { return this.rd(a & 255) | this.rd((a + 1) & 255) << 8; }
    push(v) { this.wr(0x100 | this.s, v); this.s = (this.s - 1) & 255; }
    pop() { this.s = (this.s + 1) & 255; return this.rd(0x100 | this.s); }
    get p() { return this.n << 7 | this.v << 6 | 0x20 | this.d << 3 | this.i << 2 | this.z << 1 | this.c; }
    set p(v) { this.n = v >> 7 & 1; this.v = v >> 6 & 1; this.d = v >> 3 & 1; this.i = v >> 2 & 1; this.z = v >> 1 & 1; this.c = v & 1; }
    nz(v) { v &= 255; this.z = v === 0 ? 1 : 0; this.n = v >> 7; return v; }

    // Run a subroutine until it returns (or the step limit is hit).
    call(addr, limit = 500000) {
      const ret = 0xFFFE;            // RTS pops ret-1+1 -> land on ret
      this.push((ret - 1) >> 8); this.push((ret - 1) & 255);
      this.pc = addr;
      let n = 0;
      while (this.pc !== ret) {
        this.step();
        if (++n > limit) throw new Error('6502 routine at $' + addr.toString(16) + ' did not return');
      }
    }
    // Run from addr until pc reaches stop.
    runTo(addr, stop, limit = 500000) {
      this.pc = addr;
      let n = 0;
      while (this.pc !== stop) {
        this.step();
        if (++n > limit) throw new Error('6502 run from $' + addr.toString(16) + ' did not reach $' + stop.toString(16));
      }
    }

    adc(v) {
      if (this.d) {
        let lo = (this.a & 15) + (v & 15) + this.c;
        let hi = (this.a >> 4) + (v >> 4);
        if (lo > 9) { lo += 6; hi++; }
        this.z = ((this.a + v + this.c) & 255) === 0 ? 1 : 0;
        this.n = (hi & 8) ? 1 : 0;
        this.v = (~(this.a ^ v) & (this.a ^ (hi << 4)) & 0x80) ? 1 : 0;
        if (hi > 9) hi += 6;
        this.c = hi > 15 ? 1 : 0;
        this.a = ((hi << 4) | (lo & 15)) & 255;
        return;
      }
      const r = this.a + v + this.c;
      this.v = (~(this.a ^ v) & (this.a ^ r) & 0x80) ? 1 : 0;
      this.c = r > 255 ? 1 : 0;
      this.a = this.nz(r);
    }
    sbc(v) {
      if (this.d) {
        const b = 1 - this.c;
        let lo = (this.a & 15) - (v & 15) - b;
        let hi = (this.a >> 4) - (v >> 4);
        if (lo < 0) { lo -= 6; hi--; }
        if (hi < 0) hi -= 6;
        const r = this.a - v - b;
        this.c = r >= 0 ? 1 : 0;
        this.v = ((this.a ^ v) & (this.a ^ r) & 0x80) ? 1 : 0;
        this.nz(r);
        this.a = ((hi << 4) | (lo & 15)) & 255;
        return;
      }
      const r = this.a - v - (1 - this.c);
      this.v = ((this.a ^ v) & (this.a ^ r) & 0x80) ? 1 : 0;
      this.c = r >= 0 ? 1 : 0;
      this.a = this.nz(r);
    }
    cmp(r, v) { const t = r - v; this.c = t >= 0 ? 1 : 0; this.nz(t); }
    branch(cond) {
      const o = this.rd(this.pc++);
      if (cond) this.pc = (this.pc + (o < 128 ? o : o - 256)) & 0xFFFF;
    }

    step() {
      const op = this.rd(this.pc++);
      const M = this;
      // addressing helpers (return effective address)
      const imm = () => M.pc++;
      const zp = () => M.rd(M.pc++);
      const zpx = () => (M.rd(M.pc++) + M.x) & 255;
      const zpy = () => (M.rd(M.pc++) + M.y) & 255;
      const abs = () => { const a = M.rw(M.pc); M.pc += 2; return a; };
      const abx = () => (abs() + M.x) & 0xFFFF;
      const aby = () => (abs() + M.y) & 0xFFFF;
      const izx = () => M.rwz((M.rd(M.pc++) + M.x) & 255);
      const izy = () => (M.rwz(M.rd(M.pc++)) + M.y) & 0xFFFF;
      const modes = { 0: izx, 1: zp, 2: imm, 3: abs, 4: izy, 5: zpx, 6: aby, 7: abx };
      const g = op & 3, mode = (op >> 2) & 7, oo = op >> 5;
      // group 1 (ORA AND EOR ADC STA LDA CMP SBC)
      if (g === 1) {
        const ea = modes[mode]();
        switch (oo) {
          case 0: this.a = this.nz(this.a | this.rd(ea)); break;
          case 1: this.a = this.nz(this.a & this.rd(ea)); break;
          case 2: this.a = this.nz(this.a ^ this.rd(ea)); break;
          case 3: this.adc(this.rd(ea)); break;
          case 4: this.wr(ea, this.a); break;
          case 5: this.a = this.nz(this.rd(ea)); break;
          case 6: this.cmp(this.a, this.rd(ea)); break;
          case 7: this.sbc(this.rd(ea)); break;
        }
        return;
      }
      switch (op) {
        // group 2/3 and specials
        case 0x0A: this.c = this.a >> 7; this.a = this.nz(this.a << 1); return;
        case 0x4A: this.c = this.a & 1; this.a = this.nz(this.a >> 1); return;
        case 0x2A: { const c = this.c; this.c = this.a >> 7; this.a = this.nz(this.a << 1 | c); return; }
        case 0x6A: { const c = this.c; this.c = this.a & 1; this.a = this.nz(this.a >> 1 | c << 7); return; }
        case 0x06: case 0x16: case 0x0E: case 0x1E:
        case 0x46: case 0x56: case 0x4E: case 0x5E:
        case 0x26: case 0x36: case 0x2E: case 0x3E:
        case 0x66: case 0x76: case 0x6E: case 0x7E:
        case 0xC6: case 0xD6: case 0xCE: case 0xDE:
        case 0xE6: case 0xF6: case 0xEE: case 0xFE: {
          const ea = ({ 0x04: zp, 0x14: zpx, 0x0C: abs, 0x1C: abx })[op & 0x1C]();
          let v = this.rd(ea);
          switch (op & 0xE0) {
            case 0x00: this.c = v >> 7; v = v << 1; break;
            case 0x40: this.c = v & 1; v = v >> 1; break;
            case 0x20: { const c = this.c; this.c = v >> 7; v = v << 1 | c; break; }
            case 0x60: { const c = this.c; this.c = v & 1; v = v >> 1 | c << 7; break; }
            case 0xC0: v = v - 1; break;
            case 0xE0: v = v + 1; break;
          }
          this.wr(ea, this.nz(v));
          return;
        }
        case 0xA2: this.x = this.nz(this.rd(imm())); return;
        case 0xA6: this.x = this.nz(this.rd(zp())); return;
        case 0xB6: this.x = this.nz(this.rd(zpy())); return;
        case 0xAE: this.x = this.nz(this.rd(abs())); return;
        case 0xBE: this.x = this.nz(this.rd(aby())); return;
        case 0xA0: this.y = this.nz(this.rd(imm())); return;
        case 0xA4: this.y = this.nz(this.rd(zp())); return;
        case 0xB4: this.y = this.nz(this.rd(zpx())); return;
        case 0xAC: this.y = this.nz(this.rd(abs())); return;
        case 0xBC: this.y = this.nz(this.rd(abx())); return;
        case 0x86: this.wr(zp(), this.x); return;
        case 0x96: this.wr(zpy(), this.x); return;
        case 0x8E: this.wr(abs(), this.x); return;
        case 0x84: this.wr(zp(), this.y); return;
        case 0x94: this.wr(zpx(), this.y); return;
        case 0x8C: this.wr(abs(), this.y); return;
        case 0xE0: this.cmp(this.x, this.rd(imm())); return;
        case 0xE4: this.cmp(this.x, this.rd(zp())); return;
        case 0xEC: this.cmp(this.x, this.rd(abs())); return;
        case 0xC0: this.cmp(this.y, this.rd(imm())); return;
        case 0xC4: this.cmp(this.y, this.rd(zp())); return;
        case 0xCC: this.cmp(this.y, this.rd(abs())); return;
        case 0x24: case 0x2C: { const v = this.rd(op === 0x24 ? zp() : abs()); this.z = (this.a & v) ? 0 : 1; this.n = v >> 7; this.v = v >> 6 & 1; return; }
        case 0xAA: this.x = this.nz(this.a); return;
        case 0x8A: this.a = this.nz(this.x); return;
        case 0xA8: this.y = this.nz(this.a); return;
        case 0x98: this.a = this.nz(this.y); return;
        case 0xBA: this.x = this.nz(this.s); return;
        case 0x9A: this.s = this.x; return;
        case 0xE8: this.x = this.nz(this.x + 1); return;
        case 0xCA: this.x = this.nz(this.x - 1); return;
        case 0xC8: this.y = this.nz(this.y + 1); return;
        case 0x88: this.y = this.nz(this.y - 1); return;
        case 0x48: this.push(this.a); return;
        case 0x68: this.a = this.nz(this.pop()); return;
        case 0x08: this.push(this.p | 0x10); return;
        case 0x28: this.p = this.pop(); return;
        case 0x18: this.c = 0; return;
        case 0x38: this.c = 1; return;
        case 0x58: this.i = 0; return;
        case 0x78: this.i = 1; return;
        case 0xB8: this.v = 0; return;
        case 0xD8: this.d = 0; return;
        case 0xF8: this.d = 1; return;
        case 0xEA: return;
        case 0x10: this.branch(!this.n); return;
        case 0x30: this.branch(this.n); return;
        case 0x50: this.branch(!this.v); return;
        case 0x70: this.branch(this.v); return;
        case 0x90: this.branch(!this.c); return;
        case 0xB0: this.branch(this.c); return;
        case 0xD0: this.branch(!this.z); return;
        case 0xF0: this.branch(this.z); return;
        case 0x4C: this.pc = abs(); return;
        case 0x6C: { const a = abs(); this.pc = this.rd(a) | this.rd((a & 0xFF00) | ((a + 1) & 255)) << 8; return; }
        case 0x20: { const a = abs(); const r = (this.pc - 1) & 0xFFFF; this.push(r >> 8); this.push(r & 255); this.pc = a; return; }
        case 0x60: { const lo = this.pop(), hi = this.pop(); this.pc = ((hi << 8 | lo) + 1) & 0xFFFF; return; }
        case 0x40: { this.p = this.pop(); const lo = this.pop(), hi = this.pop(); this.pc = hi << 8 | lo; return; }
        case 0x00: throw new Error('BRK at $' + ((this.pc - 1) & 0xFFFF).toString(16));
        default: throw new Error('Unsupported opcode $' + op.toString(16) + ' at $' + ((this.pc - 1) & 0xFFFF).toString(16));
      }
    }
  }

  if (typeof module !== 'undefined' && module.exports) module.exports = { Cpu6502 };
  else root.Cpu6502 = Cpu6502;
})(typeof window !== 'undefined' ? window : globalThis);
