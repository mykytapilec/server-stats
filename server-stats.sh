#!/usr/bin/env bash

set -euo pipefail

get_cpu_usage() {
    if [[ ! -r /proc/stat ]]; then
        echo "Error: CPU statistics are only available on Linux systems." >&2
        return 1
    fi

    local cpu_line
    local idle_before
    local total_before
    local idle_after
    local total_after
    local idle_delta
    local total_delta
    local cpu_usage

    read -r cpu_line < /proc/stat
    read -r _ user nice system idle iowait irq softirq steal _ <<< "$cpu_line"

    idle_before=$((idle + iowait))
    total_before=$((user + nice + system + idle + iowait + irq + softirq + steal))

    sleep 1

    read -r cpu_line < /proc/stat
    read -r _ user nice system idle iowait irq softirq steal _ <<< "$cpu_line"

    idle_after=$((idle + iowait))
    total_after=$((user + nice + system + idle + iowait + irq + softirq + steal))

    idle_delta=$((idle_after - idle_before))
    total_delta=$((total_after - total_before))

    if (( total_delta <= 0 )); then
        echo "Error: Unable to calculate CPU usage." >&2
        return 1
    fi

    cpu_usage=$(awk -v total="$total_delta" -v idle="$idle_delta" \
        'BEGIN { printf "%.2f", (total - idle) / total * 100 }')

    printf "Total CPU Usage: %s%%\n" "$cpu_usage"
}

main() {
    echo "Server Performance Stats"
    echo
    get_cpu_usage
}

main "$@"
