; Masked pixels are zero in all transparent positions. Fall through
; exactly wid columns on each row. The dark rival keeps its ink filter.
fastpaint ldx wid
        lda coljump-1,x
        sta dispatch+1
        lda colhigh-1,x
        sta dispatch+2
fastrow ldy wid
        dey
dispatch jmp col1
col7    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col6    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col5    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col4    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col3    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col2    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        dey
col1    lda (dst),y
        and (alpha),y
        ora (src),y
        sta (dst),y
        lda src
        clc
        adc wid
        sta src
        sta alpha
        bcc noalpha
        inc src+1
        inc alpha+1
noalpha lda dst
        clc
        adc #40
        sta dst
        bcc moreink
        inc dst+1
moreink dec sprheight
        bne fastrow
        rts
coljump dta <col1,<col2,<col3,<col4,<col5,<col6,<col7
colhigh dta >col1,>col2,>col3,>col4,>col5,>col6,>col7
