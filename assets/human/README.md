# People

The two players. Both models are made from works in the public domain (CC0), by the scripts next to them. The first lines of each script say where its files are and how to run it.

- `head.glb`, by `build_head.py`, comes from Blender Studio's [Human Base Meshes](https://www.blender.org/download/demo-files/): the planar head and the neck of the realistic head. The script joins them, grows the hair and bakes the paint.
- `body.glb`, by `build_body.py`, comes from the [MakeHuman community](http://www.makehumancommunity.org/): the hands of its base mesh, its skeleton and weights, and its suit `male_elegantsuit01` and shoes `shoes04`. The script fits the clothes, gives the skeleton fewer bones and bakes the paint.

`shape.py` has what both scripts share.
