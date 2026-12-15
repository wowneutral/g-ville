#!/bin/bash
cd /home/claude/g-ville
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout ${T:-600} xvfb-run -a -s "-screen 0 1600x900x24" /opt/godot/Godot_v4.4.1-stable_linux.x86_64 --rendering-driver vulkan --resolution 1280x720 -- "$@" 2>&1 | grep -v -E "ALSA|audio|^\s*at:|dummy driver|^$" | grep -v -E "status < 0|Parameter \"space\"|Parameter \"t\"" 
