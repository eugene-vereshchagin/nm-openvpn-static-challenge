# OpenVPN static-challenge (2FA / TOTP) в NetworkManager — пакеты для Debian 13

**English summary.** Patched `network-manager-openvpn` 1.12.3 and `plasma-nm` 6.3.4 for
Debian 13 (trixie, amd64) that add support for OpenVPN's `static-challenge` option, so a
profile with `static-challenge "Google Verification code:" 1` (TOTP / Google Authenticator)
connects from the desktop: NetworkManager asks for the one-time code in the usual
GNOME/KDE prompt. Not merged upstream yet; merge requests are being prepared. Install the
`.deb` files from [Releases](../../releases) or rebuild them with `./build.sh`.

---

## Зачем

Многие OpenVPN-серверы требуют, кроме сертификата и пароля, одноразовый код из
Google Authenticator или другого TOTP-приложения. В `.ovpn` это выглядит так:

```
auth-user-pass
static-challenge "Google Verification code:" 1
```

Плагин NetworkManager для OpenVPN эту опцию не поддерживает: при импорте она теряется,
кода никто не спрашивает, подключение падает. Issue висит с 2015 года
([bgo#751842](https://bugzilla.gnome.org/show_bug.cgi?id=751842),
[#98](https://gitlab.gnome.org/GNOME/NetworkManager-openvpn/-/issues/98)). Попытки были:
[форк 2022 года](https://github.com/ttys3/NetworkManager-openvpn) и черновой
[MR !75](https://gitlab.gnome.org/GNOME/NetworkManager-openvpn/-/merge_requests/75) (2024),
но ни одна не дошла ни до апстрима, ни до пакетов. Поэтому такие VPN поднимают
из консоли через `sudo openvpn`.

С этими пакетами подключение идёт из трея: выбрал VPN → окно «Google Verification code:» →
ввёл код → подключено.

## Что изменено

### network-manager-openvpn 1.12.3-1~deb13u1+sc1

Патч: [`patches/network-manager-openvpn/static-challenge.patch`](patches/network-manager-openvpn/static-challenge.patch)

- **Импорт/экспорт `.ovpn`**: `static-challenge text echo [format]` сохраняется в настройках
  подключения (`static-challenge`, `static-challenge-echo`, `static-challenge-format`) и
  записывается обратно при экспорте. Поддержаны оба формата ответа: `scrv1` (по умолчанию)
  и `concat` (OpenVPN 2.7).
- **Подключение**: код запрашивается через уже существующую подсказку challenge-response,
  ту же, что для динамического challenge (CRV1). Поэтому GNOME Shell и plasma-nm показывают
  окно без изменений в их коде. Серверу уходит `SCRV1:<base64 пароль>:<base64 код>`, как это
  делает сам openvpn.
- Код никогда не переиспользуется: при каждой повторной аутентификации спрашивается новый.
- Неверный код (`AUTH_FAILED`): пароль сохраняется, спрашивается только новый код.
- 4 новых теста импорта/экспорта.

### plasma-nm 4:6.3.4-2+sc1 (только для KDE Plasma)

Патч: [`patches/plasma-nm/openvpn-static-challenge.patch`](patches/plasma-nm/openvpn-static-challenge.patch)

Окно «Дополнительно…» в настройках OpenVPN-подключения пересобирало параметры с нуля и
стирало `static-challenge`: после «OK» подключение молча переставало спрашивать код. Теперь
настройка сохраняется, а экспорт из plasma-nm её записывает.

Пользователям GNOME plasma-nm не нужен: достаточно network-manager-openvpn.

## Что проверено

Debian 13, NetworkManager 1.52.1, KDE Plasma 6.3.4; реальный OpenVPN-сервер с клиентским
сертификатом, логином/паролем и `static-challenge "Google Verification code:" 1`:

| Проверка | Результат |
|---|---|
| Импорт `.ovpn` с `static-challenge` | ок |
| Подключение из трея: окно «Google Verification code:», код вводится видимым | ок |
| Через VPN идут только маршруты сервера, остальной трафик напрямую | ок |
| DNS от VPN-сервера через systemd-resolved, только для рабочих доменов (split DNS) | ок |
| «Дополнительно…» → OK → «Применить»: `static-challenge` сохраняется | ок |
| Неверный код → окно спрашивает код заново, без пароля | ок |
| Cancel в окне кода → подключение отменяется | ок |
| `make check` network-manager-openvpn: 82 теста, включая 4 новых | ок |
| Тесты пакета plasma-nm | 5/5 ок |
| Автоматический запрос кода, когда сервер сам завершает сессию | **не проверено** |

Пакеты в Releases — именно те, что проверялись. `build.sh` из официальных исходников Debian
даёт те же пакеты: network-manager-openvpn совпадает байт в байт (кроме даты в changelog),
у plasma-nm совпадает машинный код, отличается только build-id из-за другого пути сборки.

Известное ограничение (было и раньше, не в этих патчах): GTK-диалог `nm-openvpn-auth-dialog`
в режиме без внешнего UI не показывает поле для кода. GNOME Shell и plasma-nm используют
свой интерфейс и работают.

## Установка

Только **Debian 13 (trixie), amd64**. Скачайте `.deb` из [Releases](../../releases) и
проверьте контрольные суммы:

```
sha256sum -c SHA256SUMS
```

GitHub заменяет `~` в именах файлов на `.`, поэтому файл называется
`network-manager-openvpn_1.12.3-1.deb13u1+sc1_amd64.deb`, а версия пакета внутри —
`1.12.3-1~deb13u1+sc1`.

GNOME и другие окружения:

```
sudo apt install ./network-manager-openvpn_1.12.3-1.deb13u1+sc1_amd64.deb \
                 ./network-manager-openvpn-gnome_1.12.3-1.deb13u1+sc1_amd64.deb
```

KDE Plasma: то же самое плюс

```
sudo apt install ./plasma-nm_6.3.4-2+sc1_amd64.deb
```

Затем импортируйте профиль: в настройках сети «Импортировать VPN…» или

```
nmcli connection import type openvpn file client.ovpn
```

Если подключение импортировано до установки пакетов, `static-challenge` в нём нет. Либо
импортируйте заново, либо добавьте вручную:

```
nmcli connection modify <имя> +vpn.data "static-challenge=Google Verification code:, static-challenge-echo=yes"
```

### Обновления Debian

Когда Debian выпустит новую версию этих пакетов, `apt upgrade` заменит их, и поддержка кода
пропадёт. Чтобы этого не было:

```
sudo apt-mark hold network-manager-openvpn network-manager-openvpn-gnome plasma-nm
```

Но тогда не придут и исправления безопасности для этих пакетов: следите за обновлениями
и снимайте hold (`apt-mark unhold …`), когда правки попадут в Debian.

### Откат на пакеты Debian

```
sudo apt-mark unhold network-manager-openvpn network-manager-openvpn-gnome plasma-nm
sudo apt install --reinstall network-manager-openvpn=1.12.3-1~deb13u1 \
    network-manager-openvpn-gnome=1.12.3-1~deb13u1 plasma-nm=4:6.3.4-2
```

## Сборка самостоятельно

```
sudo apt install dpkg-dev curl
./build.sh              # или: ./build.sh nm-openvpn | ./build.sh plasma-nm
```

Скрипт скачивает исходные пакеты с deb.debian.org, добавляет патч из `patches/`, запись в
changelog и собирает `.deb` в `out/`. Если не хватает зависимостей сборки, он подскажет
команду `apt build-dep`.

## Статус в апстриме

- NetworkManager-openvpn (gitlab.gnome.org): merge request готов, ждёт подтверждения
  аккаунта на gitlab.gnome.org.
- plasma-nm (invent.kde.org): merge request готов, будет отправлен вслед за первым.

Ссылки появятся здесь, когда MR будут открыты.

## Важно

- Это **не официальные пакеты Debian**. Об ошибках в них сообщайте сюда, в Issues, а не в
  Debian и не авторам NetworkManager-openvpn или plasma-nm.
- Код написан с помощью Claude Code (Anthropic), проверен и протестирован вживую, как
  описано выше.
- Патчи распространяются под лицензиями исходных проектов: NetworkManager-openvpn —
  GPL-2.0-or-later, plasma-nm — GPL/LGPL (см. `debian/copyright` в исходном пакете).
