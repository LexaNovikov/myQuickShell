#!/usr/bin/env bash
set -euo pipefail

wallpaper_dir() {
    if [[ -n "${1:-}" ]]; then
        case "$1" in
            '~'|'$HOME') printf '%s\n' "$HOME" ;;
            '~/'*|'$HOME/'*) printf '%s/%s\n' "$HOME" "${1#*/}" ;;
            /*) printf '%s\n' "$1" ;;
            *) return 2 ;;
        esac
        return
    fi

    if [[ -n "${QS_WALLPAPER_DIR:-}" ]]; then
        printf '%s\n' "$QS_WALLPAPER_DIR"
        return
    fi

    local pictures_dir="${HOME}/Pictures"
    if command -v xdg-user-dir >/dev/null 2>&1; then
        pictures_dir="$(xdg-user-dir PICTURES)"
    fi

    local candidate
    for candidate in \
        "$pictures_dir/wallpaper" \
        "$pictures_dir/Wallpapers" \
        "$pictures_dir/Обои"; do
        if [[ -d "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return
        fi
    done

    printf '%s\n' "$pictures_dir/wallpaper"
}

sync_greeter_wallpaper() (
    local source="$1" shared_dir="/var/lib/quickshell-greeter-wallpapers/$UID"
    [[ -d "$shared_dir" ]] || return 0

    local temporary_wallpaper
    temporary_wallpaper="$(mktemp -- "$shared_dir/.wallpaper.XXXXXX")" || return 1
    trap 'rm -f -- "$temporary_wallpaper"' EXIT
    cat -- "$source" > "$temporary_wallpaper" &&
        chmod 640 "$temporary_wallpaper" &&
        mv -fT -- "$temporary_wallpaper" "$shared_dir/wallpaper"
)

list_wallpapers() {
    find -H "$1" -maxdepth 1 -type f \
        \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
        "$2"
}

case "${1:-list}" in
    directory)
        wallpaper_dir
        ;;
    list)
        directory="$(wallpaper_dir)"
        [[ -d "$directory" ]] || exit 0
        list_wallpapers "$directory" -print | sort
        ;;
    catalog)
        directory="$(wallpaper_dir "${2:-}")" || exit 2
        if [[ ! -d "$directory" || ! -r "$directory" || ! -x "$directory" ]]; then
            [[ -z "${2:-}" ]] || exit 2
            printf '%s\0' "$directory"
            exit 0
        fi
        directory="$(realpath -e -- "$directory")"
        printf '%s\0' "$directory"
        list_wallpapers "$directory" -print0 | sort -z
        ;;
    accent)
        wallpaper="${2:-}"
        [[ -n "$wallpaper" && -f "$wallpaper" ]] || exit 2
        directory="$(wallpaper_dir "${3:-}")"
        resolved_directory="$(realpath -e -- "$directory")"
        resolved_wallpaper="$(realpath -e "$wallpaper")"
        [[ "$(dirname "$resolved_wallpaper")" == "$resolved_directory" ]] || exit 2
        command -v magick >/dev/null 2>&1 || exit 127
        magick "$resolved_wallpaper" -resize 64x64 -colors 12 -depth 8 \
            -format %c histogram:info:- \
            | sort -nr \
            | tail -n 1 \
            | sed -E 's/.*#([0-9A-Fa-f]{6}).*/#\1/'
        ;;
    set)
        wallpaper="${2:-}"
        output_name="${3:-}"
        [[ -n "$wallpaper" ]] || { printf 'Wallpaper path is empty\n' >&2; exit 2; }
        [[ -f "$wallpaper" ]] || { printf 'Wallpaper does not exist\n' >&2; exit 2; }

        directory="$(wallpaper_dir "${4:-}")"
        resolved_directory="$(realpath -e -- "$directory")"
        resolved_wallpaper="$(realpath -e "$wallpaper")"
        [[ "$(dirname "$resolved_wallpaper")" == "$resolved_directory" ]] || {
            printf 'Wallpaper is outside the configured directory\n' >&2
            exit 2
        }

        command -v awww >/dev/null 2>&1 || {
            printf 'awww is not installed\n' >&2
            exit 127
        }

        if ! awww query >/dev/null 2>&1; then
            command -v awww-daemon >/dev/null 2>&1 || {
                printf 'awww daemon is unavailable\n' >&2
                exit 1
            }
            awww-daemon --quiet >/dev/null 2>&1 &
            for _ in {1..20}; do
                awww query >/dev/null 2>&1 && break
                sleep 0.05
            done
        fi

        image_command=(img "$resolved_wallpaper" \
            --resize crop \
            --transition-type grow \
            --transition-duration 0.8 \
            --transition-fps 60)
        if [[ -n "$output_name" ]]; then
            image_command+=(--outputs "$output_name")
            for _ in {1..10}; do
                awww "${image_command[@]}" && exit 0
                sleep 0.2
            done
            exit 1
        fi
        awww "${image_command[@]}"
        if ! sync_greeter_wallpaper "$resolved_wallpaper"; then
            printf 'Could not update the wallpaper for the login screen\n' >&2
        fi
        ;;
    *)
        printf 'Usage: %s {directory|list|catalog [DIRECTORY]|accent PATH [DIRECTORY]|set PATH [OUTPUT] [DIRECTORY]}\n' "$0" >&2
        exit 2
        ;;
esac
