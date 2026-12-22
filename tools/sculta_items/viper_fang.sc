_big = revolve([(0.0, 0.0), (0.13, 0.0), (0.12, 0.3), (0.08, 0.6), (0.03, 0.85), (0.0, 0.92)], segs=16) | rot(0, 12, 0) | rot(90, 0, 0) | move(0, 0.45, 0)
_root = sphere(0.15, segs=14, at=(0, 0.47, 0)) | scale(1, 0.7, 0.8)
viper_fang = _big | add(_root) | mat("ivory", color=(0.86, 0.82, 0.68), roughness=0.4)
venom = sphere(0.07, segs=12, at=(0.1, -0.42, 0.0)) | mat("venom", color=(0.35, 0.8, 0.15), roughness=0.1, emissive=(0.1, 0.4, 0.0))
