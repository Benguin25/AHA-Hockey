#!/bin/bash
# The same as test.ps1, for Linux. Needs Godot 4.8 as "godot" on the path.
cd "$(dirname "$0")/.." || exit 1
godot --headless --import --quiet >/dev/null 2>&1
logs=.tools/test-logs; rm -rf $logs; mkdir -p $logs
jobs=()
for f in tests/test_net_play.gd tests/test_goalies.gd tests/test_puck.gd; do
	for t in $(grep -oP '^func \Ktest_\w+' $f); do jobs+=("$(basename $f):$t"); done
done
for f in tests/test_*.gd; do
	case $f in *test_case.gd|*test_net_play.gd|*test_goalies.gd|*test_puck.gd) ;; *) jobs+=("$(basename $f)");; esac
done
printf '%s\n' "${jobs[@]}" | xargs -P "$(nproc)" -I{} bash -c 'godot --headless --path . -s res://tests/run_tests.gd -- {} > "'$logs'/{}.log" 2>&1 || echo "exit code $? ERROR" >> "'$logs'/{}.log"'
bad=$(grep -lE "ERROR|FAIL" $logs/*.log)
grep -c . $logs/*.log | wc -l
if [ -n "$bad" ]; then for b in $bad; do echo "== $b"; grep -v "^Godot Engine" "$b"; done; echo "FAILED"; exit 1; fi
echo "ALL TESTS PASSED"
