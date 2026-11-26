#!/usr/bin/env bash
set -euo pipefail

runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/quickshell-region-recording"
mkdir -p -m 700 "$runtime_dir"
state_file="$runtime_dir/state"
selection_file="$runtime_dir/selecting"

process_start_time() {
    [[ -r "/proc/$1/stat" ]] || return 1
    awk '{ print $22 }' "/proc/$1/stat"
}

is_recording() {
    [[ -f "$state_file" ]] || return 1
    mapfile -t state < "$state_file"
    [[ ${#state[@]} -ge 3 && ${state[0]} =~ ^[0-9]+$ ]] || return 1
    [[ $(process_start_time "${state[0]}" 2>/dev/null) == "${state[1]}" ]] || return 1
    [[ $(readlink "/proc/${state[0]}/exe" 2>/dev/null) == "$(readlink -f "$(command -v wf-recorder)")" ]]
}

save_state() {
    local temporary_state="$runtime_dir/state.$$"
    printf '%s\n' "${state[@]}" > "$temporary_state"
    mv -f "$temporary_state" "$state_file"
}

unload_owned_module() {
    local module_id="$1" sink_name="$2"
    [[ $module_id =~ ^[0-9]+$ && $module_id != 0 ]] || return 0
    local module_line
    module_line=$(pactl list short modules 2>/dev/null | awk -F '\t' -v id="$module_id" '$1 == id { print $2 " " $3; exit }')
    [[ $module_line == *"$sink_name"* ]] && pactl unload-module "$module_id" >/dev/null 2>&1 || true
}

cleanup_audio() {
    [[ ${#state[@]} -ge 8 ]] || return 0
    local sink_name="${state[4]}"
    [[ $sink_name == qs_record_* ]] || return 0
    unload_owned_module "${state[6]}" "$sink_name"
    unload_owned_module "${state[7]}" "$sink_name"
    unload_owned_module "${state[5]}" "$sink_name"
}

cleanup_stale_state() {
    if [[ -f $state_file ]] && ! is_recording; then
        cleanup_audio
        rm -f "$state_file"
    fi
}

is_selecting() {
    [[ -f "$selection_file" ]] || return 1
    local selecting_pid
    selecting_pid=$(< "$selection_file")
    [[ $selecting_pid =~ ^[0-9]+$ ]] && kill -0 "$selecting_pid" 2>/dev/null
}

case "${1:-}" in
    status)
        exec 9>"$runtime_dir/lock"
        flock 9
        if is_recording; then
            printf 'recording\t%s\t%s\t%s\t%s\t%s\n' "${state[2]}" "${state[3]:-}" \
                "$([[ ${state[6]:-0} != 0 ]] && echo 1 || echo 0)" \
                "$([[ ${state[7]:-0} != 0 ]] && echo 1 || echo 0)" "${state[10]:-0}"
        elif is_selecting; then
            printf 'selecting\n'
        else
            cleanup_stale_state
            printf 'idle\n'
        fi
        ;;
    start)
        mic_enabled="${2:-0}"
        system_enabled="${3:-0}"
        [[ $mic_enabled == 0 || $mic_enabled == 1 ]] || exit 1
        [[ $system_enabled == 0 || $system_enabled == 1 ]] || exit 1
        for tool in slurp wf-recorder flock pactl; do
            command -v "$tool" >/dev/null || { printf '%s is not installed\n' "$tool" >&2; exit 1; }
        done
        exec 9>"$runtime_dir/lock"
        flock 9
        cleanup_stale_state
        if is_recording || is_selecting; then
            printf 'A recording is already active\n' >&2
            exit 1
        fi
        printf '%s\n' "$$" > "$selection_file"
        flock -u 9
        trap 'rm -f "$selection_file"' EXIT

        # Quickshell leaves stdin as an open pipe. slurp reads rectangles from
        # non-TTY stdin before it creates its selection overlay.
        geometry=$(slurp </dev/null) || exit 2
        [[ $geometry =~ ^-?[0-9]+,-?[0-9]+\ [0-9]+x[0-9]+$ ]] || {
            printf 'Invalid screen area\n' >&2
            exit 1
        }
        video_dir="${XDG_VIDEOS_DIR:-}"
        if [[ -z $video_dir ]] && command -v xdg-user-dir >/dev/null; then
            video_dir=$(xdg-user-dir VIDEOS)
        fi
        [[ -n $video_dir && $video_dir != "$HOME" ]] || video_dir="$HOME/Videos"
        mkdir -p "$video_dir"
        output="$video_dir/Запись экрана $(date +%Y-%m-%d_%H-%M-%S)-$$.mp4"

        flock 9
        cleanup_stale_state
        if is_recording; then
            printf 'A recording was started elsewhere\n' >&2
            exit 1
        fi
        sink_name="qs_record_$$_$RANDOM"
        sink_module=$(pactl load-module module-null-sink "sink_name=$sink_name") || {
            printf 'Could not create recording audio mixer\n' >&2
            exit 1
        }
        mic_source=$(pactl get-default-source 2>/dev/null || true)
        system_source="$(pactl get-default-sink 2>/dev/null || true).monitor"
        mic_module=0
        system_module=0
        if [[ $mic_enabled == 1 ]]; then
            mic_module=$(pactl load-module module-loopback "source=$mic_source" "sink=$sink_name" "latency_msec=40") || {
                pactl unload-module "$sink_module" >/dev/null 2>&1 || true
                printf 'Could not connect the microphone\n' >&2
                exit 1
            }
        fi
        if [[ $system_enabled == 1 ]]; then
            system_module=$(pactl load-module module-loopback "source=$system_source" "sink=$sink_name" "latency_msec=40") || {
                [[ $mic_module == 0 ]] || pactl unload-module "$mic_module" >/dev/null 2>&1 || true
                pactl unload-module "$sink_module" >/dev/null 2>&1 || true
                printf 'Could not connect system audio\n' >&2
                exit 1
            }
        fi
        nohup wf-recorder -g "$geometry" -f "$output" "--audio=$sink_name.monitor" \
            </dev/null >"$runtime_dir/recorder.log" 2>&1 9>&- &
        recorder_pid=$!
        recorder_start=$(process_start_time "$recorder_pid")
        state=("$recorder_pid" "$recorder_start" "$output" "$geometry" "$sink_name" \
            "$sink_module" "$mic_module" "$system_module" "$mic_source" "$system_source" "$(date +%s)")
        save_state
        rm -f "$selection_file"
        trap - EXIT
        flock -u 9
        sleep 0.4
        if ! is_recording; then
            tail -n 3 "$runtime_dir/recorder.log" >&2
            cleanup_audio
            rm -f "$state_file" "$output"
            exit 1
        fi
        printf '%s\n' "$output"
        ;;
    stop)
        if is_recording; then
            kill -TERM "${state[0]}"
            printf '%s\n' "${state[2]}"
        else
            printf 'No active recording\n' >&2
            exit 1
        fi
        ;;
    audio)
        kind="${2:-}"
        enabled="${3:-}"
        [[ $kind == mic || $kind == system ]] || exit 1
        [[ $enabled == 0 || $enabled == 1 ]] || exit 1
        exec 9>"$runtime_dir/lock"
        flock 9
        if ! is_recording || [[ ${#state[@]} -lt 10 ]]; then
            printf 'No active recording with an audio mixer\n' >&2
            exit 1
        fi
        if [[ $kind == mic ]]; then
            module_index=6
            source="${state[8]}"
        else
            module_index=7
            source="${state[9]}"
        fi
        if [[ $enabled == 1 && ${state[$module_index]} == 0 ]]; then
            [[ -n $source && $source != .monitor ]] || {
                printf 'Audio source is unavailable\n' >&2
                exit 1
            }
            state[$module_index]=$(pactl load-module module-loopback "source=$source" \
                "sink=${state[4]}" "latency_msec=40") || {
                printf 'Could not connect audio source\n' >&2
                exit 1
            }
            save_state
        elif [[ $enabled == 0 && ${state[$module_index]} != 0 ]]; then
            unload_owned_module "${state[$module_index]}" "${state[4]}"
            state[$module_index]=0
            save_state
        fi
        printf '%s\t%s\n' "$kind" "$enabled"
        ;;
    *)
        printf 'Usage: %s {start [mic system]|stop|status|audio mic|system 0|1}\n' "$0" >&2
        exit 1
        ;;
esac
