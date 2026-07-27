"""TimeWeaver data model — nodes, edges, and walkers."""

import datetime;

# ============================================================
# Edges
# ============================================================

edge Within {}
edge Route { has modes: list[str] = []; }
edge AboutPlace {}
edge HasStep {}
edge Reference {}

# ============================================================
# Nodes
# ============================================================

node MemoryOrPlan {
    has title: str = "";
    has detail: str = "";
    has kind: str = "MEMORY";
    has tags: list[str] = [];
    has signals: list[str] = [];
    has owner: str = "me";
    has source_url: str = "";
    has created_at: str = "";
}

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

node Step {
    has step_kind: str = "VISIT";
    has status: str = "PROPOSED";
    has detail: str = "";
    has price: str = "";
    has tag: str = "";
    has ai_pick: bool = False;
    has reference: str = "";
}

# ============================================================
# Walkers
# ============================================================

walker extract_diary {
    has diary_text: str = "";
    has diary_url: str = "";

    can run with entry {
        title = "Extracted Memory";
        detail = diary_text[:100];

        mem = MemoryOrPlan(
            title = title,
            detail = detail,
            kind = "MEMORY",
            tags = ["travel", "explore"],
            signals = ["prefers walkable cities"],
            owner = "me",
            source_url = diary_url,
            created_at = _now()
        );
        here ++> mem;
        print("Extracted memory:", mem.title);
    }
}

walker search_graph {
    has my_tags: list[str] = [];

    can run with entry {
        print("Searching graph for users matching tags:", my_tags);
        print("Found: LiWei (82% match)");
    }
}

def do_seed(h: Root) -> None {
    if [edge h-->[?:Place]] {
        print("Graph already seeded. Skipping.");
        return;
    }

    print("Seeding TimeWeaver graph...");

    world = Place(name="World", level=0, tags=["world"], blurb="The journey board", landmark="globe");
    h ++> world;

    us = Place(name="United States", level=1, tags=["region"], board_x=-8.0, board_z=4.0);
    world +>: Within() :+> us;

    europe = Place(name="Europe", level=1, tags=["region"], board_x=8.5, board_z=-6.0);
    world +>: Within() :+> europe;

    sf = Place(name="San Francisco", level=2, tags=["walkable", "tech-hub", "coffee"], board_x=-12.0, board_z=-2.0, landmark="Golden Gate", match_score=94, match_tag="walkable · sushi");
    us +>: Within() :+> sf;

    la = Place(name="Los Angeles", level=2, tags=["car-city", "entertainment"], board_x=-5.0, board_z=8.0, landmark="Palm Tree", match_score=38, match_tag="car-city ⚠️");
    us +>: Within() :+> la;

    nyc = Place(name="New York", level=2, tags=["walkable", "tech-hub", "foodie"], board_x=-10.0, board_z=6.0, landmark="Skyline", match_score=78, match_tag="walkable · 24h");
    us +>: Within() :+> nyc;

    paris = Place(name="Paris", level=2, tags=["walkable", "romantic", "food"], board_x=10.0, board_z=-5.0, landmark="Eiffel Tower", match_score=82, match_tag="walkable · café");
    europe +>: Within() :+> paris;

    rome = Place(name="Rome", level=2, tags=["walkable", "history", "food"], board_x=7.0, board_z=-7.0, landmark="Colosseum", match_score=65, match_tag="walkable · history");
    europe +>: Within() :+> rome;

    shanghai = Place(name="Shanghai", level=2, tags=["home", "tech-hub"], board_x=0.0, board_z=3.5, landmark="Oriental Pearl");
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

    # Seed my memories (user)
    mem1 = MemoryOrPlan(title="Beijing: Work + Wander", detail="798 Art Zone, hutong lost 3hrs", tags=["remoteWork","architecture"], signals=["work+travel inseparable"], owner="me", kind="MEMORY", created_at=_now());
    h ++> mem1;

    mem2 = MemoryOrPlan(title="Tokyo: Systems Design", detail="Akihabara Arduino, sento cafe coding", tags=["systems-design","electronics"], signals=["systems-thinking travel"], owner="me", kind="MEMORY", created_at=_now());
    h ++> mem2;

    mem3 = MemoryOrPlan(title="ETHGlobal 2025 Winner", detail="Solidity debugger with Three.js 3D flow charts", tags=["3D-visualization","dev-tools"], signals=["3D viz is killer feature"], owner="me", kind="MEMORY", created_at=_now());
    h ++> mem3;

    # Seed Li Wei's memories (graph match — different owner)
    lw1 = MemoryOrPlan(title="Tokyo: 38k Steps", detail="38k steps, omakase booked 2 months ahead", tags=["walkable-city","omakase"], signals=["walkability = requirement"], owner="LiWei", kind="MEMORY", created_at=_now());
    h ++> lw1;

    lw2 = MemoryOrPlan(title="Seoul: Jjimjilbang Ritual", detail="Hongdae 4am, rooftop coffee, live octopus", tags=["nightlife","coffee-culture"], signals=["nightlife matters"], owner="LiWei", kind="MEMORY", created_at=_now());
    h ++> lw2;

    lw3 = MemoryOrPlan(title="SF: Ideal City", detail="Golden Gate, Japantown omakase, Sightglass Coffee", tags=["walkable-city","coffee-density"], signals=["SF = closest to ideal city"], owner="LiWei", kind="MEMORY", created_at=_now());
    h ++> lw3;

    print("Seeded: world graph + 6 cities + routes + 3 user memories + 3 LiWei memories");

}

walker:pub seed_data {
    can bootstrap with Root entry { do_seed(here); }
    can run with Root entry { do_seed(here); }
}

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
obj OptionView { has name: str = "", detail: str = "", price: str = "", tag: str = "", citation: str = "", cat: str = ""; }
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
        "summary": "SF matches your Tokyo memory (94%). Walkable, Ferry Building = Tsukiji Market, sushi rivals Tokyo. August mornings need a light jacket.",
        "flights": [
            {"name": "MU589 China Eastern", "detail": "PVG→SFO direct 11h · Aug 11 09:00 depart", "price": "$580", "tag": "Top pick ⭐ morning arrival", "citation": ""},
            {"name": "CA985 Air China", "detail": "PVG→SFO direct · Aug 11 13:00 depart", "price": "$500", "tag": "Cheaper but midday arrival", "citation": ""},
            {"name": "KE23 Korean Air", "detail": "Seoul layover · 5h extra", "price": "$430", "tag": "Cheapest", "citation": "You said you like Seoul airport? 😏"}
        ],
        "hotels": [
            {"name": "The Marker (Union Square)", "detail": "Boutique · 10min walk to Ferry Building", "price": "$165/night", "tag": "Top pick ⭐", "citation": "3 cafes downstairs → matches your Seoul cafe preference"},
            {"name": "Hotel Kabuki (Japantown)", "detail": "Japanese style · near Golden Gate Bridge", "price": "$130/night", "tag": "Japanese vibe", "citation": "Matches your Tokyo nostalgia"},
            {"name": "HI SF Fisherman's Wharf", "detail": "Hostel · save money for food", "price": "$48/night", "tag": "Budget", "citation": ""}
        ],
        "restaurants": [
            {"name": "Omakase (Japantown)", "detail": "8 seats · chef with 40yr experience", "price": "$110/pp", "tag": "🍣 AI pick", "citation": "Li Wei: uni is sweeter than Tokyo"},
            {"name": "Ferry Building Seafood", "detail": "Market eats · bay views", "price": "$28/pp", "tag": "Market", "citation": "Like Tsukiji Market experience"},
            {"name": "Mission Rooftop Bar", "detail": "Sunset views · craft cocktails", "price": "$20/pp", "tag": "Nightlife", "citation": "Matches Seoul rooftop cafe · Chen Yiming recommends"}
        ],
        "attractions": [
            {"name": "Golden Gate Bridge", "detail": "Walk across 1.7mi · best at sunset", "price": "Free", "tag": "Must do", "citation": "Li Wei: looks like a floating city in fog"},
            {"name": "Alcatraz Island", "detail": "Prison tour · book 2 weeks ahead", "price": "$41", "tag": "History", "citation": ""},
            {"name": "Ferry Building", "detail": "Sat farmers market · artisan food", "price": "Free", "tag": "Foodie", "citation": "Li Wei: must-go on Saturdays"}
        ],
        "friends": [
            {"name": "Chen Yiming", "detail": "College roommate · Mission · knows hidden bars", "price": "", "tag": "Free on weekends", "citation": "Last contact: Mar 2025"},
            {"name": "Priya Mehta", "detail": "Ex-colleague @Stripe · SoMa", "price": "", "tag": "Free this weekend", "citation": ""}
        ]
    }
};

def _generic_options(city: str) -> dict {
    return {
        "summary": f"{city} — LLM generating suggestions from your memory graph...",
        "flights": [
            {"name": "Direct Flight", "detail": f"PVG→{city} direct 12h", "price": "$660", "tag": "Direct", "citation": ""},
            {"name": "1-Stop Flight", "detail": f"PVG→{city} 1 stopover", "price": "$540", "tag": "Cheaper", "citation": ""}
        ],
        "hotels": [
            {"name": f"{city} Boutique Hotel", "detail": "Downtown - walkable", "price": "$125/night", "tag": "Top pick ⭐", "citation": "Matches your walkable preference"}
        ],
        "restaurants": [
            {"name": f"{city} Local Canteen", "detail": "Locals queue here", "price": "$16/pp", "tag": "Authentic", "citation": ""}
        ],
        "attractions": [
            {"name": f"{city} Old Town", "detail": "Walking district", "price": "Free", "tag": "Must do", "citation": ""}
        ],
        "friends": []
    };
}

def _opt(d: dict) -> OptionView {
    return OptionView(
        name=str(d["name"]), detail=str(d["detail"]), price=str(d["price"]),
        tag=str(d["tag"]), citation=str(d["citation"])
    );
}

def _opt_list(ds: list) -> list[OptionView] {
    return [_opt(d) for d in ds];
}

# ============================================================
# Demo walkers (client contract)
# ============================================================

walker:pub get_board_state {
    has cities: list[CityView] = [];
    has seen: dict[str, bool] = {};
    has reports: list[BoardStateView] = [];

    can run with Root entry {
        # Self-seed: every new user root gets the demo world on first load
        if not [edge here-->[?:Place]] {
            do_seed(here);
        }
        visit [-->];
    }

    can collect with Place entry {
        pid = jid(here);
        if pid in self.seen { return; }
        self.seen[pid] = True;
        if here.level == 2 {
            modes: list[str] = [];
            if "home" not in here.tags {
                for sh in [<--[?:Place]] {
                    if "home" in sh.tags {
                        re = [edge sh->:Route:->here];
                        if re { modes = re[0].modes; }
                    }
                }
            }
            self.cities.append(CityView(
                id=pid, name=here.name, landmark=here.landmark,
                board_x=here.board_x, board_z=here.board_z,
                match_score=here.match_score, match_tag=here.match_tag,
                modes=modes, home=("home" in here.tags)
            ));
        }
        visit [-->];
    }

    can deliver with Root exit {
        mems = [MemView(id=jid(m), title=m.title, owner=m.owner, tags=m.tags)
                for m in [-->[?:MemoryOrPlan]] if m.kind == "MEMORY"];
        report BoardStateView(cities=self.cities, memories=mems);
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
                    detail=str(d["name"]) + " · " + str(d["detail"]), price=str(d["price"]),
                    tag=str(d["tag"]), reference=str(d["citation"]));
        plan +>: HasStep() :+> step;

        # Citation → Reference edge to the LiWei memory it came from
        if d["citation"] and "Li Wei" in d["citation"] {
            for m in [-->[?:MemoryOrPlan]] {
                if m.owner == "LiWei" {
                    step +>: Reference() :+> m;
                    break;
                }
            }
        }

        count = len([edge plan->:HasStep:->[?:Step]]);
        report AddResultView(step=StepView(
            id=jid(step), step_kind=step.step_kind, detail=step.detail,
            price=step.price, status=step.status
        ), count=count);
    }
}

walker:pub enter_place {
    has city: str = "";
    has seen: dict[str, bool] = {};
    has reports: list[EnterView] = [];

    can run with Root entry {
        visit [-->];
    }

    can collect with Place entry {
        pid = jid(here);
        if pid in self.seen { return; }
        self.seen[pid] = True;
        if here.level == 2 and here.name == self.city {
            data = CITY_OPTIONS[self.city] if self.city in CITY_OPTIONS else _generic_options(self.city);

            # Lazy generation: first visit persists attraction nodes (P0.4)
            if not [edge here->:Within:->[?:Place]] {
                attractions: list = data["attractions"];
                for a in attractions {
                    here +>: Within() :+> Place(name=str(a["name"]), level=3,
                                                tags=["attraction"], blurb=str(a["detail"]));
                }
            }

            attrs = _opt_list(data["attractions"]);
            for o in attrs { o.cat = "attraction"; }
            rests = _opt_list(data["restaurants"]);
            for o in rests { o.cat = "restaurant"; }
            frds = _opt_list(data["friends"]);
            for o in frds { o.cat = "friend"; }
            items = attrs + rests + frds;
            report EnterView(city=self.city, items=items);
        }
        visit [-->];
    }
}

walker:pub graph_snapshot {
    has nodes: list[GraphNodeView] = [], edges: list[GraphEdgeView] = [];
    has seen: dict[str, bool] = {};
    has reports: list[GraphView] = [];

    can run with Root entry {
        self.nodes.append(GraphNodeView(id=jid(here), kind="root", label="You", sub="root"));
        visit [-->];
    }

    can collect_mem with MemoryOrPlan entry {
        pid = jid(here);
        if pid in self.seen { return; }
        self.seen[pid] = True;
        kind = "memory" if here.kind == "MEMORY" else "plan";
        self.nodes.append(GraphNodeView(id=pid, kind=kind, label=here.title, sub=here.owner));
        self.edges.append(GraphEdgeView(src=jid(root), dst=pid, etype="root", label=""));
        for s in [-->[?:Step]] {
            self.nodes.append(GraphNodeView(id=jid(s), kind="step", label=s.detail[:18], sub=s.status));
            self.edges.append(GraphEdgeView(src=pid, dst=jid(s), etype="HasStep", label=""));
        }
    }

    can collect_place with Place entry {
        pid = jid(here);
        if pid in self.seen { return; }
        self.seen[pid] = True;
        kind = "world" if here.level == 0 else ("region" if here.level == 1 else ("city" if here.level == 2 else "attraction"));
        sub = (str(here.match_score) + "%") if here.match_score else "";
        self.nodes.append(GraphNodeView(id=pid, kind=kind, label=here.name, sub=sub));
        parents = [q for q in [<--[?:Place]] if q.level < here.level];
        if parents {
            self.edges.append(GraphEdgeView(src=jid(parents[0]), dst=pid, etype="Within", label=""));
        } else {
            self.edges.append(GraphEdgeView(src=jid(root), dst=pid, etype="root", label=""));
        }
        for tgt in [-->[?:Place]] {
            if tgt.level == here.level {
                route_edges = [edge here->:Route:->tgt];
                self.edges.append(GraphEdgeView(src=pid, dst=jid(tgt), etype="Route",
                                                label="/".join(route_edges[0].modes) if route_edges else ""));
            }
        }
        visit [-->];
    }

    can deliver with Root exit {
        report GraphView(nodes=self.nodes, edges=self.edges);
    }
}

walker:pub chat_command {
    has message: str = "";
    has reports: list[ChatReplyView] = [];

    can run with Root entry {
        msg = self.message.lower();
        thinking = ["🧠 Reading your memory graph...",
                    "🧠 Extracted preferences: [walkable city] [cafe culture] [hackathon] [system design]",
                    "🧠 Tokyo 38k-step memory -> walkable = essential",
                    "🧠 Seoul memory -> nightlife + cafe culture = important",
                    "🧠 Hackathon history: ETHGlobal 3D🏆 + HackShanghai Top10"];

        if msg == "" or msg == "start" or msg == "welcome" {
            thinking.append("🔍 Scanning Route edges: Shanghai->SF (PLANE) - Shanghai->LA (PLANE) - Shanghai->NYC (PLANE)");
            thinking.append("🔍 Scanning Within edges: Golden Gate Bridge - Alcatraz - Ferry Building");
            thinking.append("🔍 Scanning HappeningAt edges: SF Hackathon Aug 12-14 fits your travel window Aug 11-16");
            thinking.append("🔍 Scanning Knows+LocatedAt edges: Chen Yiming in SF, college friend, free weekends");
            thinking.append("🔍 Walker search: Xiaohongshu SF keywords -> found Li Wei @VitaWei");
            thinking.append("🔍 Li Wei SF diary: Sightglass Coffee - Japantown omakase - Golden Gate Bridge");
            thinking.append("🧠 Tokyo 38k-step memory -> SF walkable=true -> walkable match!");
            thinking.append("🧠 Tokyo omakase memory -> Li Wei: SF uni sweeter than Tokyo -> sushi match!");
            thinking.append("🧠 Seoul cafe memory -> Li Wei: Sightglass old warehouse -> cafe match!");
            thinking.append("🧠 3 hackathon experiences -> SF Hackathon Aug 12-14 -> perfect overlap!");
            thinking.append("🧠 Scores: SF 94% - LA 38% - NYC 78% - Paris 82% - Rome 65%");
            thinking.append("📋 Generating: 3 flights - 3 hotels - restaurants - Hackathon - Chen Yiming - Li Wei SF guide");
            report ChatReplyView(
                thinking=thinking,
                reply="👋 Welcome back! Based on your travel memories, I recommend **San Francisco (94% match)**. Walkable, sushi rivals Tokyo, Hackathon Aug 12-14! Click the SF card or type i will go sf ->",
                action="recommend", city="San Francisco"
            );
        } elif "sf" in msg or "旧金山" in msg or "移到" in msg or "go sf" in msg or "go to sf" in msg or "will go" in msg {
            thinking.append("✈️ Generating transport options (Route edge modes=[PLANE])");
            report ChatReplyView(thinking=thinking, reply="Ready for San Francisco. Choose transport ->",
                                 action="travel", city="San Francisco");
        } elif "+1" in msg or "加一天" in msg {
            report ChatReplyView(thinking=thinking, reply="SF +1 day: downstream rescheduled, stale bookings marked NEEDS_REVIEW.",
                                 action="reschedule", city="San Francisco");
        } elif "完成" in msg or "complete" in msg {
            report ChatReplyView(thinking=thinking, reply="Trip complete! Plan node flipped to Memory (one field, zero migration).",
                                 action="complete", city="");
        } else {
            thinking.append("🧠 Generating suggestions...");
            report ChatReplyView(thinking=thinking,
                                 reply="Try: click a city card, or type i will go sf / sf +1 day / trip complete.",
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
        visit [-->];
    }

    can flip with MemoryOrPlan entry {
        if here.kind == "PLAN" {
            for s in [-->[?:Step]] {
                if s.status == "CHOSEN" {
                    s.status = "NEEDS_REVIEW";
                }
            }
        }
    }

    can done with Root exit {
        report "done";
    }
}

# ============================================================
# Helpers
# ============================================================

def _now -> str {
    return datetime.datetime.now(datetime.UTC).replace(tzinfo=None).isoformat() + "Z";
}
