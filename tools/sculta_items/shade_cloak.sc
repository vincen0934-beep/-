_c = extrude2d([(-0.5, -0.45), (0.5, -0.45), (0.42, 0.2), (0.22, 0.42), (0.0, 0.48), (-0.22, 0.42), (-0.42, 0.2)], 0.0, 0.08) | subsurf(levels=1) | deform("twist", angle=10, axis=y)
_fold = box(0.9, 0.12, 0.07, at=(0, -0.1, 0.09)) | subsurf(levels=1)
shade_cloak = _c | add(_fold) | mat("shade", color=(0.1, 0.07, 0.14), roughness=0.85)
clasp = sphere(0.05, segs=10, at=(0, 0.38, 0.1)) | mat("clasp", color=(0.6, 0.6, 0.65), metallic=0.9, roughness=0.3)
