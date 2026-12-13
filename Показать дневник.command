#!/bin/zsh
set -eu
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH:$HOME/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/bin:/Applications/ChatGPT.app/Contents/Resources"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
adb="$sdk/platform-tools/adb"
emu="$sdk/emulator/emulator"
fail(){ print -r -- "$1"; read -r "?Нажмите Enter для выхода."; exit 1; }
[[ -x "$adb" && -x "$emu" ]] || fail 'Установите Android Emulator и Platform Tools в Android Studio.'
[[ -f Diary.apk && -f server/node_modules/ws/package.json ]] || fail 'Распакуйте комплект для показа с APK и зависимостями сервера.'
node -e "require('node:sqlite')" 2>/dev/null || fail 'Требуется Node.js 22.13+ с SQLite.'
avd="${DIARY_AVD:-$("$emu" -list-avds | head -1)}"
[[ -n "$avd" ]] || fail 'Создайте виртуальное устройство Android ARM64 в Android Studio.'
if /usr/sbin/lsof -nP -iTCP:3001 -sTCP:LISTEN >/dev/null; then fail 'Порт 3001 уже занят. Закройте предыдущий запуск дневника.'; fi
"$adb" start-server
device=emulator-5580
if "$adb" devices | grep -q "^$device"; then fail 'Эмулятор на порту 5580 уже работает.'; fi
run=$(mktemp -d "${TMPDIR:-/tmp}/diary.XXXXXXXX")
print "Журнал запуска в $run"
HOST=127.0.0.1 PORT=3001 DB_PATH="$run/demo.sqlite" node server/server.mjs --demo >"$run/server.log" 2>&1 &
srv=$!
cleanup(){ kill "$srv" 2>/dev/null || true; if [[ -n "${epid:-}" ]] && kill -0 "$epid" 2>/dev/null; then kill "$epid" 2>/dev/null || true; fi; }
trap cleanup EXIT
trap 'exit 0' INT TERM HUP
sleep 1
curl -fsS http://127.0.0.1:3001/health >/dev/null || fail 'Сервер не запустился. Проверьте server.log.'
print "Запускаю $avd. Дождитесь открытия дневника."
"$emu" -avd "$avd" -port 5580 -read-only -no-snapshot -no-boot-anim -no-audio >"$run/emulator.log" 2>&1 &
epid=$!
ad(){ "$adb" -s "$device" "$@"; }
for i in {1..120}; do
 kill -0 "$epid" 2>/dev/null || fail 'Эмулятор не запустился. Проверьте emulator.log.'
 if [[ "$(ad shell getprop sys.boot_completed 2>/dev/null || true)" == 1 ]]; then break; fi
 sleep 2
done
[[ "$(ad shell getprop sys.boot_completed)" == 1 ]] || fail 'Android не загрузился за четыре минуты.'
ad shell input keyevent 82
ad install -r Diary.apk || fail 'Не удалось установить APK. Нужен эмулятор ARM64.'
ad shell am start -n ru.lgtu.pashentsev.calorie_diary_lab3/.MainActivity
print 'Нажмите «Войти в демоаккаунт». Оставьте это окно открытым до конца показа.'
print 'Закройте эмулятор для остановки сервера. Изменения в демонстрационной базе действуют только до конца сеанса.'
wait "$epid" || true
