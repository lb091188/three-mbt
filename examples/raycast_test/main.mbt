// raycast_test:A12 Raycaster 端到端示例。
// 链路:yue 窗口(窗口壳)→ GDK 取 host/顶层 XID → WebGPURenderer(from_xlib)
// 渲染地面 + 三只不同深度的彩盒;左键点击(位移 < 4px 判点击,拖拽留给
// OrbitControls)→ yue MouseEvent.window 坐标减 host 视口原点得视图坐标 →
// NDC → Raycaster::set_from_camera(本库 z∈[0,1] 深度域逆投影)→
// intersect_object 场景根 → 首命中盒高亮(变白)+ 距离遥测打印。
// 环境变量:
//   RAYCAST_TEST_MAX_FRAMES  帧数上限(默认 900 ≈ 15s,到帧正常退出)
//   RAYCAST_TEST_SHOT_FRAME  截图帧(默认 480 ≈ 8s,import -window root)
//   RAYCAST_TEST_BAIL_MS     兜底退出(默认 25000)
// 控制台打印:每次 PICK 一行(ndc/命中数/首命中名/距离/点/面法线),
// 每 60 帧一行 STATE(相机眼点/上次拾取摘要),退出 SUMMARY(点击/命中计数)。

///|
#borrow(widget)
extern "c" fn ffi_gtk_widget_get_window(widget : UInt64) -> UInt64 = "gtk_widget_get_window"

///|
#borrow(gdkwin)
extern "c" fn ffi_gdk_window_get_display(gdkwin : UInt64) -> UInt64 = "gdk_window_get_display"

///|
#borrow(gdkwin)
extern "c" fn ffi_gdk_x11_window_get_xid(gdkwin : UInt64) -> UInt = "gdk_x11_window_get_xid"

///|
#borrow(display)
extern "c" fn ffi_gdk_x11_display_get_xdisplay(display : UInt64) -> UInt64 = "gdk_x11_display_get_xdisplay"

///|
#borrow(gdkwin)
extern "c" fn ffi_gdk_window_get_toplevel(gdkwin : UInt64) -> UInt64 = "gdk_window_get_toplevel"

///|
#borrow(cmd)
extern "c" fn c_system(cmd : Bytes) -> Int = "system"

// 直接文件日志(fopen/fputs/fflush):moon 原生 stdout 在重定向下全缓冲,
// 应用不退出就一行都看不到;驱动验证要每行实时落盘。

///|
#borrow(path, mode)
extern "c" fn c_fopen(path : Bytes, mode : Bytes) -> UInt64 = "fopen"

///|
#borrow(s)
extern "c" fn c_fputs(s : Bytes, f : UInt64) -> Int = "fputs"

///|
extern "c" fn c_fflush(f : UInt64) -> Int = "fflush"

///|
let log_file : Ref[UInt64] = Ref(0)

///|
/// 打印并落盘一行(应用退出前也能实时看到)。
fn logln(s : String) -> Unit {
  println(s)
  let line : Bytes = @utf8.encode(s) + b"\n\x00"
  if log_file.val == 0 {
    log_file.val = c_fopen(b"/tmp/raycast_test_app.log\x00", b"w\x00")
  }
  if log_file.val != 0 {
    ignore(c_fputs(line, log_file.val))
    ignore(c_fflush(log_file.val))
  }
}

///|
/// 纯数字十进制串 → Int(env 解析;负数/含其他字符视为缺省)
fn parse_int_simple(s : String) -> Int? {
  let n = s.char_length()
  if n == 0 {
    return None
  }
  let mut acc = 0
  for i in 0..<n {
    let c = s.unsafe_get(i).to_int()
    if c < 48 || c > 57 {
      return None
    }
    acc = acc * 10 + (c - 48)
  }
  Some(acc)
}

///|
fn env_int(name : String, fallback : Int) -> Int {
  match @env.get_env_var(name) {
    Some(s) => parse_int_simple(s).unwrap_or(fallback)
    None => fallback
  }
}

///|
fn main raise {
  if !@yue.initialize() {
    println("init 失败")
    return
  }
  @wgpu_mbt.require_native()
  let window = @yue.Window::new()
  window.set_title("raycast-test")
  let host = @yue.Container::new()
  host.set_background_color("#222222")
  window.set_content(host)
  window.on_close(fn(_w) { @yue.quit() })
  window.set_content_size(640.0, 480.0)
  window.activate()
  // 计数与状态(退出 SUMMARY 汇报)
  let frame = Ref(0)
  let picks = Ref(0)
  let pick_hits_total = Ref(0)
  let last_pick = Ref("none")
  let viewport_w = Ref(640.0)
  let viewport_h = Ref(480.0)
  let shot_done = Ref(false)
  let max_frames = env_int("RAYCAST_TEST_MAX_FRAMES", 900)
  let bail_ms = env_int("RAYCAST_TEST_BAIL_MS", 25000)
  let shot_frame = env_int("RAYCAST_TEST_SHOT_FRAME", 480)
  // 场景:地面 + 三只不同深度的盒(红近/绿中/蓝远)
  let scene = @core.Scene::new()
  scene.background = Some(@math3d.Color::from_hex("#101822").unwrap())
  let ground = @core.Mesh::new(
    @core.BufferGeometry::plane(14.0, 14.0),
    @core.Material::basic(@math3d.Color::from_hex("#334155").unwrap()),
  )
  // 平面默认 XY 朝 +Z,放平绕 X 转 -90°(法线朝 +Y),铺在 y=0
  ground.rotation = @math3d.Quaternion::from_axis_angle(
    @math3d.Vector3::new(1.0, 0.0, 0.0),
    -3.141592653589793 / 2.0,
  )
  scene.add(ground)
  let mk_box = fn(
    x : Double,
    z : Double,
    hex : String,
    name : String,
  ) -> @core.Object3D {
    let o = @core.Mesh::new(
      @core.BufferGeometry::box(1.5, 1.5, 1.5),
      @core.Material::basic(@math3d.Color::from_hex(hex).unwrap()),
    )
    o.name = name
    o.position = @math3d.Vector3::new(x, 0.75, z)
    scene.add(o)
    o
  }
  let box_red = mk_box(-1.5, 0.0, "#ef4444", "box-red")
  let box_green = mk_box(1.5, -2.0, "#22c55e", "box-green")
  let box_blue = mk_box(0.0, -4.0, "#3b82f6", "box-blue")
  // 高亮:命中盒主色改白,失焦还原基色(基色按 id 反查)
  let highlighted : Ref[@core.Object3D?] = Ref(None)
  let set_color = fn(o : @core.Object3D, hex : String) -> Unit {
    match o.mesh {
      Some(m) =>
        match @math3d.Color::from_hex(hex) {
          Some(c) => m.material.color = c
          None => ()
        }
      None => ()
    }
  }
  // 相机 + 轨道控制器(左键拖拽环绕,滚轮缩放)
  let camera = @core.PerspectiveCamera::new(60.0, 640.0 / 480.0, 0.1, 100.0)
  let orbit = @controls.OrbitControls::new()
  orbit.target = @math3d.Vector3::new(0.0, 0.75, -1.5)
  orbit.min_distance = 2.0
  orbit.max_distance = 40.0
  camera.look_at(@math3d.Vector3::new(0.0, 3.0, 5.0), orbit.target)
  // 拾取器(射线整条由 set_from_camera 按相机重建)
  let raycaster = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 按下点(点击 vs 拖拽判别:抬起时位移 < 4px 视为点击)
  let down_x = Ref(0.0)
  let down_y = Ref(0.0)
  let down_valid = Ref(false)
  // 拖拽态(鼠标事件驱动 Orbit)
  let dragging = Ref(false)
  let last_x = Ref(0.0)
  let last_y = Ref(0.0)
  // 点击拾取:视图坐标 → NDC → set_from_camera → intersect_object 场景根
  let pick_at = fn(vx : Double, vy : Double) -> Unit {
    let ndc_x = (vx / viewport_w.val) * 2.0 - 1.0
    let ndc_y = 1.0 - (vy / viewport_h.val) * 2.0
    scene.update_matrix_world()
    raycaster.set_from_camera(@math3d.Vector2::new(ndc_x, ndc_y), camera)
    let hits = raycaster.intersect_object(scene.root, true)
    picks.val = picks.val + 1
    pick_hits_total.val = pick_hits_total.val + hits.length()
    // 高亮切换:先还原上一次命中的基色(只认三只盒),再把首命中改白
    match highlighted.val {
      Some(prev) => {
        let hex = if prev.id == box_red.id {
          "#ef4444"
        } else if prev.id == box_green.id {
          "#22c55e"
        } else if prev.id == box_blue.id {
          "#3b82f6"
        } else {
          ""
        }
        if hex != "" {
          set_color(prev, hex)
        }
      }
      None => ()
    }
    highlighted.val = None
    if hits.length() > 0 {
      let first = hits[0].object
      set_color(first, "#f8fafc")
      highlighted.val = Some(first)
      let p = hits[0].point
      let n = hits[0].face_normal
      logln(
        "PICK ndc=(\{ndc_x},\{ndc_y}) hits=\{hits.length()} first=\{first.name} d=\{hits[0].distance} point=(\{p.x},\{p.y},\{p.z}) normal=(\{n.x},\{n.y},\{n.z})",
      )
      last_pick.val = "\{first.name}@d=\{hits[0].distance}"
    } else {
      logln("PICK ndc=(\{ndc_x},\{ndc_y}) hits=0(未命中)")
      last_pick.val = "miss"
    }
  }
  // 渲染器引用(post_task 里建好;先声明供 resize 回调捕获)
  let renderer_ref : Ref[@renderers.WebGPURenderer?] = Ref(None)
  host.on_size_changed(fn() {
    let b = host.get_bounds()
    viewport_w.val = b.width
    viewport_h.val = b.height
    camera.aspect = b.width / b.height
    camera.update_projection_matrix()
    match renderer_ref.val {
      Some(r) => r.resize(b.width.to_uint(), b.height.to_uint())
      None => ()
    }
  })
  // 键盘:ESC 退出(键码统一走 input 包映射)
  window.on_key_down(fn(kev) {
    let k = @input.keysym_to_keycode(kev.code.to_uint64())
    if k is @input.KeyCode::Esc {
      logln("ESC → 退出")
      @yue.quit()
    }
    false
  })
  // 鼠标:按下记点,移动拖拽环绕,抬起判点击(位移 < 4px)拾取。
  // 坐标用 window 级事件(单一来源不双报),换算视图坐标减 host 视口原点。
  window.on_mouse_down(fn(me) {
    down_x.val = me.window_x
    down_y.val = me.window_y
    down_valid.val = true
    dragging.val = me.button == 1
    last_x.val = me.window_x
    last_y.val = me.window_y
    false
  })
  window.on_mouse_move(fn(me) {
    if dragging.val {
      let dx = me.window_x - last_x.val
      let dy = me.window_y - last_y.val
      // 拖满一个视口高度旋转一圈(three.js OrbitControls 换算)
      orbit.rotate(dx, dy, viewport_h.val)
    }
    last_x.val = me.window_x
    last_y.val = me.window_y
  })
  window.on_mouse_up(fn(me) {
    dragging.val = false
    if me.button == 1 && down_valid.val {
      down_valid.val = false
      let dx = me.window_x - down_x.val
      let dy = me.window_y - down_y.val
      if dx * dx + dy * dy < 16.0 {
        let b = host.get_bounds()
        pick_at(me.window_x - b.x, me.window_y - b.y)
      }
    }
    false
  })
  window.on_wheel(fn(d) {
    // yue 的 d ≈ ±1/格;Wheel 约定 DOM deltaY 尺度 ±100/格
    orbit.zoom(d * 100.0)
  })
  @yue.post_task(fn() {
    let widget = @yue.native_handle_view(host.view)
    let gdkwin = ffi_gtk_widget_get_window(widget)
    if gdkwin == 0 {
      logln("host 控件未 realize")
      return
    }
    let host_xid = ffi_gdk_x11_window_get_xid(gdkwin).to_uint64()
    let toplevel_gdk = ffi_gdk_window_get_toplevel(gdkwin)
    let toplevel_xid = ffi_gdk_x11_window_get_xid(toplevel_gdk).to_uint64()
    // 十进制打印(与 xdotool/wmctrl 的十进制 id 直接对得上)
    logln("XID host=\{host_xid} toplevel=\{toplevel_xid}")
    let renderer = @renderers.WebGPURenderer::from_xlib(
        ffi_gdk_x11_display_get_xdisplay(ffi_gdk_window_get_display(gdkwin)),
        host_xid,
        640U,
        480U,
      ) catch {
        e => {
          logln("渲染器建立失败 \{e}")
          return
        }
      }
    renderer_ref.val = Some(renderer)
    logln("raycast_test:渲染循环启动(点击盒高亮;ESC 或 \{max_frames} 帧退出)")
    @yue.set_timer(16, fn() {
      frame.val = frame.val + 1
      // ① 相机:轨道增量应用(拖拽/滚轮已喂入)
      orbit.update(camera)
      // ② 渲染
      match renderer_ref.val {
        Some(r) =>
          r.render(scene, camera) catch {
            e => {
              logln("渲染失败 \{e}")
              return false
            }
          }
        None => ()
      }
      // ③ 状态行(每 60 帧):相机眼点 + 上次拾取摘要
      if frame.val % 60 == 0 {
        let e = camera.obj.position
        logln(
          "STATE t=\{Int::to_double(frame.val) / 60.0}s eye=(\{e.x},\{e.y},\{e.z}) last_pick=\{last_pick.val} picks=\{picks.val}",
        )
      }
      // ④ 截图帧(真机取证,裁剪后自查)
      if frame.val == shot_frame && !shot_done.val {
        shot_done.val = true
        let cmd : Bytes = @utf8.encode(
            "import -window root /tmp/raycast_test_raw.png 2>/tmp/raycast_test_shot.err",
          ) +
          b"\x00"
        let rc = c_system(cmd)
        logln("截图 rc=\{rc}(frame \{shot_frame})→ /tmp/raycast_test_raw.png")
      }
      // ⑤ 帧数上限:正常退出
      if frame.val >= max_frames {
        logln(
          "SUMMARY frames=\{frame.val} picks=\{picks.val} hit_total=\{pick_hits_total.val} last_pick=\{last_pick.val}",
        )
        @yue.quit()
        return false
      }
      true
    })
  })
  // 兜底退出(默认 25s;RAYCAST_TEST_BAIL_MS 可调,防止任何卡态占住窗口)
  @yue.set_timer(bail_ms, fn() {
    logln("兜底退出")
    @yue.quit()
    false
  })
  @yue.run()
}
