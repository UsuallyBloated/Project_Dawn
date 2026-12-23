#!/bin/bash
# Checks the rooms of every building in Coldrun: a body walks to each of them
# from the street and back, and no face in them lies flush with another. Ten
# Blenders side by side, each a tenth of the town (build_coldrun.py --rooms).
# Usage, from the repository's root: tools/blender/check_rooms.sh [blender]
B="${1:-/d/Program Files (x86)/Steam/steamapps/common/Blender/blender.exe}"
N=10
T=$(mktemp -d)
for i in $(seq $N); do
	"$B" --background --factory-startup --python tools/blender/build_coldrun.py -- --rooms $i/$N > "$T/$i.txt" 2>&1 &
done
wait
grep -h "FLUSH\|^FAIL\|nobody comes\|Error\|Traceback\|more$" "$T"/*.txt
echo "$(cat "$T"/*.txt | grep -c "^ok  ") buildings good, $(cat "$T"/*.txt | grep -c "^FAIL") not"
! grep -q "^FAIL\|Error" "$T"/*.txt
