#!/bin/bash
# From the laptop: copies the project to the Windows PC, compiles it there with Igor and runs the self-test in its desktop session.
#     bash tools/windows/on_windowspc.sh [folder for the log and pictures]
WORK="${GM_WIN_WORK:-C:\\gmwork}"; WORK_FWD="${WORK//\\//}"   # work folder on the Windows PC (C:\gmwork unless GM_WIN_WORK is set)
cd "$(dirname "$0")/../.." || exit 1
OUT="$(realpath -m "${1:-_work/windows}")"; mkdir -p "$OUT"; SRC="${2:-source}"   # SRC: another folder that holds GMAppAttest_gml
W="$WORK\\aa"
ssh windowspc "(if exist $W\\GMAppAttest rmdir /s /q $W\\GMAppAttest) & mkdir $W\\GMAppAttest" >/dev/null 2>&1
tar cf - --exclude=out --exclude="*.zip" --transform "s,^GMAppAttest_gml,source/GMAppAttest_gml," tools/windows -C "$SRC" GMAppAttest_gml | ssh windowspc "cd /d $W\\GMAppAttest && tar xmf -"
ssh windowspc "powershell -NoProfile -ExecutionPolicy Bypass -File $W\\GMAppAttest\\tools\\windows\\aa_task.ps1 -Root $W\\GMAppAttest -Work $W\\work" | tee "$OUT/windows.txt" | grep -vE "^PASS" | head -60
scp -q "windowspc:$WORK_FWD/aa/work/out/gmappattest_autotest_*" "$OUT/" 2>/dev/null
ls "$OUT"
