_blade = extrude2d([(-0.06, 0.0), (0.06, 0.0), (0.045, 0.45), (0.0, 0.62), (-0.03, 0.42)], -0.012, 0.012)
_guard = box(0.24, 0.04, 0.05, at=(0, -0.01, 0))
blade = _blade | add(_guard) | mat("black_steel", color=(0.1, 0.1, 0.12), metallic=0.95, roughness=0.2)
grip = cyl(0.03, 0.26, axis=y, segs=10, at=(0, -0.16, 0)) | add(sphere(0.045, segs=10, at=(0, -0.31, 0))) | mat("leather", color=(0.2, 0.12, 0.08), roughness=0.9)
