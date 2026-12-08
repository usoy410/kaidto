#!/usr/bin/env bash
set -euo pipefail
mkdir -p build/logs
touch build/.gdignore
# First import creates texture loaders and the global script-class cache.
godot --headless --path . --editor --import > build/logs/import-bootstrap.log 2>&1
godot --headless --path . --editor --import > build/logs/import.log 2>&1
if grep -E 'SCRIPT ERROR:|ERROR:' build/logs/import.log; then
  exit 1
fi
for suite in test_mobile_presentation test_prop_occlusion_fade test_resident_animation_motion test_light_compatibility test_flashlight_touch test_handheld_flashlight test_flashlight_persistence test_barrio_lighting test_stamina_controller test_taguan_identification test_taguan_feedback test_readable_ui_font test_main_menu test_agawan_base test_tumbang_preso test_party_companions test_crayon_trees test_notification_popup test_taguan_nocturnal_base test_taya_player_vision; do
  timeout 180 godot --headless --path . --fixed-fps 60 --script "test/$suite.gd" 2>&1 | tee "build/logs/$suite.log"
  if grep -E 'SCRIPT ERROR:|ERROR:|\[FAIL\]' "build/logs/$suite.log"; then
    exit 1
  fi
done
