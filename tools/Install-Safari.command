#!/bin/bash
# Bundle beside Tube2015.user.js. Uses only built-in macOS utilities.
set -euo pipefail
umask 077
export PATH=/usr/bin:/bin:/usr/sbin:/sbin

fail() { printf '%s\n' "$1" >&2; exit 1; }
is_tube2015() {
  [[ -f "$1" && ! -L "$1" ]] || return 1
  LC_ALL=C awk '
    NR == 1 && $0 != "// ==UserScript==" { exit 1 }
    NR > 64 { exit 1 }
    $1 == "//" && $2 == "@name" && $3 == "Tube2015" && NF == 3 { nameOK = 1 }
    $1 == "//" && $2 == "@namespace" && $3 == "local.tube2015" && NF == 3 { nsOK = 1 }
    $0 == "// ==/UserScript==" { complete = 1; exit }
    END { if (!nameOK || !nsOK || !complete) exit 1 }
  ' "$1"
}

cd -P -- "$(dirname "$0")"
name=Tube2015.user.js
source_file="$PWD/$name"
is_tube2015 "$source_file" || fail 'Распакуйте архив целиком. Рядом с установщиком должен быть исходный файл Tube2015.user.js.'

if ! open -b com.userscripts.macos 2>/dev/null; then
  printf '%s\n' 'Установите Userscripts из App Store, откройте его и запустите этот файл ещё раз.' \
    'https://apps.apple.com/app/id1463298887'
  open 'https://apps.apple.com/app/id1463298887' || true
  exit 1
fi

default="$HOME/Library/Containers/com.userscripts.macos/Data/Documents/scripts"
if [[ ! -L "$default" ]] && is_tube2015 "$default/$name"; then
  folder="$default"
else
  printf '%s\n' 'В окне Userscripts посмотрите путь Save Location. Выберите эту папку в диалоге.'
  [[ -d "$default" ]] || default="$HOME"
  folder="$(osascript -l JavaScript - "$default" <<'PICKER'
ObjC.import("AppKit");
function run(argv) {
  const app = $.NSApplication.sharedApplication;
  app.setActivationPolicy($.NSApplicationActivationPolicyAccessory);
  app.activateIgnoringOtherApps(true);
  const panel = $.NSOpenPanel.openPanel;
  panel.message = "Выберите папку из поля Save Location приложения Userscripts";
  panel.prompt = "Установить";
  panel.canChooseDirectories = true;
  panel.canChooseFiles = false;
  panel.allowsMultipleSelection = false;
  panel.directoryURL = $.NSURL.fileURLWithPath(argv[0]);
  return panel.runModal === $.NSModalResponseOK ? ObjC.unwrap(panel.URL.path) : "";
}
PICKER
  )" || fail 'Не удалось открыть диалог выбора папки.'
  [[ -n "$folder" ]] || fail 'Установка отменена.'
fi

[[ -n "$folder" && -d "$folder" && -w "$folder" ]] || fail 'Нет доступа к выбранной папке. Выберите доступную для записи папку Userscripts.'
cd -P -- "$folder"
printf 'Папка Userscripts — %s\n' "$PWD"

tmp=''
backup=''
trap 'if [[ -n "$tmp" ]]; then rm -f "$tmp"; fi' EXIT
trap 'exit 130' INT TERM HUP

if [[ -e "$name" || -L "$name" ]]; then
  is_tube2015 "$name" || fail 'В этой папке уже есть другой файл или ссылка с именем Tube2015.user.js. Замена отменена.'
  if ! cmp -s "$source_file" "$name"; then
    backup="$(mktemp './Tube2015.user.js.backup.XXXXXX')"
    cp "$name" "$backup" && cmp -s "$name" "$backup" || fail 'Не удалось сохранить предыдущую версию. Замена отменена.'
    printf 'Предыдущая версия сохранена в %s/%s\n' "$PWD" "${backup#./}"
  fi
fi

if ! cmp -s "$source_file" "$name"; then
  tmp="$(mktemp './.tube2015.XXXXXX')"
  cp "$source_file" "$tmp"
  cmp -s "$source_file" "$tmp" || fail 'Не удалось проверить копию. Установка отменена.'
  if [[ -n "$backup" ]]; then
    [[ ! -L "$name" ]] && cmp -s "$backup" "$name" || fail 'Файл изменён во время установки. Замена отменена.'
    mv -f "$tmp" "$name"
  else
    mv -n "$tmp" "$name"
    [[ ! -e "$tmp" ]] || fail 'Файл появился в папке во время установки. Замена отменена.'
  fi
  tmp=''
fi

printf '%s\n' 'Tube2015 установлен.' \
  'В Safari откройте «Настройки → Расширения» и включите Userscripts.' \
  'На YouTube нажмите значок Userscripts, разрешите доступ к сайту и обновите вкладку через ⌘R.'
