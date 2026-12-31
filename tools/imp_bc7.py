"""Writes the import settings of world art so that Godot keeps it block compressed (BC7, one byte a pixel) with mipmaps.

usage: python -I tools/imp_bc7.py <file.webp|png> [...]      files that have settings already get only these two lines changed
"""
import sys, os
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
for f in sys.argv[1:]:
    p = os.path.abspath(f) + '.import'
    if os.path.exists(p):
        s = open(p).read().split('\n')
        s = ['compress/mode=2' if l.startswith('compress/mode=') else 'compress/high_quality=true' if l.startswith('compress/high_quality=') else 'mipmaps/generate=true' if l.startswith('mipmaps/generate=') else l for l in s]
        t = '\n'.join(s)
    else:
        t = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n' % os.path.relpath(os.path.abspath(f), ROOT)
    open(p, 'w').write(t)
