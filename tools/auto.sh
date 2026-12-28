#!/usr/bin/env bash
# The game plays or measures itself, without pictures:
#   tools/auto.sh --auto --style=loud|dark --seed=3 [--log]      tools/auto.sh --lab [--do=walk,hang,fall,senses,keys]
cd "$(dirname "$0")/.."; godot --headless --audio-driver Dummy --path game --fixed-fps 60 --quit-after 40000 -- "$@" 2>&1 | grep -E "AUTO|COST|LAB|STUCK|SCRIPT|res:"
