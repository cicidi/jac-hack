# TimeWeaver Demo UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild the TimeWeaver demo UI as a guided, auto-framed, graph-visible experience in the real Jac app, per `docs/superpowers/specs/2026-07-26-timeweaver-ui-redesign-design.md`.

**Architecture:** Backend walkers (server.jac) return typed view objs to the client; client is three `.cl.jac` files — app shell with 4-step state machine, Three.js board with fully-scripted auto camera, and a 2D canvas graph view fed by a real `graph_snapshot` walker. All LLM output is mock data behind walker interfaces.

**Tech Stack:** Jac 0.34.7 (`.jac` server + `.cl.jac` client), Three.js 0.160 (npm, via Vite), React 18 hooks, `jac start` / `jac check`.

## Global Constraints

- Run all jac commands: `cd /home/cicidi/project/jac-hack/timeweaver && export PATH="$HOME/.local/bin:$PATH" && jac <cmd>`
- **No git repo** at jac-hack or timeweaver — skip all commit steps.
- Existing walkers `extract_diary` / `search_graph` in server.jac: leave untouched.
- Client→server call pattern: `result = root spawn walker_name(...)` inside `async def`; read `result.reports[0]`. Walkers must be `walker:pub` and use `can run with Root entry`.
- View obj pattern (from tutorial 10): `obj XxxView { has ... }`, node method `def to_xxx_view -> XxxView`, walker `has reports: list[XxxView] = []` + `report view;`.
- Typed edge traversal: `[self->:Route:->[?:Place]]`, outbound create: `a +>: HasStep() :+> b`, node id: `jid(node)`.
- Client npm import: `import from "three" { Scene, ... }`; component files use `import from react { useRef, useEffect }`.
- All file paths below are relative to `/home/cicidi/project/jac-hack/timeweaver/`.
- **Reseed requirement:** seed_data skips if Places exist. Before demo/testing, stop server and `rm -rf .jac/data` to force reseed.

---

### Task 1: Backend — view objs, seed v2, 8 walkers (server.jac)

**Files:**
- Modify: `server.jac` (append new code; edit `seed_data`; extend `Place` node)
- Create: `tests/smoke_walkers.sh`

**Interfaces:**
- Produces (client contract, Task 4 consumes):
  - `get_board_state() -> reports[0]: BoardStateView{cities: list[CityView], memories: list[MemView]}`
  - `CityView{id, name, landmark, board_x: float, board_z: float, match_score: int, match_tag: str, modes: list[str], home: bool}`
  - `city_options(city: str) -> reports[0]: CityOptionsView{city, summary, flights, hotels, restaurants, attractions, friends}` — each `list[OptionView{name, detail, price, tag, citation}]`
  - `add_to_trip(city: str, category: str, idx: int) -> reports[0]: AddResultView{step: StepView, count: int}`
  - `enter_place(city: str) -> reports[0]: EnterView{city, items: list[OptionView]}`
  - `graph_snapshot() -> reports[0]: GraphView{nodes: list[GraphNodeView{id, kind, label, sub}], edges: list[GraphEdgeView{src, dst, etype, label}]}`
  - `chat_command(message: str) -> reports[0]: ChatReplyView{thinking: list[str], reply, action, city}`
  - `complete_trip(city: str) -> reports[0]: str`
  - `reschedule(city: str) -> reports[0]: str`

- [ ] **Step 1: Extend Place node + add match data to seed**

In `server.jac`, edit the `Place` node — add two fields:

```jac
node Place {
    has name: str = "";
    has level: int = 0;
    has tags: list[str] = [];
    has blurb: str = "";
    has landmark: str = "";
    has board_x: float = 0.0;
    has board_z: float = 0.0;
    has generated: bool = False;
    has match_score: int = 0;
    has match_tag: str = "";
}
```

In `seed_data`, replace the 5 city creations + route block with scored cities, Shanghai-outward routes, and 3 SF attractions:

```jac
        sf = Place(name="San Francisco", level=2, tags=["walkable"], board_x=-12.0, board_z=-2.0, landmark="Golden Gate", match_score=94, match_tag="walkable · sushi");
        us +>: Within() :+> sf;
        la = Place(name="Los Angeles", level=2, tags=["car-city"], board_x=-5.0, board_z=8.0, landmark="Palm Tree", match_score=38, match_tag="car-city ⚠️");
        us +>: Within() :+> la;
        nyc = Place(name="New York", level=2, tags=["walkable"], board_x=-10.0, board_z=6.0, landmark="Skyline", match_score=78, match_tag="walkable · 24h");
        us +>: Within() :+> nyc;
        paris = Place(name="Paris", level=2, tags=["walkable"], board_x=10.0, board_z=-5.0, landmark="Eiffel Tower", match_score=82, match_tag="walkable · café");
        europe +>: Within() :+> paris;
        rome = Place(name="Rome", level=2, tags=["walkable"], board_x=7.0, board_z=-7.0, landmark="Colosseum", match_score=65, match_tag="walkable · history");
        europe +>: Within() :+> rome;
        shanghai = Place(name="Shanghai", level=2, tags=["home"], board_x=0.0, board_z=3.5, landmark="Oriental Pearl");
        world +>: Within() :+> shanghai;

        # Routes FROM Shanghai (travel direction) + inter-city
        shanghai +>: Route(modes=["PLANE"]) :+> sf;
        shanghai +>: Route(modes=["PLANE"]) :+> la;
        shanghai +>: Route(modes=["PLANE"]) :+> nyc;
        shanghai +>: Route(modes=["PLANE"]) :+> paris;
        shanghai +>: Route(modes=["PLANE"]) :+> rome;
        sf +>: Route(modes=["PLANE","CAR"]) :+> la;
        la +>: Route(modes=["PLANE","CAR"]) :+> sf;
        paris +>: Route(modes=["PLANE","CAR","TRAIN"]) :+> rome;

        # SF attractions pre-seeded (flagship path never waits on LLM)
        gg = Place(name="Golden Gate Bridge", level=3, tags=["iconic","photo"], blurb="Walk/bike across · 1.7mi", landmark="gate");
        sf +>: Within() :+> gg;
        alc = Place(name="Alcatraz Island", level=3, tags=["history","tour"], blurb="Prison tour · ferry included", landmark="island");
        sf +>: Within() :+> alc;
        fb = Place(name="Ferry Building", level=3, tags=["market","food"], blurb="Artisan food hall · bay views", landmark="market");
        sf +>: Within() :+> fb;
```

- [ ] **Step 2: Append view objs + option catalog to server.jac**

```jac
# ============================================================
# View objs (client contract)
# ============================================================

obj CityView {
    has id: str = "", name: str = "", landmark: str = "";
    has board_x: float = 0.0, board_z: float = 0.0;
    has match_score: int = 0, match_tag: str = "";
    has modes: list[str] = [], home: bool = False;
}
obj MemView { has id: str = "", title: str = "", owner: str = "", tags: list[str] = []; }
obj BoardStateView { has cities: list[CityView] = [], memories: list[MemView] = []; }
obj OptionView { has name: str = "", detail: str = "", price: str = "", tag: str = "", citation: str = ""; }
obj CityOptionsView {
    has city: str = "", summary: str = "";
    has flights: list[OptionView] = [], hotels: list[OptionView] = [];
    has restaurants: list[OptionView] = [], attractions: list[OptionView] = [], friends: list[OptionView] = [];
}
obj StepView { has id: str = "", step_kind: str = "", detail: str = "", price: str = "", status: str = ""; }
obj AddResultView { has step: StepView = StepView(), count: int = 0; }
obj EnterView { has city: str = "", items: list[OptionView] = []; }
obj GraphNodeView { has id: str = "", kind: str = "", label: str = "", sub: str = ""; }
obj GraphEdgeView { has src: str = "", dst: str = "", etype: str = "", label: str = ""; }
obj GraphView { has nodes: list[GraphNodeView] = [], edges: list[GraphEdgeView] = []; }
obj ChatReplyView { has thinking: list[str] = [], reply: str = "", action: str = "", city: str = ""; }

# ============================================================
# Mock option catalog (LLM stand-in — swap to `by llm` later)
# ============================================================

glob CITY_OPTIONS: dict = {
    "San Francisco": {
        "summary": "SF 与你的东京记忆高度匹配 (94%)。步行友好,Ferry Building 像筑地市场,寿司不输东京。8月早晚需薄外套。",
        "flights": [
            {"name": "东航 MU589", "detail": "PVG→SFO 直飞 11h · 8/11 09:00 出发", "price": "¥4,200", "tag": "推荐⭐ 上午到下午开玩", "citation": ""},
            {"name": "国航 CA985", "detail": "PVG→SFO 直飞 · 8/11 13:00 出发", "price": "¥3,600", "tag": "便宜但中午才到", "citation": ""},
            {"name": "大韩 KE23", "detail": "首尔转机 · 多花5小时", "price": "¥3,100", "tag": "最便宜", "citation": "你说过喜欢首尔机场?😏"}
        ],
        "hotels": [
            {"name": "The Marker (联合广场)", "detail": "精品酒店 · 步行10分钟到 Ferry Building", "price": "¥1,200/晚", "tag": "推荐⭐", "citation": "楼下3家咖啡馆 → 匹配首尔咖啡偏好"},
            {"name": "Hotel Kabuki (日本城)", "detail": "日式风格 · 近金门大桥", "price": "¥950/晚", "tag": "日式", "citation": "匹配你的东京情结"},
            {"name": "HI Fisherman's Wharf", "detail": "青旅 · 省钱留给好吃的", "price": "¥350/晚", "tag": "预算", "citation": ""}
        ],
        "restaurants": [
            {"name": "Omakase (Japantown)", "detail": "8座位 · 主厨40年", "price": "¥800/人", "tag": "🍣 AI pick", "citation": "李薇: 海胆比东京更甜"},
            {"name": "Ferry Building 海鲜", "detail": "市场逛吃 · 湾景", "price": "¥200/人", "tag": "市集", "citation": "类似筑地市场体验"},
            {"name": "Mission 屋顶酒吧", "detail": "日落景观位", "price": "¥150/人", "tag": "夜生活", "citation": "匹配首尔屋顶咖啡偏好 · 陈一鸣推荐"}
        ],
        "attractions": [
            {"name": "Golden Gate Bridge", "detail": "步行过桥 1.7mi · 日落最佳", "price": "免费", "tag": "必去", "citation": "李薇: 雾里像悬空城市"},
            {"name": "Alcatraz Island", "detail": "监狱 tour · 需提前2周订票", "price": "¥300", "tag": "历史", "citation": ""},
            {"name": "Ferry Building", "detail": "周六农夫市场", "price": "免费", "tag": "美食", "citation": "李薇: 周六必去"}
        ],
        "friends": [
            {"name": "陈一鸣", "detail": "大学同学 · Mission区 · 懂吃懂隐藏酒吧", "price": "", "tag": "周末有空", "citation": "上次联系 2025年3月"},
            {"name": "Priya Mehta", "detail": "前同事 @Stripe · SoMa", "price": "", "tag": "这周末有空", "citation": ""}
        ]
    }
};

def _generic_options(city: str) -> dict {
    return {
        "summary": f"{city} — LLM 正在根据你的记忆图谱生成建议…",
        "flights": [
            {"name": "东航 MU500", "detail": f"PVG→{city} 直飞 12h", "price": "¥4,800", "tag": "直飞", "citation": ""},
            {"name": "国航 CA981", "detail": f"PVG→{city} 1次转机", "price": "¥3,900", "tag": "便宜", "citation": ""}
        ],
        "hotels": [
            {"name": f"{city} 精品酒店", "detail": "市中心 · 步行友好", "price": "¥900/晚", "tag": "推荐⭐", "citation": "匹配你的步行偏好"}
        ],
        "restaurants": [
            {"name": f"{city} 本地食堂", "detail": "本地人排队", "price": "¥120/人", "tag": "地道", "citation": ""}
        ],
        "attractions": [
            {"name": f"{city} 老城", "detail": "步行游览区", "price": "免费", "tag": "必去", "citation": ""}
        ],
        "friends": []
    };
}

def _opt(d: dict) -> OptionView {
    return OptionView(
        name=d["name"], detail=d["detail"], price=d["price"],
        tag=d["tag"], citation=d["citation"]
    );
}

def _opt_list(ds: list) -> list[OptionView] {
    return [_opt(d) for d in ds];
}
```

- [ ] **Step 3: Append the 8 walkers to server.jac**

```jac
# ============================================================
# Demo walkers (client contract)
# ============================================================

walker:pub get_board_state {
    has reports: list[BoardStateView] = [];

    can run with Root entry {
        cities: list[CityView] = [];
        for c in [-->[?:Place]] {
            if c.name == "World" or c.level != 2 {
                continue;
            }
            modes: list[str] = [];
            if "home" not in c.tags {
                for sh in [-->[?:Place]] {
                    if "home" in sh.tags {
                        for tgt in [sh->:Route:->[?:Place]] {
                            if jid(tgt) == jid(c) {
                                modes = [e.modes for e in [sh-:Route:->tgt]][0];
                            }
                        }
                    }
                }
            }
            cities.append(CityView(
                id=jid(c), name=c.name, landmark=c.landmark,
                board_x=c.board_x, board_z=c.board_z,
                match_score=c.match_score, match_tag=c.match_tag,
                modes=modes, home=("home" in c.tags)
            ));
        }
        mems = [MemView(id=jid(m), title=m.title, owner=m.owner, tags=m.tags)
                for m in [-->[?:MemoryOrPlan]] if m.kind == "MEMORY"];
        report BoardStateView(cities=cities, memories=mems);
    }
}

walker:pub city_options {
    has city: str = "";
    has reports: list[CityOptionsView] = [];

    can run with Root entry {
        data = CITY_OPTIONS[self.city] if self.city in CITY_OPTIONS else _generic_options(self.city);
        report CityOptionsView(
            city=self.city, summary=data["summary"],
            flights=_opt_list(data["flights"]), hotels=_opt_list(data["hotels"]),
            restaurants=_opt_list(data["restaurants"]),
            attractions=_opt_list(data["attractions"]), friends=_opt_list(data["friends"])
        );
    }
}

walker:pub add_to_trip {
    has city: str = "", category: str = "", idx: int = 0;
    has reports: list[AddResultView] = [];

    can run with Root entry {
        data = CITY_OPTIONS[self.city] if self.city in CITY_OPTIONS else _generic_options(self.city);
        d = data[self.category][self.idx];

        # Find or create the Plan node for this city
        plan = None;
        for p in [-->[?:MemoryOrPlan]] {
            if p.kind == "PLAN" and p.title == self.city + " Trip" {
                plan = p;
            }
        }
        if plan == None {
            plan = MemoryOrPlan(title=self.city + " Trip", kind="PLAN",
                                detail="planned " + _now(), created_at=_now());
            here ++> plan;
        }

        step = Step(step_kind=self.category.upper(), status="CHOSEN",
                    detail=d["name"] + " · " + d["detail"], price=d["price"],
                    tag=d["tag"], reference=d["citation"]);
        plan +>: HasStep() :+> step;

        # Citation → Reference edge to the LiWei memory it came from
        if d["citation"] and "李薇" in d["citation"] {
            for m in [-->[?:MemoryOrPlan]] {
                if m.owner == "LiWei" {
                    step +>: Reference() :+> m;
                    break;
                }
            }
        }

        count = len([plan-:HasStep:->[?:Step]]);
        report AddResultView(step=StepView(
            id=jid(step), step_kind=step.step_kind, detail=step.detail,
            price=step.price, status=step.status
        ), count=count);
    }
}

walker:pub enter_place {
    has city: str = "";
    has reports: list[EnterView] = [];

    can run with Root entry {
        data = CITY_OPTIONS[self.city] if self.city in CITY_OPTIONS else _generic_options(self.city);

        # Lazy generation: first visit persists attraction nodes (P0.4)
        for c in [-->[?:Place]] {
            if c.name == self.city and not [-->:Within:-->[?:Place]] {
                for a in data["attractions"] {
                    c +>: Within() :+> Place(name=a["name"], level=3,
                                             tags=["attraction"], blurb=a["detail"]);
                }
            }
        }

        items = _opt_list(data["attractions"]) + _opt_list(data["restaurants"]) + _opt_list(data["friends"]);
        report EnterView(city=self.city, items=items);
    }
}

walker:pub graph_snapshot {
    has reports: list[GraphView] = [];

    can run with Root entry {
        nodes: list[GraphNodeView] = [GraphNodeView(id=jid(here), kind="root", label="You", sub="root")];
        edges: list[GraphEdgeView] = [];

        for m in [-->[?:MemoryOrPlan]] {
            kind = "memory" if m.kind == "MEMORY" else "plan";
            nodes.append(GraphNodeView(id=jid(m), kind=kind, label=m.title, sub=m.owner));
            edges.append(GraphEdgeView(src=jid(here), dst=jid(m), etype="root", label=""));
            for s in [m-:HasStep:->[?:Step]] {
                nodes.append(GraphNodeView(id=jid(s), kind="step", label=s.detail[:18], sub=s.status));
                edges.append(GraphEdgeView(src=jid(m), dst=jid(s), etype="HasStep", label=""));
            }
        }

        for w in [-->[?:Place]] {
            if w.name != "World" { continue; }
            nodes.append(GraphNodeView(id=jid(w), kind="world", label="World", sub=""));
            edges.append(GraphEdgeView(src=jid(here), dst=jid(w), etype="root", label=""));
            for r in [w-:Within:->[?:Place]] {
                nodes.append(GraphNodeView(id=jid(r), kind="region" if r.level == 1 else "city",
                                           label=r.name, sub=str(r.match_score) + "%" if r.match_score else ""));
                edges.append(GraphEdgeView(src=jid(w), dst=jid(r), etype="Within", label=""));
                for c in [r-:Within:->[?:Place]] {
                    nodes.append(GraphNodeView(id=jid(c), kind="city", label=c.name,
                                               sub=str(c.match_score) + "%" if c.match_score else ""));
                    edges.append(GraphEdgeView(src=jid(r), dst=jid(c), etype="Within", label=""));
                    for a in [c-:Within:->[?:Place]] {
                        nodes.append(GraphNodeView(id=jid(a), kind="attraction", label=a.name, sub=""));
                        edges.append(GraphEdgeView(src=jid(c), dst=jid(a), etype="Within", label=""));
                    }
                    for tgt in [c-:Route:->[?:Place]] {
                        edges.append(GraphEdgeView(src=jid(c), dst=jid(tgt), etype="Route",
                                                   label="/".join([e.modes for e in [c-:Route:->tgt]][0])));
                    }
                }
            }
            # Shanghai hangs directly off World
            for c in [w-:Within:->[?:Place]] {
                if c.level == 2 {
                    for tgt in [c-:Route:->[?:Place]] {
                        edges.append(GraphEdgeView(src=jid(c), dst=jid(tgt), etype="Route",
                                                   label="/".join([e.modes for e in [c-:Route:->tgt]][0])));
                    }
                }
            }
        }
        report GraphView(nodes=nodes, edges=edges);
    }
}

walker:pub chat_command {
    has message: str = "";
    has reports: list[ChatReplyView] = [];

    can run with Root entry {
        msg = self.message.lower();
        thinking = ["🧠 读取你的记忆图谱…", "🧠 提取偏好: [步行城市] [咖啡文化] [系统设计]",
                    "🔍 Graph 匹配: 李薇 @VitaWei (82%)"];
        if "sf" in msg or "旧金山" in msg or "移到" in msg {
            thinking.append("✈️ 生成交通选项 (Route edge modes=[PLANE])");
            report ChatReplyView(thinking=thinking, reply="好的,准备前往旧金山。选择交通工具 →",
                                 action="travel", city="San Francisco");
        } elif "+1" in msg or "加一天" in msg {
            report ChatReplyView(thinking=thinking, reply="SF +1天:下游行程已顺延,过期预订标记 NEEDS_REVIEW。",
                                 action="reschedule", city="San Francisco");
        } elif "完成" in msg or "complete" in msg {
            report ChatReplyView(thinking=thinking, reply="旅行完成!Plan 节点已翻转为 Memory(一个字段,零迁移)。",
                                 action="complete", city="");
        } else {
            thinking.append("🧠 生成建议中…");
            report ChatReplyView(thinking=thinking,
                                 reply="试试:点击城市卡片,或输入「把我移到SF」/「SF加一天」/「完成旅行」。",
                                 action="none", city="");
        }
    }
}

walker:pub complete_trip {
    has city: str = "";
    has reports: list[str] = [];

    can run with Root entry {
        for p in [-->[?:MemoryOrPlan]] {
            if p.kind == "PLAN" {
                p.kind = "MEMORY";   # one field flip, zero migration (P0.8)
                p.tags = p.tags + ["trip-complete"];
            }
        }
        report "done";
    }
}

walker:pub reschedule {
    has city: str = "";
    has reports: list[str] = [];

    can run with Root entry {
        for p in [-->[?:MemoryOrPlan]] {
            if p.kind == "PLAN" {
                for s in [p-:HasStep:->[?:Step]] {
                    if s.status == "CHOSEN" {
                        s.status = "NEEDS_REVIEW";
                    }
                }
            }
        }
        report "done";
    }
}
```

- [ ] **Step 4: Type check**

Run: `cd /home/cicidi/project/jac-hack/timeweaver && export PATH="$HOME/.local/bin:$PATH" && jac check`
Expected: PASS. Fix syntax errors until clean. If edge-filter traversal `[sh-:Route:->tgt]` fails to compile, replace with: iterate `[sh-:Route:->[?:Place]]` and compare `jid()` (as done in get_board_state) — adjust graph_snapshot Route label lookup the same way: `modes = "" ; for e in [c-:Route:->[?:Place]] { if jid(e)==jid(tgt) { modes = "via"; } }` — simplest fallback: `label="route"`.

- [ ] **Step 5: Smoke test via REST**

Create `tests/smoke_walkers.sh`:

```bash
#!/bin/bash
# Usage: start `jac start` first, then: bash tests/smoke_walkers.sh
set -e
cd "$(dirname "$0")/.."
rm -rf .jac/data   # force reseed
jac start &
SERVER_PID=$!
sleep 12
echo "--- get_board_state ---"
curl -s -X POST localhost:8000/walker/get_board_state -H 'Content-Type: application/json' -d '{}' | head -c 600
echo; echo "--- city_options SF ---"
curl -s -X POST localhost:8000/walker/city_options -H 'Content-Type: application/json' -d '{"city":"San Francisco"}' | head -c 400
echo; echo "--- add_to_trip ---"
curl -s -X POST localhost:8000/walker/add_to_trip -H 'Content-Type: application/json' -d '{"city":"San Francisco","category":"restaurants","idx":0}' | head -c 400
echo; echo "--- graph_snapshot ---"
curl -s -X POST localhost:8000/walker/graph_snapshot -H 'Content-Type: application/json' -d '{}' | head -c 600
kill $SERVER_PID
```

Run it. Expected: all four endpoints return JSON with `reports`. If auth blocks anonymous calls (401), note it and defer to the browser E2E in Task 5 (client session handles auth) — do not add auth code.

---

### Task 2: board3d.cl.jac — Three.js board with scripted auto camera

**Files:**
- Create: `board3d.cl.jac`

**Interfaces:**
- Consumes: `CityView` fields (name/landmark/board_x/board_z/match_score/modes/home), `OptionView` fields (name/price/tag).
- Produces: `def:pub Board3D(props: dict) -> JsxElement` — props: `onReady(ctrl)`, `onCityClick(name: str)`. `obj BoardController` with `init(container)`, `build_world(cities: list)`, `travel_to(city_name: str, mode: str, on_done: any)`, `enter_city(city_name: str, items: list)`, `exit_city()`, `reset_view()`.

**Camera contract (the #1 pain-point fix):** world view camera `(16, 20, 24)` target `(0,0,0)`; city view camera `(0, 13, 10)` target `(0,0,0)`. All camera moves are scripted tweens; no user drag is ever required.

- [ ] **Step 1: Write board3d.cl.jac**

```jac
"""TimeWeaver 3D board — world + city levels, scripted auto camera."""

import from react { useRef, useEffect }
import from "three" {
    Scene, PerspectiveCamera, WebGLRenderer, Color, Fog, Clock,
    AmbientLight, DirectionalLight, PCFSoftShadowMap, ACESFilmicToneMapping,
    Group, Mesh, MeshStandardMaterial,
    CylinderGeometry, TorusGeometry, SphereGeometry, BoxGeometry, ConeGeometry,
    CapsuleGeometry, PlaneGeometry,
    Vector3, QuadraticBezierCurve3, Line, LineBasicMaterial, BufferGeometry,
    Points, PointsMaterial, BufferAttribute, PolarGridHelper
}
import from "three/addons/controls/OrbitControls.js" { OrbitControls }
import from "three/addons/renderers/CSS2DRenderer.js" { CSS2DRenderer, CSS2DObject }

glob CITY_COLORS: dict = {
    "New York": 0x8899aa, "San Francisco": 0xdd7766, "Los Angeles": 0x88cc88,
    "Paris": 0x7799cc, "Rome": 0xcc9966, "Shanghai": 0xcc8866
};

obj BoardController {
    has scene: any = None, camera: any = None, renderer: any = None,
        labeler: any = None, controls: any = None, clock: any = None;
    has world_group: any = None, city_group: any = None;
    has landmarks: dict = {}, city_pos: dict = {};
    has travel: any = None, cam_anim: any = None, glow_rings: list = [];
    has level: str = "world", on_city_click: any = None;

    def init(container: any) -> None {
        w = container.clientWidth; h = container.clientHeight;
        self.scene = Scene();
        self.scene.background = Color(0x1a1a2e);
        self.scene.fog = Fog(0x1a1a2e, 50, 150);
        self.camera = PerspectiveCamera(50, w / h, 0.5, 300);
        self.camera.position.set(16, 20, 24);
        self.renderer = WebGLRenderer({"antialias": True});
        self.renderer.setSize(w, h);
        self.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
        self.renderer.shadowMap.enabled = True;
        self.renderer.shadowMap.type = PCFSoftShadowMap;
        self.renderer.toneMapping = ACESFilmicToneMapping;
        self.renderer.toneMappingExposure = 1.1;
        container.appendChild(self.renderer.domElement);

        self.labeler = CSS2DRenderer();
        self.labeler.setSize(w, h);
        self.labeler.domElement.style.position = "absolute";
        self.labeler.domElement.style.top = "0px";
        self.labeler.domElement.style.pointerEvents = "none";
        container.appendChild(self.labeler.domElement);

        self.controls = OrbitControls(self.camera, self.renderer.domElement);
        self.controls.target.set(0, 0, 0);
        self.controls.enableDamping = True;
        self.controls.maxPolarAngle = Math.PI / 2.1;
        self.controls.minDistance = 3;
        self.controls.maxDistance = 60;

        self.scene.add(AmbientLight(0x334466, 1.8));
        sun = DirectionalLight(0xffeedd, 5);
        sun.position.set(30, 35, 15);
        sun.castShadow = True;
        self.scene.add(sun);

        self.clock = Clock();
        tick = lambda -> None {
            requestAnimationFrame(tick);
            self._frame();
        };
        tick();
    }

    def _frame -> None {
        dt = Math.min(self.clock.getDelta(), 0.1);
        self.controls.update();
        self._update_camera();
        self._update_travel(dt);
        t = performance.now() * 0.001;
        for r in self.glow_rings {
            s = 1 + Math.sin(t * 3) * 0.15;
            r.scale.set(s, s, s);
        }
        self.renderer.render(self.scene, self.camera);
        self.labeler.render(self.scene, self.camera);
    }

    def _label(text: str, css: str, x: float, y: float, z: float, parent: any) -> None {
        div = document.createElement("div");
        div.textContent = text;
        div.style.cssText = css;
        obj = CSS2DObject(div);
        obj.position.set(x, y, z);
        parent.add(obj);
    }

    def build_world(cities: list) -> None {
        g = Group();
        # ocean + board + rim
        ocean = Mesh(PlaneGeometry(70, 50), MeshStandardMaterial({"color": 0x162544, "roughness": 0.55, "metalness": 0.35}));
        ocean.rotation.x = -Math.PI / 2; ocean.position.y = -0.3; ocean.receiveShadow = True;
        g.add(ocean);
        board = Mesh(CylinderGeometry(18, 18.5, 0.3, 64), MeshStandardMaterial({"color": 0x2a2840, "roughness": 0.4, "metalness": 0.2}));
        board.position.y = -0.45; board.receiveShadow = True;
        g.add(board);
        rim = Mesh(TorusGeometry(18.25, 0.2, 16, 96), MeshStandardMaterial({"color": 0xc9a96e, "roughness": 0.3, "metalness": 0.7, "emissive": 0x332200, "emissiveIntensity": 0.3}));
        rim.rotation.x = -Math.PI / 2; rim.position.y = -0.29;
        g.add(rim);
        grid = PolarGridHelper(28, 40, 36, 80, 0x334466, 0x223355);
        grid.position.y = -0.28;
        g.add(grid);

        for c in cities {
            self.city_pos[c.name] = {"x": c.board_x, "z": c.board_z};
            color = CITY_COLORS[c.name] if c.name in CITY_COLORS else 0x8899aa;
            piece = Group();
            if c.home {
                body = Mesh(CylinderGeometry(0.22, 0.32, 1, 8), MeshStandardMaterial({"color": color, "roughness": 0.3, "metalness": 0.5}));
                body.position.y = 0.45; piece.add(body);
                orb = Mesh(SphereGeometry(0.22, 16, 12), MeshStandardMaterial({"color": 0xffaa44, "emissive": 0xff6600, "emissiveIntensity": 0.7}));
                orb.position.y = 0.9; piece.add(orb);
                self._label("🏠 " + c.name, "color:#ffcc66;font-size:15px;font-weight:700", 0, 1.9, 0, piece);
            } else {
                tower = Mesh(CylinderGeometry(0.18, 0.3, 1.8, 8), MeshStandardMaterial({"color": color, "roughness": 0.25, "metalness": 0.4}));
                tower.position.y = 0.4; tower.castShadow = True; piece.add(tower);
                spire = Mesh(ConeGeometry(0.1, 0.6, 8), MeshStandardMaterial({"color": color}));
                spire.position.y = 1.3; piece.add(spire);
                base = Mesh(CylinderGeometry(0.35, 0.4, 0.12, 16), MeshStandardMaterial({"color": 0x444466}));
                base.position.y = -0.05; piece.add(base);
                self._label(c.name, "color:#ddd;font-size:11px;font-weight:500", 0, 1.6, 0, piece);
                stars = "★".repeat(Math.round(c.match_score / 34)) if c.match_score else "";
                self._label(stars + " " + str(c.match_score) + "%", "color:#f0c040;font-size:13px", 0, 1.95, 0, piece);
                piece.userData = {"city": c.name};
            }
            piece.position.set(c.board_x, -0.1, c.board_z);
            g.add(piece);
            self.landmarks[c.name] = piece;
        }

        # route curves from Shanghai
        if "Shanghai" in self.city_pos {
            sh = self.city_pos["Shanghai"];
            for c in cities {
                if c.home { continue; }
                p = self.city_pos[c.name];
                curve = QuadraticBezierCurve3(
                    Vector3(sh["x"], 0.05, sh["z"]),
                    Vector3((sh["x"] + p["x"]) / 2, 0.8, (sh["z"] + p["z"]) / 2),
                    Vector3(p["x"], 0.05, p["z"])
                );
                line = Line(BufferGeometry().setFromPoints(curve.getPoints(60)),
                            LineBasicMaterial({"color": 0x4466aa, "transparent": True, "opacity": 0.35}));
                g.add(line);
                self._label("✈️", "font-size:16px", (sh["x"] + p["x"]) / 2, 1.1, (sh["z"] + p["z"]) / 2, g);
            }
        }

        # stars skybox
        sp = [];
        i = 0;
        while i < 800 {
            sp.append((Math.random() - 0.5) * 55);
            sp.append(5 + Math.random() * 18);
            sp.append((Math.random() - 0.5) * 40);
            i = i + 1;
        }
        geo = BufferGeometry();
        geo.setAttribute("position", BufferAttribute(Float32Array(sp), 3));
        g.add(Points(geo, PointsMaterial({"color": 0xffffff, "size": 0.04, "transparent": True, "opacity": 0.5})));

        self.world_group = g;
        self.scene.add(g);

        # click → city pick
        ray = Raycaster(); mouse = Vector2();
        self.renderer.domElement.addEventListener("dblclick", lambda e: any -> None {
            rect = self.renderer.domElement.getBoundingClientRect();
            mouse.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
            mouse.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
            ray.setFromCamera(mouse, self.camera);
            for name in Object.keys(self.landmarks) {
                hits = ray.intersectObject(self.landmarks[name], True);
                if hits.length > 0 and self.on_city_click and self.level == "world" {
                    self.on_city_click(name);
                    return;
                }
            }
        });
    }

    def _fly_camera(px: float, py: float, pz: float, tx: float, ty: float, tz: float) -> None {
        self.cam_anim = {
            "sp": self.camera.position.clone(), "ep": Vector3(px, py, pz),
            "st": self.controls.target.clone(), "et": Vector3(tx, ty, tz),
            "t": 0.0
        };
    }

    def _update_camera -> None {
        if not self.cam_anim { return; }
        a = self.cam_anim;
        a["t"] = Math.min(a["t"] + 0.016 / 1.4, 1);
        e = a["t"] * a["t"] * (3 - 2 * a["t"]);
        self.camera.position.lerpVectors(a["sp"], a["ep"], e);
        self.controls.target.lerpVectors(a["st"], a["et"], e);
        if a["t"] >= 1 { self.cam_anim = None; }
    }

    def travel_to(city_name: str, mode: str, on_done: any) -> None {
        sh = self.city_pos["Shanghai"]; p = self.city_pos[city_name];
        vehicle = Group();
        body = Mesh(CapsuleGeometry(0.12, 0.5, 4, 8), MeshStandardMaterial({"color": 0xffffff, "roughness": 0.2}));
        body.rotation.x = Math.PI / 2; vehicle.add(body);
        wing = Mesh(BoxGeometry(0.8, 0.03, 0.18), MeshStandardMaterial({"color": 0xdddddd}));
        vehicle.add(wing);
        self.scene.add(vehicle);
        curve = QuadraticBezierCurve3(
            Vector3(sh["x"], 0.3, sh["z"]),
            Vector3((sh["x"] + p["x"]) / 2, 4.5, (sh["z"] + p["z"]) / 2),
            Vector3(p["x"], 0.05, p["z"])
        );
        self.travel = {"v": vehicle, "curve": curve, "t": 0.0, "on_done": on_done};
    }

    def _update_travel(dt: float) -> None {
        if not self.travel { return; }
        tr = self.travel;
        tr["t"] = tr["t"] + dt * 0.4;
        if tr["t"] >= 1 {
            self.scene.remove(tr["v"]);
            cb = tr["on_done"]; self.travel = None;
            if cb { cb(); }
            return;
        }
        pt = tr["curve"].getPoint(tr["t"]);
        tr["v"].position.copy(pt);
    }

    def enter_city(city_name: str, items: list) -> None {
        self.level = "city";
        if self.world_group { self.world_group.visible = False; }
        if self.city_group { self.scene.remove(self.city_group); }
        g = Group();
        ground = Mesh(CylinderGeometry(8, 8.3, 0.5, 64), MeshStandardMaterial({"color": 0x3d3a55, "roughness": 0.3, "metalness": 0.4}));
        ground.position.y = -0.5; g.add(ground);
        rim = Mesh(TorusGeometry(8.15, 0.2, 8, 80), MeshStandardMaterial({"color": 0xc9a96e, "metalness": 0.75, "emissive": 0x332200, "emissiveIntensity": 0.6}));
        rim.rotation.x = -Math.PI / 2; rim.position.y = -0.25; g.add(rim);
        grid = PolarGridHelper(7.5, 20, 16, 40, 0x554466, 0x443355);
        grid.position.y = -0.24; g.add(grid);

        n = items.length;
        i = 0;
        while i < n {
            item = items[i];
            angle = (i / n) * Math.PI * 2 - Math.PI / 2;
            piece = Group();
            piece.position.set(Math.cos(angle) * 6.5, 0, Math.sin(angle) * 6.5);
            is_ai = item.tag and "AI pick" in item.tag;
            color = 0x9944ff if is_ai else 0x5599cc;
            pillar = Mesh(CylinderGeometry(0.5, 0.6, 1.3, 16), MeshStandardMaterial({"color": color, "emissive": color, "emissiveIntensity": 0.4}));
            pillar.position.y = 0.65; piece.add(pillar);
            self._label(item.name, "color:#fff;font-size:13px;font-weight:600;text-shadow:0 0 12px rgba(0,0,0,0.9)", 0, 1.8, 0, piece);
            self._label(item.price, "color:#ccc;font-size:11px", 0, 2.1, 0, piece);
            if is_ai {
                ring = Mesh(TorusGeometry(0.6, 0.05, 8, 32), MeshStandardMaterial({"color": 0x9944ff, "emissive": 0x9944ff, "emissiveIntensity": 0.9}));
                ring.rotation.x = -Math.PI / 2; ring.position.y = 0.3;
                piece.add(ring);
                self.glow_rings.append(ring);
            }
            g.add(piece);
            i = i + 1;
        }

        center = Mesh(CylinderGeometry(0.9, 1.0, 1.2, 32), MeshStandardMaterial({"color": 0xc9a96e, "metalness": 0.7, "emissive": 0x332200, "emissiveIntensity": 0.7}));
        center.position.y = 0.6; g.add(center);
        orb = Mesh(SphereGeometry(0.5, 20, 20), MeshStandardMaterial({"color": 0xffcc44, "emissive": 0xffaa00, "emissiveIntensity": 1.2}));
        orb.position.y = 1.4; g.add(orb);
        self._label("🏙️ " + city_name, "color:#e8d5b7;font-size:24px;font-weight:700;text-shadow:0 0 30px rgba(200,180,140,0.7)", 0, 2.4, 0, g);

        self.city_group = g;
        self.scene.add(g);
        # AUTO-FRAME: everything visible, no dragging (pain-point fix)
        self._fly_camera(0, 13, 10, 0, 0.5, 0);
    }

    def exit_city -> None {
        self.level = "world";
        if self.city_group { self.scene.remove(self.city_group); self.city_group = None; }
        if self.world_group { self.world_group.visible = True; }
        self._fly_camera(16, 20, 24, 0, 0, 0);
    }

    def reset_view -> None {
        if self.level == "world" {
            self._fly_camera(16, 20, 24, 0, 0, 0);
        } else {
            self._fly_camera(0, 13, 10, 0, 0.5, 0);
        }
    }
}

def:pub Board3D(props: dict) -> JsxElement {
    containerRef = useRef(None);
    ctrlRef = useRef(None);

    useEffect(lambda -> None {
        if not ctrlRef.current and containerRef.current {
            ctrl = BoardController();
            ctrl.on_city_click = props.onCityClick;
            ctrl.init(containerRef.current);
            ctrlRef.current = ctrl;
            if props.onReady { props.onReady(ctrl); }
        }
    }, []);

    return <div
        ref={containerRef}
        style={{position: 'absolute', inset: 0, overflow: 'hidden'}}
    />;
}
```

Note: `Raycaster`, `Vector2`, `Float32Array` also needed — add `Raycaster, Vector2` to the three import; `Float32Array` and `performance`/`requestAnimationFrame`/`document` are browser globals.

- [ ] **Step 2: Type check**

Run: `cd /home/cicidi/project/jac-hack/timeweaver && jac check`
Expected: PASS. If `three/addons/...` imports fail to resolve, fallback: remove OrbitControls + CSS2D usage (fixed camera, no floating labels — names shown in right panel only) and re-check. The auto-camera contract above is the requirement; OrbitControls is optional polish.

---

### Task 3: graphview.cl.jac — 2D live graph canvas

**Files:**
- Create: `graphview.cl.jac`

**Interfaces:**
- Consumes: `GraphView{nodes, edges}` (Task 1), `GraphNodeView{id, kind, label, sub}`, `GraphEdgeView{src, dst, etype, label}`.
- Produces: `def:pub GraphView(props: dict) -> JsxElement` — props: `graph` (GraphView), `highlights` (list[str] of node ids to glow), `fullscreen` (bool).

- [ ] **Step 1: Write graphview.cl.jac**

Deterministic layered layout (no physics — demo must be stable). Columns: memories left, world/cities center, plans/steps right.

```jac
"""TimeWeaver live graph view — real nodes/edges from graph_snapshot walker."""

import from react { useRef, useEffect }

glob KIND_STYLE: dict = {
    "root":       {"color": "#ffffff", "emoji": "👤"},
    "world":      {"color": "#8899aa", "emoji": "🌍"},
    "region":     {"color": "#667088", "emoji": "🗺️"},
    "city":       {"color": "#7a9cc6", "emoji": "🏙️"},
    "attraction": {"color": "#9ab86a", "emoji": "📍"},
    "memory":     {"color": "#c9a96e", "emoji": "🧠"},
    "plan":       {"color": "#5b8def", "emoji": "📋"},
    "step":       {"color": "#4caf7d", "emoji": "✅"}
};

def _layout(nodes: list, w: float, h: float) -> dict {
    pos = {};
    cols = {"memory": 0.10, "root": 0.5, "world": 0.5, "region": 0.38,
            "city": 0.62, "attraction": 0.80, "plan": 0.88, "step": 0.88};
    counters = {};
    for n in nodes {
        k = n.kind if n.kind in cols else "city";
        idx = counters[k] if k in counters else 0;
        counters[k] = idx + 1;
    }
    seen = {};
    for n in nodes {
        k = n.kind if n.kind in cols else "city";
        total = counters[k];
        idx = seen[k] if k in seen else 0;
        seen[k] = idx + 1;
        x = cols[k] * w;
        y = (idx + 1) / (total + 1) * h;
        if k == "world" { y = h * 0.12; }
        if k == "root" { y = h * 0.5; }
        if k == "plan" { y = h * 0.18 + idx * 0; }
        pos[n.id] = {"x": x, "y": y};
    }
    return pos;
}

def:pub GraphView(props: dict) -> JsxElement {
    canvasRef = useRef(None);

    useEffect(lambda -> None {
        canvas = canvasRef.current;
        if not canvas or not props.graph { return; }
        ctx = canvas.getContext("2d");
        dpr = window.devicePixelRatio or 1;
        w = canvas.clientWidth; h = canvas.clientHeight;
        canvas.width = w * dpr; canvas.height = h * dpr;
        ctx.scale(dpr, dpr);
        ctx.clearRect(0, 0, w, h);

        graph = props.graph;
        highlights = props.highlights or [];
        pos = _layout(graph.nodes, w, h);

        # edges
        for e in graph.edges {
            if e.src not in pos or e.dst not in pos { continue; }
            a = pos[e.src]; b = pos[e.dst];
            ctx.strokeStyle = "rgba(140,150,180,0.45)" if e.etype != "Route" else "rgba(201,169,110,0.7)";
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(a["x"], a["y"]);
            ctx.lineTo(b["x"], b["y"]);
            ctx.stroke();
            if e.label {
                ctx.fillStyle = "#c9a96e";
                ctx.font = "9px system-ui";
                ctx.fillText(e.label, (a["x"] + b["x"]) / 2, (a["y"] + b["y"]) / 2);
            }
        }

        # nodes
        for n in graph.nodes {
            p = pos[n.id];
            style = KIND_STYLE[n.kind] if n.kind in KIND_STYLE else KIND_STYLE["city"];
            hot = n.id in highlights;
            if hot {
                ctx.beginPath();
                ctx.arc(p["x"], p["y"], 16, 0, Math.PI * 2);
                ctx.fillStyle = "rgba(201,169,110,0.35)";
                ctx.fill();
            }
            ctx.beginPath();
            ctx.arc(p["x"], p["y"], 10, 0, Math.PI * 2);
            ctx.fillStyle = style["color"];
            ctx.fill();
            ctx.fillStyle = "#e8e0d0";
            ctx.font = "10px system-ui";
            label = n.label;
            if label.length > 12 { label = label[:12] + "…"; }
            ctx.fillText(label, p["x"] + 13, p["y"] + 3);
            if n.sub {
                ctx.fillStyle = "#888";
                ctx.font = "8px system-ui";
                ctx.fillText(n.sub, p["x"] + 13, p["y"] + 13);
            }
        }
    }, [props.graph, props.highlights]);

    return <canvas
        ref={canvasRef}
        style={{width: '100%', height: '100%', display: 'block'}}
    />;
}
```

- [ ] **Step 2: Type check**

Run: `jac check`. Expected PASS.

---

### Task 4: frontend.cl.jac — app shell, step machine, panels, chat

**Files:**
- Modify: `frontend.cl.jac` (full rewrite of the file body)

**Interfaces:**
- Consumes: all Task 1 walker contracts; `Board3D` + `BoardController` (Task 2); `GraphView` (Task 3).
- Produces: `def:pub app -> JsxElement` (unchanged signature — main.jac imports it).

- [ ] **Step 1: Rewrite frontend.cl.jac**

State machine: `step` 1=选城市 2=选交通 3=加行程 4=出发/完成. `level` "world"|"city".

```jac
"""TimeWeaver frontend — guided demo shell."""

import from react { useRef, useEffect }
import from .board3d { Board3D }
import from .graphview { GraphView }
sv import from .server {
    get_board_state, city_options, add_to_trip, enter_place,
    graph_snapshot, chat_command, complete_trip, reschedule
}

glob STEPS: list = ["① 选城市", "② 选交通", "③ 加行程", "④ 出发"];
glob CATEGORIES: list = [
    {"key": "flights", "icon": "✈️", "title": "机票"},
    {"key": "hotels", "icon": "🏨", "title": "酒店"},
    {"key": "restaurants", "icon": "🍽️", "title": "餐厅"},
    {"key": "attractions", "icon": "🎯", "title": "景点"},
    {"key": "friends", "icon": "👋", "title": "朋友"}
];

def:pub app -> JsxElement {
    has step: int = 1,
        level: str = "world",
        board: any = None,
        options: any = None,
        picked_city: str = "",
        selections: list = [],
        graph: any = None,
        highlights: list = [],
        right_tab: str = "content",
        chat: list = [],
        chat_open: bool = False,
        chat_input: str = "",
        graph_full: bool = False,
        ctrl: any = None;

    def refresh_graph -> None {
        g = root spawn graph_snapshot();
        graph = g.reports[0];
    }

    can with entry {
        b = root spawn get_board_state();
        board = b.reports[0];
        refresh_graph();
        chat = [{"role": "system", "text": "🧠 已加载你的记忆图谱: 北京·东京 + 3场Hackathon。提取偏好: [步行城市] [咖啡文化] [系统设计]。Graph 匹配到 李薇 @VitaWei (82%)。点击右侧城市开始 ↓"}];
    }

    def push_chat(role: str, text: str) -> None {
        chat = chat + [{"role": role, "text": text}];
    }

    def stream_thinking(lines: list, done: any) -> None {
        i = 0;
        def step_line -> None {
            if i < lines.length {
                push_chat("thinking", lines[i]);
                i = i + 1;
                setTimeout(step_line, 500);
            } elif done {
                done();
            }
        }
        step_line();
    }

    async def pick_city(name: str) -> None {
        if level != "world" { return; }
        picked_city = name;
        step = 2;
        right_tab = "content";
        r = root spawn city_options(city=name);
        options = r.reports[0];
        c = root spawn chat_command(message="I choose " + name);
        stream_thinking(c.reports[0].thinking, None);
        push_chat("user", "I choose " + name);
    }

    def depart(mode: str) -> None {
        city = picked_city;
        push_chat("user", "✈️ 出发去 " + city + " (" + mode + ")");
        ctrl.travel_to(city, mode, lambda -> None {
            async def after -> None {
                e = root spawn enter_place(city=city);
                ctrl.enter_city(city, e.reports[0].items);
                level = "city";
                step = 3;
                refresh_graph();
                push_chat("system", "📍 到达 " + city + "! 右侧选择喜欢的,+ Add to Trip");
            }
            after();
        });
    }

    async def add_item(category: str, idx: int) -> None {
        r = root spawn add_to_trip(city=picked_city, category=category, idx=idx);
        step_view = r.reports[0].step;
        selections = selections + [step_view.id];
        highlights = [step_view.id];
        refresh_graph();
        step = 4;
        push_chat("system", "✅ 已加入行程: " + step_view.detail + " — 切到 🕸️ Graph tab 看 Step 节点实时挂到 Plan 上!");
    }

    async def finish_trip -> None {
        root spawn complete_trip(city=picked_city);
        refresh_graph();
        push_chat("system", "🎉 旅行完成! Plan 节点 kind 翻转 plan→memory: 蓝变金,零数据迁移。这就是 Jac。");
    }

    async def send_chat -> None {
        text = chat_input.trim();
        if not text { return; }
        chat_input = "";
        push_chat("user", text);
        c = root spawn chat_command(message=text);
        stream_thinking(c.reports[0].thinking, lambda -> None {
            push_chat("ai", c.reports[0].reply);
            if c.reports[0].action == "complete" {
                async def f -> None { finish_trip(); }
                f();
            }
        });
    }

    def back_to_world -> None {
        ctrl.exit_city();
        level = "world";
        step = 1;
        options = None;
        refresh_graph();
    }

    # ---------- styles ----------
    panel = {'background': 'rgba(15,15,30,0.9)', 'border': '1px solid rgba(200,180,140,0.15)',
             'borderRadius': '14px', 'backdropFilter': 'blur(10px)'};
    gold = '#c9a96e';

    return <div style={{width: '100vw', height: '100vh', background: '#1a1a2e', position: 'relative', overflow: 'hidden', fontFamily: 'system-ui, sans-serif', color: '#e8d5b7'}}>

        <Board3D onReady={lambda c: any -> None { ctrl = c; }} onCityClick={lambda n: str -> None { pick_city(n); }} />

        <!-- top bar: logo + step indicator + graph button -->
        <div style={{position: 'absolute', top: 0, left: 0, right: 0, padding: '12px 20px', display: 'flex', justifyContent: 'space-between', alignItems: 'center', zIndex: 10}}>
            <div style={{fontSize: '22px', fontWeight: 700}}>Time<span style={{color: gold}}>Weaver</span></div>
            <div style={{display: 'flex', gap: '6px', alignItems: 'center'}}>
                {STEPS.map(lambda s: str, i: int -> any {
                    active = step == i + 1;
                    done = step > i + 1;
                    return <div key={s} style={{
                        padding: '5px 12px', borderRadius: '14px', fontSize: '12px',
                        background: 'rgba(201,169,110,0.25)' if active else 'rgba(255,255,255,0.05)',
                        border: '1px solid ' + (gold if active else 'rgba(200,180,140,0.15)'),
                        color: gold if active or done else '#777',
                        animation: 'twPulse 1.2s infinite' if active else 'none'
                    }}>{('✓ ' if done else '') + s}</div>;
                })}
                <button onClick={lambda -> None { graph_full = not graph_full; }}
                    style={{marginLeft: '10px', padding: '6px 14px', borderRadius: '10px', border: '1px solid ' + gold, background: 'transparent', color: gold, cursor: 'pointer', fontSize: '12px'}}>
                    🔍 Under the Hood
                </button>
                {level == 'city' and <button onClick={lambda -> None { back_to_world(); }}
                    style={{padding: '6px 14px', borderRadius: '10px', border: '1px solid rgba(200,180,140,0.3)', background: 'transparent', color: '#aaa', cursor: 'pointer', fontSize: '12px'}}>
                    ← 世界棋盘
                </button>}
            </div>
        </div>

        <!-- right panel: content / graph tabs -->
        <div style={{position: 'absolute', right: '16px', top: '64px', bottom: '76px', width: '320px', zIndex: 10, **panel, display: 'flex', flexDirection: 'column', overflow: 'hidden'}}>
            <div style={{display: 'flex', borderBottom: '1px solid rgba(200,180,140,0.15)'}}>
                <button onClick={lambda -> None { right_tab = 'content'; }}
                    style={{flex: 1, padding: '10px', background: 'transparent', border: 'none', cursor: 'pointer', fontSize: '13px', color: gold if right_tab == 'content' else '#666', borderBottom: '2px solid ' + (gold if right_tab == 'content' else 'transparent')}}>
                    {('🏙️ ' + picked_city) if level == 'city' else '🌆 城市'}
                </button>
                <button onClick={lambda -> None { right_tab = 'graph'; }}
                    style={{flex: 1, padding: '10px', background: 'transparent', border: 'none', cursor: 'pointer', fontSize: '13px', color: gold if right_tab == 'graph' else '#666', borderBottom: '2px solid ' + (gold if right_tab == 'graph' else 'transparent')}}>
                    🕸️ Graph
                </button>
            </div>

            {right_tab == 'graph' and <div style={{flex: 1}}>
                <GraphView graph={graph} highlights={highlights} />
            </div>}

            {right_tab == 'content' and level == 'world' and board and <div style={{flex: 1, overflowY: 'auto', padding: '10px'}}>
                <div style={{fontSize: '10px', color: '#888', letterSpacing: '1px', marginBottom: '8px'}}>DESTINATIONS — 点击开始</div>
                {board.cities.map(lambda c: any -> any {
                    if c.home { return <div key={c.id} />; }
                    sel = picked_city == c.name;
                    return <div key={c.id} onClick={lambda -> None { pick_city(c.name); }}
                        style={{padding: '10px 12px', marginBottom: '8px', borderRadius: '10px', cursor: 'pointer',
                                background: 'rgba(201,169,110,0.12)' if sel else 'rgba(30,30,50,0.7)',
                                border: '1px solid ' + (gold if sel else 'rgba(200,180,140,0.12)')}}>
                        <div style={{fontWeight: 600, fontSize: '14px'}}>{c.name}</div>
                        <div style={{fontSize: '11px', marginTop: '3px', color: '#f0c040'}}>{str(c.match_score)}% <span style={{color: '#888'}}>{c.match_tag}</span></div>
                    </div>;
                })}
            </div>}

            {right_tab == 'content' and level == 'world' and picked_city and step == 2 and <div style={{padding: '12px', borderTop: '1px solid rgba(200,180,140,0.15)'}}>
                <div style={{fontSize: '11px', color: gold, marginBottom: '6px'}}>② 选交通工具 →</div>
                <button onClick={lambda -> None { depart('PLANE'); }}
                    style={{width: '100%', padding: '12px', borderRadius: '10px', border: 'none', cursor: 'pointer', fontSize: '15px', fontWeight: 700, background: 'linear-gradient(135deg,#c9a96e,#a08040)', color: '#1a1a2e', animation: 'twPulse 1.2s infinite'}}>
                    ✈️ 飞机出发
                </button>
            </div>}

            {right_tab == 'content' and level == 'city' and options and <div style={{flex: 1, overflowY: 'auto', padding: '10px'}}>
                <div style={{fontSize: '11px', color: '#aaa', marginBottom: '10px', lineHeight: 1.5}}>{options.summary}</div>
                {CATEGORIES.map(lambda cat: any -> any {
                    items = options[cat.key];
                    if not items or items.length == 0 { return <div key={cat.key} />; }
                    return <div key={cat.key} style={{marginBottom: '12px'}}>
                        <div style={{fontSize: '11px', color: '#aaa', marginBottom: '4px'}}>{cat.icon} {cat.title}</div>
                        {items.map(lambda item: any, idx: int -> any {
                            added = False;
                            return <div key={item.name} style={{padding: '8px 10px', marginBottom: '6px', borderRadius: '8px', background: 'rgba(30,30,50,0.7)', border: '1px solid rgba(200,180,140,0.1)'}}>
                                <div style={{display: 'flex', justifyContent: 'space-between'}}>
                                    <div style={{flex: 1}}>
                                        <div style={{fontWeight: 600, fontSize: '12px'}}>{item.name}</div>
                                        <div style={{fontSize: '10px', color: '#888', marginTop: '2px'}}>{item.detail}</div>
                                        {item.citation and <div style={{fontSize: '9px', color: '#c8f', marginTop: '3px'}}>💜 {item.citation}</div>}
                                    </div>
                                    <div style={{textAlign: 'right', marginLeft: '8px'}}>
                                        <div style={{color: gold, fontSize: '12px', fontWeight: 600}}>{item.price}</div>
                                        <button onClick={lambda -> None { add_item(cat.key, idx); }}
                                            style={{marginTop: '4px', padding: '4px 10px', borderRadius: '6px', border: '1px solid rgba(200,180,140,0.3)', background: 'transparent', color: gold, fontSize: '10px', cursor: 'pointer'}}>
                                            + Add to Trip
                                        </button>
                                    </div>
                                </div>
                            </div>;
                        })}
                    </div>;
                })}
                {step >= 4 and <button onClick={lambda -> None { finish_trip(); }}
                    style={{width: '100%', padding: '12px', borderRadius: '10px', border: 'none', cursor: 'pointer', fontSize: '14px', fontWeight: 700, background: 'linear-gradient(135deg,#c9a96e,#a08040)', color: '#1a1a2e'}}>
                    🎉 完成旅行 (Plan→Memory)
                </button>}
            </div>}
        </div>

        <!-- chat bar -->
        <div style={{position: 'absolute', left: '16px', bottom: '16px', width: '380px', zIndex: 10, **panel, overflow: 'hidden'}}>
            <div onClick={lambda -> None { chat_open = not chat_open; }}
                style={{padding: '8px 12px', fontSize: '12px', color: gold, cursor: 'pointer', borderBottom: '1px solid rgba(200,180,140,0.1)'}}>
                💬 Chat · LLM 思考流 {chat_open and '▾' or '▸'}
            </div>
            {chat_open and <div style={{maxHeight: '260px', overflowY: 'auto', padding: '8px'}}>
                {chat.map(lambda m: any, i: int -> any {
                    colors = {'user': '#e8d5b7', 'system': '#8ac', 'thinking': '#b9f', 'ai': '#8c8'};
                    return <div key={i} style={{fontSize: '11px', lineHeight: 1.5, marginBottom: '6px', color: colors[m.role]}}>{m.text}</div>;
                })}
            </div>}
            <div style={{display: 'flex', padding: '8px', gap: '6px'}}>
                <input value={chat_input}
                    onChange={lambda e: any -> None { chat_input = e.target.value; }}
                    placeholder="试试: 把我移到SF / SF加一天 / 完成旅行"
                    style={{flex: 1, background: 'rgba(255,255,255,0.06)', border: '1px solid rgba(200,180,140,0.15)', borderRadius: '8px', padding: '8px', color: '#e8d5b7', fontSize: '12px', outline: 'none'}} />
                <button onClick={lambda -> None { send_chat(); }}
                    style={{padding: '8px 14px', borderRadius: '8px', border: 'none', background: gold, color: '#1a1a2e', cursor: 'pointer', fontWeight: 700}}>↑</button>
            </div>
        </div>

        <!-- full-screen graph overlay (Under the Hood) -->
        {graph_full and <div style={{position: 'absolute', inset: 0, zIndex: 40, background: 'rgba(10,10,22,0.97)', display: 'flex', flexDirection: 'column'}}>
            <div style={{padding: '16px 24px', display: 'flex', justifyContent: 'space-between', alignItems: 'center'}}>
                <div style={{fontSize: '18px', fontWeight: 700}}>🕸️ Under the Hood — <span style={{color: gold}}>The board IS the graph</span></div>
                <button onClick={lambda -> None { graph_full = False; }}
                    style={{padding: '8px 16px', borderRadius: '10px', border: '1px solid ' + gold, background: 'transparent', color: gold, cursor: 'pointer'}}>✕ 关闭</button>
            </div>
            <div style={{flex: 1, padding: '0 24px 24px'}}>
                <GraphView graph={graph} highlights={highlights} fullscreen={True} />
            </div>
            <div style={{padding: '0 24px 16px', fontSize: '12px', color: '#888'}}>
                一个文件,一张图,walker 在上面走。记忆和计划是同一节点类型,只差一个 kind 字段。
            </div>
        </div>}

        <style>{'@keyframes twPulse { 0%,100% { box-shadow: 0 0 0 0 rgba(201,169,110,0.5); } 50% { box-shadow: 0 0 14px 2px rgba(201,169,110,0.5); } }'}</style>
    </div>;
}
```

- [ ] **Step 2: Type check + fix**

Run: `jac check`. Expected PASS after fixing syntax slips. Known risk spots to adjust if the compiler complains:
- `{cond and <jsx/>}` → use `cond and <jsx/>` form shown, or rewrite as ternary `cond if ... else ...` per Jac JSX rules seen in littleX.
- `options[cat.key]` dict-style access on a view obj → if it fails, replace with five explicit blocks (`options.flights` … `options.friends`) instead of the CATEGORIES loop.
- `**panel` spread in style dict → if unsupported, inline the panel properties.

- [ ] **Step 3: Build the client bundle**

Run: `cd timeweaver && jac start` (leave running in background), open `http://localhost:8000` once manually to confirm the bundle compiles with no Vite errors in the terminal output.

---

### Task 5: E2E browser validation (the real gate)

**Files:**
- Modify: any file needing fixes discovered here.

- [ ] **Step 1: Fresh reseed + start**

```bash
cd /home/cicidi/project/jac-hack/timeweaver
export PATH="$HOME/.local/bin:$PATH"
# stop any running jac start first
rm -rf .jac/data
jac start
```

- [ ] **Step 2: Playwright — demo script walkthrough**

With `mcp__plugin_playwright_playwright__*` tools:
1. `browser_navigate` http://localhost:8000 → screenshot: world board fully visible (all 6 cities, no drag), step bar shows ① pulsing, right panel city cards with match %.
2. Click "San Francisco" card → screenshot: step ② active, transport button pulsing; chat bar expandable shows thinking lines.
3. Click "✈️ 飞机出发" → wait ~3s → screenshot: plane animation mid-flight; wait 3s more → screenshot: **city board fully framed without any mouse drag** (pain-point acceptance check).
4. Click "+ Add to Trip" on Omakase → click "🕸️ Graph" tab → screenshot: Step node visible + highlighted, HasStep edge to Plan, Reference edge toward LiWei memory.
5. Click "🎉 完成旅行" → screenshot: plan node gold (kind flipped).
6. Click "🔍 Under the Hood" → screenshot: full-screen graph with all nodes/edges.
7. `browser_console_messages` level=error → expected: zero errors.
8. `browser_navigate` again (reload) → Graph tab still shows the Step nodes → persistence proof (SC3).

- [ ] **Step 3: Fix any failures and re-run until the full script passes**

Per global rule #10: do not claim done until step 2 items 1–8 all pass with screenshots.

## Self-Review Notes

- Spec §4.1 auto camera → Task 2 camera contract + Task 5 item 3 acceptance check. ✓
- Spec §4.2 workflow guidance → Task 4 step bar + chat narration. ✓
- Spec §5 graph live proof → Task 1 graph_snapshot/add_to_trip Reference edge + Task 3 + Task 5 item 4. ✓
- Spec §6 P0.7/P0.8 simplified → reschedule walker exists (wired to chat "+1天"); complete_trip wired to button + chat. ✓
- Spec §10 Diary tab → excluded. ✓
