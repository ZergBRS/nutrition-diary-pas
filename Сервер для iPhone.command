#!/bin/zsh
set -eu
cd "${0:A:h}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fail(){ print -r -- "$1"; read -r "?Нажмите Enter для выхода."; exit 1; }
node -e 'require("node:sqlite")' 2>/dev/null || fail 'Нужен Node.js с поддержкой SQLite.'
[[ -f server/node_modules/ws/package.json ]] || fail 'Установите зависимости командой npm install --prefix server.'
wifi=$(networksetup -listallhardwareports | awk '/^Hardware Port: (Wi-Fi|AirPort)$/{getline; print $2; exit}')
[[ -n "$wifi" ]] || fail 'Не удалось определить адаптер Wi-Fi.'
ip=$(ipconfig getifaddr "$wifi") || fail 'Подключите Mac и iPhone к одной домашней сети Wi-Fi.'
case "$ip" in
  10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) ;;
  *) fail 'Для демонстрации подключитесь к частной домашней сети Wi-Fi.' ;;
esac
port=3101
url="http://$ip:$port/"
print 'Тестовый сервер доступен в локальной сети. HTTP без шифрования.'
print 'Используйте только доверенную домашнюю сеть, демоаккаунт и вымышленные данные.'
print 'Сервер для iPhone использует отдельную базу. Внешний ИИ в этом режиме отключён.'
read -r "?Для запуска введите 1 и нажмите Enter. " answer
[[ "$answer" == 1 ]] || exit 0
if /usr/sbin/lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null; then fail 'Порт 3101 уже занят. Закройте предыдущий запуск.'; fi
umask 077
dbdir="$HOME/Library/Application Support/DiaryPAS"
mkdir -p "$dbdir"
env -i HOST="$ip" PORT="$port" DB_PATH="$dbdir/phone-demo.sqlite" "$(command -v node)" server/server.mjs --demo >/dev/null &
srv=$!
trap 'kill "$srv" 2>/dev/null || true' EXIT
trap 'exit 0' INT TERM HUP
sleep 1
kill -0 "$srv" 2>/dev/null && curl --noproxy '*' --max-time 4 -fsS "${url}health" >/dev/null || fail 'Не удалось запустить сервер.'
print "Адрес для iPhone — $url"
print 'На экране входа нажмите «Адрес сервера», введите адрес, сохраните его и нажмите «Войти в демоаккаунт».'
print 'Разрешите доступ к локальной сети. При смене сети адрес может измениться.'
read -r "?Оставьте окно открытым. Для остановки сервера нажмите Enter."
