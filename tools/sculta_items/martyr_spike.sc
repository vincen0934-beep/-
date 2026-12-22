_shaft = cyl(0.07, 1.0, segs=8, axis=y)
_tip = cone(0.07, 0.0, 0.25, segs=8) | rot(90, 0, 0) | move(0, -0.62, 0)
_head = cyl(0.16, 0.06, segs=10, axis=y, at=(0, 0.52, 0))
martyr_spike = _shaft | add(_tip) | add(_head) | mat("rust_iron", color=(0.32, 0.2, 0.14), metallic=0.6, roughness=0.75)
