---
name: w-packs
description: >-
  Optional software bundles (W-Packs) — opt-in add-ons by direction (containers,
  dev, office, graphics, 3d, gaming, …) installed on top of the base system with `w-pack`. Load this when
  the user wants to see, install, or reason about optional bundles. Operating an
  already-installed bundle is covered by that bundle's own skill (skills/<bundle>).
sources:
  - path: .claude/library/packs.md
    sha256: fe18451b02e6b2c0677a3563fb8dcadd61c123d49c09cea47ab5d2450b3562db
tools:
  - w_pack_list
  - w_pack_status
  - w_pack_install
  - w_pack_upgrade
---

# W-Packs

W installs in two layers. The **base** (`apply.sh`) is must-have — the session,
theme, shell, security — and is always present. **W-Packs** are the second layer:
**opt-in bundles by direction** that not everyone needs.

- A bundle is named by *direction*, not by tool: `containers` (not `podman`),
  `gaming` (not `steam`). The user picks a capability; the engine is an
  implementation detail. Where the ecosystem itself *is* the choice, its own name is
  the direction — `flatpak` (the sandboxed-app channel), `bitwarden` (that vendor's
  desktop app wired into W's slots), `telegram` (the messenger with a W palette;
  messengers are alternatives by network, so there is no "messengers" bundle).
- A bundle is **self-contained**: one directory under `/usr/share/w/packs/<bundle>/`
  carries everything it needs — packages, config, its w-style theme axis, its AI
  knowledge, its MCP servers (if its software speaks MCP), and a setup step.
  Installing it wires all of that up; the base system carries zero references to
  bundle software.

## The `w-pack` command

```
w-pack list                  # available bundles + state (add --porcelain to parse)
w-pack status [<bundle>]     # what is installed (all, or one bundle)
sudo w-pack install <bundle> # install: packages + config + w-style + setup
w-pack setup <bundle>        # set an installed bundle up for MY account (no sudo)
sudo w-pack refresh [<b>]    # re-apply INSTALLED bundles, no package operations
w-pack outdated [<b>]        # engines installed OUTSIDE pacman vs their target version
sudo w-pack upgrade [<b>]    # move them: plan, one question, auto-rollback on failure
sudo w-pack remove <bundle>  # undo W's wiring for it (packages stay by default)
w-pack unsetup <bundle>      # undo only MY account's layer (no sudo)
```

- **`install` needs root** (it installs packages and touches system paths) and is
  **idempotent** — re-running re-applies safely. Heavy bundles (AUR builds) take a
  while. Dependencies between bundles are resolved automatically.
- **`install` needs an up-to-date system.** New packages on an outdated system end in
  404s or a partial upgrade, so pending repo updates are installed first, in full,
  after one question. Without a terminal (`w_pack_install`) it **refuses** instead:
  run `w_system_update` plan → user's go-ahead → apply, then retry the install. Never
  work around it with `pacman -Sy`. AUR updates do not block it. If the kernel or
  graphics driver was updated, tell the user a reboot is owed.
- To revert a bundle's *config* to the W default **without removing it**, use
  `w-reset <bundle>` — it restores from the bundle's own staged tree, backing up
  the current copies first, and needs no root for your own home.
- Bundles are also offered at install time (the TUI bundle checklist) and installed
  on first boot — so a fresh machine can arrive with the chosen bundles ready. Bundles
  are independent there: one failing (typically a mirror/DNS timeout) does not stop the
  rest; `/var/log/w/firstboot.log` ends with `bundle(s) failed: <names>` and the fix is
  simply `sudo w-pack install <name>` for each one listed.
  **Exception:** a bundle can set `INSTALLER=off` in its `meta.conf` to hide itself
  from that TUI checklist only — everywhere else (`w-pack list/install/status`,
  this skill, the Hub) it is a normal bundle. Used for bundles that only make sense
  from an already-running system (e.g. `ai-extra`, an advanced local-AI stack) —
  never suggest installing one of these during the OS install flow itself.

## Bundles that no catalogue lists

A bundle can also declare `AUDIENCE="maintainer"` in its `meta.conf`. That is a
different statement from `INSTALLER=off`: it says the bundle is **not product
software at all** — it equips a machine to develop W itself. Such a bundle is
absent from *every* catalogue: the installer checklist, the Hub, and the list
`w_pack_list` returns to you.

Two consequences that matter when you answer a user:

- **`w-pack list` is not the whole tree.** `w-pack list --all` is. If a user asks
  about a bundle by a name you cannot find, that is the first thing to check —
  do not tell them the bundle does not exist.
- **It reappears once installed.** The hiding stops at installation, deliberately:
  a catalogue may decline to *offer* something, but a machine must always be able
  to say what is *on* it. So anything `w-pack list` does show is genuinely there.

Do not suggest installing a maintainer bundle to someone who is using W. It is
build and release tooling for the distribution, useful only to someone working on
W itself, and it is hidden precisely so it is not offered.

## Removing a bundle

**`w-pack remove` does not mean "uninstall the software".** `pacman` has always
been able to do that. What only W can undo is what only W did: the install state,
the W-owned config, the bundle's w-style theme axes, its curated skill, and
whatever its `setup.sh` did imperatively (enabled a service, installed a package
outside `pkgs.txt`, created a symlink).

**This matters when a user says "I removed X by hand".** Uninstalling a bundle's
packages with `pacman` alone does not stick: `packs.json` still says installed, so
the next `w-sync update` runs `w-pack refresh`, which replays the bundle's
`setup.sh` and puts it back — for `ai-extra` that means reinstalling Ollama,
re-enabling its service and re-pulling a 635MB model. If someone reports a bundle
"coming back", this is why, and `sudo w-pack remove <bundle>` is the fix.

What remove does **not** touch, by design — say so plainly rather than offering to
work around it:

- **Packages stay.** The exact `pacman -Rns …` line is printed (already minus
  anything another installed bundle still lists); `--packages` runs it instead.
- **Data is never deleted** — model stores, image stores, toolchains, installed
  Flatpak apps. Their paths and sizes are printed; deleting them is the user's
  call, and some are btrfs subvolumes that need `btrfs subvolume delete` rather
  than `rm -rf`.
- **`user`-class config stays** and is listed at the end. With the packages still
  installed, deleting a user's own settings for software that is still there would
  be damage, not a rollback.

`remove` **refuses** while another installed bundle declares it in `DEPS`, naming
the dependents — remove those first.

**`unsetup` is the rootless half**, and the exact counterpart of `setup`: it undoes
one account's layer and leaves the machine (and everyone else on it) with the
bundle. That is what a non-admin wants when they no longer use a bundle someone
else installed. `w-pack setup <bundle>` puts them back any time.

## Two layers: the machine's and yours

A bundle is installed **once per machine** but used **per account**, so it has two
halves and each has its own state:

| Layer | What | State | Who |
|---|---|---|---|
| Machine | packages, system config, services, theme axes | `/var/lib/w/packs.json` | root, once |
| Per-user | the bundle's tools and config in a home (e.g. `ddgs` in `~/.local/bin`) | `~/.local/state/w/packs.json` | that account, rootless |

So on a machine with several accounts there are **three** states, not two, and
`w-pack list` names them:

```
[installed]  ready for you
[machine  ]  on this machine, but NOT set up for your account  ->  w-pack setup <b>
[         ]  not on this machine                               ->  sudo w-pack install <b>
```

`w-pack list --porcelain` gives the same thing as
`<name> TAB <machine:yes|no> TAB <user:yes|no|n/a> TAB <description>`; `n/a` means
the bundle has no per-user layer at all, so nothing needs setting up for anyone.

**This matters when answering "is X installed?"** — machine-wide "yes" does not mean
the person asking has the bundle's user-side tools. Read the per-user column before
answering, and if it says no, the fix is one un-privileged command:

```
w-pack setup <bundle>      # no sudo, no polkit — it writes only your own home
```

A bundle someone else installed is deliberately **not** set up for everyone
automatically: that would spend a person's disk and network on a choice they never
made. Nothing is broken when you see `[machine]` — it is an honest "not yet".

If the bundle is not on the machine at all, its machine half needs an administrator
(`sudo w-pack install <bundle>`). Say so plainly rather than suggesting workarounds;
a non-admin cannot install packages, and `w-pack` will tell them the same thing.

## Operating an installed bundle

When a bundle is installed, its knowledge is **curated into this knowledge base as
its own skill** (`skills/<bundle>/SKILL.md`) — for example `skills/containers`. That
skill is the single source of truth for how to *use* the bundle (its CLIs, common
operations, gotchas, reset).

There are **no dedicated per-bundle MCP tools in `w-mcp`** by design. Operate a
bundle with its documented commands through your normal shell — rootless,
user-scope operations (e.g. `docker ps`, `podman logs`, `systemctl --user start …`)
need no privilege and no special tool. Reach for a privileged W tool only when the
operation genuinely needs root.

A bundle **may bring its own MCP server(s)** instead — third-party servers for the
software it installs, registered through the `mcp.d` channel
(`/usr/share/w/ai/mcp.d/<name>.conf`, put there by `w-pack install`, taken away by
`w-pack remove`). `w-ai` hands every registered server to whichever host it
launches, so those tools simply appear in your session next to `w_*`. The
`graphics` bundle is the first: an Inkscape server (`mcpinkscape`, typed SVG
drawing/export tools) and a GIMP bridge (`gimpmcp`, Python inside a running
GIMP + viewport screenshots); `3d` adds a Blender server (`mcp-for-blender`,
bpy code inside a running Blender, safe mode on); `audio` registers Ardour's
own built-in server by URL — it answers only while the user has switched it on
in Ardour (see `skills/audio`). Two rules follow from how stdio servers are installed:

- They are **per account** (a uv tool in `~/.local/bin`, a plug-in in
  `~/.config`), so a server is offered only when its files exist for the
  account running `w-ai`. If the bundle is `[machine]` for someone, or `w-ai
  status` shows `MCP extra: … (missing)`, the fix is `w-pack setup <bundle>` — no
  sudo — and a fresh `w-ai` launch (the flags are computed per launch).
- They are the bundle's, not W's: how to use them is in that bundle's own skill
  (`skills/<bundle>`), including any manual step the software needs (the GIMP
  bridge must be started inside GIMP each session).

## MCP tools

When `w-mcp` is connected:

- `w_pack_list` — bundles available on this machine, each with its machine state
  **and** whether it is set up for the invoking account. *Read.*
- `w_pack_status` — install state (all, or one bundle), including the per-account
  line. *Read.*
- `w_pack_install` — install a bundle. **Privileged** — goes through W's polkit
  prompt and is audited, like every Tier-2 action. It can be switched off in
  `ai.conf` (`W_AI_TOOL_PACKS`); if disabled, tell the user which switch to flip
  rather than working around it.
- `w_pack_upgrade` — move a bundle's engine installed outside pacman (comfyui,
  invokeai). `plan` is read-only; `apply` is **privileged** (polkit, audited) and
  sits behind the same `W_AI_TOOL_PACKS` switch. Procedure below.

There is deliberately **no MCP tool for `w-pack setup`** or `unsetup`: both are
rootless and touch only the caller's own home, so they need no OS-enforced
privilege — run them through your normal shell, the same way you would any other
user-scope command.

There is also **no MCP tool for `w-pack remove`**: removal stays something a person
performs, not something you actuate. Tell the user the exact command (`sudo w-pack
remove <bundle>`, plus `--packages` if they want the packages gone too) and let them
run it — or point them at **Hub → Packs**, where every bundle that is on the machine
carries a Remove button. The panel asks for confirmation first and then offers the
choice the command makes explicit: take it off the machine (needs an administrator)
or undo only their own account's layer (`unsetup`, no password). The panel never
passes `--packages` — the exact `pacman -Rns` line is printed in the terminal for the
user to decide on, which is also why that terminal waits before closing.

**`refresh` vs `install` vs `setup`.** `refresh` re-applies what an already-installed
bundle owns — its config files, w-style axis, AI skill and its idempotent setup —
from the currently staged tree, and deliberately does **not** touch packages, so it
works offline and finishes in seconds. It also replays the per-user layer for every
account that already has it, and only those. An edge update runs it automatically
when the pull changed the bundle tree (`w-sync update` → `w-pack refresh`), which is
how a fix to a bundle's setup reaches machines that installed it months ago. Use
`refresh` when a bundle's config or theme looks stale for people who already have it;
use `setup` to bring **a new account** onto an installed bundle; use `install` only to
add a bundle to the machine or to deliberately re-pull its packages.

**`upgrade` is the only thing that moves an engine.** Some bundles (comfyui,
invokeai) install their engine from upstream into their own tree; no package update
reaches it and `refresh` never rebuilds it. `w-pack outdated` (no root) shows
installed vs target; `sudo w-pack upgrade <b>` prints the plan, asks once, then the
bundle's own upgrade stops the service (refusing while it is generating, unless
`--force`), records a rollback point, moves, proves the new version starts and
otherwise restores the old one — leaving the service running or stopped as it was.
The target is the newest stable upstream release unless the bundle's `VERSION`
w-conf key holds one (`sudo w-conf set comfyui VERSION 0.37.2` — also the way back).

**Where a pending engine upgrade shows up — and where it does not.** It is never
part of a system update: `w-update` does not count it (the bar's number is
packages only) and never runs it. The periodic `w-update check` asks
`w-pack outdated` at most every 6 hours (a network question) and keeps the answer
beside the package counts: `w-update status` (and so `w_updates_check`) prints a
"Pack engine upgrades" line, `w-update` ends a system upgrade by naming them, and
**Hub → Packs** shows the version move on the bundle's row with an Update button
(a terminal running `sudo w-pack upgrade <b>`). A finished upgrade re-asks at once,
so a stale "update available" there means the check has not run since — use
`w_pack_upgrade('plan')`, which always asks live.

**Upgrading an engine for the user** (`w_pack_upgrade`):

1. **Plan.** `w_pack_upgrade('plan')` (or with the bundle). Rows read
   `bundle component installed → target`; "up to date" = nothing to do; "target
   unknown" = upstream unreachable (offline) — say so, do not guess. A version the
   account cannot read is not an upgrade signal either.
2. **Tell the user the cost and get an explicit yes.** The engine service is
   **stopped** for the move (minutes; a generation in progress is not allowed —
   the upgrade refuses while the queue is busy), it downloads from upstream, and
   for invokeai a release may bring a **new torch — a multi-GB download** (the
   plan from the root side names it; the apply output starts with that line).
   Mention the way back: hold the old version with `VERSION`. Load the bundle's
   own skill for its specifics (custom nodes, database) before answering
   follow-ups.
3. **Apply** — `w_pack_upgrade('apply', '<bundle>')`, one bundle per call, only
   after the yes. The user approves the polkit prompt. It never passes `--force`.
4. **Read the verdict from the output.** Success = the bundle's own proof that
   the new version started. "busy" refusal = relay it: wait for the queue, or the
   user runs `sudo w-pack upgrade <b> --force` themselves (cuts off the job).
   Failure = the bundle already rolled back to the old version — report the error
   lines verbatim, do not retry blindly; holding the old `VERSION` keeps it there.
   The service is left running or stopped as it was before.

Without `w-mcp` (or with the switch off): hand the user `sudo w-pack upgrade <b>`
for their terminal, or Hub → Packs → Update; `--yes` only when they said so.

Prefer the read tools (or `w-pack list`/`status`) to ground answers in what is
actually installed before suggesting anything.

## Rules

- **Confirm before installing.** `w_pack_install` pulls packages and changes the
  system — state what the bundle adds and why, then let the user approve the polkit
  prompt. Never try to bypass that prompt.
- **Confirm before an engine upgrade** — plan first, cost stated, explicit yes;
  never fold it into a system update or run it because `w-update` mentioned it.
- **Bundle first, not tool.** If the user wants a capability W packages as a bundle,
  install the bundle rather than hand-picking individual packages — the bundle
  carries W's curated config and theming for that direction.
- **Check the per-account column before saying "it's installed".** A bundle can be
  on the machine and absent from the asking user's home; that is a real, expected
  state with a one-command fix (`w-pack setup <bundle>`), not a fault to debug.
- **Never suggest `sudo` for `setup`.** It writes only the caller's own home; running
  it as root would target the wrong account.
- **Load the bundle's own skill** for operating details; keep this skill for the
  framework (list/install/setup/status) only.
