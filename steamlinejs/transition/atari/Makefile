MADS ?= mads
TARGET := bin/transition.xex

.PHONY: all clean test title-assets

all: $(TARGET)

MUSIC := ../../../makeatarimusic
FREE := 4a00-4fff,5a00-5fff,6a00-6fff,8a60-8fff,9b00-9fff

../music/romek.asm: ../music/romek.py
	python3 $(MUSIC)/tools/amusic.py build $< --regions $(FREE)

$(TARGET): main.asm levels.inc assets/romek-title.2bpp ../music/romek.asm $(MUSIC)/player/player.asm | bin
	$(MADS) main.asm -o:$(TARGET)

title-assets:
	python3 tools/make_title.py

bin:
	mkdir -p bin

test: $(TARGET)
	@test -s $(TARGET)
	@printf 'Built %s (%s bytes)\n' "$(TARGET)" "$$(wc -c < $(TARGET))"

clean:
	rm -f $(TARGET) bin/transition.lab
