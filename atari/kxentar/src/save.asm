; ------------------------------------------------------------ saved games
; (overlay 0) The LOAD script's files, on a disk in D1: (kxsave.atr, 720
; sectors of 128 bytes; an empty, all-zero disk is a disk without saves):
;   sectors 1-5   directory: SVNMAX entries of 16 bytes - name (8 + NUL),
;                 location (the save's G+136A), date (4, DOS; 0 here: no
;                 clock), +14 = 1: used
;   sector 8 + 16 k ..  slot k: the save (host 5d's block, 2012 bytes)
; A save is the PC's: 16-byte header ('KX', 1, ..., size, sum, location)
; and G+32 .. G+32+G[1322] (1996 bytes).  The files' hosts take the save's
; far block (host a4: VRAM seg * 16).
;
; Disk I/O goes through the OS (SIOV): the OS ROM is switched on for the
; time, with its page 0 ($00-$7F) and pages 2-3 as they were at boot (the
; loader copies them to $C000, o_svin to V_OSSN); the game's are kept in
; V_SIOSV.  CRITIC = 1: the OS VBI does stage 1 only (timers for SIO),
; no shadow registers.

SVNMAX    = 40
SVDATA = 8
SVNSEC = 16
V_OSSN  = $7c000            ; the OS's page 0 / pages 2-3 (+$80)
V_SIOSV = $7c300            ; the game's page 0 / pages 2-3 / SECBUF
V_SVDIR = $7c800            ; the directory (5 sectors)
SVDIR_W = MEMW+(V_SVDIR & $fff) ; (in the window, bank V_SVDIR >> 12)
SECBUF  = $0480
SIOV    = $e459
DDEVIC  = $0300
DUNIT   = $0301
DCOMND  = $0302
DSTATS  = $0303
DBUFLO  = $0304
DTIMLO  = $0306
DBYTLO  = $0308
DAUX1   = $030a
CRITIC  = $42
SOUNDR  = $41

zv_sec  = ovar+80           ; sector (word)
zv_dir  = ovar+82           ; zv_vx: 0 RAM -> VRAM, $80 VRAM -> RAM, $40 sum
zv_k    = ovar+83           ; slot
zv_i    = ovar+84
zv_n    = ovar+85
zv_nm   = ovar+86           ; a name, 9 bytes
zv_sum  = ovar+95           ; (word: +95, +96)
zv_hd   = ovar+97           ; a save's header (16 bytes, to ovar+112)

.macro  SVVA                    ; va = :1
        lda #<[:1]
        sta va0
        lda #>[:1]
        sta va1
        lda #^[:1]
        sta va2
.endm
.macro  SVP0                    ; p0 = :1, cnt = :2
        lda #<[:1]
        sta p0
        lda #>[:1]
        sta p0+1
        lda #<[:2]
        sta cnt0
        lda #>[:2]
        sta cnt1
.endm

; ---------------------------------------------- RAM <-> VRAM, cnt bytes
; p0 RAM, va0..2 VRAM, zv_dir as above (the sum adds the VRAM bytes)
zv_vx   jsr vseek
svx_l   lda cnt0
        ora cnt1
        beq svx_x
        ldy #0
        bit zv_dir
        bmi svx_r
        bvs svx_s
        lda (p0),y
        sta (vp),y
        jmp svx_n
svx_s   lda (vp),y
        clc
        adc zv_sum
        sta zv_sum
        bcc svx_n
        inc zv_sum+1
        bcs svx_n
svx_r   lda (vp),y
        sta (p0),y
svx_n   inc p0
        bne *+4
        inc p0+1
        inc vp
        bne svx_c
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne svx_c
        jsr vnext
svx_c   lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        jmp svx_l
svx_x   rts

; 5d / 5e: the segment is the first argument (zv_far takes the second)
zv_seg1 lda ha
        sta ha+2
        lda ha+1
        sta ha+3
        rts

; va = the far block ha+2:ha+3 (segment) * 16 + A
zv_far  sta t0
        lda ha+2
        asl
        sta va0
        lda ha+3
        rol
        sta va1
        lda #0
        rol
        sta va2
        ldx #3
sf_l    asl va0
        rol va1
        rol va2
        dex
        bne sf_l
        clc
        lda va0
        adc t0
        sta va0
        bcc *+8
        inc va1
        bne *+4
        inc va2
        rts

; ---------------------------------------------- the OS in / out
o_svin  SVVA V_OSSN             ; (at the start: the loader's copy)
        SVP0 $c000, $280
        lda #0
        sta zv_dir
        jmp zv_vx

zv_osin sei
        lda #0
        sta NMIEN
        sta IRQEN
        sta AUDC1
        sta zv_dir              ; the game's -> V_SIOSV
        SVVA V_SIOSV
        SVP0 $0000, $80
        jsr zv_vx
        SVVA V_SIOSV+$80
        SVP0 $0200, $200
        jsr zv_vx
        SVVA V_SIOSV+$280
        SVP0 SECBUF, $80
        jsr zv_vx
        lda #$80                ; the OS's in
        sta zv_dir
        SVVA V_OSSN
        SVP0 $0000, $80
        jsr zv_vx
        SVVA V_OSSN+$80
        SVP0 $0200, $200
        jsr zv_vx
        lda #0
        sta $022f               ; SDMCTL: (no ANTIC screen)
        sta $02c8               ; COLOR4
        sta SOUNDR              ; quiet I/O
        lda #1
        sta CRITIC
        lda PORTB
        ora #1                  ; OS ROM on
        sta PORTB
        lda #$40
        sta NMIEN
        cli
        rts

zv_osout
        sei
        lda #0
        sta NMIEN
        lda PORTB
        and #$fe
        sta PORTB
        lda #$80
        sta zv_dir
        SVVA V_SIOSV
        SVP0 $0000, $80
        jsr zv_vx
        SVVA V_SIOSV+$80
        SVP0 $0200, $200
        jsr zv_vx
        SVVA V_SIOSV+$280
        SVP0 SECBUF, $80
        jsr zv_vx
        lda #0
        sta IRQEN
        sta AUDCTL
        sta DMACTL
        sta COLBK
        lda #3
        sta SKCTL
        lda #$40
        sta NMIEN
        cli
        rts

; ---------------------------------------------- one sector
; A = 'R' / 'W', sector zv_sec, SECBUF -> C = 1 on an error
zv_sio  sta DCOMND
        ldx #$40
        cmp #'R'
        beq *+4
        ldx #$80
        stx DSTATS
        lda #$31
        sta DDEVIC
        lda #1
        sta DUNIT
        lda #<SECBUF
        sta DBUFLO
        lda #>SECBUF
        sta DBUFLO+1
        lda #7
        sta DTIMLO
        lda #128
        sta DBYTLO
        lda #0
        sta DBYTLO+1
        lda zv_sec
        sta DAUX1
        lda zv_sec+1
        sta DAUX1+1
        jsr SIOV
        lda DSTATS
        cmp #2                  ; (1: done)
        rts

; n = zv_n sectors from zv_sec <-> VRAM va (cnt0:cnt1 bytes), A = 'R'/'W'
; -> C = 1 on an error (OS in)
zv_secs sta zv_i
sk_l    lda cnt0
        ora cnt1
        bne sk_1
        clc
        rts
sk_1    lda va0                 ; (zv_vx moves va on: keep it)
        pha
        lda va1
        pha
        lda va2
        pha
        lda cnt0                ; this sector: min(cnt, 128) bytes
        sec
        sbc #128
        tax
        lda cnt1
        sbc #0
        bcs sk_big
        lda cnt0                ; (the last one)
        ldx #0
        stx cnt0
        stx cnt1
        jmp sk_n
sk_big  sta cnt1
        stx cnt0
        lda #128
sk_n    sta zv_n
        lda zv_i
        cmp #'R'
        beq sk_r
        jsr sk_cp               ; write: VRAM -> SECBUF, then the sector
        lda #'W'
        jsr zv_sio
        bcs sk_e
        bcc sk_nx
sk_r    lda #'R'
        jsr zv_sio
        bcs sk_e
        jsr sk_cp
sk_nx   pla                     ; va += 128
        sta va2
        pla
        sta va1
        pla
        clc
        adc #128
        sta va0
        bcc *+8
        inc va1
        bne *+4
        inc va2
        inc zv_sec
        bne sk_l
        inc zv_sec+1
        bne sk_l
sk_e    pla
        pla
        pla
        sec
        rts
; zv_n bytes SECBUF <-> VRAM va (keeps cnt)
sk_cp   lda cnt0
        pha
        lda cnt1
        pha
        lda #<SECBUF
        sta p0
        lda #>SECBUF
        sta p0+1
        lda zv_n
        sta cnt0
        lda #0
        sta cnt1
        ldx #0                  ; read: SECBUF -> VRAM
        lda zv_i
        cmp #'R'
        beq *+4
        ldx #$80                ; write: VRAM -> SECBUF
        stx zv_dir
        jsr zv_vx
        pla
        sta cnt1
        pla
        sta cnt0
        rts

; the directory <-> the disk (OS in), A = 'R' / 'W' -> C = 1 on an error
zv_dirio
        pha
        lda #1
        sta zv_sec
        lda #0
        sta zv_sec+1
        SVVA V_SVDIR
        lda #<(SVNMAX*16)
        sta cnt0
        lda #>(SVNMAX*16)
        sta cnt1
        pla
        jmp zv_secs

; ---------------------------------------------- names
; the name at ha:ha+1 -> zv_nm (upper case, 8 letters at most, up to '.');
; C = 1: a path (':' or '\' in it: the PC's own files, none here)
zv_name ldy #0
sp_l    lda (ha),y
        beq sp_e
        cmp #':'
        beq sp_p
        cmp #'\'
        beq sp_p
        iny
        bne sp_l
sp_p    lda #0                  ; invalid names must never reuse the previous slot
        sta zv_nm
        sec
        rts
sp_e    ldy #0
sn_l    lda (ha),y
        beq sn_e
        cmp #'.'
        beq sn_e
        cmp #'a'
        bcc *+8
        cmp #'z'+1
        bcs *+4
        and #$df
        sta zv_nm,y
        iny
        cpy #8
        bne sn_l
sn_e    cpy #0                  ; an empty name terminates the save list
        beq sp_p
        lda #0
sn_z    sta zv_nm,y
        iny
        cpy #9
        bcc sn_z
        clc
        rts

; the directory's bank in the window
zv_dbank
        lda #(V_SVDIR >> 12)
        jmp vsel

; entry k (A) -> p1 (in the window)
zv_ent  sta zv_k
        lda #0
        sta p1+1
        lda zv_k
        ldx #4
se_l    asl
        rol p1+1
        dex
        bne se_l
        clc
        adc #<SVDIR_W
        sta p1
        lda p1+1
        adc #>SVDIR_W
        sta p1+1
        rts

; slot of zv_nm -> A (C = 0), or C = 1: none (A = a free slot, or $ff)
zv_find jsr zv_dbank
        lda #$ff
        sta zv_n                ; first free slot
        lda #0
sfd_l   pha
        jsr zv_ent
        ldy #14
        lda (p1),y
        beq sfd_fr
        ldy #8
sfd_c   lda (p1),y
        cmp zv_nm,y
        bne sfd_n
        dey
        bpl sfd_c
        pla
        clc
        rts
sfd_fr  lda zv_n
        bpl sfd_n
        lda zv_k
        sta zv_n
sfd_n   pla
        clc
        adc #1
        cmp #SVNMAX
        bcc sfd_l
        lda zv_n
        sec
        rts

; slot k's first sector -> zv_sec
zv_slot lda #0
        sta zv_sec+1
        lda zv_k
        ldx #4                  ; * 16
ssl_l   asl
        rol zv_sec+1
        dex
        bne ssl_l
        clc
        adc #SVDATA
        sta zv_sec
        bcc *+5
        inc zv_sec+1
        rts

; ---------------------------------------------- hosts
; 5b(): the saves -> G*[1362] (14 bytes each: name, location, date;
; name 0 ends) -> count
o_5b    lda G_BASE+$1362
        ora G_BASE+$1363
        bne o5b_1
        lda #<(SVNMAX*14+1)
        sta ha
        lda #>(SVNMAX*14+1)
        sta ha+1
        jsr o_a3
        lda hret
        sta G_BASE+$1362
        lda hret+1
        sta G_BASE+$1363
o5b_1   lda G_BASE+$1362
        sta p2
        lda G_BASE+$1363
        sta p2+1
        lda #0
        sta hret
        sta hret+1
        jsr zv_osin
        lda #'R'
        jsr zv_dirio
        php
        jsr zv_osout
        plp
        bcs o5b_x
        jsr zv_dbank
        lda #0
o5b_l   pha
        jsr zv_ent
        ldy #14
        lda (p1),y
        beq o5b_n
        ldy #13                 ; name, location, date
o5b_c   lda (p1),y
        sta (p2),y
        dey
        bpl o5b_c
        clc
        lda p2
        adc #14
        sta p2
        bcc *+4
        inc p2+1
        inc hret
o5b_n   pla
        clc
        adc #1
        cmp #SVNMAX
        bcc o5b_l
o5b_x   ldy #0
        tya
        sta (p2),y
        rts

; 62(dst, name, ext): the file name for name -> dst (no extension here)
o_62    lda ha
        sta p2
        sta hret
        lda ha+1
        sta p2+1
        sta hret+1
        lda ha+2
        sta ha
        lda ha+3
        sta ha+1
        jsr zv_name
        ldy #8
o62_l   lda zv_nm,y
        sta (p2),y
        dey
        bpl o62_l
        rts
; ff(name): upper case; 0 = a usable name
o_ff    jsr zv_name
        bcc off_ok
        lda #1
        sta hret
        lda #0
        sta hret+1
        rts
off_ok  ldy #8
off_l   lda zv_nm,y
        sta (ha),y
        dey
        bpl off_l
        lda #0
        sta hret
        sta hret+1
        rts

; 61(name): 1 if there is such a save
o_61    jsr zv_name
        bcs o61_0
        jsr zv_osin
        lda #'R'
        jsr zv_dirio
        php
        jsr zv_osout
        lda #0
        sta hret+1
        plp
        bcs o61_0
        jsr zv_find
        lda #0
        rol
        eor #1
        sta hret
        rts
o61_0   lda #0
        sta hret
        sta hret+1
        rts

; 60(name): delete -> 0, or 1 (not there, disk error)
o_60    lda #1
        sta hret
        lda #0
        sta hret+1
        jsr zv_name
        bcc *+3
        rts
        jsr zv_osin
        lda #'R'
        jsr zv_dirio
        bcs o60_x
        jsr zv_find
        bcs o60_x
        jsr zv_ent
        ldy #14
        lda #0
        sta (p1),y
        lda #'W'
        jsr zv_dirio
        bcs o60_x
        lda #0
        sta hret
o60_x   jmp zv_osout

; e9(name, seg, 0, 0, n): the save in the far block -> its slot -> n
o_e9    lda #0
        sta hret
        sta hret+1
        jsr zv_far0             ; (others' files: none here)
        bcs oe9_r
        jsr zv_osin
        lda #'R'
        jsr zv_dirio
        bcs oe9_x
        jsr zv_find
        bcc oe9_1
        cmp #$ff
        beq oe9_x               ; (the disk is full)
oe9_1   sta zv_k
        jsr zv_slot
        lda #0
        jsr zv_far
        lda ha+8
        sta cnt0
        lda ha+9
        sta cnt1
        lda #'W'
        jsr zv_secs
        bcs oe9_x
        lda #10                 ; the location: header +10
        jsr zv_far
        jsr vseek
        lda (vp),y
        pha
        jsr zv_dbank
        lda zv_k
        jsr zv_ent
        pla
        ldy #9
        sta (p1),y
        lda #0                  ; date: none
        ldy #13
oe9_d   sta (p1),y
        dey
        cpy #9
        bne oe9_d
        ldy #14
        lda #1
        sta (p1),y
        ldy #8
oe9_n   lda zv_nm,y
        sta (p1),y
        dey
        bpl oe9_n
        lda #'W'
        jsr zv_dirio
        bcs oe9_x
        lda ha+8
        sta hret
        lda ha+9
        sta hret+1
oe9_x   jmp zv_osout
oe9_r   rts

; a save's name and far block (offset ha+4 = 0) -> zv_nm; C = 1 if not
zv_far0 lda ha+4
        ora ha+5
        beq *+4
        sec
        rts
        jmp zv_name

; 63(name, seg, off, pos, pos, n): a save -> the far block -> n read
o_63    lda #0
        sta hret
        sta hret+1
        jsr zv_far0
        bcs oe9_r
        jsr zv_osin
        lda #'R'
        jsr zv_dirio
        bcs o63_x
        jsr zv_find
        bcs o63_x
        sta zv_k
        jsr zv_slot
        lda #0
        jsr zv_far
        lda ha+10
        sta cnt0
        lda ha+11
        sta cnt1
        lda #'R'
        jsr zv_secs
        bcs o63_x
        lda ha+10
        sta hret
        lda ha+11
        sta hret+1
o63_x   jmp zv_osout

; 5d(seg): the save -> the far block
o_5d    jsr zv_seg1
        lda #16
        jsr zv_far
        lda #0
        sta zv_sum
        sta zv_sum+1
        lda G_BASE+$1322
        sta cnt0
        lda G_BASE+$1323
        sta cnt1
        jsr zv_vxg              ; G+32 .. -> the block, its sum
        ldx #15
        lda #0
o5d_z   sta zv_hd,x
        dex
        bpl o5d_z
        lda #'K'
        sta zv_hd
        lda #'X'
        sta zv_hd+1
        lda #1
        sta zv_hd+2
        lda G_BASE+$1322
        sta zv_hd+6
        lda G_BASE+$1323
        sta zv_hd+7
        lda zv_sum
        sta zv_hd+8
        lda zv_sum+1
        sta zv_hd+9
        lda G_BASE+$136a
        sta zv_hd+10
        lda #0
        jsr zv_far
        lda #<zv_hd
        sta p0
        lda #>zv_hd
        sta p0+1
        lda #16
        sta cnt0
        lda #0
        sta cnt1
        sta zv_dir
        jmp zv_vx
; G+32.. -> the far block +16 (cnt bytes), then the sum of what is there
zv_vxg  lda #0
        sta zv_dir
        lda #<(G_BASE+$32)
        sta p0
        lda #>(G_BASE+$32)
        sta p0+1
        lda cnt0
        pha
        lda cnt1
        pha
        lda #16
        jsr zv_far
        jsr zv_vx
        pla
        sta cnt1
        pla
        sta cnt0
        lda #16
        jsr zv_far
        lda #$40
        sta zv_dir
        jmp zv_vx

; 5e(seg): the far block -> the save; 0, or an error (as the PC: 5 not a
; save, 4 another version, 3 sum, 2 size)
o_5e    jsr zv_seg1
        lda #0
        jsr zv_far
        lda #<zv_hd
        sta p0
        lda #>zv_hd
        sta p0+1
        lda #16
        sta cnt0
        lda #0
        sta cnt1
        sta hret+1
        lda #$80
        sta zv_dir
        jsr zv_vx
        ldx #5
        lda zv_hd
        cmp #'K'
        bne o5e_e
        lda zv_hd+1
        cmp #'X'
        bne o5e_e
        dex
        lda zv_hd+2
        cmp #1
        bne o5e_e
        ldx #2
        lda zv_hd+6
        cmp G_BASE+$1322
        bne o5e_e
        lda zv_hd+7
        cmp G_BASE+$1323
        bne o5e_e
        lda #0                  ; the sum
        sta zv_sum
        sta zv_sum+1
        lda #$40
        sta zv_dir
        lda zv_hd+6
        sta cnt0
        lda zv_hd+7
        sta cnt1
        lda #16
        jsr zv_far
        jsr zv_vx
        ldx #3
        lda zv_sum
        cmp zv_hd+8
        bne o5e_e
        lda zv_sum+1
        cmp zv_hd+9
        bne o5e_e
        lda #$80                ; the block -> G+32
        sta zv_dir
        lda #<(G_BASE+$32)
        sta p0
        lda #>(G_BASE+$32)
        sta p0+1
        lda zv_hd+6
        sta cnt0
        lda zv_hd+7
        sta cnt1
        lda #16
        jsr zv_far
        jsr zv_vx
        ldx #0
o5e_e   stx hret
        rts
