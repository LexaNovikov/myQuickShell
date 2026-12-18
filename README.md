# Quickshell panel

Персональная панель для Wayland на Quickshell. В ней есть плеер MPRIS, календарь Google, уведомления с быстрым ответом, Wi-Fi, Bluetooth, ночной режим, управление звуком и яркостью, а также блокировка и переход в сон.

## Возможности

- управление MPRIS-плеерами с автоматическим и ручным выбором источника;
- Wi-Fi через NetworkManager (`nmcli`);
- Bluetooth через BlueZ (`bluetoothctl`);
- выбор устройств ввода и вывода PipeWire/PulseAudio, общая громкость и громкость отдельных приложений;
- яркость экрана через `brightnessctl`;
- заряд, здоровье батареи и переключение профилей Eco/Balance/Turbo;
- загрузка событий из приватной ссылки Google Calendar в формате iCalendar;
- уведомления на пять секунд, действия уведомлений и inline reply;
- звук уведомлений, режим «Не беспокоить» и история последних 50 уведомлений в панели настроек;
- запись выбранной области экрана через `slurp` и `wf-recorder` по горячей клавише;
- быстрое меню эмодзи с поиском и вставкой через `Mod+.` (в Niri); русский словарь включён в конфигурацию, установка Smile не требуется;
- системный OSD внутри динамического островка для громкости, mute, микрофона, яркости, смены раскладки Niri, Caps Lock и Num Lock;
- ночной режим через `wlsunset`;
- персонализация акцентного цвета, размытия и цвета фона островков, выбор обоев через `awww`;
- собственный экран блокировки через `ext-session-lock-v1`, PAM-пароль и отпечаток пальца;
- автоматическое выключение мониторов через 5 минут бездействия, защищённый сон через 10 минут и контроль блокировки через 15 минут;
- экран входа при загрузке в том же стиле через `greetd`, Cage и Quickshell.

## Требования

- Wayland-композитор. Конфигурация проверена с Niri.
- Arch Linux или EndeavourOS для готовой команды установки ниже.
- Quickshell 0.3.2 или новее.
- Шрифт **SF Pro Rounded** для точного совпадения с дизайном. Без него Qt подставит системный шрифт.

Пакеты перечислены в [`dependencies.txt`](dependencies.txt). Для ночного режима используется вложенный `bin/wlsunset` или установленный системный `wlsunset`. Экран блокировки полностью реализован в Quickshell.

Список эмодзи включён в `assets/emoji.json` из Noctalia и распространяется по MIT; текст лицензии находится в `assets/emoji-LICENSE`. Для открытия меню из другого лаунчера используйте `quickshell ipc call emoji toggle`.

Русские названия и ключевые слова в `assets/emoji-ru.json` взяты из Unicode CLDR: [annotations](https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-annotations-full/annotations/ru/annotations.json) и [annotationsDerived](https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-annotations-derived-full/annotationsDerived/ru/annotations.json). Словарь содержит записи для включённого списка эмодзи; при сопоставлении символов исключён селектор представления U+FE0F. Лицензия Unicode License V3 находится в `assets/emoji-ru-LICENSE`. Поиск работает без интернета, не различает регистр и буквы «е»/«ё».

Меню предпочитает свободный шрифт [Fluent Emoji 3D](https://github.com/microsoft/fluentui-emoji) (MIT), установленный в `~/.local/share/fonts/FluentEmoji3D/FluentEmoji3D.ttf`. Цветная сборка взята из [emojifonts](https://github.com/iebb/emojifonts); лицензии лежат рядом со шрифтом. Если шрифта нет, используется Noto Color Emoji. Флаги всегда отображаются через Noto, поскольку в Fluent Emoji 3D нет флагов стран.

В «Оформлении» нажмите карандаш рядом с путём под заголовком `Wallpaper`. Укажите свой каталог в открывшемся поле и нажмите `Save` или Enter. Можно ввести абсолютный путь или путь от домашней папки, например `~/Изображения/Мои обои`. Путь сохраняется в поле `wallpaperDirectory` файла `personalization.json`. Чтобы вернуться к автоматическому поиску, очистите поле и сохраните его. Тогда панель использует `QS_WALLPAPER_DIR`, если переменная задана, или ищет папку `wallpaper`, `Wallpapers` либо `Обои` в системной папке изображений. Поддерживаются PNG, JPG, JPEG и WebP.

В разделе Palette переключатель `Panel blur` включает размытие фона островков, а `Accent background` окрашивает их в выбранный акцентный цвет. Настройки сохраняются в `personalization.json`. Для размытия нужен Niri 26.04 или новее.

Карандаш в строке `Font` открывает поиск по установленным шрифтам. Выбранный шрифт сразу применяется к интерфейсу панели на всех мониторах и сохраняется в `personalization.json`. Чтобы вернуть исходный шрифт, выберите `SF Pro Rounded (default)`.

Чтобы размывались окна за островками, добавьте в конфигурацию Niri:

```kdl
layer-rule {
    match namespace="^quickshell$"
    background-effect {
        xray false
    }
}
```

Панель создаётся на каждом подключённом мониторе и возвращается после выключения и повторного включения экрана. Для нового монитора сохранённые обои применяются отдельно через `awww`.
Календарь, системная статистика и сводка сети опрашиваются основной панелью; остальные экраны получают эти данные от неё. При открытии сетевого меню на другом экране подробности запрашиваются отдельно. Если данные календаря или системных команд недоступны, панель показывает это рядом с соответствующим блоком.

В раскрытом плеере нажмите на название источника, чтобы выбрать приложение или режим `Auto`. В режиме `Auto` приложение, которое сейчас играет, имеет приоритет над приостановленным. Выбранный вручную источник сохраняется между запусками и действует на всех экранах.

Кнопка «Оформление» находится на главной странице панели настроек. Маленькая кнопка с колокольчиком включает звук уведомлений; по умолчанию он выключен. Звук воспроизводится через PipeWire из темы `sound-theme-freedesktop`. Колокольчик в заголовке раздела «Уведомления» включает режим «Не беспокоить». В этом режиме всплывающие уведомления и их звук скрыты, но текст можно посмотреть в истории. История хранится только в текущем сеансе пользователя в `XDG_RUNTIME_DIR`, ограничена 50 записями и очищается вручную кнопкой «Очистить» или при завершении сеанса. Состояния обоих переключателей сохраняются в `notification-settings.json`.

`Win+Shift+D` открывает выбор области мышью. При начале записи три островка сразу переключаются на панель записи, а после остановки возвращаются без анимации. В панели есть таймер, глифы микрофона и системного звука и кнопка остановки. Источники звука можно переключать во время записи. Панель располагается вне выбранной области, чтобы не попадать в видео. Если выбран весь единственный монитор, безопасного места для неё нет: панель скрывается, а запись останавливается повторным `Win+Shift+D`. После остановки появляется уведомление с путём к файлу. Видео сохраняется в пользовательской папке «Видео» (или `~/Videos`) в MP4. В конфигурации Niri используется привязка `Mod+Shift+D { spawn "quickshell" "ipc" "call" "recording" "toggle"; }`.

## Установка на Arch Linux / EndeavourOS

Скопируйте весь каталог в стандартное место Quickshell:

```bash
mkdir -p ~/.config/quickshell
cp -a /путь/к/этому/каталогу/. ~/.config/quickshell/
cd ~/.config/quickshell
```

Установите зависимости:

```bash
sudo pacman -S --needed - < dependencies.txt
```

## Установка шрифта

Интерфейс рассчитан на семейство **SF Pro Rounded**. Сам шрифт не лежит в этом каталоге, поэтому его нужно отдельно получить и перенести на новый компьютер. Для текущего оформления нужны как минимум начертания `Regular`, `Semibold` и `Bold`.

Скопируйте файлы `SF-Pro-Rounded-*.otf` в пользовательский каталог шрифтов и пересоберите кэш:

```bash
mkdir -p ~/.local/share/fonts/SF-Pro
cd ~/.local/share/fonts/SF-Pro

# 2. Скачиваем архив с готовыми шрифтами SF Pro
curl -LO https://github.com/sahibjotsaggu/San-Francisco-Pro-Fonts/archive/refs/heads/master.zip

# 3. Распаковываем и достаем нужные файлы
unzip master.zip
mv San-Francisco-Pro-Fonts-master/*.otf .

# 4. Убираем мусор и обновляем системный кэш шрифтов
rm -rf master.zip San-Francisco-Pro-Fonts-master
fc-cache -fv
```

Проверьте, какое семейство выбрал fontconfig:

```bash
fc-match "SF Pro Rounded"
```

Первая строка должна содержать примерно такой результат:

```text
SF-Pro-Rounded-Regular.otf: "SF Pro Rounded" "Regular"
```

Если вместо него выводится `DejaVu Sans` или другой системный шрифт, проверьте имя файла, внутреннее имя семейства и ещё раз выполните `fc-cache -f`. После установки обязательно перезапустите Quickshell, потому что уже запущенный процесс может продолжить использовать старый кэш:

```bash
qs kill
qs -d
```

Без SF Pro Rounded панель запустится, но ширина текста, расположение подписей и визуальное выравнивание глифов могут отличаться.

## Установка Fluent Emoji 3D

Меню эмодзи использует рисунки [Microsoft Fluent Emoji](https://github.com/microsoft/fluentui-emoji) из цветной сборки [emojifonts](https://github.com/iebb/emojifonts). Это не отдельный официальный шрифт Microsoft: проект emojifonts собирает `fluent.ttf` из свободно доступных материалов. В текущем релизе `latest` файла `.ttf` нет, поэтому используйте [релиз 2026.10](https://github.com/iebb/emojifonts/releases/tag/2026.10). Установите файл в путь, который ожидает `EmojiPicker.qml`:

```bash
emoji_font_dir="$HOME/.local/share/fonts/FluentEmoji3D"
mkdir -p "$emoji_font_dir"
curl -fL --retry 3 'https://github.com/iebb/emojifonts/releases/download/2026.10/fluent.ttf' -o "$emoji_font_dir/FluentEmoji3D.ttf"
curl -fL --retry 3 'https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/LICENSE' -o "$emoji_font_dir/Microsoft-LICENSE"
curl -fL --retry 3 'https://raw.githubusercontent.com/tetunori/fluent-emoji-webfont/main/LICENSE' -o "$emoji_font_dir/Webfont-LICENSE"
fc-cache -f "$emoji_font_dir"
fc-scan --format '%{family}\n' "$emoji_font_dir/FluentEmoji3D.ttf"
fc-match 'Fluent Emoji Color'
```

`fc-scan` должен показать `Fluent Emoji Color`, а `fc-match` — файл `FluentEmoji3D.ttf`. Затем перезапустите Quickshell, чтобы меню подхватило новый шрифт. Сборка не содержит флаги стран: для них меню использует Noto Color Emoji.

## Запуск панели

Включите службы сети и Bluetooth:

```bash
sudo systemctl enable --now NetworkManager.service bluetooth.service
```

Верните исполняемые права вспомогательным файлам, если они потерялись при копировании:

```bash
chmod +x ./*.pl ./*.sh ./bin/wlsunset
```

Запустите панель:

```bash
qs
```

Для просмотра ошибок используйте:

```bash
qs log -f
```

## Автозапуск в Niri

Добавьте в `~/.config/niri/config.kdl`:

```kdl
spawn-at-startup "qs" "-d"
```

После изменения конфигурации Niri перезапустите сеанс или один раз выполните `qs -d` вручную.

## Alt+Tab на другом компьютере

Скопируйте весь каталог `~/.config/quickshell`, включая `AltTabSwitcher.qml`, `alt-tab-key-monitor.py` и `shell.qml`. Для размытия нужен Niri 26.04 или новее, а для интерфейса — Quickshell 0.3.2 или новее. Для закрытия Alt+Tab при быстром отпускании Alt нужен системный Python с модулем `gi` (PyGObject), например пакет `python-gobject` в Arch Linux. Шрифт SF Pro Rounded установите по инструкции выше.

В `~/.config/niri/config.kdl` добавьте правило **вне** блока `binds {}`:

```kdl
layer-rule {
    match namespace="^quickshell-alt-tab$"
    background-effect {
        xray false
    }
}
```

Внутри блока `binds {}` добавьте или замените бинды:

```kdl
Alt+Tab { spawn-sh "quickshell ipc call altTab next >/dev/null 2>&1 || niri msg action focus-window-previous"; }
Alt+Shift+Tab { spawn-sh "quickshell ipc call altTab previous >/dev/null 2>&1 || niri msg action focus-window-previous"; }
```

Quickshell сам запрашивает блюр только за скруглённой панелью; правило Niri разрешает размывать окна под ней. Проверьте конфигурацию и примените её:

```bash
niri validate -c ~/.config/niri/config.kdl
niri msg action load-config-file
qs kill
qs -d
```

Если иконка PyCharm отсутствует, проверьте путь `/opt/pycharm/bin/pycharm.svg` в `AltTabSwitcher.qml`: он может отличаться на другом компьютере.

## Google Calendar

1. В Google Calendar откройте настройки нужного календаря.
2. Скопируйте **Secret address in iCal format**.
3. Запишите ссылку одной строкой:

```bash
printf '%s\n' 'https://calendar.google.com/calendar/ical/...' > ~/.config/quickshell/google-calendar.url
chmod 600 ~/.config/quickshell/google-calendar.url
```

`google-calendar.url` содержит приватную ссылку. Не публикуйте этот файл и не добавляйте его в публичный репозиторий. Если файл пуст или отсутствует, календарь продолжит работать и покажет отсутствие задач.

## Ночной режим

Настройки панели хранятся в `night-mode.json`.

Откройте плашку **Night mode**, укажите время **From** и **To** в формате `ЧЧ:ММ` и включите переключатель расписания. Настройки сохраняются после завершения редактирования поля; расписание может переходить через полночь. Включение расписания снимает ручной режим «всегда включено».

- Панель управляет одним процессом `wlsunset` и меняет состояние только на границах расписания. Это позволяет задать любой интервал, в том числе дневной.
- Если есть настройки Noctalia, её ночной режим отключается, чтобы два процесса не управляли цветовой температурой одновременно.
- В каталоге лежит сборка `bin/wlsunset` для Linux x86_64. На ARM или другой архитектуре установите системный `wlsunset`: скрипт автоматически выберет его.

## Батарея и режимы питания

Заряд, состояние, время до полной зарядки и здоровье аккумулятора читаются напрямую из `/sys/class/power_supply`. На компьютере без батареи панель показывает прочерк и сообщение `No battery detected`.

Кнопки `Eco`, `Balance` и `Turbo` через D-Bus переключают профили `power-saver`, `balanced` и `performance` в power-profiles-daemon. Пакет `power-profiles-daemon` включён в `dependencies.txt`. Доступность Turbo зависит от оборудования и драйвера компьютера.

## Блокировка экрана

Панель использует собственный экран блокировки на Quickshell и не зависит от Noctalia. Он запускается отдельным процессом из каталога `lockscreen/` и блокирует Wayland-сессию через `ext-session-lock-v1`.

- пароль проверяется через системный PAM-профиль `system-auth`;
- отпечаток проверяется параллельно через `pam_fprintd`;
- при выборе сна команда `systemctl suspend` запускается только после того, как композитор подтвердил защищённое состояние экрана;
- при отсутствии `fprintd`, зарегистрированного отпечатка или поддерживаемого сенсора остаётся обычная разблокировка паролем.

В Niri откройте **Night mode → Idle timeout**, чтобы задать отдельные интервалы бездействия для затемнения экрана, выключения мониторов, блокировки и сна. По умолчанию действия срабатывают через 3, 5, 10 и 15 минут соответственно. Значение `0` отключает соответствующий таймер. Настройки сохраняются в `idle-settings.json`.

Движение мыши или нажатие клавиши снимает затемнение и включает мониторы. Перед сном панель блокирует сессию и ждёт подтверждения от композитора. Активные Wayland idle inhibitors (например, при просмотре видео) учитываются.

После установки `fprintd` зарегистрируйте отпечаток и проверьте его:

```bash
fprintd-enroll
fprintd-verify
```

Для Niri рекомендуется назначить запуск locker-а на сочетание, разрешённое даже во время блокировки. Оно позволит повторно открыть интерфейс, если процесс lock screen аварийно завершится:

```kdl
binds {
    Super+Alt+L allow-when-locked=true { spawn "bash" "-lc" "$HOME/.config/quickshell/session-action.sh lock"; }
}
```

При аварии lock screen Niri намеренно не показывает рабочий стол: сессия остаётся защищённой однотонным фоном. В таком состоянии используйте сочетание выше либо запустите `session-action.sh lock` из другой TTY с правильным `WAYLAND_DISPLAY`.

## Экран входа при загрузке

В каталоге `greeter/` находится отдельный Quickshell-интерфейс для `greetd`. Он использует тот же шрифт, цвета и форму элементов, что панель и lock screen, но запускается до пользовательской сессии. Под полем пароля можно выбрать установленный сеанс: Niri, GNOME или другую DE/WM. Список автоматически читается из `/usr/share/wayland-sessions/`, `/usr/share/xsessions/` и аналогичных каталогов `/usr/local/share/`. По умолчанию выбирается Niri, если он установлен; после успешной аутентификации запускается выбранный сеанс. Для X11-сеансов требуется `startx`.

Сначала откройте безопасный preview в текущей сессии. Он не подключён к greetd, не принимает пароль и закрывается по `Esc`:

```bash
cd ~/.config/quickshell
./install-greeter.sh preview
```

Пользователь `greeter` не имеет доступа к домашнему каталогу. Поэтому установщик автоматически копирует SF Pro из `~/.local/share/fonts/SF-Pro/` в `/usr/local/share/fonts/SF-Pro/` и обновляет системный кэш шрифтов.

Установите greeter и назначьте greetd display manager-ом для следующей загрузки:

```bash
sudo ./install-greeter.sh install "$USER"
sudo reboot
```

Установщик:

- проверяет наличие `greetd`, Cage, Quickshell и `niri-session`;
- сохраняет исходные `/etc/greetd/config.toml` и `/etc/pam.d/greetd` в `/etc/greetd/quickshell-backup/`;
- копирует greeter в `/etc/greetd/quickshell-greeter/`, доступный системному пользователю `greeter`;
- копирует скрипт поиска и запуска сеансов вместе с интерфейсом;
- устанавливает SF Pro системно, чтобы шрифт был доступен до входа пользователя;
- включает `greetd.service` вместо текущего display manager-а, не останавливая открытую графическую сессию;
- записывает имя пользователя в конфигурацию; на экране входа оно показывается как фиксированная подпись без поля ввода;
- запускает Cage без оконных декораций, поэтому у greeter-а нет рамки и кнопок управления окном.

Если установлен `fprintd` и для выбранного пользователя зарегистрирован отпечаток, проверка пальца запускается сразу при появлении greeter-а и ждёт без короткого таймаута. Если начать вводить пароль, greeter отменит ожидание сенсора и немедленно перезапустит аутентификацию через стандартный `system-local-login`; повторно прикладывать палец после пароля не нужно. На компьютере без сенсора PAM сразу показывает запрос пароля.

Чтобы перенести оформление на ноутбук, скопируйте весь каталог `~/.config/quickshell`, установите зависимости, SF Pro Rounded и Fluent Emoji 3D по инструкциям выше, зарегистрируйте отпечаток, проверьте preview и выполните ту же команду установки:

```bash
sudo pacman -S --needed - < dependencies.txt
fprintd-enroll
fprintd-verify
./install-greeter.sh preview
sudo ./install-greeter.sh install "$USER"
sudo reboot
```

После обновления интерфейса или скрипта выбора сеансов скопируйте их в `/etc/greetd` без изменения PAM и настроек службы:

```bash
sudo ./install-greeter.sh update-ui
```

После обновления выберите обои в «Оформлении». Экран блокировки берёт картинку из настроек оболочки, а для экрана входа оболочка сохраняет копию в `/var/lib/quickshell-greeter-wallpapers/`. Изменение видно при следующем открытии соответствующего экрана.

На другом компьютере после копирования каталога Quickshell выполните полную установку `sudo ./install-greeter.sh install "$USER"`. Установленные там DE/WM появятся в списке автоматически. GNOME запускается через пользовательскую шину D-Bus от `systemd`; отдельную шину через `dbus-run-session` для него создавать нельзя.

Если установленная версия greeter-а принимает отпечаток только в первые секунды после загрузки, обновите её PAM-настройки и скрипт запуска:

```bash
sudo ./install-greeter.sh update-auth
```

Команда сохраняет прежний `/etc/pam.d/greetd` в `/etc/greetd/quickshell-backup/greetd.pam.before-auth-update`. Изменение вступит в силу при следующем входе.

### Возврат к SDDM

Если greeter не запустился, перейдите в TTY через `Ctrl+Alt+F3`, войдите в систему и выполните:

```bash
cd ~/.config/quickshell
sudo ./install-greeter.sh restore-sddm
sudo reboot
```

Вернуть прежнюю конфигурацию greetd и PAM можно отдельно:

```bash
sudo ./install-greeter.sh restore-greetd-config
```

## Разрешения

Если яркость отображается, но не изменяется, добавьте пользователя в группу `video`, затем войдите в систему заново:

```bash
sudo usermod -aG video "$USER"
```

На части ноутбуков `brightnessctl` уже получает доступ через udev, и этот шаг не требуется.

## Структура

| Файл | Назначение |
|---|---|
| `shell.qml` | окна панели, общие настройки и уведомления |
| `PlayerWidget.qml`, `IslandWidget.qml`, `NotificationPopup.qml` | плеер, календарь, OSD и всплывающие уведомления |
| `ControlWidget.qml`, `ControlCenter.qml` | кнопка и содержимое панели настроек |
| `SharedSystemData.qml` | общий для всех экранов опрос календаря и системной статистики |
| `NotificationHistoryPanel.qml` | история уведомлений |
| `audio-status.pl` | текущие аудиоустройства и приложения |
| `google-calendar.pl` | загрузка и разбор iCalendar |
| `google-calendar.url` | приватная ссылка календаря, создаётся пользователем |
| `night-mode-helper.sh` | один процесс wlsunset для ночного режима |
| `lock-key-monitor.pl` | отслеживание переключений Caps Lock и Num Lock |
| `night-mode.json` | сохранённые параметры ночного режима |
| `session-action.sh` | блокировка и сон |
| `lockscreen/shell.qml` | отдельный безопасный экран блокировки |
| `lockscreen/pam.d/fingerprint` | PAM-профиль проверки отпечатка |
| `greeter/shell.qml` | экран входа через API greetd |
| `greeter/system/` | шаблоны greetd, PAM и запуска через Cage |
| `install-greeter.sh` | preview, установка greeter-а и возврат к SDDM |
| `system-stats.sh` | загрузка процессора и оперативной памяти |
| `assets/` | растровые глифы интерфейса |
| `bin/wlsunset` | fallback для ночного режима на Linux x86_64 |

## Проверка после переноса

```bash
cd ~/.config/quickshell
qmllint shell.qml PlayerWidget.qml IslandWidget.qml NotificationPopup.qml ControlWidget.qml ControlCenter.qml SharedSystemData.qml NotificationHistoryPanel.qml
qmllint lockscreen/shell.qml
qmllint greeter/shell.qml
command -v qs greetd cage niri-session nmcli bluetoothctl brightnessctl pactl perl curl fprintd-verify
```

Затем проверьте плеер, Wi-Fi, Bluetooth, звук, яркость, календарь и уведомление с быстрым ответом. Если другой демон уведомлений уже запущен, завершите его перед запуском панели: владельцем интерфейса `org.freedesktop.Notifications` может быть только один процесс.
