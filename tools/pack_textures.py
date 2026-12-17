"""Pictures of the models: compressed for the graphics card, and half size for small things.

    python tools/pack_textures.py        (then let Godot import)
"""
import glob, os, re

SMALL = """alarm_clock_01 all_purpose_cleaner bleach_bottle book_encyclopedia_set_01 boombox carrot_cake croissant desk_lamp_arm_01
food_apple_01 food_avocado_01 food_lime_01 lemon long_life_food medical_box multi_cleaner_bottle plastic_crate_01 plastic_crate_02
pot_enamel_01 strawberry_chocolate_cake tea_set_01 vintage_microwave wall_clock wine_bottles_01 yellow_onion wooden_broom
korean_fire_extinguisher_01 WetFloorSign_01 vintage_crutches_01 hanging_picture_frame_02 hanging_picture_frame_03 CashRegister_01
security_camera_01 industrial_microscope street_rat rusted_hacksaw clipboard metal_toolbox handsaw_wood machete sledgehammer_01
bolt_cutters_01 fire_alarm hamburger_buns gaming_console chemistry_set trashbag caged_hanging_light industrial_wall_lamp
small_lpg_tank utility_box_01 fire_hydrant modern_ceiling_lamp_01 mounted_fluorescent_lights hanging_industrial_lamp""".split()
n = 0
for f in glob.glob("props/*.import") + glob.glob("textures/*.import") + glob.glob("cars/tex/*.import"):
    if f.endswith(".glb.import") or "sky" in f:
        continue
    s = old = open(f, encoding="utf-8").read()
    name = os.path.basename(f)
    if "compress/mode" not in s:
        continue
    s = re.sub(r"compress/mode=\d", "compress/mode=2", s)
    s = s.replace("compress/high_quality=false", "compress/high_quality=true").replace("mipmaps/generate=false", "mipmaps/generate=true")
    s = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", s)
    if f.startswith("props") and any(name.startswith(x + "_") or name.startswith(x + ".") for x in SMALL):
        s = re.sub(r"process/size_limit=\d+", "process/size_limit=512", s)
    if s != old:
        open(f, "w", encoding="utf-8", newline="\n").write(s)
        n += 1
print(n, "changed")
