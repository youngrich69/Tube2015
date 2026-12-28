#!/bin/bash
# Launch one private Tube2015 window with a temporary loopback HTTP proxy.
# No service registration, system proxy changes or default TOML files.
set -euo pipefail
cd "$(/usr/bin/dirname "$0")"

fail() { printf '%s\n' "$1" >&2; exit 1; }
app=Tube2015.app/Contents/MacOS/Tube2015
if [[ -x "./$app" ]]; then
    player="./$app"
elif [[ -x "../dist/$app" ]]; then
    player="../dist/$app"
else
    fail 'Распакуйте Tube2015.app и файл .command в одну папку.'
fi
[[ -x /usr/sbin/lsof ]] || fail 'Не удалось найти lsof для проверки порта.'

helper=
brew=
for bin in /opt/homebrew/bin /usr/local/bin; do
    if [[ -x "$bin/spoofdpi" ]]; then helper="$bin/spoofdpi"; break; fi
    if [[ -z "$brew" && -x "$bin/brew" ]]; then brew="$bin/brew"; fi
done
if [[ -z "$helper" ]]; then
    [[ -n "$brew" && -t 0 ]] || fail 'Для этого режима нужен SpoofDPI. Установите его командой brew install spoofdpi.'
    printf 'Установить SpoofDPI через Homebrew командой «brew install spoofdpi»? [y/N] '
    IFS= read -r answer || exit 1
    case "$answer" in
        y|Y|yes|да|Да) "$brew" install spoofdpi ;;
        *) echo 'Установка отменена.'; exit 0 ;;
    esac
    helper="${brew%/*}/spoofdpi"
    [[ -x "$helper" ]] || fail 'Homebrew не создал исполняемый файл spoofdpi.'
fi

proxy_pid=
player_pid=
cleanup() {
    trap '' INT TERM HUP
    local pid
    for pid in "$player_pid" "$proxy_pid"; do
        [[ -n "$pid" ]] || continue
        if jobs -pr | /usr/bin/grep -qx "$pid"; then
            kill -TERM "$pid" 2>/dev/null || true
        fi
        wait "$pid" 2>/dev/null || true
    done
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

port=
for ((i=0; i<16; i++)); do
    candidate=$((49152 + RANDOM % 16384))
    if ! /usr/sbin/lsof -nP -iTCP:"$candidate" -sTCP:LISTEN >/dev/null 2>&1; then
        port="$candidate"
        break
    fi
done
[[ -n "$port" ]] || fail 'Не удалось найти свободный локальный порт.'

"$helper" --clean --app-mode http --listen-addr "127.0.0.1:$port" \
    --auto-configure-network=false --no-tui &
proxy_pid=$!
ready=false
for ((i=0; i<60; i++)); do
    kill -0 "$proxy_pid" 2>/dev/null || break
    # Require this specific child to own the exact loopback listener.
    if /usr/sbin/lsof -nP -a -p "$proxy_pid" -iTCP:"$port" -sTCP:LISTEN -Fn 2>/dev/null |
        /usr/bin/grep -Fxq "n127.0.0.1:$port"; then
        ready=true
        break
    fi
    /bin/sleep 0.15
done
[[ "$ready" == true ]] || fail 'SpoofDPI не запустился. Проверьте его версию и сообщения выше.'

echo 'Прокси работает для отдельного окна Tube2015. Закройте окно для завершения сеанса.'
"$player" --tube2015-local-port "$port" &
player_pid=$!
while kill -0 "$player_pid" 2>/dev/null; do
    kill -0 "$proxy_pid" 2>/dev/null || fail 'SpoofDPI остановился. Закрываю окно Tube2015.'
    /bin/sleep 1
done
wait "$player_pid"
player_pid=
