#!/bin/bash
# Runs the data validator and every headless test tests/t_*.gd. One PASS / FAIL line per test, exit code 1 if anything failed.
#   tools/run_tests.sh                 everything
#   tools/run_tests.sh t_boot t_save   only these tests (the validator is skipped)
#   tools/run_tests.sh --no-validate   all Godot tests without tools/validate_data.py
#   tools/run_tests.sh --list          show which tests would run
#   tools/run_tests.sh -v              print the whole log of a failed test, not only its error lines
# Environment: GODOT (default ~/tools/godot), PYTHON (default ~/tools/venv/bin/python), TEST_TIMEOUT (seconds, default 120),
#              TEST_LOG_DIR (default /tmp/a05/run; one <test>.log per test).
# A test PASSES only if: it printed its own OK line, no "SCRIPT ERROR" was printed, it did not time out or crash.
# The OK line is the last string literal containing the word OK in the test's source (e.g. print("SAVE OK")).
cd "$(dirname "$0")/.." || exit 2
GODOT=${GODOT:-$HOME/tools/godot}
PY=${PYTHON:-$HOME/tools/venv/bin/python}
[ -x "$PY" ] || PY=python3
TMO=${TEST_TIMEOUT:-120}
LOGDIR=${TEST_LOG_DIR:-/tmp/a05/run}
NOISE='ALSA|alsa|dummy driver|audio_driver'
validate=1; verbose=0; list=0; names=()
for a in "$@"; do
	case "$a" in
		--no-validate) validate=0 ;;
		--list) list=1 ;;
		-v|--verbose) verbose=1 ;;
		-h|--help) sed -n '2,12p' "$0"; exit 0 ;;
		-*) echo "unknown option $a"; exit 2 ;;
		*) n=$(basename "$a" .gd); names+=("$n"); validate=0 ;;
	esac
done
if [ ${#names[@]} -eq 0 ]; then
	for f in tests/t_*.gd; do [ -e "$f" ] && names+=("$(basename "$f" .gd)"); done
fi
if [ $list -eq 1 ]; then
	[ $validate -eq 1 ] && echo "validate_data"
	printf '%s\n' "${names[@]}"
	exit 0
fi
mkdir -p "$LOGDIR"
pass=0; fail=0; failed=()
t_all=$(date +%s)

report() {  # status name seconds reason
	if [ "$1" = PASS ]; then
		pass=$((pass + 1)); printf 'PASS  %-18s %4ss  %s\n' "$2" "$3" "$4"
	else
		fail=$((fail + 1)); failed+=("$2"); printf 'FAIL  %-18s %4ss  %s\n' "$2" "$3" "$4"
	fi
}

if [ $validate -eq 1 ]; then
	log="$LOGDIR/validate_data.log"; t0=$(date +%s)
	"$PY" tools/validate_data.py > "$log" 2>&1; code=$?
	last=$(tail -1 "$log")
	if [ $code -eq 0 ]; then report PASS validate_data $(( $(date +%s) - t0 )) "$last"
	else
		report FAIL validate_data $(( $(date +%s) - t0 )) "$last  (log: $log)"
		if [ $verbose -eq 1 ]; then sed 's/^/      /' "$log"; else grep -E '^\s*ERROR|Traceback|Error' "$log" | head -25 | sed 's/^ */      /'; fi
	fi
fi

for name in "${names[@]}"; do
	src="tests/$name.gd"; log="$LOGDIR/$name.log"; t0=$(date +%s)
	if [ ! -f "$src" ]; then report FAIL "$name" 0 "no such test: $src"; continue; fi
	timeout -k 5 "$TMO" "$GODOT" --headless --windowed --resolution 1600x900 --path . -- --test="$name" > "$log" 2>&1; code=$?
	secs=$(( $(date +%s) - t0 ))
	# the test's own OK line: last literal with the word OK in its source, cut at the first format placeholder
	marker=$(grep -oE '"[^"]*\bOK\b[^"]*"' "$src" | grep -v -E 'NOT OK|not OK|FAIL|PARTIAL' | tail -1 | tr -d '"' | sed -E 's/%.*$//; s/[[:space:]]+$//')
	ok=0
	if [ ${#marker} -ge 4 ]; then grep -a -q -F -- "$marker" "$log" && ok=1
	else marker='<any line with the word OK>'; grep -a -q -E '(^|[^A-Za-z_])OK($|[^A-Za-z_])' "$log" && ok=1; fi
	nerr=$(grep -a -c 'SCRIPT ERROR' "$log")
	reason=""
	[ $code -eq 124 ] || [ $code -eq 137 ] && reason="timeout after ${TMO}s"
	[ -z "$reason" ] && [ $code -ge 128 ] && reason="crashed (exit code $code)"
	[ $nerr -gt 0 ] && reason="${reason:+$reason, }$nerr SCRIPT ERROR line(s)"
	[ $ok -eq 0 ] && reason="${reason:+$reason, }OK line '$marker' not printed"
	[ -z "$reason" ] && [ $code -ne 0 ] && reason="exit code $code"
	if [ -z "$reason" ]; then report PASS "$name" $secs "$(grep -a -F -- "${marker#<*}" "$log" | tail -1 | cut -c1-90)"
	else
		report FAIL "$name" $secs "$reason  (log: $log)"
		if [ $verbose -eq 1 ]; then grep -a -v -E "$NOISE" "$log" | sed 's/^/      /'
		else grep -a -v -E "$NOISE" "$log" | grep -a -E -A1 'SCRIPT ERROR|FAIL|^ERROR|ERROR:|crashed' | grep -v '^--$' | head -14 | cut -c1-200 | sed 's/^ */      /'; fi
	fi
done

total=$((pass + fail))
echo "----"
echo "SUMMARY: $pass passed, $fail failed (of $total) in $(( $(date +%s) - t_all ))s${failed:+   failed: ${failed[*]}}"
[ $fail -eq 0 ]
