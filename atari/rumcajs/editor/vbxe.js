// Browser host for the Rumcajs XEX. The cartridge's own code runs physics,
// collisions, AI, controls and rendering. Only its Atari peripherals live here.
class RumcajsMachine extends Cpu6502 {
  constructor(bytes) {
    super();
    this.vram = new Uint8Array(0x80000);
    this.reg = new Uint8Array(256);
    this.colors = new Uint32Array(256);
    this.keys = 0;
    this.waitPC = -1;
    this.waiting = false;
    this.m[0xd301] = 255;
    const word = i => bytes[i] | bytes[i+1]<<8;
    let run = 0;
    for (let p=0; p<bytes.length;) {
      const start=word(p); p+=2;
      if (start===65535) continue;
      const end=word(p); p+=2;
      const size=end-start+1;
      if(size<=0 || p+size>bytes.length) throw Error('Invalid game image.');
      if(start===0x2e2) this.call(word(p));
      else if(start===0x2e0) run=word(p);
      else this.m.set(bytes.subarray(p,p+size),start);
      p+=size;
    }
    if(!run) throw Error('Game image has no start address.');
    this.pc=run;
  }
  rd(addr) {
    addr &= 65535;
    if(addr>=0x9000 && addr<0xa000 && (this.reg[0x5e]&8) && (this.reg[0x5f]&128))
      return this.vram[((this.reg[0x5f]&127)<<12)+(addr&4095)];
    switch(addr) {
      case 0x14:
        // The game polls RTCLOK at the end of a frame. Yield at its wait loop.
        if(this.pc===this.waitPC) this.waiting=true;
        this.waitPC=this.pc;
        break;
      case 0xd300:return 255-(this.keys&15);
      case 0xd010:return this.keys&16?0:1;
      case 0xd011:case 0xd014:return 1;
      case 0xd20f:return this.keys&32?247:255;
      case 0xd01f:return 7-((this.keys>>6)&3);
      case 0xd640:return 16;
      case 0xd653:return 0;
    }
    return this.m[addr];
  }
  wr(addr,v) {
    addr &= 65535; v &= 255;
    if(addr>=0x9000 && addr<0xa000 && (this.reg[0x5e]&8) && (this.reg[0x5f]&128)){
      this.vram[((this.reg[0x5f]&127)<<12)+(addr&4095)]=v; return;
    }
    if((addr>>8)===0xd6){
      const r=addr&255;
      this.reg[r]=v;
      if(r===0x48){
        const index=this.reg[0x44]++;
        this.colors[index]=(0xff000000|(v<<16)|(this.reg[0x47]<<8)|this.reg[0x46])>>>0;
      }
      if(r===0x53 && (v&1)) this.blit();
      return;
    }
    this.m[addr]=v;
  }
  blit() {
    const v=this.vram,r=this.reg;
    const word=i=>v[i]|v[i+1]<<8;
    const wide=i=>word(i)|(v[i+2]&7)<<16;
    const signed8=n=>(n<<24)>>24, signed16=n=>(n<<16)>>16;
    let p=r[0x50]|r[0x51]<<8|(r[0x52]&7)<<16;
    for(;;p+=21){
      const src=wide(p),dst=wide(p+6),sy=signed16(word(p+3)),dy=signed16(word(p+9));
      const sx=signed8(v[p+5]),dx=signed8(v[p+11]),w=(word(p+12)&511)+1,h=v[p+14]+1;
      const mask=v[p+15],xor=v[p+16],ctrl=v[p+20],keyed=ctrl&1;
      const zx=1+(v[p+18]&7),zy=1+(v[p+18]>>4&7);
      if((ctrl&7)>1 || v[p+19]) throw Error('Unsupported VBXE blit.');
      for(let y=0;y<h;y++){
        for(let ry=0;ry<zy;ry++){
          let s=src+y*sy,d=dst+(y*zy+ry)*dy;
          for(let x=0;x<w;x++,s+=sx){
            const color=(v[s&0x7ffff]&mask)^xor;
            for(let rx=0;rx<zx;rx++,d+=dx) if(color || !keyed) v[d&0x7ffff]=color;
          }
        }
      }
      if(!(ctrl&8)) break;
    }
  }
  frame() {
    this.waiting=false; this.waitPC=-1;
    this.m[0x14]++;
    for(let i=0;i<500000;i++){
      this.step();
      if(this.waiting) return;
    }
    throw Error('Game did not reach its next video frame.');
  }
  paint(pixels) {
    const r=this.reg,v=this.vram;
    const xdl=r[0x41]|r[0x42]<<8|(r[0x43]&7)<<16;
    const base=v[xdl+3]|v[xdl+4]<<8|(v[xdl+5]&7)<<16;
    for(let i=0;i<256*240;i++) pixels[i]=this.colors[v[base+i]] || 0xff000000;
  }
}
