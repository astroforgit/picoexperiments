MADS ?= mads
TARGET := bin/transition.xex

.PHONY: all clean test

all: $(TARGET)

MUSIC := ../../../makeatarimusic
FREE := 9b00-9fff,b500-bfff
ART := $(wildcard art/*.png)

../music/romek.asm: ../music/romek.py
	python3 $(MUSIC)/tools/amusic.py build $< --regions $(FREE)

gfxdata.inc: tools/make_graphics.py art/spec.py levels.inc $(ART)
	python3 tools/make_graphics.py

assets/title.bin: tools/make_screens.py tools/pal_colours.txt story.txt art/title.png art/font_big.png tiles/spec.py $(wildcard tiles/*.png)
	python3 tools/make_screens.py

$(TARGET): main.asm engine.asm screens.asm gfxdata.inc assets/title.bin ../music/romek.asm $(MUSIC)/player/player.asm | bin
	$(MADS) main.asm -o:$(TARGET) -t:bin/transition.lab

bin:
	mkdir -p bin

test: $(TARGET)
	@test -s $(TARGET)
	@printf 'Built %s (%s bytes)\n' "$(TARGET)" "$$(wc -c < $(TARGET))"

clean:
	rm -f $(TARGET) bin/transition.lab
