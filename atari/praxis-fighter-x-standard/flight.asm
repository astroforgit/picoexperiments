; Three consecutive poses per fighter. Selection is independent of game state.
hull_index dta 0
hull_pose_lo dta <ship0,<ship3,<ship5,<lance_left,<lance_centre,<lance_right,<manta_left,<manta_centre,<manta_right
hull_pose_hi dta >ship0,>ship3,>ship5,>lance_left,>lance_centre,>lance_right,>manta_left,>manta_centre,>manta_right
cockpit_colour dta $ac,0,0,$0e,0,0,$ea
body_colour dta $98,0,0,$38,0,0,$a6
random_hull
 lda $d20a              ; POKEY RANDOM; reject the unused fourth result.
 and #3
 cmp #3
 beq random_hull
 tax
 lda hull_choices,x
 sta hull_index
 rts
hull_choices dta 0,3,6
