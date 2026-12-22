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
# Prefer the newest installed runtime. Keep any older simulator and its data.
id=$(xcrun simctl list devices available --json | node -e '
  const devices = JSON.parse(require("node:fs").readFileSync(0, "utf8")).devices;
  const runtimes = Object.keys(devices).filter(k => k.includes(".iOS-"))
    .sort((a, b) => b.localeCompare(a, "en", {numeric: true}));
  const preferred = process.env.DIARY_IOS;
  for (const runtime of runtimes) {
    const version = runtime.split(".iOS-")[1].replaceAll("-", ".");
    if (preferred && version !== preferred) continue;
    const phones = devices[runtime].filter(d => d.deviceTypeIdentifier?.includes(".iPhone-"));
    const phone = phones.find(d => d.state === "Booted") ?? phones[0];
    if (phone) {
      console.error("Симулятор " + phone.name + ", iOS " + version);
      console.log(phone.udid);
      break;
    }
  }
')
[[ -n "$id" ]] || fail 'Не найден iPhone для выбранной версии iOS. Проверьте список симуляторов в Xcode.'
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
bundle=ru.lgtu.pashentsev.calorieDiaryLab3
installed=$(xcrun simctl get_app_container "$id" "$bundle" app 2>/dev/null || true)
if [[ ! -d "$installed" ]] || ! diff -qr "$app" "$installed" >/dev/null 2>&1; then
  print 'Устанавливаю дневник на симулятор. Первый запуск может занять несколько минут…'
  xcrun simctl install "$id" "$app" || fail 'Не удалось установить приложение на симулятор.'
fi
print 'Открываю дневник…'
xcrun simctl launch --terminate-running-process "$id" "$bundle"
read -r "?Откройте «Регистрация» или войдите в аккаунт. Для остановки тестового сервера нажмите Enter."
