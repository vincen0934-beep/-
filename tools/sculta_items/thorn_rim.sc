_rim = torus(0.42, 0.06, segs=32, rings=10)
_spikes = [cone(0.05, 0.0, 0.22, segs=6) | rot(0, 90, 0) | move(0.46, 0, 0) | rot(0, 0, i * 30) for i in range(12)]
thorn_rim = _rim | add(union(_spikes)) | mat("black_iron", color=(0.2, 0.19, 0.18), metallic=0.85, roughness=0.45)
