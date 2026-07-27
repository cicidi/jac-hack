# TimeWeaver Demo UI Redesign — Design Spec

**Date:** 2026-07-26
**Status:** Approved (direction confirmed by user)
**Target:** `timeweaver/frontend.cl.jac` (the real Jac app, `jac start`) — mockup HTML is reference only
**Context:** Jac hackathon demo. Judges see the running Jac app.

## 1. Problem

Current UI (frontend.cl.jac + 3D mockup) has three demo-killing flaws:

1. **进城看不到内容** — entering a city does not auto-frame the city board; users must drag the mouse to find content. Judges get lost.
2. **Workflow 不清晰** — no guidance on what to do next; the flow (pick city → transport → add to trip → depart) is implicit.
3. **Graph story invisible** — the core Jac selling point ("the board IS the graph", walker traversal, plan→memory flip) is not visible anywhere in the UI.

## 2. Goals

- **Simple, easy to operate**: a judge can drive the full demo with zero instructions.
- **Cool-looking**: full-screen 3D board, cinematic auto camera, glow, travel animation.
- **Proves why Jac's graph design is good**: live graph view fed by real walkers on the real persisted graph; every UI action visibly mutates the graph.
- Cover as much of `docs/prd/timeweaver-prd.md` P0 as hackathon time allows.

## 3. Layout (approved hybrid: guided flow + contextual panel)

```
┌────────────────────────────────────────────────────────┐
│ TimeWeaver  ①选城市→②选交通→③加行程→④出发   [🔍 Graph] │
├───────────────────────────┬────────────────────────────┤
│                           │ Right panel (two tabs)      │
│   🗺️ 3D BOARD (hero)      │ world: [🌆城市] [🕸️Graph]   │
│   auto camera on enter    │ city:  [📋选项] [🕸️Graph]   │
│                           │ Graph tab: live nodes/edges │
│ ┌──────────────────────┐  │ + walker path highlight     │
│ │💬 Chat bar (expandable)│ │                             │
│ │🧠 LLM thinking + input │ │                             │
│ └──────────────────────┘  │                             │
└───────────────────────────┴────────────────────────────┘
```

- **Step bar (top)**: 4 steps; current step pulses; completed steps get a checkmark; step auto-advances on action.
- **Right panel**: always tabbed. First tab is contextual content (world → city cards with match scores; city → 5 booking categories with "+ Add to Trip"). Second tab is always the live graph.
- **Chat bar (bottom-left)**: collapsed by default to a single input row; expands to show LLM thinking stream. UI clicks auto-type natural-language messages (PRD §2.4: chat is the only channel).

## 4. UX Fixes

### 4.1 Camera (pain point #1)
- On city entry: camera auto-animates to a fixed cinematic 3/4 top-down framing where all city pieces are visible at once. No dragging required at any point in the scripted demo flow.
- "Reset view" button as fallback.
- World view default framing shows all 6 cities + Shanghai + route lines on load.

### 4.2 Workflow guidance (pain point #2)
- Step bar pulses the current step; after each action the step auto-advances.
- Chat narrates the next action after every state change ("现在选个交通工具 →").
- Only the relevant action is visually emphasized at each step (e.g., transport buttons glow after city pick).

## 5. Graph View (why Jac is good)

- Data source: real `graph_snapshot` walker returning nodes + edges from the actual persisted per-user graph. **No fake data in the graph view.**
- 2D canvas force-layout (hand-rolled, no extra npm dep beyond three).
- Renders: root, regions, cities, memories, plans, steps; edges Within / Route / Next / HasStep / Reference.
- **Live mutation proof**:
  - "+ Add to Trip" → new Step node + HasStep edge appears live (switch to Graph tab right after clicking).
  - `enter_place` → walker traversal path along Within edges highlights frame-by-frame.
  - "完成旅行" → plan node color flips blue → gold (kind: plan → memory, one field flip, zero migration).
- "🔍 Graph" button (top bar) expands the graph tab to full-screen overlay = PRD P0.9 Under-the-Hood reveal.

## 6. PRD Coverage

| PRD item | In scope | Notes |
|----------|----------|-------|
| P0.1 Chat→walker | ✅ | Real `root spawn`; fixed trigger-phrase mapping ("把我移到SF" etc.) per PRD risk table |
| P0.2 World board + city cards + match scores | ✅ | Match scores from seeded data |
| P0.3 City options, 5 categories, Add to Trip, Confirm | ✅ | flights/hotels/restaurants/attractions/friends |
| P0.4 Recursive drill-down | ✅ (1 level) | city board with attraction ring; sub-levels cut |
| P0.5 Memory-cited recommendations | ✅ | "李薇说比东京更甜"-style citation tags on options |
| P0.6 Step nodes + live cost update | ✅ | cost summary in options panel header |
| P0.7 Reschedule propagation | ⚠️ simplified | "SF +1天" button → affected Steps flip NEEDS_REVIEW color |
| P0.8 Plan→Memory flip | ⚠️ simplified | "完成旅行" button → node flips blue→gold |
| P0.9 Under-the-Hood reveal | ✅ | = Graph tab + full-screen overlay |

**LLM strategy:** jac.toml has no DeepSeek configured yet. Walkers are written to the PRD interface but return seeded mock data + simulated thinking stream (typewriter effect in chat). When a key is configured, swap internals to `by llm` with zero client changes.

## 7. Architecture

### Files

| File | Responsibility |
|------|----------------|
| `timeweaver/frontend.cl.jac` | App shell: step state machine, panels, chat bar, layout |
| `timeweaver/board3d.cl.jac` | Three.js scene: world board, city board, travel animation, auto camera |
| `timeweaver/graphview.cl.jac` | 2D graph canvas: force layout, node/edge rendering, path highlight |
| `timeweaver/server.jac` | New walkers + extended seed (edit in place) |

### New walkers (server.jac)

| Walker | Input | Returns |
|--------|-------|---------|
| `get_board_state` | — | regions, cities, routes, match scores, pawn location |
| `city_options` | city name | 5 categories × 3 options, each with price/tag/citation |
| `add_to_trip` | city, category, option index | created Step node (persisted) |
| `enter_place` | city name | attraction list for city board + traversal path |
| `graph_snapshot` | — | all nodes + edges (id, kind, label, color, edge type) |
| `chat_command` | message text | intent → spawns walker above, returns thinking lines + result |
| `complete_trip` | plan id | flips kind plan→memory |
| `reschedule` | city, days delta | shifts Next chain, flips stale Steps to NEEDS_REVIEW |

### Client state machine

Steps: `WORLD(1) → CITY_PICKED(2: transport) → IN_CITY(3: add to trip) → DEPARTED/BOOKED(4)`.
State lives in frontend.cl.jac `useState`; graph snapshots re-fetched after every mutation.

## 8. Demo Narrative (90-second script the UI must support)

1. Open app → chat shows "已加载你的记忆图谱" + extracted preference tags
2. Click SF city card → step ② pulses, transport buttons glow
3. Pick ✈️ → plane arc animation → auto camera into city board
4. Right panel shows options with 李薇 citations → click "+ Add to Trip" ×2
5. Switch to Graph tab → judge sees the two Step nodes attached to the Plan node
6. Click "完成旅行" → plan node flips blue → gold
7. Full-screen graph overlay → closing line: "一个文件，一张图，walker 在上面走"

## 9. Validation

- `jac check` passes after every change
- `jac start` runs; browser test via Playwright: full demo script above executes with no console errors; city board is fully visible without dragging (screenshot verified)
- Refresh persistence: Step nodes survive reload (proves auto-persistence)

## 10. Explicit Non-Goals

- No real LLM calls until key is configured (mock behind walker interface)
- No sub-city drill-down (level 3+)
- No Diary tab (diary HTML pages already exist separately; chat welcome message links concept only)
- No mobile layout
- No auth hardening
