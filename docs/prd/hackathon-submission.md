## Inspiration

The two hardest unsolved problems in AI agents right now are **long-term memory** (agents that remember you across sessions) and **agentic planning** (agents that reason forward from what they know). Today these are two separate stacks: a vector store + a planner + a state machine + a graph DB + an agent framework, glued together in Python. We asked: what if memory and plan are the same thing at different points in time? A plan is a not-yet-happened memory; a memory is a plan that came true. Modeled as a graph, the two are one node type separated by a single field. TimeWeaver was born from this insight.

## What it does

TimeWeaver is a full-stack travel planning app where your past memories and future plans live as nodes on a single, self-persisting graph — rendered as a 3D Monopoly-style board. The protagonist is **you**: a developer based in Shanghai with past trips (Tokyo, Seoul, Singapore) and 3 hackathon experiences. The LLM reads your memory graph, walks edges (Route, Within, Knows, LocatedAt, HappeningAt), discovers intersections, and recommends where to go next.

**Key features:**
- 🗺️ 3D board with per-category icons (bridge for attractions, avatar for friends, house for restaurants)
- 💬 Chat-driven UI — UI clicks auto-translate to natural language, LLM is the single entry point
- 🧠 Thinking stream — every LLM reasoning step visible in chat as a log
- 🔍 Walker search discovers strangers (Li Wei on Xiaohongshu) whose travel diaries match your preferences
- ✈️ "i will go sf" → plane auto-flies, no clicking required
- 🕸️ Under the Hood — live graph visualization showing the real nodes and edges
- 📋 Sidebar with LLM-generated flights, hotels, restaurants, friends, events — all with "why this fits you" citations
- ⏳ TimeWeave — +1 day ripples through the trip chain, stale bookings auto-flagged

## How we built it

**Language:** Jac (compiles to Python bytecode + JavaScript, single codebase for server + client)

**Server** (`server.jac` — ~500 lines):
- 1 Node type (Entry) + 1 Step type + 9 Edge types — all entities share the same node
- 4 core walkers: `agent_loop` (routes intent), `graph_weaver` (reads graph, recommends), `graph_update` (writes graph, propagates changes), `enter_place` (recursive drill-down)
- `by llm` for type-safe AI calls — compiler enforces return types, catches LLM errors at build time
- Zero database code — nodes under `root` auto-persist, per-user isolation is native

**Client** (`frontend.cl.jac` + `board3d.cl.jac` — ~700 lines):
- Three.js 3D board via `.cl.jac` (React-compatible)
- CSS2DRenderer for labels and SVG icons
- SSE streaming for thinking display (adapted from `this_is_jac` reference)
- `sv import` generates transparent RPC — no fetch, no JSON.parse, no serializers

**Data model (the key insight):**
- Every entity is an `Entry` node with different attributes — restaurant has `cuisine`, city has `landmark`, friend has `knows_food`
- LLM discovers attributes at runtime and adds them to the graph — no pre-defined schema
- Schema only exists at the render boundary — `by llm` returns a typed `CitySidebar` obj, compiler-enforced
- Plan → Memory = one field flip (`kind = "memory"`) — same node, same edges, zero migration

## Challenges we ran into

**Mermaid compatibility** — Diagrams broke across multiple version changes (11.x → 10.9 → 10.8). The `>` flag shape, `\` escape characters, and `<br/>` inside circular nodes all caused silent parse failures in different Mermaid versions.

**React state batching** — Multiple `push_chat` calls in a synchronous block after `root spawn` were batched by React, causing only the final state to render. Fixed by collecting all messages and assigning `chat` once.

**CSS specificity on dark backgrounds** — The Python column (`#2b5b84` dark blue) and Jac column (`#0d1117` dark) needed complete CSS rewrites. The generic `code { background: #F5F2EC }` rule kept showing white patches on dark backgrounds until we scoped every element (p, pre, code, strong, winner) to `.py` and `.jac` explicitly.

**Seed data persistence** — Clearing `.jac/data` to rebuild the client bundle also wiped the persisted graph. Had to remember to re-run `seed_data` walker after every clean build.

**Jac type checker** — `list[dict[str,str]]` doesn't support `.concat()` or `+` operator natively. Had to use `push_chat` helper which calls `chat.concat` on the component's `has` field (which is typed as `any`).

## Accomplishments that we're proud of

- **4-hour build** — 0 lines of database infrastructure. In Python this would be ~200 lines of SQLAlchemy + Alembic + connection pooling before writing a single feature.
- **Plan → Memory flip** — one field change. Same node, same edges, same graph. No cross-table migration, no transaction, no rollback handling. This is the demo's "aha" moment.
- **LLM walks edges, not queries a database** — the recommendation engine doesn't call `search_flights()` then `search_hotels()` then `find_friends()`. It walks `Route → Within → Knows+LocatedAt → HappeningAt` edges in parallel, discovers intersections, and assembles the recommendation from what it finds.
- **UI clicks = natural language** — clicking "San Francisco" auto-types "I choose San Francisco" into chat. The LLM is the single entry point for all interactions. No two-path architecture (click handlers vs chat handlers).
- **Schema only at the render boundary** — intermediate data has no schema. The LLM discovers a hackathon, gives it `capacity=200`, adds it to the graph. No `ALTER TABLE events ADD COLUMN capacity`. The render schema (`CitySidebar`) is assembled at the last moment from whatever the walker finds.

## What we learned

- **The domain IS the architecture.** TimeWeaver's graph (places, people, plans, memories connected by relationships) maps 1:1 to Jac's Object Spatial Programming model. When the domain is a graph, graph-native languages eliminate an entire infrastructure layer.
- **LLM calls need compiler enforcement.** `by llm` returning a typed Obj (not a dict) means the LLM can hallucinate content but can't corrupt the data model. A typo in a field name is a compile error, not a runtime crash.
- **Attributes should be runtime, not compile-time.** 10 entity types × 1 Node type = all entities share the same structure. Adding a new attribute (like `capacity` on an event) costs zero schema changes. In SQL, this would be `ALTER TABLE` + migration + ORM update + serializer update × every consumer.
- **The graph popup sells the idea.** When users click "Under the Hood" and see the real nodes and edges, they understand that "the board IS the graph" — not a UI metaphor, but the actual data structure.
- **Mock data with LLM citations feels real.** Every flight/hotel/restaurant has a "why this fits you" citation referencing a specific memory. It creates the illusion of personalization even with mock data.

## What's next for TimeWeaver

- **Real `by llm` integration** — current mock data is hardcoded. Swap to actual LLM calls for dynamic option generation and personalized citations.
- **Multi-user graph search** — walker traverses other users' public memories to find matching travel patterns (Li Wei @ 82% match was the demo of this concept).
- **Social graph crawling** — connect LinkedIn and Xiaohongshu APIs to discover real friends and real travel content near destinations.
- **Memory → Vlog auto-generation** — after a trip completes, LLM generates a new diary entry in the user's writing style (few-shot from existing diaries).
- **Real-time collaboration** — shared trip planning with WebSocket board sync.
- **Mobile WASM build** — Jac supports WASM compilation natively, enabling offline-capable mobile app.
