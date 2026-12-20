#!/usr/bin/env python3
"""What each key of the keyboard types, as JSON: {"<keycode>": ["<keysym name>", "<character>", "<character with Shift>"]}.

usage: keymap.py <layout> [variant] [options] [model]
Only the first layout: Hyprland looks shortcuts up in that one too (input:resolve_binds_by_sym off). Uses libxkbcommon, as Hyprland does,
so a layout of your own in ~/.config/xkb works.
"""
import ctypes
import json
import sys

xkb = ctypes.CDLL("libxkbcommon.so.0")
P, U32, I = ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int


class Names(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]


def fn(name, res, *args):
    f = getattr(xkb, name)
    f.restype, f.argtypes = res, args
    return f


context = fn("xkb_context_new", P, I)(0)
syms_at = fn("xkb_keymap_key_get_syms_by_level", I, P, U32, U32, U32, ctypes.POINTER(ctypes.POINTER(U32)))
sym_name = fn("xkb_keysym_get_name", I, U32, ctypes.c_char_p, ctypes.c_size_t)
sym_char = fn("xkb_keysym_to_utf32", U32, U32)
load = fn("xkb_keymap_new_from_names", P, P, ctypes.POINTER(Names), I)

given = (sys.argv[1:] + [""] * 4)[:4]
layout, variant, options, model = (a.encode() for a in given)
keymap = load(context, Names(b"evdev", model or b"pc105", layout or b"us", variant, options), 0) or load(context, Names(b"evdev", b"pc105", b"us", b"", b""), 0)
if not keymap:
    sys.exit("no keymap")


def sym(code, level):
    out = ctypes.POINTER(U32)()
    return out[0] if syms_at(keymap, code, 0, level, ctypes.byref(out)) > 0 else 0


keys = {}
for code in range(9, 256):
    s = sym(code, 0)
    if not s:
        continue
    buf = ctypes.create_string_buffer(64)
    sym_name(s, buf, 64)
    chars = [sym_char(x) if x else 0 for x in (s, sym(code, 1))]
    keys[code] = [buf.value.decode()] + [chr(c) if c > 32 and c != 127 else "" for c in chars]
print(json.dumps(keys, ensure_ascii=False))
