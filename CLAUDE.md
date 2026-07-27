# jac-hack — CLAUDE.md

<!-- PROTECTED:CRITICAL-RULES -->

## Local Override

CRITICAL: If `CLAUDE.local.md` exists, read it before doing anything else.
- Claude Code auto-loads this file; OpenCode must use Read tool explicitly.

## Project: Jac Hackathon

Build a full-stack web application using the Jac programming language during a hackathon.
Active initiative: `jac-hackathon`

### Tech Stack
- **Language:** Jac (compiles to Python bytecode, JavaScript, native machine code)
- **Package Manager:** `jac` binary (self-contained toolchain)
- **UI:** `.cl.jac` (React-style components) + jac-shadcn component library
- **Backend:** Jac walkers + graph-native persistence
- **AI:** `by llm()` typed function calls, MCP integration
- **Deployment:** `jac start` (single command: local dev to K8s)
- **Testing:** `jac test`

### Reference Ecosystem (58 repos in `reference/`)
- `reference/jac/` — language compiler & 9 example apps
- `reference/this_is_jac/` — tech demo (guestbook, LLM, wasm, npm+PyPI interop)
- `reference/littleX/` — full-stack social media app (best reference architecture)
- `reference/jac-shadcn/` — shadcn/ui components for Jac
- `reference/agentic-ai-tutorial/` — 7 AI agent patterns (generate, extract, invoke, route, pipe, loop, spawn)
- `reference/jac-mcp-playground/` — MCP integration
- `reference/jaseci_tutorial_code/` — linear tutorial episodes (4-10)
- See `REFERENCE.md` for full curated map

### Key Commands
```bash
export PATH="$HOME/.local/bin:$PATH"
jac create <name>       # scaffold new project
jac start               # serve with hot reload
jac check               # type check
jac test                # run tests
jac build               # production build
jac fmt                 # format source
```

## Mandatory Guardrails

### Git
- Never push to main/master — all changes through PR
- Never force push; never delete remote branches without confirmation
- Branch: `{type}/{issue-id}-{short-description}`
- Commit: Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`)

### Code
- Never hardcode secrets or tokens — use env vars; never commit `.env` files
- Never log passwords, tokens, or PII
- Never bypass auth checks — always validate permissions
- Use parameterized queries — never interpolate user input into SQL/shell/HTML
- Code must pass `jac check` before commit
- No commented-out code; no `TODO` without a linked GitHub issue
- Don't modify PROTECTED blocks; don't fabricate information — ask when uncertain
- Reference examples in `reference/` before writing from scratch

### Jac-Specific
- `.jac` = backend (walkers, nodes, edges), `.cl.jac` = frontend components
- Graph-native persistence: objects persist automatically via `root` — no database needed
- `by llm()` is a typed function call — the compiler builds the prompt and enforces the return type
- `pub` walkers auto-generate REST endpoints; use `:pub` tag
- One codebase, all targets: `jac start` (web), `jac run` (CLI), `jac build` (native)

## Compaction & State Persistence

- Save task progress to `docs/state/` before compaction; compact early (50-70% context)
- After compaction: re-read `docs/state/` and `CLAUDE.local.md`

## Context Management

1. Clarify goal — if unclear, ask user
2. Check `docs/<initiative>/` for PRD/design docs and prior discussions
3. Recall state — read prior state files and `CLAUDE.local.md`
4. Verify all referenced documents are actually read before proceeding

## Workflow Selection

- Simple, clear, low-risk → just do it
- Bug fix with reproduction → debug → fix → verify
- Minor refactoring → edit, run tests, done
- Unclear requirements / large scope → brainstorm → spec → implement
- Complex or high-risk → TDD + loop engineering
- Large feature → brainstorming + TDD + loop

## Auto Memory

- Upfront rules override auto-memory; never let auto-memory write back into CLAUDE.md

## Development Loop

- After every code change: run `jac check` + `jac test` before marking task complete
- Commit in logical chunks with conventional commit messages
- Check `reference/` for examples before implementing new patterns

<!-- END PROTECTED:CRITICAL-RULES -->
