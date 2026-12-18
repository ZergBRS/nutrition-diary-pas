#!/bin/zsh
set -eu
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH:/Applications/ChatGPT.app/Contents/Resources"
fail(){ print -r -- "$1"; read -r "?Нажмите Enter для выхода."; exit 1; }
root="$PWD"
app="$root/build/ios/iphonesimulator/Runner.app"
if [[ ! -x "$app/Runner" ]]; then
  command -v flutter >/dev/null || fail "Добавьте Flutter в PATH и запустите команду из каталога проекта."
  print 'Готовлю сборку для симулятора iPhone…'
  (cd "$root" && flutter build ios --simulator --debug) || fail 'Сборка iOS завершилась ошибкой.'
fi
[[ -f server/node_modules/ws/package.json ]] || fail 'Установите зависимости в папке server командой npm install.'
node -e "require('node:sqlite')" 2>/dev/null || fail 'Требуется Node.js 22.13+ с SQLite.'
id=$(xcrun simctl list devices available | awk -F '[()]' '/iPhone.*\(Booted\)/{print $2;exit} /iPhone/ && !first {first=$2} END{if(!NR) exit}' )
if [[ -z "$id" ]]; then id=$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/{print $2;exit}'); fi
[[ -n "$id" ]] || fail 'Установите симулятор iPhone в Xcode.'
if /usr/sbin/lsof -nP -iTCP:3001 -sTCP:LISTEN >/dev/null; then fail 'Порт 3001 уже занят. Закройте предыдущий запуск.'; fi
umask 077
dbdir="$HOME/Library/Application Support/DiaryPAS"
mkdir -p "$dbdir"
HOST=127.0.0.1 PORT=3001 DB_PATH="$dbdir/demo.sqlite" node server/server.mjs --demo &
srv=$!
trap 'kill "$srv" 2>/dev/null || true' EXIT
trap 'exit 0' INT TERM HUP
sleep 1
kill -0 "$srv" 2>/dev/null || fail 'Не удалось запустить сервер.'
xcrun simctl bootstatus "$id" -b
dev=$(xcode-select -p)
if [[ -d "$dev/../Applications/DeviceHub.app" ]]; then
  open "${dev:h}/Applications/DeviceHub.app" --args -CurrentDeviceUDID "$id"
  print 'Если экран не появился, дважды нажмите на загруженный iPhone в Device Hub.'
elif [[ -d "$dev/Applications/Simulator.app" ]]; then
  open "$dev/Applications/Simulator.app" --args -CurrentDeviceUDID "$id"
else
  fail 'Не найдено окно симулятора в выбранном Xcode.'
fi
xcrun simctl install "$id" "$app"
xcrun simctl launch --terminate-running-process "$id" ru.lgtu.pashentsev.calorieDiaryLab3
read -r "?Откройте «Регистрация» или войдите в аккаунт. Для остановки тестового сервера нажмите Enter."
