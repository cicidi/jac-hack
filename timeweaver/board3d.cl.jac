"""TimeWeaver 3D board — world + city levels, scripted auto camera.

The camera is FULLY scripted: entering a city auto-frames the whole city
board (no mouse dragging ever needed to find content).
"""

import from react { useRef, useEffect }
import from "three" {
    Scene, PerspectiveCamera, WebGLRenderer, Color, Fog, Clock,
    AmbientLight, DirectionalLight, PCFSoftShadowMap, ACESFilmicToneMapping,
    Group, Mesh, MeshStandardMaterial,
    CylinderGeometry, TorusGeometry, SphereGeometry, BoxGeometry, ConeGeometry,
    CapsuleGeometry, PlaneGeometry,
    Vector2, Vector3, QuadraticBezierCurve3, Line, LineBasicMaterial, BufferGeometry,
    Points, PointsMaterial, BufferAttribute, PolarGridHelper, Raycaster
}
import from "three/addons/controls/OrbitControls.js" { OrbitControls }
import from "three/addons/renderers/CSS2DRenderer.js" { CSS2DRenderer, CSS2DObject }


def _city_color(name: str) -> int {
    if name == "New York" { return 0x8899aa; }
    if name == "San Francisco" { return 0xdd7766; }
    if name == "Los Angeles" { return 0x88cc88; }
    if name == "Paris" { return 0x7799cc; }
    if name == "Rome" { return 0xcc9966; }
    return 0xcc8866;
}

def _stars(score: int) -> str {
    n = Math.round(score / 34);
    s = "";
    i = 0;
    while i < n {
        s = s + "★";
        i = i + 1;
    }
    return s;
}


def _item_emoji(cat: str, name: str) -> str {
    if "Bridge" in name { return "🌉"; }
    if "Alcatraz" in name { return "🏝️"; }
    if "Ferry" in name { return "⛴️"; }
    if "Omakase" in name { return "🍣"; }
    if cat == "attraction" { return "🏛️"; }
    if cat == "restaurant" { return "🏠"; }
    if cat == "friend" { return "👤"; }
    return "📍";
}


obj BoardController {
    has scene: any = None, camera: any = None, renderer: any = None,
        labeler: any = None, controls: any = None, clock: any = None;
    has world_group: any = None, city_group: any = None;
    has landmarks: dict = {}, city_pos: dict = {};
    has travel: any = None, cam_anim: any = None, glow_rings: list = [];
    has level: str = "world", on_city_click: any = None;
    has _label_recs: list = [];

    def init(container: any = None) -> None {
        if not container { return; }
        w = container.clientWidth;
        h = container.clientHeight;
        self.scene = new(Scene);
        self.scene.background = new(Color, 0x1a1a2e);
        self.scene.fog = new(Fog, 0x1a1a2e, 50, 150);
        self.camera = new(PerspectiveCamera, 50, w / h, 0.5, 300);
        self.camera.position.set(16, 20, 24);
        self.renderer = new(WebGLRenderer, {"antialias": True});
        self.renderer.setSize(w, h);
        self.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
        self.renderer.shadowMap.enabled = True;
        self.renderer.shadowMap.type = PCFSoftShadowMap;
        self.renderer.toneMapping = ACESFilmicToneMapping;
        self.renderer.toneMappingExposure = 1.1;
        container.appendChild(self.renderer.domElement);

        self.labeler = new(CSS2DRenderer);
        self.labeler.setSize(w, h);
        self.labeler.domElement.style.position = "absolute";
        self.labeler.domElement.style.top = "0px";
        self.labeler.domElement.style.pointerEvents = "none";
        container.appendChild(self.labeler.domElement);

        self.controls = new(OrbitControls, self.camera, self.renderer.domElement);
        self.controls.target.set(0, 0, 0);
        self.controls.enableDamping = True;
        self.controls.maxPolarAngle = Math.PI / 2.1;
        self.controls.minDistance = 3;
        self.controls.maxDistance = 60;

        self.scene.add(new(AmbientLight, 0x334466, 1.8));
        sun: any = new(DirectionalLight, 0xffeedd, 5);
        sun.position.set(30, 35, 15);
        sun.castShadow = True;
        self.scene.add(sun);

        self.clock = new(Clock);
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
        win: any = window;
        t = float(win.performance.now()) * 0.001;
        for r in self.glow_rings {
            s = 1 + Math.sin(t * 3) * 0.15;
            r.scale.set(s, s, s);
        }
        self.renderer.render(self.scene, self.camera);
        self.labeler.render(self.scene, self.camera);
    }

    def _label(text: str, css: str, x: float, y: float, z: float, parent: any) -> None {
        div: any = document.createElement("div");
        div.innerHTML = text;
        div.style.cssText = css;
        lobj: any = new(CSS2DObject, div);
        lobj.position.set(x, y, z);
        parent.add(lobj);
        self._label_recs.append({"obj": lobj, "div": div});
    }

    def _icon_svg(kind: str) -> str {
        # Return inline SVG data URI as img tag for each category
        if kind == "attraction" {
            return '<img src="data:image/svg+xml,' +
                '<svg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 48 48%22>' +
                '<rect x=%222%22 y=%2230%22 width=%2244%22 height=%2210%22 rx=%222%22 fill=%22%2388bbee%22/>' +
                '<rect x=%2218%22 y=%226%22 width=%224%22 height=%2224%22 fill=%22%2388bbee%22/>' +
                '<line x1=%223%22 y1=%2235%22 x2=%2245%22 y2=%2235%22 stroke=%22%23ffffff%22 stroke-width=%222%22 stroke-dasharray=%224,2%22/>' +
                '<line x1=%2212%22 y1=%2230%22 x2=%222%22 y2=%2218%22 stroke=%22%2388bbee%22 stroke-width=%223%22/>' +
                '<line x1=%2228%22 y1=%2230%22 x2=%2246%22 y2=%2216%22 stroke=%22%2388bbee%22 stroke-width=%223%22/>' +
                '</svg>" style="width:40px;height:40px">';
        } elif kind == "friend" {
            return '<img src="data:image/svg+xml,' +
                '<svg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 48 48%22>' +
                '<circle cx=%2224%22 cy=%2214%22 r=%2210%22 fill=%22%23ff9944%22/>' +
                '<ellipse cx=%2224%22 cy=%2238%22 rx=%2216%22 ry=%2210%22 fill=%22%23ff9944%22/>' +
                '<circle cx=%2220%22 cy=%2212%22 r=%222%22 fill=%22%23fff%22/>' +
                '<circle cx=%2228%22 cy=%2212%22 r=%222%22 fill=%22%23fff%22/>' +
                '<path d=%22M18 17 Q24 22 30 17%22 stroke=%22%23fff%22 stroke-width=%222%22 fill=%22none%22/>' +
                '</svg>" style="width:40px;height:40px">';
        } elif kind == "restaurant" {
            return '<img src="data:image/svg+xml,' +
                '<svg xmlns=%22http://www.w3.org/2000/svg%22 viewBox=%220 0 48 48%22>' +
                '<rect x=%226%22 y=%2214%22 width=%2236%22 height=%2228%22 fill=%22%23ee6644%22 rx=%222%22/>' +
                '<polygon points=%224,14 24,2 44,14%22 fill=%22%23cc4422%22/>' +
                '<rect x=%2220%22 y=%2222%22 width=%228%22 height=%2220%22 fill=%22%23ffeebb%22 rx=%221%22/>' +
                '<rect x=%2212%22 y=%2218%22 width=%226%22 height=%226%22 fill=%22%23aaddff%22 rx=%221%22/>' +
                '<rect x=%2230%22 y=%2218%22 width=%226%22 height=%226%22 fill=%22%23aaddff%22 rx=%221%22/>' +
                '</svg>" style="width:40px;height:40px">';
        }
        return "";
    }

    def _set_group_labels_visible(group: any, visible: bool) -> None {
        for rec in self._label_recs {
            if self._is_descendant(group, rec["obj"]) {
                rec["obj"].visible = visible;
            }
        }
    }

    def _is_descendant(group: any, target: any) -> bool {
        p = target.parent;
        while p {
            if p is group { return True; }
            p = p.parent;
        }
        return False;
    }

    def build_world(cities: list) -> None {
        g: any = new(Group);
        ocean: any = new(Mesh, 
            new(PlaneGeometry, 70, 50),
            new(MeshStandardMaterial, {"color": 0x162544, "roughness": 0.55, "metalness": 0.35})
        );
        ocean.rotation.x = -Math.PI / 2;
        ocean.position.y = -0.3;
        ocean.receiveShadow = True;
        g.add(ocean);

        board: any = new(Mesh, 
            new(CylinderGeometry, 18, 18.5, 0.3, 64),
            new(MeshStandardMaterial, {"color": 0x2a2840, "roughness": 0.4, "metalness": 0.2})
        );
        board.position.y = -0.45;
        board.receiveShadow = True;
        g.add(board);

        rim: any = new(Mesh, 
            new(TorusGeometry, 18.25, 0.2, 16, 96),
            new(MeshStandardMaterial, {"color": 0xc9a96e, "roughness": 0.3, "metalness": 0.7, "emissive": 0x332200, "emissiveIntensity": 0.3})
        );
        rim.rotation.x = -Math.PI / 2;
        rim.position.y = -0.29;
        g.add(rim);

        grid: any = new(PolarGridHelper, 28, 40, 36, 80, 0x334466, 0x223355);
        grid.position.y = -0.28;
        g.add(grid);

        for c in cities {
            cname = str(c.name);
            cms: any = c.match_score;
            self.city_pos[c.name] = {"x": c.board_x, "z": c.board_z};
            color = _city_color(cname);
            mat: any = new(MeshStandardMaterial, {"color": color, "roughness": 0.25, "metalness": 0.4});
            piece: any = new(Group);
            if c.home {
                body: any = new(Mesh, new(CylinderGeometry, 0.22, 0.32, 1, 8), mat);
                body.position.y = 0.45;
                piece.add(body);
                orb: any = new(Mesh, 
                    new(SphereGeometry, 0.22, 16, 12),
                    new(MeshStandardMaterial, {"color": 0xffaa44, "emissive": 0xff6600, "emissiveIntensity": 0.7})
                );
                orb.position.y = 0.9;
                piece.add(orb);
                self._label("🏠 " + cname, "color:#ffcc66;font-size:15px;font-weight:700", 0, 1.9, 0, piece);
            } else {
                tower: any = new(Mesh, new(CylinderGeometry, 0.18, 0.3, 1.8, 8), mat);
                tower.position.y = 0.4;
                tower.castShadow = True;
                piece.add(tower);
                spire: any = new(Mesh, new(ConeGeometry, 0.1, 0.6, 8), mat);
                spire.position.y = 1.3;
                piece.add(spire);
                base: any = new(Mesh, 
                    new(CylinderGeometry, 0.35, 0.4, 0.12, 16),
                    new(MeshStandardMaterial, {"color": 0x444466})
                );
                base.position.y = -0.05;
                piece.add(base);
                self._label(cname, "color:#ddd;font-size:11px;font-weight:500", 0, 1.6, 0, piece);
                if cms {
                    self._label(
                        _stars(int(cms)) + " " + str(cms) + "%",
                        "color:#f0c040;font-size:13px", 0, 1.95, 0, piece
                    );
                }
                piece.userData = {"city": c.name};
            }
            piece.position.set(c.board_x, -0.1, c.board_z);
            g.add(piece);
            self.landmarks[c.name] = piece;
        }

        # route curves from Shanghai
        if "Shanghai" in self.city_pos {
            sh: any = self.city_pos["Shanghai"];
            shx = float(sh["x"]);
            shz = float(sh["z"]);
            for c in cities {
                if c.home { continue; }
                p: any = self.city_pos[c.name];
                px = float(p["x"]);
                pz = float(p["z"]);
                curve: any = new(QuadraticBezierCurve3, 
                    new(Vector3, shx, 0.05, shz),
                    new(Vector3, (shx + px) / 2, 0.8, (shz + pz) / 2),
                    new(Vector3, px, 0.05, pz)
                );
                bgeo: any = new(BufferGeometry);
                line: any = new(Line,
                    bgeo.setFromPoints(curve.getPoints(60)),
                    new(LineBasicMaterial, {"color": 0x4466aa, "transparent": True, "opacity": 0.35})
                );
                g.add(line);
                self._label("✈️", "font-size:16px", (shx + px) / 2, 1.1, (shz + pz) / 2, g);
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
        geo: any = new(BufferGeometry);
        geo.setAttribute("position", new(BufferAttribute, new(Float32Array, sp), 3));
        g.add(new(Points, geo, new(PointsMaterial, {"color": 0xffffff, "size": 0.04, "transparent": True, "opacity": 0.5})));

        self.world_group = g;
        self.scene.add(g);

        # double-click a landmark → pick that city
        ray: any = new(Raycaster);
        mouse: any = new(Vector2);
        def handle_dblclick(e: any) -> None {
            rect: any = self.renderer.domElement.getBoundingClientRect();
            rl = float(rect.left);
            rt = float(rect.top);
            rw = float(rect.width);
            rh = float(rect.height);
            ex = float(e.clientX);
            ey = float(e.clientY);
            mouse.x = ((ex - rl) / rw) * 2 - 1;
            mouse.y = -((ey - rt) / rh) * 2 + 1;
            ray.setFromCamera(mouse, self.camera);
            names = Object.keys(self.landmarks);
            ni = 0;
            nn = len(names);
            while ni < nn {
                hits = ray.intersectObject(self.landmarks[names[ni]], True);
                if hits.length > 0 and self.on_city_click and self.level == "world" {
                    self.on_city_click(names[ni]);
                    return;
                }
                ni = ni + 1;
            }
        }
        self.renderer.domElement.addEventListener("dblclick", handle_dblclick);
    }

    def _fly_camera(px: float, py: float, pz: float, tx: float, ty: float, tz: float) -> None {
        self.cam_anim = {
            "sp": self.camera.position.clone(), "ep": new(Vector3, px, py, pz),
            "st": self.controls.target.clone(), "et": new(Vector3, tx, ty, tz),
            "t": 0.0
        };
    }

    def _update_camera -> None {
        if not self.cam_anim { return; }
        a = self.cam_anim;
        a["t"] = Math.min(a["t"] + 0.016 / 1.4, 1);
        at = float(a["t"]);
        e = at * at * (3 - 2 * at);
        self.camera.position.lerpVectors(a["sp"], a["ep"], e);
        self.controls.target.lerpVectors(a["st"], a["et"], e);
        if a["t"] >= 1 { self.cam_anim = None; }
    }

    def travel_to(city_name: str, mode: str, on_done: any) -> None {
        sh: any = self.city_pos["Shanghai"];
        p: any = self.city_pos[city_name];
        shx = float(sh["x"]);
        shz = float(sh["z"]);
        px = float(p["x"]);
        pz = float(p["z"]);
        vehicle: any = new(Group);
        vbody: any = new(Mesh, 
            new(CapsuleGeometry, 0.12, 0.5, 4, 8),
            new(MeshStandardMaterial, {"color": 0xffffff, "roughness": 0.2})
        );
        vbody.rotation.x = Math.PI / 2;
        vehicle.add(vbody);
        wing: any = new(Mesh, new(BoxGeometry, 0.8, 0.03, 0.18), new(MeshStandardMaterial, {"color": 0xdddddd}));
        vehicle.add(wing);
        vehicle.position.set(shx, 0.3, shz);
        self.scene.add(vehicle);
        curve: any = new(QuadraticBezierCurve3, 
            new(Vector3, shx, 0.3, shz),
            new(Vector3, (shx + px) / 2, 4.5, (shz + pz) / 2),
            new(Vector3, px, 0.05, pz)
        );
        self.travel = {"v": vehicle, "curve": curve, "t": 0.0, "on_done": on_done};
    }

    def _update_travel(dt: float) -> None {
        if not self.travel { return; }
        tr = self.travel;
        tr["t"] = tr["t"] + dt * 0.4;
        if tr["t"] >= 1 {
            self.scene.remove(tr["v"]);
            cb = tr["on_done"];
            self.travel = None;
            if cb { cb(); }
            return;
        }
        pt = tr["curve"].getPoint(tr["t"]);
        tr["v"].position.copy(pt);
    }

    def enter_city(city_name: str, items: list) -> None {
        self.level = "city";
        if self.world_group {
            self.world_group.visible = False;
            self._set_group_labels_visible(self.world_group, False);
        }
        if self.city_group {
            self._set_group_labels_visible(self.city_group, False);
            self.scene.remove(self.city_group);
        }
        self.glow_rings = [];
        g: any = new(Group);

        ground: any = new(Mesh, 
            new(CylinderGeometry, 8, 8.3, 0.5, 64),
            new(MeshStandardMaterial, {"color": 0x3d3a55, "roughness": 0.3, "metalness": 0.4})
        );
        ground.position.y = -0.5;
        g.add(ground);

        crim: any = new(Mesh, 
            new(TorusGeometry, 8.15, 0.2, 8, 80),
            new(MeshStandardMaterial, {"color": 0xc9a96e, "metalness": 0.75, "emissive": 0x332200, "emissiveIntensity": 0.6})
        );
        crim.rotation.x = -Math.PI / 2;
        crim.position.y = -0.25;
        g.add(crim);

        cgrid: any = new(PolarGridHelper, 7.5, 20, 16, 40, 0x554466, 0x443355);
        cgrid.position.y = -0.24;
        g.add(cgrid);

        n = len(items);
        i = 0;
        while i < n {
            item: any = items[i];
            angle = (i / n) * Math.PI * 2 - Math.PI / 2;
            piece: any = new(Group);
            piece.position.set(Math.cos(angle) * 6.5, 0, Math.sin(angle) * 6.5);
            tag: any = item.tag;
            is_ai = False;
            if tag {
                is_ai = "AI pick" in str(tag);
            }
            icat = item.cat if item.cat else "";
            pcolor = 0xff9944 if icat == "friend" else (0xee6644 if icat == "restaurant" else 0x5599cc);
            if is_ai { pcolor = 0x9944ff; }
            mat: any = new(MeshStandardMaterial, {"color": pcolor, "emissive": pcolor, "emissiveIntensity": 0.4});

            if icat == "attraction" {
                tower: any = new(Mesh, new(CylinderGeometry, 0.25, 0.35, 1.8, 16), mat);
                tower.position.y = 0.9; piece.add(tower);
                top: any = new(Mesh, new(SphereGeometry, 0.3, 12, 12), mat);
                top.position.y = 1.85; piece.add(top);
                self._label(self._icon_svg("attraction"), "pointer-events:none", 0, 2.2, 0, piece);
                self._label(item.name, "color:#fff;font-size:13px;font-weight:600", 0, 2.7, 0, piece);
            } elif icat == "friend" {
                body: any = new(Mesh, new(CylinderGeometry, 0.35, 0.4, 0.9, 16), mat);
                body.position.y = 0.45; piece.add(body);
                head: any = new(Mesh, new(SphereGeometry, 0.38, 16, 16), mat);
                head.position.y = 1.1; piece.add(head);
                self._label(self._icon_svg("friend"), "pointer-events:none", 0, 1.7, 0, piece);
                self._label(item.name, "color:#fff;font-size:13px;font-weight:600", 0, 2.1, 0, piece);
            } elif icat == "restaurant" {
                base: any = new(Mesh, new(BoxGeometry, 0.8, 0.9, 0.8), mat);
                base.position.y = 0.45; piece.add(base);
                roof: any = new(Mesh, new(ConeGeometry, 0.55, 0.5, 6), mat);
                roof.position.y = 1.15; piece.add(roof);
                self._label(self._icon_svg("restaurant"), "pointer-events:none", 0, 1.8, 0, piece);
                self._label(item.name, "color:#fff;font-size:13px;font-weight:600", 0, 2.2, 0, piece);
            } else {
                pillar: any = new(Mesh, new(CylinderGeometry, 0.5, 0.6, 1.3, 16), mat);
                pillar.position.y = 0.65; piece.add(pillar);
                self._label(item.name, "color:#fff;font-size:13px;font-weight:600", 0, 1.9, 0, piece);
            }
            if item.price and item.price != "" {
                self._label(item.price, "color:#ccc;font-size:11px", 0, 2.35, 0, piece);
            }
            if is_ai {
                ring: any = new(Mesh, 
                    new(TorusGeometry, 0.6, 0.05, 8, 32),
                    new(MeshStandardMaterial, {"color": 0x9944ff, "emissive": 0x9944ff, "emissiveIntensity": 0.9})
                );
                ring.rotation.x = -Math.PI / 2;
                ring.position.y = 0.3;
                piece.add(ring);
                self.glow_rings.append(ring);
            }
            g.add(piece);
            i = i + 1;
        }

        center: any = new(Mesh, 
            new(CylinderGeometry, 0.9, 1.0, 1.2, 32),
            new(MeshStandardMaterial, {"color": 0xc9a96e, "metalness": 0.7, "emissive": 0x332200, "emissiveIntensity": 0.7})
        );
        center.position.y = 0.6;
        g.add(center);
        corb: any = new(Mesh, 
            new(SphereGeometry, 0.5, 20, 20),
            new(MeshStandardMaterial, {"color": 0xffcc44, "emissive": 0xffaa00, "emissiveIntensity": 1.2})
        );
        corb.position.y = 1.4;
        g.add(corb);
        self._label("🏙️ " + city_name, "color:#e8d5b7;font-size:24px;font-weight:700;text-shadow:0 0 30px rgba(200,180,140,0.7)", 0, 2.4, 0, g);

        self.city_group = g;
        self.scene.add(g);
        # AUTO-FRAME: whole city board visible, zero mouse dragging
        self._fly_camera(-2, 19, 13, 0, 0, 0);
    }

    def exit_city -> None {
        self.level = "world";
        if self.city_group {
            self._set_group_labels_visible(self.city_group, False);
            self.scene.remove(self.city_group);
            self.city_group = None;
        }
        if self.world_group {
            self.world_group.visible = True;
            self._set_group_labels_visible(self.world_group, True);
        }
        self._fly_camera(16, 20, 24, 0, 0, 0);
    }

    def reset_view -> None {
        if self.level == "world" {
            self._fly_camera(16, 20, 24, 0, 0, 0);
        } else {
            self._fly_camera(-2, 19, 13, 0, 0, 0);
        }
    }
}


def:pub Board3D(onReady: any, onCityClick: any) -> JsxElement {
    containerRef = useRef(None);
    ctrlRef = useRef(None);

    useEffect(lambda -> None {
        if not ctrlRef.current and containerRef.current {
            ctrl = BoardController();
            ctrl.on_city_click = onCityClick;
            ctrl.init(containerRef.current);
            ctrlRef.current = ctrl;
            if onReady { onReady(ctrl); }
        }
    }, []);

    return <div
        ref={containerRef}
        style={{position: 'absolute', inset: 0, overflow: 'hidden'}}
    />;
}
