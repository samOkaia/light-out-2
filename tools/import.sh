#!/usr/bin/env bash
# Import, one at a time. Prints only problems.
cd "$(dirname "$0")/.."; flock /tmp/lo2-import.lock godot --headless --path game --import 2>&1 | grep -E "ERROR|rror:|at: " | grep -vE "core/object|core/io/resource|still in use"
exit 0
