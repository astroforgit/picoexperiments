"""Use the same inputs and cycle measurements as the 64 KB cartridge."""
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
exec("until('MENULOOP')"+Path('../standard/bench.py').read_text().split("\nuntil('MENULOOP')",1)[1])
