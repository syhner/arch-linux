# Resolve a host's package list files (common.conf entries + local files) into `host_files`.
resolve_host_files() {
    local dir="$1"
    local host="$2"
    local host_dir="${dir}/hosts/${host}"
    local name path

    [[ -d "$host_dir" ]] || { echo "Unknown host '${host}' (no directory: ${host_dir})" >&2; return 1; }
    [[ -f "${host_dir}/common.conf" ]] || { echo "Missing ${host_dir}/common.conf" >&2; return 1; }

    host_files=()
    while IFS= read -r name; do
        path="${dir}/common/${name}"
        [[ -f "$path" ]] || { echo "Missing common list: ${path}" >&2; return 1; }
        host_files+=("$path")
    done < <(awk 'NF && $1 !~ /^#/ {print $1}' "${host_dir}/common.conf")

    for path in "${host_dir}"/*; do
        [[ -f "$path" && "${path##*/}" != "common.conf" ]] || continue
        host_files+=("$path")
    done
}
