# Tube2015

**Версия 1.6.1** возвращает оформление YouTube конца 2015 года. На главной один крупный ролик и три справа. Кнопка меню находится справа от логотипа. Под плеером длинные заголовки переносятся, рядом с каналом видны кнопка подписки и число подписчиков, если его показывает YouTube. Кнопка **2015** включает и выключает тему, луна и солнце переключают палитру.

**[Скачать последнюю версию](https://github.com/youngrich69/Tube2015/releases/latest)** · [Все версии](https://github.com/youngrich69/Tube2015/releases) · [Сообщить об ошибке](https://github.com/youngrich69/Tube2015/issues)

| Браузер | Система | Скачать |
| --- | --- | --- |
| Chrome, Opera, Opera GX, Edge, Brave с помощником установки | Windows | [Tube2015-Setup-Windows.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-Setup-Windows.zip) |
| Safari с Userscripts и помощником установки | macOS | [Tube2015-Setup-Safari.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-Setup-Safari.zip) |
| Chrome, Chromium, Opera, Opera GX, Edge, Brave | Windows, macOS или Linux, если доступен браузер | [Tube2015-Chrome-Opera.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-Chrome-Opera.zip) |
| Safari с Userscripts | macOS | [Tube2015.user.js](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015.user.js) |
| Firefox с менеджером пользовательских скриптов | Windows, macOS или Linux | [Tube2015.user.js](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015.user.js) |

Выберите один файл для своего браузера. Архивы **Source code** в GitHub предназначены для разработчиков. Для Windows и Linux используется общий пакет Manifest V3.

## Установка

### Windows с помощником установки

1. Распакуйте **[Tube2015-Setup-Windows.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-Setup-Windows.zip)**. Оставьте внутренний ZIP рядом с `Install-Windows.cmd` и запустите этот файл. Права администратора не нужны.
2. Выберите установленный браузер. Помощник откроет страницу расширений и выделит папку `Extension` в Проводнике.
3. Включите **Режим разработчика**, нажмите **Загрузить распакованное расширение** и выберите `%LOCALAPPDATA%\Tube2015\Extension`. Обновите YouTube через **Ctrl+R**.

Если страница расширений не открылась, введите в адресную строку `chrome://extensions`, `edge://extensions`, `opera://extensions` или `brave://extensions`. При повторной установке помощник сохраняет предыдущую копию в `%LOCALAPPDATA%\Tube2015`. Для обновления уже подключённой папки нажмите кнопку перезагрузки на карточке Tube2015.

В архив входит `Test-Tube2015-Edge.html`. Если хотите проверить логику расширения без сети, откройте этот файл в Edge. Он выполняет 11 проверок на локальных примерах без установки. Чтобы проверить работу на YouTube, подключите расширение, откройте видео с длинным описанием и разверните текст. Затем выберите другой ролик в рекомендациях и убедитесь, что описание сменилось.

### Chrome, Opera, Edge и Brave вручную

1. Скачайте **Tube2015-Chrome-Opera.zip** и распакуйте его в постоянную папку. Внутри должен лежать файл `manifest.json`.
2. Откройте страницу расширений. Вставьте в адресную строку `chrome://extensions`, `opera://extensions`, `edge://extensions` или `brave://extensions`.
3. Включите **Режим разработчика** и нажмите **Загрузить распакованное расширение**. Выберите папку с `manifest.json`.
4. Обновите [YouTube](https://www.youtube.com/). Не перемещайте папку, пока расширение подключено.

### Safari на Mac

1. Установите [Userscripts из App Store](https://apps.apple.com/app/id1463298887). Откройте приложение и найдите папку **Save Location**.
2. Распакуйте **[Tube2015-Setup-Safari.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-Setup-Safari.zip)** и запустите `Install-Safari.command`. Если появится диалог, выберите папку из **Save Location**. При замене старой версии помощник сохраняет её копию.
3. В Safari откройте **Настройки → Расширения**, включите **Userscripts** и разрешите доступ к [YouTube](https://www.youtube.com/). Обновите вкладку через **⌘R**.

Для ручной установки сохраните [Tube2015.user.js](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015.user.js) в **Save Location** и выполните шаг 3. Оставьте в папке одну активную копию скрипта.

### Отдельное окно на Mac с Apple Silicon

**[Tube2015-macOS-arm64.zip](https://github.com/youngrich69/Tube2015/releases/latest/download/Tube2015-macOS-arm64.zip)** — экспериментальная сборка для macOS 14 и новее. У приложения локальная подпись ad hoc, нотарификации Apple нет. macOS может заблокировать запуск. Для оформления обычного Safari достаточно Userscripts.

Распакуйте архив целиком. В `Tube2015.app` можно открыть YouTube в приватном окне WebKit без входа в Google и без переноса сеанса Safari. Тема уже встроена. По умолчанию окно работает без прокси.

- Для запуска с локальным прокси откройте `Tube2015-SpoofDPI.command`. Если SpoofDPI отсутствует, помощник предложит установить его через [Homebrew](https://formulae.brew.sh/formula/spoofdpi) с вашего согласия. Оставьте Терминал открытым. После закрытия окна помощник остановит свою копию SpoofDPI.
- Для ручной настройки запустите `spoofdpi --config ./spoofdpi.toml` из папки архива и выберите этот файл через **Импорт TOML…** в приложении. Импорт читает только параметры подключения к локальному прокси.

Прокси применяется к YouTube и его медиаресурсам в отдельном окне. Safari и системные настройки сети остаются без изменений. Доступность видео зависит от сети. Запуск с настоящим SpoofDPI в этой версии не проверяли.

### Firefox

Установите [Violentmonkey](https://addons.mozilla.org/firefox/addon/violentmonkey/). Скачайте **Tube2015.user.js**, откройте его в текстовом редакторе и целиком скопируйте в новый скрипт в менеджере. Сохраните скрипт и обновите YouTube. Не запускайте одновременно две копии темы.

## Обновления

Сохраните [ссылку на последнюю версию](https://github.com/youngrich69/Tube2015/releases/latest). Чтобы получать уведомления на GitHub, выберите **Watch → Custom → Releases** вверху страницы репозитория.

Обновление устанавливается вручную. Для Chromium замените содержимое подключённой папки файлами из свежего ZIP и нажмите кнопку перезагрузки расширения. В Userscripts замените старый файл с тем же именем. В других менеджерах обновите содержимое существующего скрипта. Затем перезагрузите вкладки YouTube.

## Доступ и реклама

Тема работает на `www.youtube.com` и `youtube.com`. Она не меняет YouTube Music, Studio, мобильный сайт и плееры, встроенные на другие сайты. Настройки хранятся в браузере.

**Описание ролика.** Под кнопками видео видны дата и начало текста. Нажмите **Показать ещё** (Show more) или **…ещё** (…more), чтобы прочитать весь текст. Кнопка **Свернуть** (Show less) вернёт краткий вид. Если под видео уже есть описание YouTube, тема сохраняет его и штатные кнопки. Если YouTube переместил описание в боковую панель, Tube2015 берёт данные из страницы текущего видео. При переходе без перезагрузки, когда данные недоступны, тема один раз запрашивает страницу этого же видео на YouTube без cookie и без адреса перехода. При недоступности текста остаётся штатная вкладка YouTube. Описание другого ролика не используется.

**Оценки видео.** При включённой теме на страницах роликов и трансляций с кнопками оценок Tube2015 автоматически запрашивает данные у [Return YouTube Dislike](https://returnyoutubedislike.com/). Сервис получает ID ролика в GET-запросе и видит IP-адрес подключения. Tube2015 не передаёт ему ваши голоса. Числа и доли голосов приблизительные. Наведите курсор на шкалу, чтобы увидеть проценты. Если данных нет, остаются штатные кнопки YouTube. Отключение темы кнопкой **2015** прекращает новые запросы.

**Реклама.** При включённой теме [SamovarVPN](https://t.me/samovarvpn_bot) виден на всех поддерживаемых страницах YouTube. На главной баннер расположен над темами, на остальных страницах он занимает часть шапки. В полноэкранном режиме баннер скрыт. Отдельной кнопки закрытия нет. Telegram открывается по нажатию. Расширение не подключает VPN и не меняет тариф оператора.

## Разработка

Для сборки нужны Node.js, `zip` и `unzip`. Зависимости npm устанавливать не требуется. Из корня проекта выполните

```sh
node tools/pack.mjs
node tests/extension.mjs
node tests/ratings-api.mjs
node tools/check-edge.mjs
```

Готовые файлы появятся в `dist/Tube2015-Chrome-Opera.zip` и `Tube2015/Tube2015.user.js`. Скрипт `tools/check-edge.mjs` создаёт локальную страницу `.work/v161/Test-Tube2015-Edge.html` из содержимого ZIP. Общая версия задаётся в `extension/manifest.json`. В релизах сохраняйте имена файлов, чтобы ссылки на скачивание продолжали работать.

<details>
<summary>Как устроена тема, архивные материалы и дополнительные тесты</summary>

## Страница просмотра и главная

За основу взяты [страница ролика](https://www.webdesignmuseum.org/uploaded/fullscreen-others/2015/youtube-2015-03.jpg) и [главная YouTube за декабрь 2015 года](https://www.pagerewind.com/youtube/img/2015.webp). В двухколоночном режиме ширина основного блока ограничена 854 или 640 пикселями в зависимости от окна. Боковая колонка занимает до 400 пикселей с превью 120 × 68. В режиме «Театр» сохраняется широкая полоса плеера высотой до 720 пикселей и 70% окна. В полноэкранном режиме эти ограничения отключаются.

Заголовок, канал с кнопкой подписки и действия занимают отдельные строки. При наличии оценок шкала показывает долю лайков от общего числа голосов. При нуле голосов шкала скрыта. Варианты YouTube с другим расположением метаданных могут отличаться. Тема сохраняет штатные кнопки и меню, современные разделы и ссылки на каналы.

В [декабрьском архиве](https://www.pagerewind.com/youtube/img/2015.webp) видны пять роликов в ряду. В [материалах YouTube Rewind 2015](https://mir-s3-cdn-cf.behance.net/project_modules/max_1200_webp/489f6b58439595.5a00a4e9bf6ad.png) их шесть. Обе версии сохраняют центрирование и одинаковый размер обложек. Размеры восстановлены по пропорциям снимков. Переключение между ними зависит от доступного места рядом с меню. При ширине от 1290 пикселей в современных браузерах помещается лента шириной 1262 пикселя, ниже этого порога она сужается до 1056 пикселей или меньше. При поддержке только базовых функций CSS ширина меняется плавно. Кнопка меню стоит справа от логотипа, регион берётся из интерфейса YouTube.

Если в начале идут четыре обычных ролика с подходящей разметкой, слева выводится превью 402 × 226, рядом подпись, справа три превью около 122 × 69. Дальше идут группы рекомендаций с заголовками и рядами до шести роликов. Название выбранной темы берётся из фильтра YouTube. Кнопки подписки остаются в тех блоках, где их предоставляет сайт. Если имя автора уже ведёт на канал, лишняя аватарка скрывается. На компьютере меню карточки появляется при наведении и с клавиатуры, на сенсорном экране оно доступно постоянно. Короткие ряды перед Shorts и другими разделами заполняют ширину ленты. Например, если после верхней подборки остаются два ролика, каждый занимает половину ряда. При подгрузке видео и изменении ширины окна сетка перестраивается с сохранением порядка рекомендаций.

## Шрифт

Интерфейс ориентирован на вторую половину 2015 года. [The Next Web](https://thenextweb.com/news/did-you-notice-youtubes-new-font) и [9to5Google](https://9to5google.com/2015/05/13/youtube-new-font-today/) зафиксировали переход YouTube с Arial на Roboto 13 мая. Сборки содержат Roboto 2.137 в WOFF с латиницей и кириллицей. Файлы в tools/roboto распространяются с Apache License 2.0, её текст включён в обе сборки. При недоступности встроенных шрифтов остаются Roboto сайта и Arial. Текст набран с весом 400, заголовки главной с весом 500, рекомендации сбоку с весом 700. На пяти строках [архивного фрагмента Chrome](https://googlesystem.blogspot.com/2015/05/youtube-switches-to-roboto.html) при 13 px средняя разница ширины у Roboto 700 составила 0,8 px. Это сравнение растров. Точный файл шрифта и все стили того времени из снимка установить нельзя.

## Исходники и сборка

В папке `extension` находятся общие исходники. `theme.css`, `feed.css` и `watch.css` задают базовый вид, `dark.css` меняет палитру, `comments.css` оформляет ветки. В guide.css находятся стили навигации. За размеры колонок и расположение действий отвечает classic-watch.css, за список рекомендаций отвечает related.css. Подписи кнопок и расположение баннера задаёт `content.js`. Стили действий находятся в `actions.css`. Запросы оценок обрабатывает `ratings-api.js`, за показ счётчиков отвечает `ratings.js`. Тесты запросов используют локальные ответы. Оформление баннера задаёт `samovar.css`. Сборщик встраивает 12 таблиц кадров из `tools/samovar/` и два статичных изображения в `samovar-art.js`. Он также генерирует локальный `fonts.js`. Для Userscripts генератор добавляет метаданные и встраивает эти же стили. Для дополнительных проверок в WebKit на Mac выполните команды после сборки.

```sh
mkdir -p .work
swift -module-cache-path /tmp/tube15-modules tests/webkit.swift
swift -module-cache-path /tmp/tube15-modules tests/feed.swift
swift -module-cache-path /tmp/tube15-modules tests/watch.swift
swift -module-cache-path /tmp/tube15-modules tests/watch-modern.swift
swift -module-cache-path /tmp/tube15-modules tests/actions.swift
swift -module-cache-path /tmp/tube15-modules tests/description.swift
swift -module-cache-path /tmp/tube15-modules tests/comments.swift
swift -module-cache-path /tmp/tube15-modules tests/overflow.swift
swiftc -parse-as-library native/ProxyProfile.swift tests/profiles.swift -o .work/profiles
.work/profiles
```

Дополнительная проверка с установленными Playwright и Chromium — `node tests/mv3-smoke.cjs extension tests/sample.html`. Тест использует временный профиль и локальный HTML вместо сетевых страниц. Сценарии описания с распакованным расширением запускаются командой `node tests/description-chromium.cjs extension`.

На Mac с Xcode команда `bash tools/build-native.sh` создаёт в `dist/` экспериментальное приложение для Safari с локальной подписью. Для установки через Userscripts оно не требуется.

[Инструкция Chrome](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world) · [Инструкция Opera](https://help.opera.com/en/extensions/testing/) · [Режим разработки Safari](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension)

Оригинальная сцена маскота Blender в этот репозиторий не входит. Скрипт `tools/render-samovar.py` создаёт отдельную сцену в памяти и пишет 144 кадра в `.work/action`. Исходная сцена на диске не меняется. Запускать в Blender в фоновом режиме из корня проекта с `--disable-autoexec` и параметром `--python tools/render-samovar.py`. Затем выполните `zsh tools/encode-samovar.zsh` с установленными утилитами WebP и `node tools/pack.mjs`. Обычная пересборка расширения использует готовые WebP и не требует Blender.

</details>
