#!/usr/bin/env bash
TRIGGER="/tmp/qs-osd-trigger"
shopt -s nullglob

# Auto-detect backlight (prefers real GPU drivers over acpi_video0)
BL=""
BL_MAX=100
for d in /sys/class/backlight/amdgpu_bl* /sys/class/backlight/intel_backlight /sys/class/backlight/nvidia_* /sys/class/backlight/*; do
    if [[ -r "$d/brightness" && -r "$d/max_brightness" ]]; then
        BL="$d/brightness"
        BL_MAX="$(<"$d/max_brightness")"
        break
    fi
done

# Auto-detect keyboard backlight
KBD=""
KBD_MAX=1
for d in /sys/class/leds/*kbd_backlight; do
    if [[ -r "$d/brightness" && -r "$d/max_brightness" ]]; then
        KBD="$d/brightness"
        KBD_MAX="$(<"$d/max_brightness")"
        break
    fi
done

# Auto-detect lock LEDs & wireless radios
CAPS=(/sys/class/leds/*capslock/brightness)
NUM=(/sys/class/leds/*numlock/brightness)
SCROLL=(/sys/class/leds/*scrolllock/brightness)
RF=()
for d in /sys/class/rfkill/rfkill*; do
    [[ -r "$d/type" && -r "$d/soft" ]] || continue
    t="$(<"$d/type")"
    if [[ "$t" == "wlan" || "$t" == "bluetooth" ]]; then
        RF+=("$d/soft")
    fi
done

send() {
    printf '%s|%s|%s\n' "$(date +%s%N)" "$1" "$2" > "$TRIGGER"
}

any_on() {
    local f v found=0 on=0
    for f in "$@"; do
        [[ -r "$f" ]] || continue
        v="$(<"$f")"
        found=1
        (( v > 0 )) && on=1
    done
    (( found )) && echo "$on" || echo ""
}

all_on() {
    local f v found=0 all=1
    for f in "$@"; do
        [[ -r "$f" ]] || continue
        v="$(<"$f")"
        found=1
        (( v == 0 )) && all=0
    done
    (( found )) && echo "$all" || echo ""
}

# Initial baseline (silent — no fake popups on startup)
pb=""; [[ -n "$BL" ]] && pb="$(<"$BL")"
pk=""; [[ -n "$KBD" ]] && pk="$(<"$KBD")"
pc="$(any_on "${CAPS[@]}")"
pn="$(any_on "${NUM[@]}")"
ps="$(any_on "${SCROLL[@]}")"
pr="$(all_on "${RF[@]}")"

while true; do
    if [[ -n "$BL" && -r "$BL" ]] && (( BL_MAX > 0 )); then
        v="$(<"$BL")"
        if [[ "$v" != "$pb" ]]; then
            pb="$v"
            pct=$(( (v * 100 + BL_MAX / 2) / BL_MAX ))
            send brightness "$pct"
        fi
    fi

    if [[ -n "$KBD" && -r "$KBD" ]] && (( KBD_MAX > 0 )); then
        v="$(<"$KBD")"
        if [[ "$v" != "$pk" ]]; then
            pk="$v"
            pct=$(( (v * 100 + KBD_MAX / 2) / KBD_MAX ))
            send kbd "$pct"
        fi
    fi

    v="$(any_on "${CAPS[@]}")"
    if [[ -n "$v" && "$v" != "$pc" ]]; then pc="$v"; send capslock "$v"; fi

    v="$(any_on "${NUM[@]}")"
    if [[ -n "$v" && "$v" != "$pn" ]]; then pn="$v"; send numlock "$v"; fi

    v="$(any_on "${SCROLL[@]}")"
    if [[ -n "$v" && "$v" != "$ps" ]]; then ps="$v"; send scrolllock "$v"; fi

    v="$(all_on "${RF[@]}")"
    if [[ -n "$v" && "$v" != "$pr" ]]; then pr="$v"; send airplane "$v"; fi

    sleep 0.12
done
