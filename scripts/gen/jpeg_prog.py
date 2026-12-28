# Writes the dequantization of finish_progressive_decoding in src/image/jpeg_asm.x.
import sys

out = []
def w(s=''):
    out.append(s)

w('// finish_progressive_decoding\'s dequantization of a block: 64 i16 coefficients times the quantization table')
w('// (64 i32) into 64 i32')
w('#target arm64')
w('asm jp_dequant_asm(anyptr src, anyptr qt, anyptr dst):int {')
for i in range(8):
    w(f'    i16x8 s{i} = VLD [src + {i * 16}]')
    w(f'    i32x4 l{i} = simd.VSXTLH s{i}')
    w(f'    i32x4 h{i} = simd.VSXTLH2 s{i}')
    w(f'    i32x4 q{i} = VLD [qt + {i * 32}]')
    w(f'    i32x4 p{i} = VLD [qt + {i * 32 + 16}]')
    w(f'    l{i} = VMUL l{i}, q{i}')
    w(f'    h{i} = VMUL h{i}, p{i}')
    w(f'    [dst + {i * 32}] = VST l{i}')
    w(f'    [dst + {i * 32 + 16}] = VST h{i}')
w('    RET 0')
w('}')
w()
sys.stdout.write('\n'.join(out) + '\n')
