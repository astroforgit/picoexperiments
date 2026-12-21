; Physical distance still drives the road at full speed. Two 2048-unit
; projections make one route section. Keep 64 fuel charges and event slots.
routepos lda dist+1
        :3 lsr
        sta routelow
        lda dist+2
        :5 asl
        ora routelow
        and #127
        rts
routelow dta 0
routeindex jsr routepos
        lsr
        rts
; When tucked behind a rival ease off by one mph per update.
followgas lda speed
        cmp following
        beq heldspeed
        bcc freegas
        dec speed
heldspeed jmp steer
freegas jmp throttle
; Only close the gap if the lane is open. Lifting or braking can
; increase the distance to the truck ahead.
relative lda following
        beq usualpace
        cmp speed
        bcc closed
        beq closed
        lsr
        sta prev
        lda stepdist
        sec
        sbc prev
        bcs closed
        jmp losing
closed  jmp sound
usualpace lda stepdist
        sec
        sbc pace
        jmp relgain
