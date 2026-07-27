import from react { useRef, useEffect }


def _kind_color(kind: str) -> str {
    if kind == "root" { return "#ffffff"; }
    if kind == "world" { return "#8899aa"; }
    if kind == "region" { return "#667088"; }
    if kind == "city" { return "#7a9cc6"; }
    if kind == "attraction" { return "#9ab86a"; }
    if kind == "memory" { return "#c9a96e"; }
    if kind == "plan" { return "#5b8def"; }
    if kind == "step" { return "#4caf7d"; }
    return "#888888";
}

def _has_id(ids: any, nid: str) -> bool {
    if not ids { return False; }
    for x in ids {
        if x == nid { return True; }
    }
    return False;
}

def _find_root(graph: any) -> any {
    for n in graph.nodes {
        if n.kind == "root" { return n.id; }
    }
    if len(graph.nodes) > 0 { return graph.nodes[0].id; }
    return None;
}

def _depths(graph: any) -> dict {
    depths: dict = {};
    visited: dict = {};
    maxd: int = 0;
    root_id = _find_root(graph);
    if root_id != None {
        visited[root_id] = True;
        depths[root_id] = 0;
        queue = [root_id];
        qi = 0;
        while qi < len(queue) {
            cur = queue[qi];
            qi = qi + 1;
            dcur: int = depths[cur];
            for e in graph.edges {
                if e.etype != "Route" {
                    if e.src == cur and not visited[e.dst] {
                        visited[e.dst] = True;
                        depths[e.dst] = dcur + 1;
                        queue.append(e.dst);
                    }
                    if e.dst == cur and not visited[e.src] {
                        visited[e.src] = True;
                        depths[e.src] = dcur + 1;
                        queue.append(e.src);
                    }
                }
            }
        }
        changed = True;
        iters = 0;
        while changed and iters < 50 {
            changed = False;
            iters = iters + 1;
            for e in graph.edges {
                if e.etype == "Route" {
                    if visited[e.src] and not visited[e.dst] {
                        visited[e.dst] = True;
                        depths[e.dst] = depths[e.src];
                        changed = True;
                    }
                    if visited[e.dst] and not visited[e.src] {
                        visited[e.src] = True;
                        depths[e.src] = depths[e.dst];
                        changed = True;
                    }
                }
            }
        }
        for n in graph.nodes {
            if visited[n.id] {
                dn: int = depths[n.id];
                if dn > maxd { maxd = dn; }
            }
        }
        for n in graph.nodes {
            if not visited[n.id] {
                visited[n.id] = True;
                depths[n.id] = maxd;
            }
        }
    }
    return {"depths": depths, "max": maxd};
}

def _layout(graph: any, w: float, h: float) -> dict {
    res: any = _depths(graph);
    depths: any = res["depths"];
    maxd: int = res["max"];
    layers: dict = {};
    for n in graph.nodes {
        d: int = depths[n.id];
        lst: any = layers[d];
        if not lst {
            lst = [];
            layers[d] = lst;
        }
        lst.append(n.id);
    }
    pos: dict = {};
    d = 0;
    while d <= maxd {
        ids: any = layers[d];
        if ids {
            cnt = len(ids);
            xf: float = w / 2;
            if maxd > 0 {
                xf = 30 + d * (w - 60) / maxd;
            }
            i = 0;
            while i < cnt {
                yf: float = 30 + (i + 1) * (h - 60) / (cnt + 1);
                pos[ids[i]] = {"x": xf, "y": yf};
                i = i + 1;
            }
        }
        d = d + 1;
    }
    d = 2;
    while d <= maxd {
        ids2: any = layers[d];
        if ids2 and len(ids2) > 1 {
            pairs = [];
            for nid in ids2 {
                tot: float = 0.0;
                pc: int = 0;
                for e in graph.edges {
                    if e.etype != "Route" and e.dst == nid {
                        pp: any = pos[e.src];
                        if pp {
                            tot = tot + pp["y"];
                            pc = pc + 1;
                        }
                    }
                }
                by: float = 0.0;
                if pc > 0 { by = tot / pc; }
                pairs.append({"id": nid, "by": by});
            }
            n2 = len(pairs);
            i2 = 0;
            while i2 < n2 {
                j = 0;
                while j < n2 - i2 - 1 {
                    pa: any = pairs[j];
                    pb: any = pairs[j + 1];
                    if pa["by"] > pb["by"] {
                        pairs[j] = pb;
                        pairs[j + 1] = pa;
                    }
                    j = j + 1;
                }
                i2 = i2 + 1;
            }
            i3 = 0;
            while i3 < n2 {
                pit: any = pairs[i3];
                pt: any = pos[pit["id"]];
                if pt {
                    pt["y"] = 30 + (i3 + 1) * (h - 60) / (n2 + 1);
                }
                i3 = i3 + 1;
            }
        }
        d = d + 1;
    }
    return pos;
}

def _edge_label(e: any) -> str {
    if e.etype == "Route" {
        if e.label and len(e.label) > 0 { return e.label; }
        return "";
    }
    if e.etype == "HasStep" { return "HasStep"; }
    if e.etype == "Reference" { return "Reference"; }
    return "";
}

def _edge_label_color(etype: str) -> str {
    if etype == "Route" { return "#c9a96e"; }
    if etype == "HasStep" { return "#4caf7d"; }
    if etype == "Reference" { return "#bb99ff"; }
    return "#778899";
}

def _draw_edges(ctx: any, graph: any, pos: dict) -> None {
    for e in graph.edges {
        p1: any = pos[e.src];
        p2: any = pos[e.dst];
        if p1 and p2 {
            x1: float = p1["x"];
            y1: float = p1["y"];
            x2: float = p2["x"];
            y2: float = p2["y"];
            if e.etype == "Route" {
                ctx.strokeStyle = "rgba(201,169,110,0.7)";
            } else {
                ctx.strokeStyle = "rgba(140,150,180,0.45)";
            }
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(x1, y1);
            ctx.lineTo(x2, y2);
            ctx.stroke();
            txt: str = _edge_label(e);
            if len(txt) > 0 {
                mx: float = (x1 + x2) / 2;
                my: float = (y1 + y2) / 2 - 4;
                ctx.font = "8px sans-serif";
                ctx.textAlign = "center";
                ctx.lineWidth = 2;
                ctx.strokeStyle = "rgba(10,10,20,0.85)";
                ctx.strokeText(txt, mx, my);
                ctx.fillStyle = _edge_label_color(e.etype);
                ctx.fillText(txt, mx, my);
            }
        }
    }
}

def _draw_nodes(ctx: any, graph: any, pos: dict, highlights: any) -> None {
    for n in graph.nodes {
        p: any = pos[n.id];
        if p {
            x: float = p["x"];
            y: float = p["y"];
            if _has_id(highlights, n.id) {
                ctx.fillStyle = "rgba(201,169,110,0.35)";
                ctx.beginPath();
                ctx.arc(x, y, 16, 0, Math.PI * 2);
                ctx.fill();
            }
            color: str = _kind_color(n.kind);
            if n.kind == "step" and n.sub == "NEEDS_REVIEW" {
                color = "#e0a030";
            }
            ctx.fillStyle = color;
            ctx.beginPath();
            ctx.arc(x, y, 10, 0, Math.PI * 2);
            ctx.fill();
            label: str = n.label;
            if label and len(label) > 12 {
                label = label[:12] + "…";
            }
            ctx.textAlign = "center";
            if label {
                ctx.font = "10px sans-serif";
                ctx.fillStyle = "#e8e0d0";
                ctx.fillText(label, x, y + 22);
            }
            if n.sub and len(n.sub) > 0 {
                ctx.font = "8px sans-serif";
                ctx.fillStyle = "#888888";
                ctx.fillText(n.sub, x, y + 32);
            }
        }
    }
}


def:pub GraphView(graph: any, highlights: any, fullscreen: bool = False) -> JsxElement {
    canvasRef = useRef(None);

    useEffect(lambda -> None {
        canvas = canvasRef.current;
        if canvas {
            w = canvas.clientWidth;
            h = canvas.clientHeight;
            if w > 0 and h > 0 {
                dpr = window.devicePixelRatio or 1;
                canvas.width = w * dpr;
                canvas.height = h * dpr;
                ctx = canvas.getContext("2d");
                ctx.scale(dpr, dpr);
                ctx.clearRect(0, 0, w, h);
                if graph and graph.nodes {
                    pos = _layout(graph, w, h);
                    if graph.edges {
                        _draw_edges(ctx, graph, pos);
                    }
                    _draw_nodes(ctx, graph, pos, highlights);
                }
            }
        }
    }, [graph, highlights, fullscreen]);

    return <canvas
        ref={canvasRef}
        style={{width: '100%', height: '100%', display: 'block'}}
    />;
}
