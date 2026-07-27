# Why Jac for TimeWeaver — Honest Technology Analysis

**Context:** TimeWeaver is a 4-hour hackathon project. Full-stack travel planning app with AI agent, graph-native persistence, 3D board, chat-driven interaction. Spec and PRD: `docs/prd/timeweaver-prd.md`.

This document analyzes what TimeWeaver actually needs, where Jac genuinely helps, where it doesn't, and where other stacks would be better. No hype.

---

## 1. What TimeWeaver Actually Needs

Stripped of narrative, the technical requirements are:

| Requirement | Concrete Need |
|-------------|---------------|
| **Data persistence** | Store user memories, plans, cities, attractions, friends, chat history. Multi-entity graph with relationships. |
| **AI agent** | Call LLM to extract preferences, match cities, generate mock bookings, reason about friend overlap. Tool calling (ReAct). |
| **Frontend** | 3D board (Three.js), chat panel, sidebar. React components. |
| **State sync** | Client triggers LLM → LLM updates data → client re-renders. Streaming for thinking display. |
| **Business logic** | Travel rules (Pacific = no car), schedule propagation (+1 day ripples), plan→memory lifecycle. |
| **User isolation** | Per-user data isolation out of the box. |
| **Auth** | Login/signup (demo quality is fine). |
| **Time budget** | 4 hours total. Cannot spend 2 hours on infrastructure. |

---

## 2. Jac's Genuine Advantages

### 2.1 Graph-Native Persistence — Zero Infrastructure Code

**What TimeWeaver needs:** Store Entry nodes (person, city, attraction, restaurant, memory, plan, event, tip, chat) + Step nodes (flight, hotel, rental, visit, meet) + 9 edge types connecting them. All per-user isolated. Queryable. Survives page refresh.

**In Python (FastAPI + SQLAlchemy + PostgreSQL):**

```python
# models.py — ~80 lines
class Entry(Base):
    __tablename__ = "entries"
    id = Column(UUID, primary_key=True)
    user_id = Column(UUID, ForeignKey("users.id"))
    kind = Column(String)  # "person" | "city" | ...
    name = Column(String)
    properties = Column(JSONB)  # free-form attributes

class Edge(Base):
    __tablename__ = "edges"
    id = Column(UUID, primary_key=True)
    from_id = Column(UUID, ForeignKey("entries.id"))
    to_id = Column(UUID, ForeignKey("entries.id"))
    edge_type = Column(String)  # "LocatedAt" | "Within" | ...
    properties = Column(JSONB)

# Plus: Alembic migration, session management, connection pooling,
# query builders for graph traversal, N+1 optimization...
# ~200 lines before any feature code
```

Plus you'd either write raw SQL for graph traversal or add Neo4j alongside PostgreSQL. Two databases, two ORMs, two connection pools.

**In Jac:**

```jac
node Entry {
    kind: str,
    name: str,
    // free-form attributes, no schema migration needed
}

edge LocatedAt { }   // Entry → Entry
edge Within { }
edge Route { modes: list<str>, distance_km: float }
// ... 6 more edges

// Persistence: 0 lines. Nodes under root, auto-persisted, per-user isolated.
// Graph traversal: walker沿边走过去. No SQL, no query builder.
```

**Real savings:** ~200 lines of infrastructure → 0. But more importantly: 0 ongoing maintenance. No migrations when you add a field to Entry. No N+1 bugs from ORM lazy loading. Graph traversal that reads like the domain.

**Honest caveat:** Jac's graph persistence is a black box compared to PostgreSQL. You can't run `SELECT * FROM entries WHERE ...` for debugging. The tradeoff is DX simplicity vs operational visibility. For a hackathon demo, DX wins. For production, you'd want observability tooling.

---

### 2.2 Walker Traversal = Domain Logic in the Graph

**What TimeWeaver needs:** Travel logic lives in relationships between places, not in imperative code.

Example: "Shanghai → San Francisco: can fly, cannot drive. San Francisco → Los Angeles: can fly or drive."

**In Python:**

```python
# booking_agent.py
def get_travel_modes(origin: str, destination: str) -> list[str]:
    if origin == "Shanghai":
        return ["PLANE"]  # Pacific rule — hardcoded
    if (origin, destination) in [("SF", "LA"), ("LA", "SF")]:
        return ["PLANE", "CAR"]  # same-region rule — hardcoded
    # ... more hardcoded rules
```

Rules scattered across service files. Adding a city pair = finding every file that checks travel modes.

**In Jac:**

```jac
// The rule lives on the edge itself. One place.
edge Route {
    modes: list<str>,      // ["PLANE"] or ["PLANE", "CAR"]
    distance_km: float,
}

// Shanghai→SF:    modes = ["PLANE"]           — Pacific rule is HERE, not in code
// SF→LA:          modes = ["PLANE", "CAR"]     — same-region rule is HERE
// Paris→Rome:     modes = ["PLANE", "CAR"]

// The walker doesn't check rules. It reads the edge.
walker booking_agent(city) {
    route = -->Route;        // walk to the connecting edge
    if "CAR" in route.modes {
        // show rental car options
    }
}
```

**Real advantage:** Adding Rome→Milan just means creating one more Route edge with `modes: ["PLANE", "CAR"]`. Zero code changes. The walker doesn't need to know about Italy.

**Honest caveat:** This pattern works well for declarative rules (modes, distance). It doesn't help with complex conditional logic ("if season is winter AND distance > 500km AND user has snow tires"). For those, you'd still write conditional walker code.

---

### 2.3 Plan → Memory Flip — One Field, Zero Migration

**What TimeWeaver needs:** When a trip ends, the Plan becomes a Memory. It keeps the same attractions, same friends, same references. It just changes role — from "about to happen" to "happened."

**In Python:**

```python
# Two tables: plans, memories
# Flip = SELECT from plans + INSERT INTO memories + DELETE from plans
# Plus: copy foreign keys (steps, places, friends), rebuild edges,
# update Reference targets, wrap in a transaction, handle rollback.

def flip_plan_to_memory(plan_id: UUID, user_id: UUID):
    with transaction():
        plan = db.query(Plan).filter(Plan.id == plan_id).first()
        memory = Memory(
            id=plan.id,  # keep same ID for references
            user_id=user_id,
            title=plan.title,
            detail=plan.detail,
            tags=plan.tags,
            # ... copy every shared field
        )
        db.add(memory)
        # Copy steps → memory_steps
        # Update Reference edges: plan_id → memory_id
        db.delete(plan)
        # ~40 lines, must be tested
```

**In Jac:**

```jac
walker plan_to_memory(plan_node) {
    plan_node.kind = "memory";  // That's it.
    // Same node. Same edges. Same graph.
    // Everything that referenced this plan still works.
    // The board just renders it in gold instead of blue.
}
```

**Why this matters for the demo:** This is the "aha" moment. The judge sees a node change color and keep all its connections, and realizes there's no database migration happening. It's visible, immediate, and technically correct.

**Honest caveat:** If Memory and Plan need genuinely different schemas (e.g., Memory has a `rating` field that Plan doesn't), you'd still handle that — but in Jac you just add the field to Entry and it's available. No ALTER TABLE.

---

### 2.4 `by llm` as Language Primitive — Compiler-Enforced AI Calls

**What TimeWeaver needs:** Every user action triggers LLM reasoning. Extract preferences from diaries. Match cities to memories. Generate mock flights and hotels. Reason about friend overlap. Nine walkers, most of them call the LLM.

**In Python (LangGraph):**

```python
from langgraph.preprocessed import create_react_agent

agent = create_react_agent(
    model,
    tools=[search_flights, search_hotels, find_friends],
    state_schema=AgentState,
)

result = agent.invoke({"messages": [HumanMessage(content="...")]})
# result is a dict. Hope the keys are right.
# Parse manually. Hope the types are right.
# If the LLM returns {"flghts": [...]} (typo), it fails at runtime.
```

**In Jac:**

```jac
// The compiler enforces the return type.
// If by llm returns {flghts: [...]} (typo), it's a COMPILE error, not a runtime crash.
obj CitySidebar {
    city_name: str,
    flights: list<FlightOption>,
    hotels: list<HotelOption>,
    // ...
}

result: CitySidebar = by llm(tools=[...]);
// Type mismatch → caught at jac check, before the demo starts.
```

**Real advantage:** The compiler is a safety net between the LLM and your graph. The LLM can hallucinate, but it can't corrupt your data model — the compiler rejects invalid returns before they touch a node.

**Honest caveat:** `by llm` is still calling an LLM. DeepSeek can still return nonsense content inside valid fields (e.g., a flight price of ¥99,999). Type safety prevents structural errors, not semantic errors. You still need the same prompt engineering effort.

---

### 2.5 One Language, Full Stack

**What TimeWeaver needs:** Server (graph + walkers + AI) + Client (React + Three.js + chat + sidebar). Data flows between them.

**In Python + React:**

```
Server:   FastAPI (Python) — route handlers, serialization, error handling
Client:   React (TypeScript) — components, state, fetch calls
Bridge:   OpenAPI schema, fetch(), JSON.parse(), type definitions on both sides
          If server changes a field name → client silently breaks → runtime error
```

**In Jac:**

```
Server:   .jac file — nodes, edges, walkers
Client:   .cl.jac file — same language, same type system
Bridge:   sv import from .server { walker1, walker2 }  ← transparent RPC
          root spawn walker(args)  ← looks like a function call
          Compiler checks parameter types across the boundary
```

**Real advantage:** No API schema to maintain. No fetch boilerplate. No JSON parsing. `sv import` generates the RPC layer. The compiler catches type mismatches between client and server at build time.

**Honest caveat:** `.cl.jac` components still compile to React/JavaScript. The Three.js integration is the same npm packages you'd use in any React project. The 3D board isn't magically easier — Jac just removes the API bridge layer, not the rendering complexity.

---

### 2.6 Recursive Drill-Down — One Walker, N Levels

**What TimeWeaver needs:** World board → click city → attraction board → click attraction → sub-spot board. Potentially infinite depth. Each level has the same structure: places, edges between them, a board rendering.

**In Python:**

```python
# You'd write a recursive function or a separate handler per level:
@app.get("/board/world")
def world_board(): ...

@app.get("/board/city/{city_id}")
def city_board(city_id: UUID): ...    # different params, different query

@app.get("/board/attraction/{attraction_id}")
def attraction_board(attraction_id: UUID): ...  # another one

@app.get("/board/subspot/{subspot_id}")
def subspot_board(subspot_id: UUID): ...  # and another
```

**In Jac:**

```jac
walker enter_place(current_place) {
    visit current_place;              // render this level
    children = -->Within;             // walk one edge deeper
    for child in children {
        spawn enter_place(child);     // SAME walker, next level
    }
}

// 4 levels deep = enter_place called 4 times. Same code.
```

**Real advantage:** Adding a 5th level (sub-spot → sub-sub-spot) costs zero additional code. The walker recurses as deep as your Within edges go.

**Honest caveat:** This is elegant, but it's also achievable in Python with a recursive function + a generic `board_renderer(place, level)`. The Jac version is cleaner, but the concept isn't exclusive to Jac.

---

## 3. Where Jac Doesn't Help (Honest Assessment)

### 3.1 The 3D Board

Three.js is JavaScript. `.cl.jac` components compile to React/JS. The 3D rendering complexity — camera, lighting, geometry, animations — is identical in any stack. Jac removes the API bridge but doesn't make Three.js easier.

### 3.2 The LLM's Intelligence

`by llm` is a typed function call to DeepSeek. The quality of recommendations, the relevance of city matching, the creativity of mock data — these depend on prompt engineering and model capability. Jac doesn't make the LLM smarter.

### 3.3 Frontend Complexity

Chat panel with streaming, sidebar with collapsible sections, 3D board with drag/zoom, state management across components — this is React complexity. `.cl.jac` gives you React with a cleaner syntax, but the architectural decisions (where does state live, how do components communicate) are the same.

### 3.4 Ecosystem & Tooling

- **Python** has: pytest, FastAPI built-in OpenAPI docs, SQLAlchemy migrations, LangChain ecosystem, HuggingFace, 10+ years of StackOverflow.
- **Jac** has: `jac check`, `jac test`, `jac fmt`. Much smaller. If you hit a Jac-specific bug, you're reading compiler source.

### 3.5 Production Readiness

For a production app, you'd still need (regardless of language):
- Proper error handling and retry logic
- Rate limiting for LLM calls
- Observability (logging, metrics, tracing)
- CI/CD pipeline
- Secrets management

Jac doesn't eliminate any of these. The hackathon demo doesn't need them, but a real product would.

---

## 4. Honest Comparison Matrix

| Capability | Jac | Python + LangGraph | Next.js + Vercel AI SDK |
|-----------|-----|-------------------|------------------------|
| Graph persistence | ✅ Built-in, zero code | ❌ PostgreSQL + Neo4j, ~200 lines | ❌ Same |
| Walker/graph traversal | ✅ Native, reads like domain | ❌ SQL queries or Neo4j Cypher | ❌ Same |
| Plan→Memory flip | ✅ One field change | ❌ Cross-table migration, ~50 lines | ❌ Same |
| LLM call with type safety | ✅ `by llm`, compiler-enforced | ⚠️ LangGraph, runtime validation | ⚠️ Vercel AI SDK, runtime |
| Full-stack type safety | ✅ Same language, `sv import` | ❌ Python↔TypeScript, no shared types | ✅ tRPC (TypeScript only) |
| Recursive drill-down | ✅ One walker, N levels | ⚠️ Recursive function, manageable | ⚠️ Same |
| Business rules on edges | ✅ Route.modes lives on edge | ❌ Scattered in service files | ❌ Same |
| 3D board (Three.js) | ⚠️ Same JS complexity | ⚠️ Same | ⚠️ Same |
| LLM quality | ⚠️ Same prompt engineering | ⚠️ Same | ⚠️ Same |
| Ecosystem / libraries | ❌ Small | ✅ Massive | ✅ Massive |
| Production tooling | ❌ Immature | ✅ Mature (pytest, Alembic, etc.) | ✅ Mature |
| 4-hour hackathon viability | ✅ **0 infrastructure lines** | ❌ ~2 hours on infrastructure | ⚠️ ~1 hour on setup |

---

## 5. Conclusion: When Jac Wins, When It Doesn't

### Jac is the right choice for TimeWeaver because:

1. **The domain IS a graph.** Travel = places connected by routes, people connected to places, memories referencing plans. Jac's graph-native persistence removes the biggest source of boilerplate.

2. **4-hour time budget.** Infrastructure code that takes 2 hours in Python takes 0 hours in Jac. Those 2 hours go into demo features instead.

3. **The demo's "aha" moment depends on graph traversal being visible.** Plan→Memory flip, recursive drill-down, Route edge rules — these are the judge's WOW beats, and they're genuinely cleaner in Jac than in any alternative.

4. **LLM calling is first-class.** `by llm` with compiler-enforced return types prevents the most common AI integration bug (LLM returns wrong shape → runtime crash). For a live demo where you can't afford crashes, this matters.

### Jac would NOT be the right choice if:

- You needed to integrate with the Python AI ecosystem (LangChain tools, HuggingFace models, pandas/numpy)
- You needed production-grade observability and debugging tooling
- Your team already knew Python + React and had 0 Jac experience
- The app didn't have a graph-shaped domain (e.g., a simple CRUD API)
- You had more than 4 hours (the infrastructure gap shrinks with time)

### Bottom line

TimeWeaver's domain model (places, people, plans, memories — connected by relationships) maps directly to Jac's Object Spatial Programming model. The graph IS the app. In any other stack, you'd spend significant effort building the graph layer that Jac gives you for free. That's the honest advantage.

But Jac doesn't make the LLM smarter, the 3D board easier, or the frontend simpler. It wins in the layer between the LLM and the UI — where data needs to be structured, related, persisted, and traversed. For TimeWeaver, that layer is the entire product.
