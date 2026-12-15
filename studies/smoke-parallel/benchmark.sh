#!/usr/bin/env bash
# Study only. Never publish or change the production workflow.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
out="${1:?output directory}"
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
export LC_ALL=C
: "${BUILD_IMAGE:?}" "${DEV_IMAGE:?}"
nproc > "$out/cpus.txt"
free -b > "$out/memory.txt"
lsblk > "$out/disks.txt"
docker image inspect "$BUILD_IMAGE" "$DEV_IMAGE" > "$out/images.json"
printf 'round\tmode\tbuild_s\tdev_s\twall_s\tbuild_rc\tdev_rc\n' > "$out/times.tsv"

elapsed() { awk -v a="$1" -v b="$2" 'BEGIN {printf "%.3f", (b-a)/1e9}'; }

run_trial() {
    local round="$1" mode="$2" fail="${3:-none}"
    local dir="$out/$round-$mode-$fail" start end bpid dpid monitor brc=0 drc=0 parallel=0
    mkdir -p "$dir/build-pdfs" "$dir/dev-pdfs" "$dir/build-source" "$dir/dev-source" "$dir/tmp"
    cp -R "$root/tests/." "$dir/build-source/"
    cp -R "$root/tests/." "$dir/dev-source/"
    if [[ "$fail" != none ]]; then
        # Fail a real engine build, not the orchestration wrapper.
        printf '\\errmessage{STUDY deliberate engine failure}\\end\n' > "$dir/${fail%%-*}-source/${fail#*-}/main.tex"
    fi
    case "$mode" in P2|P3) parallel=1;; esac
    docker ps -aq | sort > "$dir/containers.before"
    for p in cpu memory io; do cat "/proc/pressure/$p" > "$dir/$p.before"; done
    stdbuf -oL vmstat -w -t 1 > "$dir/vmstat.txt" &
    monitor=$!
    start="$(date +%s%N)"
    # Run external Bash processes so wait/errexit in the parent never weakens the workers.
    worker() {
        local variant="$1" image="$2" script="$3" begin finish rc=0
        begin="$(date +%s%N)"
        STUDY_TEST_ROOT="$dir/$variant-source" STUDY_ENGINE_PARALLEL="$parallel" \
            TMPDIR="$dir/tmp" bash "$root/studies/smoke-parallel/$script" "$image" "$dir/$variant-pdfs" \
            > "$dir/$variant.log" 2>&1 || rc=$?
        finish="$(date +%s%N)"
        elapsed "$begin" "$finish" > "$dir/$variant.seconds"
        return "$rc"
    }
    worker build "$BUILD_IMAGE" smoke.sh & bpid=$!
    case "$mode" in
        P1|P3)
            worker dev "$DEV_IMAGE" devcontainer-smoke.sh & dpid=$!
            wait "$bpid" || brc=$?
            wait "$dpid" || drc=$?
            ;;
        P0|P2)
            wait "$bpid" || brc=$?
            worker dev "$DEV_IMAGE" devcontainer-smoke.sh & dpid=$!
            wait "$dpid" || drc=$?
            ;;
        *) exit 2 ;;
    esac
    end="$(date +%s%N)"
    kill "$monitor" 2>/dev/null || true
    wait "$monitor" 2>/dev/null || true
    for p in cpu memory io; do cat "/proc/pressure/$p" > "$dir/$p.after"; done
    docker ps -aq | sort > "$dir/containers.after"
    cmp "$dir/containers.before" "$dir/containers.after"
    while IFS= read -r workspace; do test ! -e "$workspace"; done < <(sed -n 's/^WORKSPACE //p' "$dir/build.log" "$dir/dev.log")
    local bs ds wall
    bs="$(cat "$dir/build.seconds")"; ds="$(cat "$dir/dev.seconds")"; wall="$(elapsed "$start" "$end")"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$round" "$mode-$fail" "$bs" "$ds" "$wall" "$brc" "$drc" | tee -a "$out/times.tsv"
    grep -E '^(MEASURE|STATUS|CACHE|Passed:)' "$dir/build.log" "$dir/dev.log" || true
    if [[ "$fail" == none ]]; then
        if (( brc || drc )); then cat "$dir/build.log" "$dir/dev.log"; return 1; fi
        for variant in build dev; do for engine in lualatex uplatex; do test -s "$dir/$variant-pdfs/$engine.pdf"; done; done
    else
        local failed="${fail%%-*}" engine="${fail#*-}" other sibling
        if [[ "$failed" == build ]]; then
            (( brc != 0 && drc == 0 )); other=dev
        else
            (( drc != 0 && brc == 0 )); other=build
        fi
        if [[ "$engine" == lualatex ]]; then sibling=uplatex; else sibling=lualatex; fi
        grep -F "STUDY deliberate engine failure" "$dir/$failed.log"
        grep -Fx "STATUS $failed-$sibling 0" "$dir/$failed.log"
        test -z "$(find "$dir/$failed-pdfs" -type f -print -quit)"
        for engine in lualatex uplatex; do test -s "$dir/$other-pdfs/$engine.pdf"; done
        echo "Expected failure detected; sibling and other variant completed; workspaces and containers removed."
    fi
    # Source copies and temporary runtime files are not evidence.
    rm -rf -- "$dir/build-source" "$dir/dev-source" "$dir/tmp"
}
# A warm-up is excluded. Every trial uses fresh workspaces/containers; image layers stay warm.
run_trial warmup P0
# Balanced order: each mode appears once in each ordinal position.
round=0
for order in 'P0 P1 P3 P2' 'P1 P2 P0 P3' 'P2 P3 P1 P0' 'P3 P0 P2 P1'; do
    round=$((round+1))
    for mode in $order; do run_trial "$round" "$mode"; done
done
for failure in build-lualatex build-uplatex dev-lualatex dev-uplatex; do
    run_trial failure P3 "$failure"
done
