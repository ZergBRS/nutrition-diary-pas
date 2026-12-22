#!/bin/zsh
set -eu
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
fail(){ print -r -- "$1"; read -r "?Нажмите Enter для выхода."; exit 1; }
cd "${0:A:h}"
[[ -d ios/Runner.xcworkspace ]] || fail 'Не найден проект Xcode.'
command -v flutter >/dev/null || fail 'Не найден Flutter.'
command -v node >/dev/null || fail 'Добавьте Node.js в PATH.'
flutter pub get || fail 'Не удалось загрузить зависимости Flutter.'
print 'Подключите один разблокированный iPhone к Mac по USB и подтвердите доверие.'
print 'В Xcode откройте Settings → Apple Accounts и войдите в свой Apple Account.'
print 'Выберите синий Runner слева → TARGETS → Runner → Signing & Capabilities.'
print 'Включите Automatically manage signing и выберите свою Personal Team для всех конфигураций.'
print 'Выберите свой iPhone сверху в Xcode. На iPhone включите режим разработчика'
print 'в разделе «Настройки → Конфиденциальность и безопасность». Подтвердите после перезапуска.'
open -a Xcode ios/Runner.xcworkspace || fail 'Проект не открылся в Xcode.'
read -r "?Когда iPhone и подпись будут готовы, нажмите Enter. "
phone=$(flutter devices --machine | node -e '
  const devices=JSON.parse(require("node:fs").readFileSync(0,"utf8"));
  const phones=devices.filter(d=>d.targetPlatform==="ios" && d.emulator===false && d.isSupported);
  if (phones.length!==1) process.exit(1);
  console.error("Устройство — "+phones[0].name);
  console.log(phones[0].id);
') || fail 'Нужен один подключённый физический iPhone или iPad. Проверьте подключение и доверие в Xcode.'
[[ -n "$phone" ]] || fail 'Не удалось определить устройство.'
read -r "?Для установки на это устройство введите 1 и нажмите Enter. " answer
[[ "$answer" == 1 ]] || exit 0
flutter run --release --no-resident -d "$phone" || fail 'Установка прервалась. Проверьте сообщения выше и подпись в Xcode.'
print 'Для автономной работы нажмите «Открыть без аккаунта». Для тестового входа запустите на Mac «Сервер для iPhone.command».'
read -r "?Нажмите Enter для выхода."
