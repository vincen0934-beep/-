_beads = [sphere(0.05, segs=10, rings=6, at=(0.34 * cos(2 * pi * i / 18), 0.1 + 0.4 * sin(2 * pi * i / 18), 0)) for i in range(18)]
_cord = torus(0.0001 + 0.36, 0.012, segs=36, rings=6) | scale(0.95, 1.12, 1) | move(0, 0.1, 0)
_cross = box(0.06, 0.4, 0.04, at=(0, -0.55, 0)) | add(box(0.24, 0.06, 0.04, at=(0, -0.48, 0)))
rosary = union(_beads) | add(_cord) | mat("bone", color=(0.78, 0.72, 0.6), roughness=0.55)
cross = _cross | add(tube([(0, -0.35, 0), (0, -0.28, 0)], r=0.012)) | mat("silver", color=(0.75, 0.75, 0.78), metallic=0.9, roughness=0.3)
