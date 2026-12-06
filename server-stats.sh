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

get_memory_usage() {
    if [[ ! -r /proc/meminfo ]]; then
        echo "Error: Memory statistics are only available on Linux systems." >&2
        return 1
    fi

    local total_memory
    local free_memory
    local available_memory
    local used_memory
    local memory_usage

    total_memory=$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo)
    free_memory=$(awk '/^MemFree:/ { print $2 }' /proc/meminfo)
    available_memory=$(awk '/^MemAvailable:/ { print $2 }' /proc/meminfo)

    if [[ -z "$total_memory" || -z "$free_memory" || -z "$available_memory" ]] || (( total_memory <= 0 )); then
        echo "Error: Unable to read memory statistics." >&2
        return 1
    fi

    used_memory=$((total_memory - available_memory))

    memory_usage=$(awk -v total="$total_memory" -v used="$used_memory" \
        'BEGIN { printf "%.2f", used / total * 100 }')

    printf "Total Memory: %s MB\n" "$((total_memory / 1024))"
    printf "Used Memory: %s MB\n" "$((used_memory / 1024))"
    printf "Free Memory: %s MB\n" "$((free_memory / 1024))"
    printf "Available Memory: %s MB\n" "$((available_memory / 1024))"
    printf "Memory Usage: %s%%\n" "$memory_usage"
}

get_disk_usage() {
    if ! command -v df >/dev/null 2>&1; then
        echo "Error: The df command is required to read disk statistics." >&2
        return 1
    fi

    if [[ "$(uname -s)" != "Linux" ]]; then
        echo "Error: Disk statistics are only supported on Linux systems." >&2
        return 1
    fi

    local disk_stats
    local total_disk
    local used_disk
    local free_disk
    local disk_usage

    if ! disk_stats=$(df -kP / 2>/dev/null | awk 'NR == 2 { print $2, $3, $4, $5 }'); then
        echo "Error: Unable to read disk statistics." >&2
        return 1
    fi

    read -r total_disk used_disk free_disk disk_usage <<< "$disk_stats"

    if [[ -z "$total_disk" || -z "$used_disk" || -z "$free_disk" || -z "$disk_usage" ]]; then
        echo "Error: Unable to parse disk statistics." >&2
        return 1
    fi

    total_disk=$(awk -v value="$total_disk" 'BEGIN { printf "%.2f", value / 1048576 }')
    used_disk=$(awk -v value="$used_disk" 'BEGIN { printf "%.2f", value / 1048576 }')
    free_disk=$(awk -v value="$free_disk" 'BEGIN { printf "%.2f", value / 1048576 }')

    printf "Total Disk Space: %s GB\n" "$total_disk"
    printf "Used Disk Space: %s GB\n" "$used_disk"
    printf "Free Disk Space: %s GB\n" "$free_disk"
    printf "Disk Usage: %s\n" "$disk_usage"
}

get_top_cpu_processes() {
    if ! command -v ps >/dev/null 2>&1; then
        echo "Error: The ps command is required to read process statistics." >&2
        return 1
    fi

    if [[ "$(uname -s)" != "Linux" ]]; then
        echo "Error: Process statistics are only supported on Linux systems." >&2
        return 1
    fi

    local processes

    if ! processes=$(ps -eo pid,user,%cpu,comm --sort=-%cpu | awk 'NR == 1 || NR <= 6'); then
        echo "Error: Unable to read process statistics." >&2
        return 1
    fi

    if [[ -z "$processes" ]]; then
        echo "Error: No process statistics available." >&2
        return 1
    fi

    echo "Top 5 Processes by CPU Usage:"
    printf "%s\n" "$processes"
}

get_top_memory_processes() {
    if ! command -v ps >/dev/null 2>&1; then
        echo "Error: The ps command is required to read process statistics." >&2
        return 1
    fi

    if [[ "$(uname -s)" != "Linux" ]]; then
        echo "Error: Process statistics are only supported on Linux systems." >&2
        return 1
    fi

    local processes

    if ! processes=$(ps -eo pid,user,%mem,comm --sort=-%mem | awk 'NR <= 6'); then
        echo "Error: Unable to read process statistics." >&2
        return 1
    fi

    if [[ -z "$processes" ]]; then
        echo "Error: No process statistics available." >&2
        return 1
    fi

    echo "Top 5 Processes by Memory Usage:"
    printf "%s\n" "$processes"
}

get_os_version() {
    if [[ ! -r /etc/os-release ]]; then
        echo "Error: OS version information is only available on Linux systems." >&2
        return 1
    fi

    local os_name
    local os_version

    os_name=$(awk -F= '$1 == "PRETTY_NAME" { sub(/^"/, "", $2); sub(/"$/, "", $2); print $2; exit }' /etc/os-release)

    if [[ -z "$os_name" ]]; then
        os_name=$(awk -F= '$1 == "NAME" { sub(/^"/, "", $2); sub(/"$/, "", $2); print $2; exit }' /etc/os-release)
        os_version=$(awk -F= '$1 == "VERSION" { sub(/^"/, "", $2); sub(/"$/, "", $2); print $2; exit }' /etc/os-release)

        if [[ -z "$os_name" ]]; then
            echo "Error: Unable to read OS version information." >&2
            return 1
        fi

        if [[ -n "$os_version" ]]; then
            os_name="$os_name $os_version"
        fi
    fi

    printf "OS Version: %s\n" "$os_name"
}

get_uptime() {
    if [[ ! -r /proc/uptime ]]; then
        echo "Error: Uptime information is only available on Linux systems." >&2
        return 1
    fi

    local uptime_seconds
    local days
    local hours
    local minutes
    local seconds

    read -r uptime_seconds _ < /proc/uptime

    if [[ ! "$uptime_seconds" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        echo "Error: Unable to read uptime information." >&2
        return 1
    fi

    uptime_seconds=${uptime_seconds%%.*}

    days=$((uptime_seconds / 86400))
    hours=$(((uptime_seconds % 86400) / 3600))
    minutes=$(((uptime_seconds % 3600) / 60))
    seconds=$((uptime_seconds % 60))

    printf "Uptime: %d days, %02d hours, %02d minutes, %02d seconds\n" \
        "$days" "$hours" "$minutes" "$seconds"
}

get_load_average() {
    if [[ ! -r /proc/loadavg ]]; then
        echo "Error: Load average information is only available on Linux systems." >&2
        return 1
    fi

    local load_1
    local load_5
    local load_15

    read -r load_1 load_5 load_15 _ < /proc/loadavg

    if [[ ! "$load_1" =~ ^[0-9]+([.][0-9]+)?$ ]] ||
        [[ ! "$load_5" =~ ^[0-9]+([.][0-9]+)?$ ]] ||
        [[ ! "$load_15" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        echo "Error: Unable to read load average information." >&2
        return 1
    fi

    printf "Load Average: 1 min: %s, 5 min: %s, 15 min: %s\n" \
        "$load_1" "$load_5" "$load_15"
}

get_logged_in_users() {
    if ! command -v who >/dev/null 2>&1; then
        echo "Error: The who command is required to read logged-in users." >&2
        return 1
    fi

    local logged_in_users

    if ! logged_in_users=$(who 2>/dev/null); then
        echo "Error: Unable to read logged-in users." >&2
        return 1
    fi

    echo "Logged-in Users:"

    if [[ -z "$logged_in_users" ]]; then
        echo "No users are currently logged in."
        return 0
    fi

    printf "%s\n" "$logged_in_users"
}

get_failed_login_attempts() {
    if ! command -v lastb >/dev/null 2>&1; then
        echo "Error: The lastb command is required to read failed login attempts." >&2
        return 1
    fi

    if [[ ! -r /var/log/btmp ]]; then
        echo "Error: Failed login records are unavailable or inaccessible." >&2
        return 1
    fi

    local failed_logins

    if ! failed_logins=$(lastb 2>/dev/null); then
        echo "Error: Unable to read failed login attempts." >&2
        return 1
    fi

    echo "Failed Login Attempts:"

    if [[ -z "$failed_logins" ]]; then
        echo "No failed login attempts found."
        return 0
    fi

    printf "%s\n" "$failed_logins"
}

main() {
    local status=0

    echo "Server Performance Stats"
    echo

    get_cpu_usage || status=1
    echo
    get_memory_usage || status=1
    echo
    get_disk_usage || status=1
    echo
    get_top_cpu_processes || status=1
    echo
    get_top_memory_processes || status=1
    echo
    get_os_version || status=1
    echo
    get_uptime || status=1
    echo
    get_load_average || status=1
    echo
    get_logged_in_users || status=1
    echo
    get_failed_login_attempts || status=1

    return "$status"
}

main "$@"
