---
title: w-voice
section: reference
order: 0
summary: Голосовой ввод: речь в текст для ассистента и диктовки.
---

`w-voice` — Голосовой ввод: речь в текст для ассистента и диктовки.

## Использование

```
Использование: w-voice <команда> [аргументы]

Info: Голосовой ввод: речь в текст для ассистента и диктовки.

Команды:
  status [--porcelain]         Движок, модели, сервер распознавания, ключ облака
  session [--json] [--hold]    Слушать до тишины или `stop` в stdin; печатать
                               фразы (--json: поток событий для шелла;
                               --hold: только `stop` завершает, режим удержания)
  type [--window <addr>] [--enter] [--after-lock] [-- <text>]
                               Напечатать текст (или Enter) в окно с фокусом
  transcribe <file.wav>        Распознать WAV-файл 16 кГц моно, напечатать текст
  config [--porcelain]         Показать действующие настройки голоса
  config set <KEY> <value>     Изменить настройку в ~/.config/w/voice.conf
  model list [--porcelain]     Локальные модели и скачаны ли они
  model pull <lite|standard>   Скачать локальную модель в общее хранилище
  serve                        Запустить локальный сервер распознавания (его
                               запускает user-юнит w-whisper.service)
  help                         Показать эту справку

Настройки (w-conf cat voice):
  ENGINE            auto (лучшая локальная) | lite | standard | cloud
  LANG              auto | ru | en | ...
  AUTOLISTEN        on | off — слушать сразу при открытии палитры Super+W
  PALETTE_AUTOSEND  off | 1..5 — отправить после стольких секунд тишины
  SILENCE_STOP      off | 1..10 — перестать слушать после такой тишины
  PREVIEW           auto | on | off — текст растёт по ходу речи
  CLOUD_PROVIDER    openrouter | openai | groq; ключ: w-ai key set <имя>
  CLOUD_MODEL       пусто = модель провайдера по умолчанию
  IDLE_UNLOAD       минут до выгрузки локального сервера (0 = никогда)
  DICTATE_MODE      toggle (Super+Shift+W — старт и стоп) | hold (говорить, держа)
  DICTATE_AUTOSEND  off | 1..5 — нажать Enter через столько секунд после диктовки
  DICTATE_POSITION  bottom | top — где показывать индикатор диктовки
  TYPE_METHOD       type (wtype) | paste (буфер + Ctrl+V, для капризных программ)

Управление сессией (stdin):  stop — дописать фразу, выйти;  cancel — бросить

Коды выхода:
  0  Успех
  1  Ошибка выполнения (нет движка, модели, микрофона, сбой распознавания)
  2  Ошибка вызова
  3  type: окно потеряло фокус; ничего не напечатано
  4  type: экран заблокирован; ничего не напечатано

Примеры:
  w-voice session              # скажите что-нибудь — текст будет напечатан
  w-voice config set ENGINE cloud
  w-ai key set openrouter      # ключ облака, общий с ассистентом
```

Эта страница генерируется из собственной справки команды (w-docs-refgen). Живая
версия того же текста на машине с W: `w-voice help`.
