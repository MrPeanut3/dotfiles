# ascii/

The ASCII wallpaper converter, so the wallpaper picker (Super+W, ASCII) can make wallpapers on any install:
`asciiwall.py` bakes an image into a pack, makes random fractals (`fractal --color '#3aa0ff' [--live]`) and upgrades old live packs;
`fractals.py` is the fractal maths. `bin/hc-ascii` runs them (it looks here first).

It needs `python`, `python-pillow` and `python-numpy`, and `qt6-shadertools` for live random formulas: all in `packages.txt`,
installed by `setup.sh` / `update.sh`.

These two files are a copy: the project they come from is the ascii-wallpaper converter. To refresh them after changing the converter:
`./ascii/sync.sh <folder with asciiwall.py and fractals.py>`.
