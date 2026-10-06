// blend_test:A9 透明排序 + 渲染状态控制端到端示例。
// 链路:yue 窗口 → GDK 取 host/顶层 XID → WebGPURenderer(from_xlib)→
// 两遍制绘制(不透明桶视深升序 F2B → 透明桶视深降序 B2F)。
// 四列对照(相机 +z 看 -z,列距 2.2):
//   ① 半透明盒前后叠:白不透明底板 + 透明蓝盒(z=-4)+ 透明绿盒(z=-2)
//      —— 透明桶 B2F,绿(近)后画叠在蓝上,再透出白底;
//   ② 加法混合叠不透明底:灰底板 + AdditiveBlending 黄盒(z=-4,写深关);
//   ③ 挖深对照(depthWrite=true):透明紫薄盒(z=-5.5,视深远)写深 +
//      长红盒(z=-1..-6,中心 -3.5)后画 —— 透明桶 B2F 视深降序,紫盒
//      先画写深;红盒没入紫盒背后的远端片元比紫盒写下的深度远,
//      depth test 剔除,"被挖掉"(预期可见缺陷,作对照);
//   ④ depthWrite=false 不挖深度:同款青薄盒(z=-5.5)但 depth_write=false
//      + 同款长红盒 —— 红盒完整(近/远端都参与混合)。
//      两列底板后移到 z=-7:底板是不透明桶先画写深,若压在长盒远端
//      (z≤底板近面)会把两列的远端一起剔掉,毁掉对照。
// 环境变量:
//   BLEND_TEST_MAX_FRAMES  帧数上限(默认 900 ≈ 15s,到帧正常退出)
//   BLEND_TEST_SHOT_FRAME  截图帧(默认 480 ≈ 8s,import -window root)
//   BLEND_TEST_BAIL_MS     兜底退出(默认 25000)
// 控制台打印:SETUP(四组材质字段与生效管线状态),每 60 帧 STATE,
// 退出 SUMMARY。截图交 PIL 断言(见仓库提交记录的验收方式):
// ③ 梁红像素止于紫盒近面投影线(视深排序 B2F 下写深盒先画生效),
// ④ 梁达模型远端顶角 —— "③挖④完整" 的像素差异已真机锁定。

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
    log_file.val = c_fopen(b"/tmp/blend_test_app.log\x00", b"w\x00")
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
/// 混合模式名(遥测用)
fn blending_name(b : @core.Blending) -> String {
  match b {
    NoBlending => "none"
    NormalBlending => "normal"
    AdditiveBlending => "additive"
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
  window.set_title("blend-test")
  let host = @yue.Container::new()
  host.set_background_color("#222222")
  window.set_content(host)
  window.on_close(fn(_w) { @yue.quit() })
  window.set_content_size(800.0, 600.0)
  window.activate()
  let frame = Ref(0)
  let shot_done = Ref(false)
  let max_frames = env_int("BLEND_TEST_MAX_FRAMES", 900)
  let bail_ms = env_int("BLEND_TEST_BAIL_MS", 25000)
  let shot_frame = env_int("BLEND_TEST_SHOT_FRAME", 480)
  // 场景:四列对照(见文件头)
  let scene = @core.Scene::new()
  scene.background = Some(@math3d.Color::from_hex("#101822").unwrap())
  let mk_plate = fn(
    x : Double,
    z : Double,
    hex : String,
    name : String,
  ) -> @core.Object3D {
    let o = @core.Mesh::new(
      @core.BufferGeometry::box(1.9, 1.9, 0.15),
      @core.Material::basic(@math3d.Color::from_hex(hex).unwrap()),
    )
    o.name = name
    o.position = @math3d.Vector3::new(x, 0.0, z)
    scene.add(o)
    o
  }
  let mk_box = fn(
    x : Double,
    z : Double,
    hex : String,
    name : String,
    transparent : Bool,
    blending : @core.Blending,
    depth_write : Bool,
  ) -> @core.Object3D {
    let m = @core.Material::basic(@math3d.Color::from_hex(hex).unwrap())
    m.transparent = transparent
    m.blending = blending
    m.depth_write = depth_write
    m.opacity = 0.6
    let o = @core.Mesh::new(@core.BufferGeometry::box(1.3, 1.3, 1.3), m)
    o.name = name
    o.position = @math3d.Vector3::new(x, 0.0, z)
    scene.add(o)
    o
  }
  // ① 半透明前后叠:白底 + 蓝(-4)+ 绿(-2)(全走默认 Normal 混合+写关)
  let plate_white = mk_plate(-3.3, -6.0, "#f8fafc", "plate-white")
  let glass_blue = mk_box(
    -3.3,
    -4.0,
    "#3b82f6",
    "glass-blue",
    true,
    NormalBlending,
    false,
  )
  let glass_green = mk_box(
    -3.3,
    -2.0,
    "#22c55e",
    "glass-green",
    true,
    NormalBlending,
    false,
  )
  // ② 加法混合叠不透明底:灰底 + 黄 Additive(写关;B2F 在透明桶后画)
  ignore(mk_plate(-1.1, -6.0, "#6b7280", "plate-gray"))
  let glow_yellow = mk_box(
    -1.1,
    -4.0,
    "#facc15",
    "glow-yellow",
    true,
    AdditiveBlending,
    false,
  )
  // ③ 挖深对照:紫薄盒(z=-5.5)视深更长红盒(中心 -3.5)远,B2F 先画
  //    写深;长盒后画,没入紫盒背后的远端被剔 → 远半截消失。
  //    底板移到 z=-7 让出长盒远端(z 到 -6)的射线位,不透明写深不越权遮挡
  ignore(mk_plate(1.1, -7.0, "#111827", "plate-dark"))
  let sharp_purple = mk_box(
    1.1,
    -5.5,
    "#a855f7",
    "sharp-purple",
    true,
    NormalBlending,
    true,
  )
  // ④ depthWrite=false:同款青薄盒不写深 + 同款长红盒(完整混合)
  ignore(mk_plate(3.3, -7.0, "#111827", "plate-dark2"))
  let soft_cyan = mk_box(
    3.3,
    -5.5,
    "#06b6d4",
    "soft-cyan",
    true,
    NormalBlending,
    false,
  )
  let mk_beam = fn(
    x : Double,
    hex : String,
    name : String,
  ) -> @core.Object3D {
    // 长盒 z∈[-1,-6](中心 -3.5):中心比写深薄盒(z=-5.5)近 → B2F 后画
    // (透明桶视深降序,远者先画);没入薄盒背后的远端片元比薄盒写下的
    // 深度远,depth test 剔除(③被挖);depth_write=false 时无深可挡(④完整)
    let m = @core.Material::basic(@math3d.Color::from_hex(hex).unwrap())
    m.transparent = true
    m.blending = NormalBlending
    m.depth_write = false
    m.opacity = 0.6
    let o = @core.Mesh::new(@core.BufferGeometry::box(1.0, 1.0, 5.0), m)
    o.name = name
    o.position = @math3d.Vector3::new(x, 0.0, -3.5)
    scene.add(o)
    o
  }
  let beam_a = mk_beam(1.1, "#ef4444", "beam-a")
  let beam_b = mk_beam(3.3, "#ef4444", "beam-b")
  // SETUP 遥测:每组材质字段与生效管线状态(字段→键映射的人读版)
  fn describe(o : @core.Object3D) -> String {
    match o.mesh {
      Some(m) =>
        "transparent=\{m.material.transparent} blending=\{blending_name(m.material.effective_blending())} depth_write=\{m.material.depth_write} depth_test=\{m.material.depth_test} opacity=\{m.material.opacity}"
      None => "-"
    }
  }

  logln("SETUP \{plate_white.name}: \{describe(plate_white)}")
  logln("SETUP \{glass_blue.name}: \{describe(glass_blue)}")
  logln("SETUP \{glass_green.name}: \{describe(glass_green)}")
  logln("SETUP \{glow_yellow.name}: \{describe(glow_yellow)}")
  logln("SETUP \{sharp_purple.name}: \{describe(sharp_purple)} + \{beam_a.name}: \{describe(beam_a)}(预期:beam 远半截被挖)")
  logln("SETUP \{soft_cyan.name}: \{describe(soft_cyan)} + \{beam_b.name}: \{describe(beam_b)}(预期:beam 完整)")
  // 相机 + 轨道控制器(左键拖拽环绕,滚轮缩放)
  let camera = @core.PerspectiveCamera::new(60.0, 800.0 / 600.0, 0.1, 100.0)
  let orbit = @controls.OrbitControls::new()
  orbit.target = @math3d.Vector3::new(0.0, 0.0, -3.5)
  orbit.min_distance = 2.0
  orbit.max_distance = 40.0
  camera.look_at(@math3d.Vector3::new(0.0, 2.0, 3.5), orbit.target)
  let viewport_w = Ref(800.0)
  let viewport_h = Ref(600.0)
  let dragging = Ref(false)
  let last_x = Ref(0.0)
  let last_y = Ref(0.0)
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
  // 键盘:ESC 退出
  window.on_key_down(fn(kev) {
    let k = @input.keysym_to_keycode(kev.code.to_uint64())
    if k is @input.KeyCode::Esc {
      logln("ESC → 退出")
      @yue.quit()
    }
    false
  })
  window.on_mouse_down(fn(me) {
    dragging.val = me.button == 1
    last_x.val = me.window_x
    last_y.val = me.window_y
    false
  })
  window.on_mouse_move(fn(me) {
    if dragging.val {
      let dx = me.window_x - last_x.val
      let dy = me.window_y - last_y.val
      orbit.rotate(dx, dy, viewport_h.val)
    }
    last_x.val = me.window_x
    last_y.val = me.window_y
  })
  window.on_mouse_up(fn(_me) {
    dragging.val = false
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
    logln("XID host=\{host_xid} toplevel=\{toplevel_xid}")
    let renderer = @renderers.WebGPURenderer::from_xlib(
        ffi_gdk_x11_display_get_xdisplay(ffi_gdk_window_get_display(gdkwin)),
        host_xid,
        800U,
        600U,
      ) catch {
        e => {
          logln("渲染器建立失败 \{e}")
          return
        }
      }
    renderer_ref.val = Some(renderer)
    logln("blend_test:渲染循环启动(ESC 或 \{max_frames} 帧退出)")
    @yue.set_timer(16, fn() {
      frame.val = frame.val + 1
      // ① 相机:轨道增量应用
      orbit.update(camera)
      // ② 渲染(两遍制:不透明 F2B → 透明 B2F)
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
      // ③ 状态行(每 60 帧)
      if frame.val % 60 == 0 {
        logln("STATE t=\{Int::to_double(frame.val) / 60.0}s frames=\{frame.val}")
      }
      // ④ 截图帧(真机取证,裁剪后自查)
      if frame.val == shot_frame && !shot_done.val {
        shot_done.val = true
        let cmd : Bytes = @utf8.encode(
            "import -window root /tmp/blend_test_raw.png 2>/tmp/blend_test_shot.err",
          ) +
          b"\x00"
        let rc = c_system(cmd)
        logln("截图 rc=\{rc}(frame \{shot_frame})→ /tmp/blend_test_raw.png")
      }
      // ⑤ 帧数上限:正常退出
      if frame.val >= max_frames {
        logln("SUMMARY frames=\{frame.val}")
        @yue.quit()
        return false
      }
      true
    })
  })
  // 兜底退出(默认 25s;BLEND_TEST_BAIL_MS 可调,防止任何卡态占住窗口)
  @yue.set_timer(bail_ms, fn() {
    logln("兜底退出")
    @yue.quit()
    false
  })
  @yue.run()
}
