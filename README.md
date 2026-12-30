# Agent Recall

[![MELPA](https://melpa.org/packages/agent-recall-badge.svg)](https://melpa.org/#/agent-recall)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-support-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/mrxdev)

Search, browse, and resume [agent-shell](https://github.com/xenodium/agent-shell) conversation transcripts.

![total-recall](total-recall.png)

## agent-recall

[agent-shell](https://github.com/xenodium/agent-shell) automatically saves full conversation transcripts as Markdown or Org-mode files in `.agent-shell/transcripts/` within your projects (or in a separate directory via `agent-shell-org-transcript`). It provides native session listing and resuming. Agent Recall adds cross-project archive search and resume directly from saved transcripts.

agent-recall maintains a persistent index of all transcripts, provides fast full-text search, and can resume past agent-shell sessions from any transcript.

Features:

- **Search** all transcripts with built-in grep (no external dependencies) or optional [ripgrep](https://github.com/BurntSushi/ripgrep) backends
- **Live search** with real-time filtering via counsel-rg or consult-ripgrep
- **Aggregated Consult search** with one result per matching transcript
- **Browse** transcripts by project and date with live preview (consult or ivy/counsel)
- **Resume** past agent-shell sessions directly from a transcript
- **Track** session IDs automatically via hook
- **Backfill** session IDs into old transcripts retroactively
- **Stats** about your transcript collection

## Setup

### Dependencies

- **agent-shell** — required for session resume and automatic session tracking. Search and browse work without it.
- **ripgrep** (optional) — needed for the deadgrep, counsel-rg, and consult-ripgrep search backends. The default grep backend uses standard grep and requires no extra installation.
- **Consult + Vertico** (optional) — enable live previews and persistent picker navigation. The suspension path is tested with Consult 3.6 and Vertico 2.10 and is detected at runtime; neither package is a hard dependency.

### Installation

#### MELPA (recommended)

agent-recall is available on [MELPA](https://melpa.org/#/agent-recall). Make sure MELPA is in your `package-archives`, then:

```
M-x package-install RET agent-recall RET
```

Or with `use-package`:

```elisp
(use-package agent-recall
  :ensure t
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

#### Elpaca

```elisp
(elpaca agent-recall
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

Or with use-package integration:

```elisp
(use-package agent-recall
  :ensure t
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

#### straight.el

```elisp
(use-package agent-recall
  :straight (:host github :repo "Marx-A00/agent-recall")
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

#### Doom Emacs

In `packages.el`:

```elisp
(package! agent-recall)
```

In `config.el`:

```elisp
(use-package! agent-recall
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

#### Manual

```bash
git clone https://github.com/Marx-A00/agent-recall.git ~/.emacs.d/agent-recall
```

```elisp
(use-package agent-recall
  :load-path "~/.emacs.d/agent-recall"
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")))
```

### Configuration

#### Search paths

Tell agent-recall where your projects live. These directories are scanned recursively for `.agent-shell/transcripts/` subdirectories:

```elisp
(setq agent-recall-search-paths '("~/projects" "~/work" "~/personal"))

;; Or scan everything (slow on large home directories):
;; (setq agent-recall-search-paths '("~"))
```

#### Org-mode transcripts

If you use [agent-shell-org-transcript](https://github.com/lllShamanlll/agent-shell-org-transcript) to save transcripts as Org files outside the conventional `.agent-shell/transcripts/` layout, add those directories directly:

```elisp
(setq agent-recall-extra-transcript-dirs
      '((:dir "~/org/agent-shell/")))
```

Then run `M-x agent-recall-reindex` to pick them up.

#### Search backend

Choose how search results are displayed. The default `grep` backend works everywhere with no extra dependencies; the others require [ripgrep](https://github.com/BurntSushi/ripgrep) and provide live-filtering:

```elisp
;; Built-in grep (default, no external dependencies)
(setq agent-recall-search-function 'grep)

;; deadgrep (requires ripgrep + deadgrep package)
(setq agent-recall-search-function 'deadgrep)

;; counsel-rg (requires ripgrep + ivy/counsel)
(setq agent-recall-search-function 'counsel-rg)

;; consult-ripgrep (requires ripgrep + vertico/consult)
(setq agent-recall-search-function 'consult-ripgrep)
```

Deadgrep searches follow the index's symlinks and retain the selected scope
when restarted. Transcript searches exclude summary sidecars; summary searches
include only sidecars. Starting another Recall search from a results buffer
uses the newly requested scope. Recall controls symlink following and file
globs; custom Deadgrep globs cannot override that scope. Other original
Deadgrep options are preserved. Use `agent-recall-file-patterns` to choose
which transcript extensions to search.
Missing indexed directories are skipped when rebuilding the search links;
their saved index metadata is retained if they become available again.

Transcript paths are stored with symlinks resolved, so indexing a transcript
visited through a search link updates its original entry. When reading older
indexes, search resolves valid directory aliases and skips cyclic paths or
directories inside its generated search storage.

If an older version left duplicate entries or cyclic search links, run
`M-x agent-recall-reindex` after upgrading. This rebuilds the index and search
links from `agent-recall-search-paths` and `agent-recall-extra-transcript-dirs`.
Those settings must point to the original transcript locations.

#### Session tracking

To automatically embed session IDs in new transcripts (enabling instant resume):

```elisp
(add-hook 'agent-shell-mode-hook #'agent-recall-track-sessions)
```

Tracking also captures session titles when agent-shell emits a title change.
Titles appear in Browse and are stored in the transcript header (`**Title:**`
in Markdown or `Session_Title` in Org), so they are searchable. Reindexing
preserves titles already present in those headers. Agents that do not provide
a title keep the usual project and timestamp display.

#### Browse sort order

```elisp
;; Newest first by creation date (default)
(setq agent-recall-browse-sort 'date-desc)

;; Oldest first by creation date
(setq agent-recall-browse-sort 'date-asc)

;; Most recently modified first (recommended — resumed sessions float to top)
(setq agent-recall-browse-sort 'modified-desc)

;; Least recently modified first
(setq agent-recall-browse-sort 'modified-asc)

;; Group by project
(setq agent-recall-browse-sort 'project)
```

#### Full example

```elisp
(use-package agent-recall
  :ensure t
  :hook (agent-shell-mode . agent-recall-track-sessions)
  :config
  (setq agent-recall-search-paths '("~/projects" "~/work")
        agent-recall-search-function 'consult-ripgrep
        agent-recall-browse-sort 'modified-desc))
```

## Usage

### Quick start

```elisp
;; 1. Set your search paths
(setq agent-recall-search-paths '("~/projects"))

;; 2. Build the index (one-time, scans filesystem)
;; M-x agent-recall-reindex

;; 3. Search, browse, or resume
;; M-x agent-recall-search
;; M-x agent-recall-browse
;; M-x agent-recall-resume
```

### Searching transcripts

`M-x agent-recall-search` prompts for a query and searches all indexed transcripts. The display depends on `agent-recall-search-function`.

`M-x agent-recall-search-live` opens a live-filtering search. It auto-selects the best available backend (`counsel-rg` or `consult-ripgrep`); falls back to a one-shot search if neither is installed.

`M-x agent-recall-consult-search` provides a richer Consult interface when `consult` and `ripgrep` are installed. It groups matches by transcript and shows candidates in `[project] [match-count] date first-match` format, then jumps to the first match in the selected transcript. With Vertico's `vertico-suspend` extension available, `RET` visits a result without closing the search; `M-x agent-recall-browse-from-transcript` returns to the exact query, result, and matched line.

Transcripts visited from Agent Recall's grep and deadgrep result buffers also remember their exact result buffer and point; run `M-x agent-recall-browse-from-transcript` to return there.

### Browsing transcripts

`M-x agent-recall-browse` shows a completion list of all transcripts in `[project] timestamp` format with preview annotations. Timestamps include the time of day, and genuinely duplicate labels gain a path suffix so every choice remains unambiguous.

When `agent-recall-browse-preview` is non-nil (the default), browse provides live preview of transcripts as you navigate candidates:

- **consult** users get preview via `consult--read` (vertico ecosystem)
- **ivy/counsel** users get preview via `ivy-read` with `:update-fn` (ivy ecosystem)
- Without either, falls back to plain `completing-read`

When Consult, Vertico, and `vertico-suspend` are available, Browse preserves the live picker automatically. This still works when `agent-recall-browse-preview` is nil; that option controls preview only.

| Key | Action |
|-----|--------|
| `RET` | Visit the highlighted transcript while keeping the exact picker alive |
| `M-RET` | Accept normally, close the picker, and keep the transcript open |
| `C-g` | Abort the picker and restore the pre-picker window state |

Run `M-x agent-recall-browse-from-transcript` in the visited transcript to return to the same input, candidate order, selected item, viewport, and preview. The candidate list is a snapshot: edits do not reorder it, and newly created transcripts appear the next time Browse is opened. Run `M-x agent-recall-quit-transcript` to close the transcript and abort its suspended picker cleanly.

If Consult, Vertico, `vertico-suspend`, or automatic transcript mode is unavailable, Browse retains its one-shot behavior and `M-x agent-recall-browse-from-transcript` opens a fresh picker. If a recorded picker later becomes stale, `M-x agent-recall-browse-from-transcript` safely discards that link and falls back to a fresh Browse picker.

#### Embark integration

If you use [embark](https://github.com/oantolin/embark), agent-recall registers actions for browse candidates automatically:

| Key | Action |
|-----|--------|
| `o` | Open transcript in other window |
| `r` | Resume session (switches to existing buffer if already running) |
| `R` | Force resume session (always starts a new buffer) |

### Transcript mode

When you open a transcript via `agent-recall-browse`, `agent-recall-search`, or `agent-recall-search-live`, `agent-recall-transcript-mode` activates automatically. The buffer becomes read-only and shows a header line with available actions.

To disable auto-activation:

```elisp
(setq agent-recall-auto-transcript-mode nil)
```

You can always toggle it manually with `M-x agent-recall-transcript-mode`, or enable it globally for all transcript files (including those opened outside of agent-recall):

```elisp
(global-agent-recall-transcript-mode 1)
```

### Resuming sessions

There are two ways to resume a past session:

- Run `M-x agent-recall-resume-current` in transcript mode to resume that transcript's session
- `M-x agent-recall-resume` to pick from all resumable transcripts

If the session is already running in an agent-shell buffer, `M-x agent-recall-resume-current` will switch to that buffer instead of starting a new one. Run `M-x agent-recall-force-resume-current` to force a fresh resume regardless.

Requires agent-shell to be loaded.

UUID session IDs and OpenCode's `ses_` session IDs are supported in both
Markdown and Org transcript headers. Run `M-x agent-recall-reindex` to make
existing OpenCode transcripts resumable after updating.

#### Transcript continuity

When you resume a session, agent-recall defaults to appending new messages to the **original transcript file** rather than creating a new one. This keeps the full conversation history in a single file.

agent-recall reads the original agent and working directory from YAML frontmatter,
legacy Markdown headers, or Org properties. If the agent cannot be identified or
matched to an installed configuration, it prompts you to select one.

The original transcript is attached only after the resumed session ID matches
the requested ID and any restored history has finished replaying. This keeps
replayed messages from being appended to the archive a second time. If the
agent falls back to a different session, that session keeps its own transcript.

> **Note:** Transcripts created by older versions of agent-shell may have a shortened agent name in the header (e.g., `Claude` instead of `Claude Code`). These won't auto-match a config and will prompt you to select one manually.

If you would like to create new transcripts instead:

```elisp
(setq agent-recall-resume-continue-transcript nil)
```

#### Restoring session preferences

While a tracked session runs, agent-recall snapshots its preferences — model, thought level (effort), and permission mode — into a sidecar metadata store (`agent-recall-metadata-file`), keyed by session ID. Snapshots happen after every completed turn and when the shell buffer is killed, so the stored values always reflect the session's **last** state, even if you switched models mid-conversation. Transcript files themselves are never touched.

On resume, those preferences are re-applied: model and permission mode during agent-shell's session bootstrap, effort right after initialization. Saved values are validated against what the live session actually offers — a model that no longer exists is skipped with a message, never an error.

Control this with:

```elisp
(setq agent-recall-resume-restore-preferences t)   ; always restore (default)
(setq agent-recall-resume-restore-preferences 'ask) ; prompt each time
(setq agent-recall-resume-restore-preferences nil) ; never restore
```

The store is extensible: packages (or your config) can persist arbitrary per-session data and restore it on resume. Each capture function returns an alist to merge into the session's metadata (nil values remove keys); each restore function receives the saved metadata and the new shell buffer. For example, to preserve a custom buffer label across resumes:

```elisp
(add-hook 'agent-recall-capture-functions
          (lambda () `((label . ,(my-app-get-label (current-buffer))))))

(add-hook 'agent-recall-restore-functions
          (lambda (metadata shell-buffer)
            (when-let ((label (alist-get 'label metadata)))
              (my-app-set-label shell-buffer label))))
```

Preferences only exist for sessions tracked by `agent-recall-track-sessions` from v0.7.0 onward; older sessions simply resume with agent-shell's defaults.

#### Session load vs resume

agent-shell supports two ACP methods for resuming sessions:

- **`session/resume`** — reconnects to the session server-side but does **not** return previous messages to the buffer
- **`session/load`** — reconnects and **returns previous messages**, so you can see the full conversation history in the buffer

To get previous messages when resuming, set:

```elisp
;; Note that this is an agent-shell variable, NOT a part of agent-recall
(setq agent-shell-prefer-session-resume nil)
```

This tells agent-shell to use `session/load` instead of `session/resume` when both are available.

### Backfilling session IDs

If you have existing transcripts from before you set up session tracking, you can retroactively match them to sessions:

```
;; Dry-run (preview matches, no changes)
M-x agent-recall-backfill

;; Actually write session IDs to transcript headers
C-u C-u M-x agent-recall-backfill
```

An undo log is saved alongside the index file so you can reverse the changes if needed.

Note: In my experience, Claude chats get offloaded, so there's a good chance that older conversations won't be able to be matched.

### Key bindings

`agent-recall-transcript-mode` keeps its default bindings:

- `r` resumes, `R` forces resume, and `c` opens a clean view.
- `b` returns to the picker, `s` catalogues the session, and `q` quits.
- `C-c C-n` / `C-c C-p` navigate user messages.
- In Evil normal state, `C-j` / `C-k`, `]]` / `[[`, and `gj` / `gk`
  also navigate user messages.

Customize `agent-recall-transcript-mode-map` in your own configuration;
Evil users can override its normal-state bindings with `evil-define-key*`.
The header displays the active bindings, including your overrides. Unbound
actions are shown as `M-x` commands. No `C-c r` prefix is installed.

`M-x agent-recall-quit-transcript` buries the transcript and aborts its
suspended picker while preserving the current pane layout and any resumed
conversation. Older transcripts in the pane history are skipped, so one
quit leaves the Recall view. It does not stop the agent.

## Customizations

| Custom variable | Description |
|-----------------|-------------|
| `agent-recall-search-paths` | Root directories to scan for transcripts |
| `agent-recall-max-depth` | Maximum directory depth when scanning (default: 6) |
| `agent-recall-transcript-dir-name` | Relative path identifying transcript dirs |
| `agent-recall-file-patterns` | Glob patterns for transcript files (default: `*.md`, `*.org`) |
| `agent-recall-extra-transcript-dirs` | Extra transcript directories indexed directly (e.g. org-mode output) |
| `agent-recall-rg-executable` | Path to ripgrep executable for rg-based backends (default: `rg`) |
| `agent-recall-search-extra-args` | Extra arguments passed to ripgrep (rg-based backends only) |
| `agent-recall-search-context-lines` | Context lines around search matches (default: 2) |
| `agent-recall-search-function` | Search backend: grep, deadgrep, counsel-rg, consult-ripgrep |
| `agent-recall-index-file` | Path to persistent index file |
| `agent-recall-browse-sort` | Sort order: date-desc, date-asc, modified-desc, modified-asc, project |
| `agent-recall-browse-preview` | Live preview in browse via consult or ivy (default: t) |
| `agent-recall-auto-transcript-mode` | Auto-activate transcript-mode from agent-recall commands (default: t) |
| `agent-recall-resume-continue-transcript` | Append to original transcript on resume (default: t) |
| `agent-recall-claude-config-dir` | Claude CLI config directory for session matching |
| `agent-recall-session-match-window` | Max seconds for timestamp matching (default: 120) |

### Catalogue

A catalogued session is one you kept on purpose: the existing transcript, flagged in the sidecar metadata store with an ISO timestamp, an optional note (why you kept it) and optional tags. Nothing is copied and nothing touches Emacs bookmarks. Uncataloguing drops the flag only, so the note and tags come back on a later re-save.

- `agent-recall-catalogue` saves or edits. It resolves the session from a live agent-shell buffer, a transcript-mode buffer, or the highlighted candidate of a Browse picker, then prompts for the note and the tags (with completion over tags already in use). In transcript mode, run `M-x agent-recall-catalogue` or bind it in your configuration; on Browse candidates it is the embark action `k`.
- `agent-recall-uncatalogue` removes the flag.
- `agent-recall-catalogue-browse` lists catalogued sessions newest save first, with `#tags` on the row and the note as the annotation. A prefix argument narrows to one tag.
- `agent-recall-browse` with a prefix argument shows catalogued sessions only.

Programmatic API:

```elisp
(agent-recall-catalogue-put session-id :note "why" :tags '("syzygy" "resume"))
(agent-recall-catalogue-remove session-id)     ; drops `catalogued' only
(agent-recall-catalogue-get session-id)        ; alist or nil
(agent-recall-catalogue-entries &optional tag) ; (session-id . entry), newest save first
(agent-recall-catalogue-tags)                  ; every tag in use
```

## Commands

| Command | Description |
|---------|-------------|
| `agent-recall-catalogue` | Keep this session on purpose, with a note and tags |
| `agent-recall-uncatalogue` | Drop the catalogue flag (note and tags survive) |
| `agent-recall-catalogue-browse` | Browse catalogued sessions, newest save first (`C-u`: by tag) |
| `agent-recall-reindex` | Rebuild transcript index from filesystem |
| `agent-recall-search` | Search all transcripts for a query |
| `agent-recall-search-live` | Live-filtering search with auto backend selection |
| `agent-recall-consult-search` | Aggregated Consult search grouped by transcript |
| `agent-recall-browse` | Browse transcripts by project with previews |
| `agent-recall-resume` | Resume a past session (pick from all resumable) |
| `agent-recall-resume-current` | Resume session from current transcript (smart — switches to existing buffer) |
| `agent-recall-force-resume-current` | Force resume, always starting a new agent-shell buffer |
| `agent-recall-clean-view` | Strip tool calls, show clean user/agent messages |
| `agent-recall-next-user-message` | Jump to next user message in transcript |
| `agent-recall-prev-user-message` | Jump to previous user message in transcript |
| `agent-recall-stats` | Display transcript collection statistics |
| `agent-recall-track-sessions` | Hook: auto-embed session IDs in new transcripts |
| `agent-recall-backfill` | Retroactively match old transcripts to session IDs |
| `agent-recall-summarize` | Generate structured summaries for all transcripts |
| `agent-recall-invalidate-cache` | Clear in-memory caches |

## How it works

### Index

agent-recall maintains a persistent index (default: `<user-emacs-directory>/agent-recall/index.el`, or under `no-littering-var-directory` if available). The index is a hash-table mapping file paths to metadata (project, timestamp, session ID, preview).

The index is built by `agent-recall-reindex` (scans the filesystem) and grows automatically via the `agent-recall-track-sessions` hook.

### Session ID resolution

Session IDs are resolved in order:

1. **Embedded header** — YAML frontmatter `session_id`, `**Session ID:** UUID` (older agent-shell), or `**Session:** UUID` / `#+PROPERTY: Session UUID` (written by `agent-recall-track-sessions` or `agent-recall-backfill`)
2. **Retroactive matching** — hybrid approach: narrows candidates by comparing the transcript's `started` / `**Started:**` (markdown) or `#+DATE:` (org-mode) timestamp against Claude session data in `~/.claude/projects/` (within `agent-recall-session-match-window` seconds), then confirms by comparing the first user message in the transcript against the first message in the Claude JSONL file

The main index is persisted to disk and loads automatically. Retroactive matching results are cached in memory to avoid re-running the expensive JSONL comparison on every access.

### Transcript metadata compatibility

Native YAML metadata takes precedence over duplicate legacy fields. Existing
Markdown and Org transcripts remain supported. Run `M-x agent-recall-reindex`
after updating to refresh cached entries that were indexed before YAML support.

Titles are read from either YAML `title:` or a Markdown `**Title:**` field before
the conversation body. Updating an existing YAML title preserves that format;
new titles use a Markdown field below the YAML block. Session tracking preserves
native `session_id` values without inserting a duplicate. Older Recall headers
above YAML are moved below it when metadata is next written. Unknown YAML fields
and conversation text are preserved; no bulk migration is required.
The reader targets agent-shell's flat metadata format. Hand-edited multiline
YAML titles are not supported; attempts to update them leave the file unchanged
and report an error.

If resume still fails, check that the selected agent retains that session.
Transcript metadata identifies a session but cannot recreate an expired or
deleted agent session. Personal labels, catalogue notes, and preferences remain
in Recall's separate sidecar store.

### Search directory

For search backends that need a single root directory (deadgrep, counsel-rg, and the built-in Consult ripgrep backend), agent-recall creates a symlink directory alongside the index file pointing to all indexed transcript directories. `agent-recall-consult-search` passes the indexed directories directly to ripgrep.
The directory is refreshed whenever the index is saved, including when a tracked session adds a transcript or `agent-recall-reindex` runs. Projects whose transcripts are created outside tracked agent-shell sessions still need a reindex before they appear.
Refreshes update symlinks in place and preserve regular files in the directory.

## Claude Code Skill

agent-recall includes a [Claude Code skill](https://docs.anthropic.com/en/docs/claude-code/skills) that lets your AI agents search past transcripts as a knowledge base. When running inside agent-shell, agents can look up how similar problems were solved before, recall previous decisions, and retrieve context from earlier sessions.

### Skill installation

Symlink the skill to your Claude Code skills directory:

```bash
ln -s /path/to/agent-recall/skills/agent-recall ~/.claude/skills/agent-recall
```

Once installed, agents can search your transcript history when you ask things like "how did we solve X before?" or "search past conversations for Y".

### Transcript summarization

For better search quality, you can generate structured summaries of your transcripts. Summaries contain Topic, Problem, Outcome, and Tags — making them far more useful for semantic search than raw transcripts full of tool calls and code blocks.

```
M-x agent-recall-summarize
```

This launches an agent-shell session and sends each un-summarized transcript through the LLM. Summary files are saved as `TIMESTAMP.summary.md` next to the original transcripts. Transcripts that already have summaries are skipped.

Embedded NUL characters (for example, from pasted `rg --null` output) are
removed from the outgoing summary text without modifying the transcript file.
Local prompt-encoding or send errors appear immediately as `send failed` in the
progress buffer; the batch continues with the next transcript. Failed items
remain eligible for a later run because no summary file is written for them.

The skill automatically searches summaries first and falls back to raw transcripts when no summaries are available.

### Programmatic API

These functions are designed for use from `emacsclient --eval`:

| Function | Description |
|----------|-------------|
| `(agent-recall-search-string QUERY)` | Search transcripts, return results as string |
| `(agent-recall-search-summaries-string QUERY)` | Search summary files only |
| `(agent-recall-list-projects-string)` | List indexed projects and transcript counts |

## Contributing

Issues and pull requests welcome at https://github.com/Marx-A00/agent-recall.

With agent-shell, Consult, Vertico, and Evil installed through `package.el`,
run the automated tests from the repository root:

```bash
emacs -Q --batch -l test/run-tests.el
```

For other package managers, add those dependencies to `load-path` before loading
the runner. The runner uses source files unless byte-compiled files are present.
CI runs the suite both ways on Emacs 29.1, 29.4, and 30.1, alongside package-lint,
checkdoc, and strict compilation of both Lisp modules. The three real-minibuffer
tests in `test/test-picker-integration.el` require interactive Emacs and are
skipped in batch mode.

## Support

If agent-recall saves you time, you can buy me a coffee on [Ko-fi](https://ko-fi.com/mrxdev).
