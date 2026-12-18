# In Grimtown

godot-latency-upscaling v1.0.0 (MIT, github.com/M-Rocchinotti/godot-latency-upscaling), rebuilt here with one change:
`src/godot/bootstrap.cpp` accepts Godot 4.8 as well as 4.7 (`minor != 7 && minor != 8`). Tested on Godot 4.8 with an RTX 5060:
Reflex active; DLSS DLAA, Quality, Balanced and Performance active.

NVIDIA's runtime (Streamline 2.14.1 with the DLSS library) sits in `bin/nvidia/`, fetched on this PC under NVIDIA's licences.
It is in .gitignore and never goes to GitHub.
