---
name: ai-voice
description: >-
  The `ai-voice` W-Pack: voice input for the assistant — the microphone in the
  Super+W palette, dictation into any field with Super+Shift+W, `w-voice` (local whisper.cpp or a cloud recogniser), the
  lite/standard models in the shared ai-models store, the per-user
  w-whisper.service, and the Voice settings in Hub → AI. Load this when the user
  asks about speaking to the assistant, dictation/typing by voice, speech
  recognition, the microphone button, recognition quality/language, or a cloud speech-to-text key — and
  `w-pack status ai-voice` reports installed.
---

# Voice input (`ai-voice`)

The user can talk to you instead of typing: in the Super+W palette the
microphone button (or `AUTOLISTEN=on`) records, the recognised text lands in the
prompt field, and Enter (or `PALETTE_AUTOSEND`) hands it to you as usual. You
receive plain text — nothing about the audio reaches you.

**Dictation** (`Super+Shift+W`, hotkey token `dictate`) types speech into the
window that had focus — any app, including a terminal with you in it. A pill at
the bottom (or top) of the screen shows the state; each finished phrase is typed
once the keys are released; Escape cancels and never reaches the window. With
the palette open the same chord toggles the palette's microphone. Typing pauses
if the focus moves, a W popup or password prompt is open, or the screen locks,
and resumes when that clears (the text is dropped after 15 s). While it listens, the
bar's microphone icon breathes; clicking it finishes the dictation like the chord does.

## Commands

- `w-voice status` — engine in use, models present, server state, cloud key.
- `w-voice config` / `w-voice config set <KEY> <value>` — the user's settings
  (`~/.config/w/voice.conf`; `w-conf cat voice` shows every layer).
- `w-voice model list` / `w-voice model pull lite|standard` — local models in
  `/var/lib/w/ai-models/whisper` (needs group `w-ai`, granted by the pack; it
  applies at the user's next login).
- `w-voice transcribe <file.wav>` — recognise a 16 kHz mono WAV file.
- `w-voice session` — listen once and print the phrases (useful to test the
  microphone from a terminal).
- `w-voice type -- <text>` — dictation's typist (wtype, or the clipboard with
  `TYPE_METHOD=paste`); exit 3 = focus moved, 4 = screen locked.

## Engines (`ENGINE`)

| Value | What | Notes |
|---|---|---|
| `auto` | standard if a GPU backend + model, else lite (never cloud) | default |
| `lite` | whisper `small`, ~190 MB | any CPU |
| `standard` | whisper `large-v3-turbo`, ~550 MB | GPU (Vulkan); slow on CPU |
| `cloud` | `CLOUD_PROVIDER`: openrouter, openai, groq | audio leaves the machine |

Cloud keys are the SAME keyring entries the assistant's profiles use: a key
stored with `w-ai key set openrouter` serves voice too. Never ask the user to
paste a key into the chat — point them to Hub → AI → Voice or `w-ai key set`.

Other keys: `LANG` (auto/ru/en…), `AUTOLISTEN` (on/off), `PALETTE_AUTOSEND`
(off/1–5 s), `SILENCE_STOP` (off/1–10 s), `PREVIEW` (auto/on/off — live text
while speaking), `IDLE_UNLOAD` (minutes before the local server frees memory).
Dictation: `DICTATE_MODE` (`toggle` — press to start, again to stop, plus
`SILENCE_STOP`; `hold` — talk while the chord is held, pauses never end it, the
text goes in at release), `DICTATE_AUTOSEND` (off/1–5 s, then Enter),
`DICTATE_POSITION` (bottom/top), `TYPE_METHOD` (type/paste).

## Troubleshooting

- No microphone button in the palette → the pack is not installed, or no engine
  resolves (`w-voice status`: `engine none`).
- "No model" → `w-voice model pull lite` (or standard).
- Local server problems → `journalctl --user -u w-whisper`; it starts on demand
  and stops itself when idle, so `inactive` is normal.
- Wrong language guesses on short phrases → set `LANG` to a fixed code.
- Dictated text missing in one app → `TYPE_METHOD=paste`; but GTK3 apps ignore
  wtype's Ctrl+V, so there keep `type` (it works).
- Hotkeys dead and Escape not reaching apps → the compositor is stuck in the
  `dictate` submap: Escape or `SUPER+CTRL+ALT+Escape` leaves it.
- Is the GPU used? `w-voice status` → `gpu_backend vulkan`; `cpu` means the
  machine has no GPU backend installed, or its GPU failed to run the model (old
  Intel graphics) and recognition moved to the CPU by itself until logout.
- Slow on a CPU → a fixed `LANG` is about twice as fast as `auto`; the `lite`
  model or the cloud engine helps too.
