# tmux config for multi-agent + worktree workflow (JetBrains-Air–like)

## Context

Цель — собрать удобный tmux-конфиг для рабочего сценария:

- Кодинг через Neovim (его настраивать не нужно — tmux-конфиг просто запускает `nvim .` в нужной директории).
- Параллельная работа над несколькими задачами/проектами с AI-агентом (Claude Code).
- По духу — JetBrains Air: единая точка входа («open anything»), AI-чат как первый класс, минимум хрома, всё остальное призывается хоткеями.

Финальный конфиг: **`~/.config/tmux/tmux.conf`**. Существующие конфиги в других местах не трогаем.

Окружение: tmux работает внутри Docker-контейнера. Минимальная версия tmux — **3.2** (для `display-popup`).

## Ментальная модель

| tmux-сущность | Маппинг |
|---|---|
| **session** | проект (один git-репо) |
| **window** | либо **корневой** (всегда window 1, существует с момента создания session, shell в project-root), либо **task** (= git worktree в `<repo>/.worktrees/<sanitized-branch>`) |
| **pane**   | до трёх «пиннед» ролей: **chat** (claude), **nvim**, **shell**. Создаются лениво по хоткею, всегда показаны full-screen через zoom |

Корневой window всегда есть, никогда не закрывается через `prefix + x`/`X`. Только `prefix + Q` (close project) убивает session целиком. Worktree-директории на диске сохраняются между жизненными циклами session.

Task-window открывается с **одним** pane'ом — `claude` (автостарт). Корневой window открывается с **одним** pane'ом — shell. Остальные pane'ы появляются по хоткеям.

Внутри session: `renumber-windows on` — root всегда window 1, task'и нумеруются дальше без дыр.

## Keybinding map

Префикс — `C-a` (как в существующем стартовом конфиге).

### Pane focus (direct addressing, всегда full-screen / zoom)

| Хоткей | Действие |
|---|---|
| `prefix + a` | Focus chat. Если pane'а нет — создать (через `launch-agent.sh`) и zoom |
| `prefix + e` | Focus nvim. Если pane'а нет — создать (`nvim .` в cwd window'а) и zoom |
| `prefix + s` | Focus shell. Если pane'а нет — создать в cwd window'а и zoom (на root window'е — pane уже существует с момента создания session) |

### Task lifecycle

| Хоткей | Действие |
|---|---|
| `prefix + c` | Новая задача: popup с fzf по local branches (без тех что уже в worktree) + `+ new branch` сверху; preview = `git log --oneline -5 <branch>`. Создаёт `.worktrees/<sanitized>`, новый window, автостарт `claude` |
| `prefix + x` | Close task: `kill-window`. Worktree-директория остаётся на диске. На root window'е — заблокировано, popup-toast «root window can't be closed» |
| `prefix + X` | Close task + `git worktree remove`. При dirty — confirm-popup. На root — заблокировано |

### Project lifecycle

| Хоткей | Действие |
|---|---|
| `prefix + P` | Open project: popup с fzf по `${PROJECT_ROOTS:-~/code}/*`. Если session уже live — switch; иначе создать session с одним root window'ом (shell в project-root), set `@project_root`. Существующие worktree-ы автоматически НЕ открываются — пересоздаются вручную через `prefix + c` (они появятся в fzf-списке local branches) |
| `prefix + Q` | Close project: confirm-popup → `kill-session`. Worktree-ы на диске сохраняются |

### Switchers

| Хоткей | Действие |
|---|---|
| `prefix + Space` | fzf-popup со списком **live** sessions. Preview справа: `tmux list-windows -t {}` raw. Enter → `switch-client -t <session>` (last-active window) |
| `prefix + Tab` | fzf-popup с windows текущей session (минимум preview, имя ветки) |
| `prefix + n` / `prefix + p` | next/prev window (default tmux behaviour) |

### Misc

| Хоткей | Действие |
|---|---|
| `prefix + r` | reload `~/.config/tmux/tmux.conf` |
| `prefix + |` | vertical split в cwd window'а |
| `prefix + -` | horizontal split в cwd window'а |
| `C-h/j/k/l` | smart pane navigation: tmux-side проверяет `pane_current_command` (vim/nvim/fzf/etc.) — если совпало, send-keys внутрь; иначе `select-pane -L/-D/-U/-R`. Hand-rolled, ~5 строк inline |

Сохраняется vi-mode для copy-mode, mouse on, system-clipboard, base-index 1, focus-events on, escape-time 0, history-limit 50000.

## Status bar

Inline (без плагинов), палитра — **Catppuccin Mocha** (хардкод hex'ов: base `#1e1e2e`, surface0 `#313244`, mauve `#cba6f7`, green `#a6e3a1`, etc.).

- **Слева:** имя session (= проект). При `client_prefix=1` (prefix зажат) фон меняется на `mauve` — визуальный prefix-mode индикатор.
- **По центру:** window-list. Для каждого window'а — индекс + имя. Если хоть один pane window'а runs `claude` — рендерится `●` через per-window shell-out: `tmux list-panes -t @<id> -F '#{pane_current_command}' | grep -qx claude && echo ●`.
- **Справа:** branch + dirty/clean текущего window'а (`git -C #{pane_current_path}` shell-outs), кол-во window'ов session'а.
- **Refresh interval:** 5s.

При ~4 windows на session: ~4 shell-outs / 5s — незаметно.

## Helper scripts

Лежат в `~/.config/tmux/scripts/`, executable. Вызываются из биндингов через `run-shell` / `display-popup`.

- **`new-project.sh`** — fzf по `${PROJECT_ROOTS:-~/code}/*`. Если session с таким именем live → `switch-client`. Иначе: `new-session -d -s <name> -c <path>`, set-option `@project_root=<path>`, переименовать window 1 в `▸ root`, set window-option `@is_root=1`, сделать `switch-client`.
- **`new-task.sh`** — fzf-popup local-веток без тех что уже в worktree (`git branch --format='%(refname:short)'` минус `git worktree list --porcelain | awk '/^branch/'`), сверху entry `+ new branch`. Preview: `git log --oneline -5 {}`. На выборе:
  - `+ new branch` → второй popup `read -p` для имени → `git worktree add -b <name> .worktrees/<sanitized>`
  - existing branch → `git worktree add .worktrees/<sanitized> <name>`
  - sanitization: `tr '/' '-'` для имени window'а **и** пути директории (т.е. `feat/auth` → window `feat-auth`, путь `.worktrees/feat-auth`)
  - первый запуск в репо: проверить `.gitignore` на наличие `.worktrees/`, если нет — дописать строку (versioned)
  - `git` stderr на ошибке → `display-message`/popup-toast, window не создаётся
  - после успеха: `tmux new-window -c <worktree-path> -n <window-name> 'launch-agent.sh'`, set window-option `@agent_started=0` (потом `launch-agent.sh` обновит на 1)
- **`close-task.sh <keep|remove>`** — проверяет, что window не root (по window-option `@is_root`). Иначе toast и выход. В режиме `keep`: `tmux kill-window`. В режиме `remove`: `git status -s` в worktree → если dirty, confirm-popup; затем `git worktree remove <path>`, потом `kill-window`.
- **`close-project.sh`** — confirm-popup `Close project <name>? [y/N]` → `tmux kill-session -t <name>`. Worktree-ы не трогаем.
- **`switch-project.sh`** — fzf live-sessions (`tmux list-sessions -F '#{session_name}'`), `--preview 'tmux list-windows -t {}'`. Enter → `switch-client -t <session>`.
- **`switch-task.sh`** — fzf windows текущей session (`tmux list-windows -F '#{window_index}: #{window_name}'`). Enter → `select-window -t :<index>`.
- **`focus-pane.sh <role>`** где role ∈ `agent|nvim|shell`. Читает window-option `@<role>_pane_id`. Если pane живой → `select-pane` + `resize-pane -Z`. Если нет:
  - `agent` → `split-window 'launch-agent.sh'`, store new pane id в `@agent_pane_id`
  - `nvim` → `split-window -c '#{pane_current_path}' 'nvim .'`, store в `@nvim_pane_id`
  - `shell` → `split-window -c '#{pane_current_path}'`, store в `@shell_pane_id`
  - затем zoom
- **`launch-agent.sh`** — wrapper: читает window-option `@agent_started`. На 0 → `exec claude`, set `@agent_started=1`. На 1 → `exec claude --resume` (interactive picker). Запускается в pane-контексте.

## Структура директорий

```
~/.config/tmux/
├── tmux.conf
└── scripts/
    ├── new-project.sh
    ├── new-task.sh
    ├── close-task.sh
    ├── close-project.sh
    ├── switch-project.sh
    ├── switch-task.sh
    ├── focus-pane.sh
    └── launch-agent.sh
```

Никаких `plugins/`, `themes/`, `resurrect/`. Конфиг полностью самодостаточный после `chmod +x scripts/*.sh`.

## Файлы

**Создать:**
- `~/.config/tmux/tmux.conf` — главный конфиг
- `~/.config/tmux/scripts/*.sh` — 8 скриптов выше, executable

**Не трогать:**
- `~/.tmux.conf`, `~/tmux/`, любые другие старые tmux-локации (caveat: на tmux ≥3.1 наш `~/.config/tmux/tmux.conf` подхватится сам, но если `~/.tmux.conf` существует у старых версий — может перебить наш)
- `~/.config/nvim/*` (по требованию пользователя — nvim не настраиваем)

## Допущения

1. **tmux ≥ 3.2** — `display-popup`, advanced format strings.
2. **fzf** в `$PATH` — все switcher'ы и picker'ы. Без него скрипты падают с обычной shell-ошибкой.
3. **claude CLI** в `$PATH`. Если нет — `launch-agent.sh` упадёт, agent-pane умрёт сразу.
4. **git ≥ 2.5** — все современные версии поддерживают worktree.
5. **`PROJECT_ROOTS`** дефолтится на `~/code`, переопределяется env-переменной (например, в `~/.profile` или прямо в `tmux.conf` через `setenv -g PROJECT_ROOTS ...`).
6. Пользователь сам добавит соответствующие nvim-side mapping'и `<C-h/j/k/l>` → split navigation, чтобы smart-navigation работал в обе стороны.

## Verification

После применения — ручной smoke-test:

1. `tmux kill-server && tmux` — запуск с нуля.
2. `prefix + P` → видится список директорий из `~/code/`. Выбор → создаётся session, единственный window переименован в `▸ root`, в нём shell в project-root.
3. `prefix + c` → fzf со списком local-веток + `+ new branch` сверху. Выбираем `+ new branch`, печатаем `test-feat` → window 2 создан в `<repo>/.worktrees/test-feat`, в нём `claude` запущен. `git status` в project-root показывает `.gitignore` modified (auto-добавлена строка `.worktrees/`).
4. `prefix + a` → focus chat (уже там, no-op). `prefix + e` → создаётся nvim-pane с `nvim .` в worktree. `prefix + s` → shell-pane в worktree. `prefix + a` → возврат к chat'у.
5. `:q` в nvim → pane исчез. `prefix + e` снова → nvim создаётся заново.
6. `Ctrl-D` в claude → pane исчез. `prefix + a` → запускается `claude --resume`, видно interactive picker'ом со всеми сессиями (выбираем нужную).
7. `C-h/j/k/l` внутри nvim → проходит сквозь tmux в nvim (для навигации между nvim-split'ами при наличии user-side mapping в nvim). Снаружи nvim → `select-pane`.
8. `prefix + Tab` → fzf-popup со списком window'ов session, переключение.
9. `prefix + Space` → fzf-popup live sessions, preview справа показывает `list-windows`.
10. `prefix + n` / `prefix + p` → next/prev window (default).
11. `prefix + x` на task-window → window закрылся, `git worktree list` — worktree остался на диске.
12. `prefix + X` на task-window (clean) → window закрылся, `git worktree list` — worktree удалён.
13. `prefix + X` на task-window (dirty) → confirm-popup, при `y` — то же что #12.
14. `prefix + x` или `prefix + X` на root window → toast «root window can't be closed».
15. `prefix + Q` → confirm-popup `Close project myapp? [y/N]`, при `y` → session killed.
16. `prefix + P` → пере-открыть тот же проект → root window появляется, task-windows пусты. `prefix + c` → fzf теперь показывает `test-feat` как existing local — выбираем → window пересоздан в существующем `.worktrees/test-feat`, новый `claude --resume`.
17. Status bar: слева project name (фон меняется при зажатом prefix); по центру windows c `●` для тех где жив `claude`; справа branch + dirty/clean + window count. Refresh каждые 5s.

## Open follow-ups (не входят в этот план)

- Точная привязка `claude --resume <session-id>` per-window (требует знания внутреннего API claude CLI; сейчас MVP с picker'ом).
- Авто-restore task'ов из existing `.worktrees/*` при `prefix + P` (сейчас manual через `prefix + c`).
- lazygit popup (`prefix + g`).
- Второй AI-агент на одну задачу (codex/aider в дополнение к claude).
- Защита от двух одновременных `prefix + c` с одним именем ветки (race condition).
