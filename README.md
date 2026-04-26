# GCP Switcher

A macOS menu bar app for switching between gcloud configurations and GKE
contexts with one click.

Source-only — clone, build, and run yourself. Not distributed as a binary.

## What it does

- Lists your gcloud configurations as profiles in the menu bar
- One click switches the active gcloud configuration **and** the matching
  kubectl context together — they always move in lockstep
- Re-derives "what's active" from `gcloud config configurations list` and
  `kubectl config current-context` on every refresh, so switching from a
  terminal doesn't desync the UI
- When a switch fails, surfaces a copyable recovery command and an
  [Open in Terminal] button instead of a generic error

## Requirements

- macOS 13.0+
- Xcode 14+ (for building)
- `gcloud` and `kubectl` on PATH (the app falls back to a manual-override
  picker if it can't find them)

## Build

```bash
brew install xcodegen        # one-time
xcodegen generate            # regenerates GCPSwitcher.xcodeproj
open GCPSwitcher.xcodeproj   # then ⌘R in Xcode
```

`.xcodeproj` is gitignored. `project.yml` is the source of truth — edit it
instead of fiddling with project settings inside Xcode. Re-run `xcodegen
generate` after pulling or adding new files.

The app uses ad-hoc signing (`-`), which Xcode handles automatically for
local builds. No Apple Developer account required.

## Usage

1. First launch: the dropdown shows **No profiles**. Open Manage Profiles
   from the dropdown (⌘,).
2. The empty state offers **Import N gcloud configurations** — one click
   creates a Profile per existing gcloud configuration, carrying over
   project / region / zone.
3. Edit a profile to add a kube context (toggle **Set kubectl context on
   switch**, then either type or pick from the existing-contexts menu).
4. Click any profile in the menu bar dropdown to switch — gcloud config
   activates, project / region / zone get set, and kubectl context follows.

Profile data lives at `~/.config/gcp-switcher/profiles.json`. The schema
is versioned (`version: 1`) and meant to be backed up, dotfile-synced, or
hand-edited as you like.

## Design notes

- **The app is a remote control, not a source of truth.** It does not
  store "which profile is currently active." It re-derives that from real
  gcloud / kubectl state — so switching manually from a terminal won't
  desync the UI.
- **Kube moves with the profile, always.** Profiles without a
  `kubernetes` block run `kubectl config unset current-context` on
  switch. The intent is to avoid the silent-failure mode where you think
  you're on dev but kubectl is still pointed at prod.
- **Fail fast, no rollback.** Preflight catches ~90% of failures
  (missing gcloud config, missing kube context, missing binary) before
  any state mutation. Mid-flow failures stop immediately and surface a
  recovery command rather than attempting a rollback that can also fail.

See [`CLAUDE.md`](./CLAUDE.md) for the full architecture, layout,
implementation notes, and contributor conventions.

## Status

V1 feature-complete. No automated tests yet — `SwitchOrchestrator` and
`ProfileStore` are the planned first targets when the test bundle lands
(they take a `CommandRunner` protocol, so both are unit-testable with a
mock runner).
