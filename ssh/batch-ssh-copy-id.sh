#!/bin/bash
# curl -fsSL https://raw.githubusercontent.com/cqroot/ops-scripts/main/sshd/ssh-nopass.sh | bash -s -- -f hosts

print_version() {
    echo "ssh-nopass v0.0.1"
}

print_help() {
    echo 'Usage: ssh-nopass [-h|-?] [-f host_file]'
    echo '       -v: print version'
    echo '       -h: print this help'
}

function check_dependencies() {
    local missing=()
    local cmd

    for cmd in expect ssh-copy-id; do
        if ! command -v "${cmd}" >/dev/null 2>&1; then
            missing+=("${cmd}")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo "Error: missing required dependencies:" >&2
        for cmd in "${missing[@]}"; do
            echo "  - $cmd" >&2
        done
        echo "" >&2
        echo "Please install them before running." >&2
        return 1
    fi

    echo "Dependency check passed: expect, ssh-copy-id are available"
    return 0
}

function batch_ssh_copy_id() {
    local file="$1"

    if [[ ! -f "${file}" ]]; then
        echo "Error: file not found: ${file}" >&2
        return 1
    fi

    local line user password ip
    while IFS= read -r line || [[ -n "${line}" ]]; do
        # Skip empty lines and comment lines
        [[ -z "${line}" || "${line}" == \#* ]] && continue

        # Parse user:password@ip
        if [[ "${line}" =~ ^([^:]+):([^@]+)@(.+)$ ]]; then
            user="${BASH_REMATCH[1]}"
            password="${BASH_REMATCH[2]}"
            ip="${BASH_REMATCH[3]}"

            ssh_copy_id "${user}" "${ip}" "${password}"
        else
            echo "Warning: format mismatch, skipping: ${line}" >&2
        fi
    done <"${file}"
}

function ssh_copy_id() {
    local user=$1
    local ip=$2
    local passwd=$3

    expect <<EOF
        spawn ssh-copy-id ${user}@${ip}
        set timeout -1
        expect {
                "*yes/no"       {send "yes\r";exp_continue}
                "*password:"    {send "${passwd}\r"}
            }
        expect eof
EOF
}

function main() {
    if ! check_dependencies; then
        return 1
    fi

    while getopts "vhf:" opt; do
        case $opt in
        v)
            print_version
            exit 0
            ;;
        h)
            print_version
            echo ""
            print_help
            exit 0
            ;;
        f)
            host_file=${OPTARG}
            ;;
        \?)
            echo "invalid arg"
            exit 1
            ;;
        esac
    done

    if [[ -n ${host_file} ]]; then
        echo "host file: ${host_file}"
        batch_ssh_copy_id "${host_file}"
        return $?
    fi

    echo "invalid arg"
    return 1
}

main "$@"
