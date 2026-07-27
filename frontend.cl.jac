"""TimeWeaver frontend — guided demo shell.

Layout: top step bar · full-screen 3D board · right tabbed panel
(content / live graph) · bottom-left chat bar.
"""

import from react { useRef, useEffect }
import from .board3d { Board3D }
import from .graphview { GraphView }
sv import from .server {
    get_board_state, city_options, add_to_trip, enter_place,
    graph_snapshot, chat_command, complete_trip, reschedule, seed_data
}


def msg_color(role: str) -> str {
    if role == "user" { return "#e8d5b7"; }
    if role == "thinking" { return "#bb99ff"; }
    if role == "ai" { return "#88cc88"; }
    return "#88aacc";
}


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
        chat: any = [],
        chat_open: bool = True,
        chat_input: str = "",
        graph_full: bool = False,
        world_built: bool = False;

    ctrlRef = useRef(None);
    boardRef = useRef(None);
    builtRef = useRef(False);

    # ---------- data ----------

    async def load_all -> None {
        root spawn seed_data();
        b = root spawn get_board_state();
        boardRef.current = b.reports[0];
        board = b.reports[0];
        g = root spawn graph_snapshot();
        graph = g.reports[0];
        maybe_build();
        r = root spawn chat_command(message="");
        if r.reports and len(r.reports) > 0 {
            rep = r.reports[0];
            msgs: any = [{"role": "system", "text": "🧠 Memory graph loaded: Tokyo Seoul Singapore + 3 Hackathons"}];
            for line in rep.thinking { msgs = msgs.concat([{"role": "thinking", "text": str(line)}]); }
            msgs = msgs.concat([{"role": "ai", "text": rep.reply}]);
            chat = msgs;
        }
    }

    def maybe_build -> None {
        c = ctrlRef.current;
        b = boardRef.current;
        if c and b and not builtRef.current {
            builtRef.current = True;
            c.build_world(b.cities);
        }
    }

    async def refresh_graph -> None {
        g = root spawn graph_snapshot();
        graph = g.reports[0];
    }

    def push_chat(role: str, text: str) -> None {
        chat = chat.concat([{"role": role, "text": text}]);
    }

    def stream_thinking(lines: any) -> None {
        for line in lines { push_chat("thinking", str(line)); }
    }

    # ---------- actions ----------

    async def pick_city(name: str) -> None {
        if level != "world" { return; }
        picked_city = name;
        step = 2;
        right_tab = "content";
        r = root spawn city_options(city=name);
        options = r.reports[0];
        push_chat("user", "I choose " + name);
        c = root spawn chat_command(message="I choose " + name);
        stream_thinking(c.reports[0].thinking);
    }

    def make_pick(name: str) -> any {
        return lambda -> None { pick_city(name); };
    }

    async def arrive(city: str) -> None {
        e = root spawn enter_place(city=city);
        ctrlRef.current.enter_city(city, e.reports[0].items);
        level = "city";
        step = 3;
        refresh_graph();
        push_chat("system", "📍 Arrived in " + city + "! Browse right panel, + Add to Trip. Switch to Graph for live updates");
    }

    def make_arrive(city: str) -> any {
        return lambda -> None { arrive(city); };
    }

    def depart(mode: str) -> None {
        push_chat("user", "✈️ Departing to " + picked_city);
        ctrlRef.current.travel_to(picked_city, mode, make_arrive(picked_city));
    }

    async def add_item(category: str, idx: int, name: str) -> None {
        if name in selections { return; }
        r = root spawn add_to_trip(city=picked_city, category=category, idx=idx);
        step_view = r.reports[0].step;
        selections = selections + [name];
        highlights = [step_view.id];
        refresh_graph();
        step = 4;
        push_chat("system", "✅ Added to trip: " + step_view.detail + " - Switch to Graph, Step node attached to Plan!");
    }

    def make_add(category: str, idx: int, name: str) -> any {
        return lambda -> None { add_item(category, idx, name); };
    }

    async def finish_trip -> None {
        root spawn complete_trip(city=picked_city);
        refresh_graph();
        highlights = [];
        push_chat("system", "🎉 Trip complete! Plan flipped plan->memory: blue to gold, zero migration. Open Graph!");
    }

    def back_to_world -> None {
        ctrlRef.current.exit_city();
        level = "world";
        step = 1;
        options = None;
        refresh_graph();
    }

    async def send_chat -> None {
        raw: any = chat_input;
        text = raw.trim();
        if not text { return; }
        chat_input = "";
        push_chat("user", str(text));
        c = root spawn chat_command(message=str(text));
        stream_thinking(c.reports[0].thinking);
        push_chat("ai", c.reports[0].reply);
        if c.reports[0].action == "recommend" {
            if c.reports[0].city and c.reports[0].city != "" {
                pick_city(str(c.reports[0].city));
            }
        }
        if c.reports[0].action == "travel" {
            if c.reports[0].city and c.reports[0].city != "" and level == "world" {
                picked_city = str(c.reports[0].city);
                step = 2;
                right_tab = "content";
                r = root spawn city_options(city=picked_city);
                options = r.reports[0];
                # Auto-depart: plane flies directly
                ctrlRef.current.travel_to(picked_city, "PLANE", make_arrive(picked_city));
            }
        }
        if c.reports[0].action == "complete" {
            finish_trip();
        }
        if c.reports[0].action == "reschedule" {
            root spawn reschedule(city="San Francisco");
            refresh_graph();
        }
    }

    def on_input(e: any) -> None {
        chat_input = e.target.value;
    }

    def on_input_key(e: any) -> None {
        if e.key == "Enter" { send_chat(); }
    }

    def toggle_chat -> None { chat_open = not chat_open; }
    def toggle_graph_full -> None { graph_full = not graph_full; }
    def close_graph_full -> None { graph_full = False; }
    def tab_content -> None { right_tab = "content"; }
    def tab_graph -> None { right_tab = "graph"; }
    def do_reset_view -> None { if ctrlRef.current { ctrlRef.current.reset_view(); } }
    def do_depart -> None { depart("PLANE"); }
    def do_finish -> None { finish_trip(); }
    def do_back -> None { back_to_world(); }
    def do_send -> None { send_chat(); }
    async def do_seed -> None { root spawn seed_data(); push_chat("system", "Data seeded"); refresh_graph(); load_all(); }

    def on_board_ready(c: any) -> None {
        ctrlRef.current = c;
        maybe_build();
    }
    def on_city_click(name: str) -> None { pick_city(name); }

    can with entry {
        chat = [{"role": "system", "text": "🧠 Loading your memory graph..."}];
        load_all();
    }

    can with entry {
        chat = [{"role": "system", "text": "🧠 Loading your memory graph..."}];
        load_all();
    }

    # ---------- render helpers ----------

    def chip_style(n: int) -> dict {
        active = step == n;
        done = step > n;
        return {
            'padding': '5px 12px', 'borderRadius': '14px', 'fontSize': '12px',
            'background': 'rgba(201,169,110,0.25)' if active else 'rgba(255,255,255,0.05)',
            'border': '1px solid ' + ('#c9a96e' if active or done else 'rgba(200,180,140,0.15)'),
            'color': '#c9a96e' if active or done else '#777',
            'animation': 'twPulse 1.2s infinite' if active else 'none'
        };
    }

    def render_city_cards -> any {
        cards = [];
        if not board { return cards; }
        for c in board.cities {
            if c.home { continue; }
            sel = picked_city == c.name;
            cards.append(<div key={c.id} onClick={make_pick(c.name)}
                style={{padding: '10px 12px', marginBottom: '8px', borderRadius: '10px', cursor: 'pointer',
                        background: 'rgba(201,169,110,0.12)' if sel else 'rgba(30,30,50,0.7)',
                        border: '1px solid ' + ('#c9a96e' if sel else 'rgba(200,180,140,0.12)')}}>
                <div style={{fontWeight: 600, fontSize: '14px'}}>{c.name}</div>
                <div style={{fontSize: '11px', marginTop: '3px', color: '#f0c040'}}>
                    {str(c.match_score)}% <span style={{color: '#888'}}>{c.match_tag}</span>
                </div>
            </div>);
        }
        return cards;
    }

    def render_category(cat_key: str, icon: str, title: str, items: any) -> JsxElement {
        if not items or items.length == 0 { return <div key={cat_key} />; }
        rows = [];
        idx = 0;
        while idx < items.length {
            item = items[idx];
            added = item.name in selections;
            rows.append(<div key={item.name}
                style={{padding: '8px 10px', marginBottom: '6px', borderRadius: '8px',
                        background: 'rgba(30,30,50,0.7)', border: '1px solid rgba(200,180,140,0.1)'}}>
                <div style={{display: 'flex', justifyContent: 'space-between'}}>
                    <div style={{flex: 1}}>
                        <div style={{fontWeight: 600, fontSize: '12px'}}>{item.name}</div>
                        <div style={{fontSize: '10px', color: '#888', marginTop: '2px'}}>{item.detail}</div>
                        {item.citation and <div style={{fontSize: '9px', color: '#cc88ff', marginTop: '3px'}}>💜 {item.citation}</div>}
                    </div>
                    <div style={{textAlign: 'right', marginLeft: '8px'}}>
                        <div style={{color: '#c9a96e', fontSize: '12px', fontWeight: 600}}>{item.price}</div>
                        <button onClick={make_add(cat_key, idx, item.name)}
                            style={{marginTop: '4px', padding: '4px 10px', borderRadius: '6px', cursor: 'pointer', fontSize: '10px',
                                    border: '1px solid ' + ('#4caf7d' if added else 'rgba(200,180,140,0.3)'),
                                    background: 'rgba(76,175,125,0.15)' if added else 'transparent',
                                    color: '#4caf7d' if added else '#c9a96e'}}>
                            {('✓ Added') if added else ('+ Add to Trip')}
                        </button>
                    </div>
                </div>
            </div>);
            idx = idx + 1;
        }
        return <div key={cat_key} style={{marginBottom: '12px'}}>
            <div style={{fontSize: '11px', color: '#aaa', marginBottom: '4px'}}>{icon} {title}</div>
            {rows}
        </div>;
    }

    def render_messages -> any {
        out = [];
        i = 0;
        while i < chat.length {
            m = chat[i];
            out.append(<div key={i} style={{fontSize: '11px', lineHeight: 1.5, marginBottom: '6px', color: msg_color(m.role)}}>
                {m.text}
            </div>);
            i = i + 1;
        }
        return out;
    }

    # ---------- layout ----------

    return <div style={{width: '100vw', height: '100vh', background: '#1a1a2e', position: 'relative', overflow: 'hidden', fontFamily: 'system-ui, sans-serif', color: '#e8d5b7'}}>

        <Board3D onReady={on_board_ready} onCityClick={on_city_click} />

        <!-- top bar -->
        <div style={{position: 'absolute', top: 0, left: 0, right: 0, padding: '12px 20px', display: 'flex', justifyContent: 'space-between', alignItems: 'center', zIndex: 10}}>
            <div style={{fontSize: '22px', fontWeight: 700}}>Time<span style={{color: '#c9a96e'}}>Weaver</span></div>
            <div style={{display: 'flex', gap: '6px', alignItems: 'center'}}>
                <div style={chip_style(1)}>{('✓ ' if step > 1 else '') + '1. Pick City'}</div>
                <div style={chip_style(2)}>{('✓ ' if step > 2 else '') + '2. Transport'}</div>
                <div style={chip_style(3)}>{('✓ ' if step > 3 else '') + '3. Add to Trip'}</div>
                <div style={chip_style(4)}>{('✓ ' if step > 4 else '') + '4. Depart'}</div>
                <button onClick={do_seed}
                    style={{padding: '6px 12px', borderRadius: '10px', border: '1px solid rgba(255,149,0,0.4)', background: 'transparent', color: '#ff9500', cursor: 'pointer', fontSize: '12px'}}>
                    🌱 Seed Data
                </button>
                <button onClick={do_reset_view}
                    style={{padding: '6px 12px', borderRadius: '10px', border: '1px solid rgba(200,180,140,0.3)', background: 'transparent', color: '#aaa', cursor: 'pointer', fontSize: '12px'}}>
                    🎥 Camera
                </button>
                <button onClick={toggle_graph_full}
                    style={{padding: '6px 14px', borderRadius: '10px', border: '1px solid #c9a96e', background: 'transparent', color: '#c9a96e', cursor: 'pointer', fontSize: '12px'}}>
                    🔍 Under the Hood
                </button>
                {level == 'city' and <button onClick={do_back}
                    style={{padding: '6px 14px', borderRadius: '10px', border: '1px solid rgba(200,180,140,0.3)', background: 'transparent', color: '#aaa', cursor: 'pointer', fontSize: '12px'}}>
                    ← World Board
                </button>}
            </div>
        </div>

        <!-- right panel -->
        <div style={{position: 'absolute', right: '16px', top: '64px', bottom: '76px', width: '320px', zIndex: 10,
                     background: 'rgba(15,15,30,0.9)', border: '1px solid rgba(200,180,140,0.15)',
                     borderRadius: '14px', backdropFilter: 'blur(10px)', display: 'flex', flexDirection: 'column', overflow: 'hidden'}}>
            <div style={{display: 'flex', borderBottom: '1px solid rgba(200,180,140,0.15)'}}>
                <button onClick={tab_content}
                    style={{flex: 1, padding: '10px', background: 'transparent', border: 'none', cursor: 'pointer', fontSize: '13px',
                            color: '#c9a96e' if right_tab == 'content' else '#666',
                            borderBottom: '2px solid ' + ('#c9a96e' if right_tab == 'content' else 'transparent')}}>
                    {('🏙️ ' + picked_city) if level == 'city' else ('🌆 City')}
                </button>
                <button onClick={tab_graph}
                    style={{flex: 1, padding: '10px', background: 'transparent', border: 'none', cursor: 'pointer', fontSize: '13px',
                            color: '#c9a96e' if right_tab == 'graph' else '#666',
                            borderBottom: '2px solid ' + ('#c9a96e' if right_tab == 'graph' else 'transparent')}}>
                    🕸️ Graph
                </button>
            </div>

            {right_tab == 'graph' and <div style={{flex: 1}}>
                <GraphView graph={graph} highlights={highlights} fullscreen={False} />
            </div>}

            {right_tab == 'content' and level == 'world' and board and <div style={{flex: 1, overflowY: 'auto', padding: '10px'}}>
                <div style={{fontSize: '10px', color: '#888', letterSpacing: '1px', marginBottom: '8px'}}>DESTINATIONS — Click to start</div>
                {render_city_cards()}
            </div>}

            {right_tab == 'content' and level == 'world' and step == 2 and <div style={{padding: '12px', borderTop: '1px solid rgba(200,180,140,0.15)'}}>
                <div style={{fontSize: '11px', color: '#c9a96e', marginBottom: '6px'}}>② Choose transport →</div>
                <button onClick={do_depart}
                    style={{width: '100%', padding: '12px', borderRadius: '10px', border: 'none', cursor: 'pointer', fontSize: '15px', fontWeight: 700, background: 'linear-gradient(135deg,#c9a96e,#a08040)', color: '#1a1a2e', animation: 'twPulse 1.2s infinite'}}>
                    ✈️ Depart
                </button>
            </div>}

            {right_tab == 'content' and level == 'city' and options and <div style={{flex: 1, overflowY: 'auto', padding: '10px'}}>
                <div style={{fontSize: '11px', color: '#aaa', marginBottom: '10px', lineHeight: 1.5}}>{options.summary}</div>
                {render_category('flights', '✈️', 'Flights', options.flights)}
                {render_category('hotels', '🏨', 'Hotels', options.hotels)}
                {render_category('restaurants', '🍽️', 'Restaurants', options.restaurants)}
                {render_category('attractions', '🎯', 'Attractions', options.attractions)}
                {render_category('friends', '👋', 'Friends', options.friends)}
                {step >= 4 and <button onClick={do_finish}
                    style={{width: '100%', padding: '12px', borderRadius: '10px', border: 'none', cursor: 'pointer', fontSize: '14px', fontWeight: 700, background: 'linear-gradient(135deg,#c9a96e,#a08040)', color: '#1a1a2e'}}>
                    🎉 Complete Trip (Plan->Memory)
                </button>}
            </div>}
        </div>

        <!-- chat bar -->
        <div style={{position: 'absolute', left: '16px', bottom: '16px', width: '380px', zIndex: 10,
                     background: 'rgba(15,15,30,0.9)', border: '1px solid rgba(200,180,140,0.15)',
                     borderRadius: '14px', backdropFilter: 'blur(10px)', overflow: 'hidden'}}>
            <div onClick={toggle_chat}
                style={{padding: '8px 12px', fontSize: '12px', color: '#c9a96e', cursor: 'pointer', borderBottom: '1px solid rgba(200,180,140,0.1)'}}>
                💬 Chat - LLM Thinking {('▾') if chat_open else ('▸')}
            </div>
            {chat_open and <div style={{maxHeight: '400px', overflowY: 'auto', padding: '8px'}}>
                {render_messages()}
            </div>}
            <div style={{display: 'flex', padding: '8px', gap: '6px'}}>
                <input value={chat_input} onChange={on_input} onKeyDown={on_input_key}
                    placeholder="Try: go sf / sf +1 day / trip complete"
                    style={{flex: 1, background: 'rgba(255,255,255,0.06)', border: '1px solid rgba(200,180,140,0.15)', borderRadius: '8px', padding: '8px', color: '#e8d5b7', fontSize: '12px', outline: 'none'}} />
                <button onClick={do_send}
                    style={{padding: '8px 14px', borderRadius: '8px', border: 'none', background: '#c9a96e', color: '#1a1a2e', cursor: 'pointer', fontWeight: 700}}>↑</button>
            </div>
        </div>

        <!-- Under the Hood: full-screen graph -->
        {graph_full and <div>
            <div onClick={close_graph_full} style={{position:'fixed',inset:0,zIndex:39,background:'rgba(0,0,0,0.6)',cursor:'pointer'}}></div>
            <div style={{position:'fixed',top:'10vh',left:'10vw',width:'80vw',height:'80vh',zIndex:40,background:'rgba(10,10,22,0.98)',borderRadius:'16px',border:'1px solid rgba(201,169,110,0.3)',display:'flex',flexDirection:'column',boxShadow:'0 0 60px rgba(0,0,0,0.8)'}}>
                <div style={{padding:'16px 24px',display:'flex',justifyContent:'space-between',alignItems:'center',borderBottom:'1px solid rgba(201,169,110,0.15)'}}>
                    <div style={{fontSize:'18px',fontWeight:700}}>🕸️ Under the Hood — <span style={{color:'#c9a96e'}}>The board IS the graph</span></div>
                    <button onClick={close_graph_full}
                        style={{padding:'8px 16px',borderRadius:'10px',border:'1px solid #c9a96e',background:'transparent',color:'#c9a96e',cursor:'pointer'}}>✕ Close</button>
                </div>
                <div style={{flex:1,padding:'16px 24px 24px',minHeight:0}}>
                    <GraphView graph={graph} highlights={highlights} fullscreen={True} />
                </div>
                <div style={{padding:'0 24px 16px',fontSize:'12px',color:'#888'}}>
                    One file. One graph. Walkers on top. Memory and plan are one node type, one kind field apart.
                </div>
            </div>
        </div>}

        <style>{'@keyframes twPulse { 0%,100% { box-shadow: 0 0 0 0 rgba(201,169,110,0.5); } 50% { box-shadow: 0 0 14px 2px rgba(201,169,110,0.5); } }'}</style>
    </div>;
}
