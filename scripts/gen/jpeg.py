# Writes the generated half of src/image/jpeg_asm.x, which is everything below its heading "(generated)":
#   python3 scripts/gen/jpeg.py
import os, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
target = os.path.join(here, '../../src/image/jpeg_asm.x')
parts = [subprocess.run([sys.executable, os.path.join(here, f'jpeg_{part}.py')], check=True, capture_output=True, text=True).stdout
         for part in ('huff', 'prog', 'idct')]
head, mark, rest = open(target, encoding='utf-8').read().partition('IDCT (generated)\n')
assert mark, 'src/image/jpeg_asm.x has no heading "IDCT (generated)"'
line = rest.split('\n', 1)[0]
with open(target, 'w', encoding='utf-8') as f:
    f.write(head + mark + line + '\n\n' + ''.join(parts))
