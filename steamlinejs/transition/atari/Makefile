MADS ?= mads
TARGET := bin/transition.xex

.PHONY: all clean test title-assets

all: $(TARGET)

MUSIC := ../../../makeatarimusic
FREE := 4a00-4e7f,8a60-8fff,9b00-9fff
ART := $(wildcard art/*.png)

../music/romek.asm: ../music/romek.py
	python3 $(MUSIC)/tools/amusic.py build $< --regions $(FREE)

gfxdata.inc: tools/make_graphics.py art/spec.py levels.inc $(ART)
	python3 tools/make_graphics.py

$(TARGET): main.asm engine.asm gfxdata.inc assets/romek-title.2bpp ../music/romek.asm $(MUSIC)/player/player.asm | bin
	$(MADS) main.asm -o:$(TARGET) -t:bin/transition.lab

title-assets:
	python3 tools/make_title.py

bin:
	mkdir -p bin

test: $(TARGET)
	@test -s $(TARGET)
	@printf 'Built %s (%s bytes)\n' "$(TARGET)" "$$(wc -c < $(TARGET))"

clean:
	rm -f $(TARGET) bin/transition.lab
