#!/bin/sh
# Runs every test in tests/, each on a fresh save. Usage: tools/run_tests.sh [path-to-godot]
godot="${1:-godot}"
failed=""
for test in tests/*.gd; do
	home=$(mktemp -d)
	echo "== $test"
	log="$home/log"
	if ! HOME="$home" timeout 900 "$godot" --headless --fixed-fps 60 --path . -s "$test" >"$log" 2>&1 || grep -q "SCRIPT ERROR\|Parse Error" "$log"; then
		grep -v "^ *at:\|ObjectDB\|resources still" "$log" | tail -30
		failed="$failed $test"
	else
		grep "errors=" "$log" | tail -1
	fi
	rm -rf "$home"
done
if [ -n "$failed" ]; then
	echo "failed:$failed"
	exit 1
fi
