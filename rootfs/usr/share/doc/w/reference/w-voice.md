---
title: w-voice
section: reference
order: 0
summary: Voice input: speech to text for the assistant and dictation.
---

`w-voice` — Voice input: speech to text for the assistant and dictation.

## Usage

```
Usage: w-voice <command> [args]

Info: Voice input: speech to text for the assistant and dictation.

Commands:
  status [--porcelain]         Engine, models, recognition server, cloud key
  session [--json] [--hold]    Listen until silence or `stop` on stdin; print each
                               phrase (--json: the event stream the shell reads;
                               --hold: only `stop` ends it, for push-to-talk)
  type [--window <addr>] [--enter] [--after-lock] [-- <text>]
                               Type text (or press Enter) into the focused window
  transcribe <file.wav>        Recognise a 16 kHz mono WAV file, print the text
  config [--porcelain]         Show the effective voice settings
  config set <KEY> <value>     Change one setting in your ~/.config/w/voice.conf
  model list [--porcelain]     Local models and whether they are downloaded
  model pull <lite|standard>   Download a local model into the shared store
  serve                        Run the local recognition server (the
                               w-whisper.service user unit runs this)
  help                         Show this help

Settings (w-conf cat voice):
  ENGINE            auto (best local model) | lite | standard | cloud
  LANG              auto | ru | en | ...
  AUTOLISTEN        on | off — listen as soon as the Super+W palette opens
  PALETTE_AUTOSEND  off | 1..5 — send after that many seconds of silence
  SILENCE_STOP      off | 1..10 — stop listening after this much silence
  PREVIEW           auto | on | off — text grows while you speak
  CLOUD_PROVIDER    openrouter | openai | groq; its key: w-ai key set <name>
  CLOUD_MODEL       empty = the provider's default
  IDLE_UNLOAD       minutes before the local server frees its memory (0 = never)
  DICTATE_MODE      toggle (Super+Shift+W starts and stops) | hold (talk while held)
  DICTATE_AUTOSEND  off | 1..5 — press Enter that many seconds after dictation
  DICTATE_POSITION  bottom | top — where the dictation indicator shows
  TYPE_METHOD       type (wtype) | paste (clipboard + Ctrl+V, for picky apps)

Session control (stdin):  stop — finish the phrase, exit;  cancel — drop it, exit

Exit codes:
  0  Success
  1  Runtime error (no engine, no model, no microphone, recogniser failed)
  2  Usage error
  3  type: the window is no longer focused; nothing typed
  4  type: the screen is locked; nothing typed

Examples:
  w-voice session              # say something, the text is printed
  w-voice config set ENGINE cloud
  w-ai key set openrouter      # the cloud key, shared with the assistant
```

This page is generated from the command's own help text (w-docs-refgen). The
live version of the same text on a W machine: `w-voice help`.
