#!/bin/bash
S=/tmp/claude-0/-home-claude/2ab8cafc-6f9d-5af2-b9c6-12af3aaef620/scratchpad
cd /home/claude/g-ville
i=0
for seg in "0:20.5" "20.5:41.5" "41.5:56.5" "56.5:72.6"; do
  a=${seg%%:*}; b=${seg##*:}
  if [ ! -s $S/seg$i.done ]; then
    rm -f $S/seg$i.avi
    TQ=1 TSTART=$a TSTOP=$b VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout 6800 xvfb-run -a -s "-screen 0 1600x900x24" /opt/godot/Godot_v4.4.1-stable_linux.x86_64 --rendering-driver vulkan --resolution 1024x576 --write-movie $S/seg$i.avi --fixed-fps 24 -- --trailer > $S/seg$i.log 2>&1
    echo ok > $S/seg$i.done
  fi
  i=$((i+1))
done
echo RENDER_DONE
