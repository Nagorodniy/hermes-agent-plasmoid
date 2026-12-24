# Hermes Agent — плазмоид для KDE Plasma 6

[![Release](https://img.shields.io/github/v/release/Nagorodniy/hermes-agent-plasmoid)](https://github.com/Nagorodniy/hermes-agent-plasmoid/releases)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or-later-blue.svg)](LICENSE)

[English](README.md) · **Русский**

Десктопный дашборд для [Hermes Agent](https://hermes-agent.nousresearch.com/) на KDE Plasma 6: статус шлюза, активная модель, расход токенов за сегодня и последние чаты — в тёмной «стеклянной» карточке с янтарно-фиолетовым градиентом в тон приложению Hermes и низкополигональным обоям.

![Рабочий стол](screenshots/desktop.png)

| Русский интерфейс | English UI |
| --- | --- |
| ![Виджет (ru)](screenshots/widget-ru.png) | ![Виджет (en)](screenshots/widget-en.png) |

## Возможности

- **Статус шлюза** — `Онлайн`, `Работает` (идёт ход агента) или `Офлайн` по `~/.hermes/gateway_state.json` с проверкой живого PID.
- **Модель и провайдер** — `model.default` и `model.provider` из `~/.hermes/config.yaml`.
- **Метрики за сегодня** — токены (вход/выход), процент и объём чтений из кэша, число чатов; подробности — в подсказке при наведении на плитку.
- **Последние чаты** — до 5 непустых сессий из `~/.hermes/state.db` (открывается только на чтение): заголовок в две строки, время последней активности, число сообщений, токены. Зелёная точка — чат активен прямо сейчас. Клик по строке открывает Hermes.
- **Действия** — **Открыть Hermes** запускает `hermes desktop --skip-build` (уже открытое окно поднимается, дубль не создаётся), кнопка терминала открывает `hermes chat` в новой вкладке Konsole (или через `xdg-terminal-exec`), третья кнопка сразу обновляет данные.
- **Режим панели** — на панели сворачивается в компактную иконку «H» со статусной точкой; клик открывает полную карточку.
- **Настройки** — интервал обновления (5–300 с), показывать ли последние чаты, их количество (1–5), свой каталог Hermes.
- **Локализация** — русский и английский, выбирается по языку системы/Plasma.
- **Без сети** — виджет только читает локальные файлы Hermes и запускает локальные команды.

## Требования

| Компонент | Требование |
| --- | --- |
| Рабочий стол | KDE Plasma 6 (разработано и проверено на Plasma 6.8.4, CachyOS/Arch; должно работать на 6.0+) |
| Python | Python 3.9+ только со стандартной библиотекой (`sqlite3`, `json`, `urllib.parse`). Никаких pip-пакетов |
| Hermes Agent | Установлен локально, каталог по умолчанию `~/.hermes` (или свой путь в настройках) |
| Терминал | `konsole` (по умолчанию в KDE) или `xdg-terminal-exec`; необязательно |
| Иконка | Иконка `hermes` из установленного десктоп-приложения Hermes (нужна только для списка виджетов) |

## Установка

### Из релиза (рекомендуется)

1. Скачайте `org.viktor.hermesagent.plasmoid` со страницы [Releases](../../releases).
2. Установите — через GUI (**правый клик по рабочему столу → Добавить виджеты… → Получить новые виджеты → Установить виджет из файла…**) или в терминале:

   ```bash
   kpackagetool6 --type Plasma/Applet --install org.viktor.hermesagent.plasmoid
   ```

   Для обновления уже установленного виджета используйте `--upgrade` вместо `--install`.
3. Если виджет не появился, перезапустите оболочку:

   ```bash
   systemctl --user restart plasma-plasmashell.service
   ```

4. Добавьте виджет: **правый клик по рабочему столу → Добавить виджеты… → Hermes Agent** или из терминала:

   ```bash
   qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
     'desktops()[0].addWidget("org.viktor.hermesagent", 2112, 64, 0)'
   ```

   Числа — координаты левого верхнего угла и номер экрана; после добавления виджет можно перетащить.

### Из исходников

```bash
git clone https://github.com/Nagorodniy/hermes-agent-plasmoid.git
cd hermes-agent-plasmoid
make check        # проверка metadata, скриптов, конфига и переводов
make install      # собирает .plasmoid и устанавливает/обновляет его
systemctl --user restart plasma-plasmashell.service
```

Цели `make`: `check`, `translations`, `package`, `install`, `uninstall`, `clean`. Пакет собирается в `dist/org.viktor.hermesagent.plasmoid`.

### Удаление

```bash
kpackagetool6 --type Plasma/Applet --remove org.viktor.hermesagent
```

## Настройки

Правый клик по виджету → **Настроить Hermes Agent…**

| Параметр | По умолчанию | Описание |
| --- | --- | --- |
| Обновление | 15 с | Интервал опроса данных (5–300 с) |
| Последние чаты | вкл. | Показывать список последних чатов |
| Количество чатов | 3 | Сколько чатов показывать (1–5) |
| Каталог Hermes | пусто | Путь к каталогу Hermes; пусто — `~/.hermes`. Если поле пустое, учитывается и `$HERMES_HOME` |

## Как это устроено

- `contents/scripts/hermes_status.py` читает `gateway_state.json`, `config.yaml` и `state.db` (SQLite в режиме `mode=ro`, без записи) и печатает один JSON-объект. Скрипт не падает: ошибки возвращаются как JSON (`code`: `not_installed`, `no_db`, `db_error`, `internal`).
- `contents/scripts/hermes_action.py` запускает приложение в отдельной сессии; если `hermes` не найден — показывает уведомление вместо тихого отказа.
- `contents/ui/main.qml` опрашивает скрипт через `Plasma5Support.DataSource` (executable engine) и рисует всё сам (`Plasmoid.backgroundHints: NoBackground`), поэтому виджет одинаково выглядит на любом Plasma-стиле и наследует системный шрифт и масштаб.
- Данные никуда не отправляются: нет сетевых запросов, телеметрии и записи в `~/.hermes`.

## Локализация

Строки интерфейса используют английские `msgid`; русский перевод лежит в `po/ru.po` и компилируется в `contents/locale/ru/LC_MESSAGES/plasma_applet_org.viktor.hermesagent.mo`.

Чтобы добавить язык: скопируйте `po/ru.po` в `po/<lang>.po`, переведите `msgstr`, соберите `msgfmt --check -o contents/locale/<lang>/LC_MESSAGES/plasma_applet_org.viktor.hermesagent.mo po/<lang>.po` и добавьте файл в репозиторий. `python3 tools/check.py` проверяет, что для каждой строки `i18n()` в QML есть перевод.

## Структура проекта

```
metadata.json                 метаданные KPackage (Plasma/Applet)
contents/
  ui/main.qml                 вёрстка и логика (PlasmoidItem + inline-компоненты)
  ui/ConfigGeneral.qml        страница настроек
  config/main.xml|config.qml  схема kcfg и модель настроек
  scripts/hermes_status.py    снимок состояния Hermes (только чтение)
  scripts/hermes_action.py    открыть приложение / чат в терминале
  images/*.svg                логотип-H и глиф чата
  locale/ru/.../*.mo          скомпилированный русский каталог
  preview.png                 превью для списка виджетов
po/ru.po                      исходник русского перевода
tools/check.py|build.py       проверка и сборка .plasmoid
screenshots/                  изображения для README
Makefile                      check / package / install / uninstall
ci/                           шаблоны GitHub Actions (скопировать в .github/workflows)
```

## Если что-то не работает

- **«Hermes Agent не найден в ~/.hermes»** — Hermes не установлен для этого пользователя или лежит в другом месте. Установите Hermes Agent или укажите путь в настройках виджета.
- **Статус «Офлайн», но чаты видны** — шлюз не запущен; запустите Hermes (приложение или `hermes gateway run`). Чаты всё равно читаются из `state.db`.
- **«Открыть Hermes» ничего не делает / уведомление про `hermes`** — убедитесь, что `hermes` есть в `PATH` (виджет также проверяет `~/.local/bin`).
- **Виджет не появился после установки** — перезапустите оболочку: `systemctl --user restart plasma-plasmashell.service`.
- **Пустая карточка после обновления Plasma** — посмотрите `journalctl --user -u plasma-plasmashell -n 50` на ошибки QML и создайте issue.

## Дисклеймер

Это неофициальный виджет сообщества. Он не связан с Nous Research и не одобрен ею. «Hermes» и «Hermes Agent» — названия их соответствующих авторов.

## Лицензия

[GPL-3.0-or-later](LICENSE) © 2026 Viktor
