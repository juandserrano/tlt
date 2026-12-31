#!/bin/sh
# Runs every tests/*_test.gd headless. A test fails on a non-zero exit, a FAIL line,
# a script error or a timeout. Usage, from anywhere: GODOT=path/to/godot sh tests/run_all.sh
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-godot}"
status=0
for test in tests/*_test.gd; do
	echo "== $test"
	output=$(timeout 600 "$GODOT" --headless --path . -s "res://$test" 2>&1)
	code=$?
	printf '%s\n' "$output" | grep -E '^(PASS|FAIL|--)|failure\(s\)|SCRIPT ERROR|Parse Error|^ +at: '
	if [ $code -ne 0 ] || printf '%s\n' "$output" | grep -qE '^FAIL|SCRIPT ERROR|Parse Error'; then
		echo "== FAILED: $test (exit $code)"
		status=1
	fi
done
[ $status -eq 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
exit $status
