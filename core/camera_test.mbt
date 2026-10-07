// core 包黑盒测试:cameras 一档(计划 §2.3)—— zoom/view_offset/
// projection_matrix_inverse/get_world_direction/ArrayCamera。
// 真值来源:three.cjs 0.186.0 实跑(WebGPUCoordinateSystem 域,
// 与本仓 make_perspective/make_orthographic 的 WebGPU 深度域一致),
// 脚本见批次报告;元素对拍列主序 e[0..15]。

///| 元素级对拍容差(native libm 与 V8 的 1 ulp 级差)
fn cam_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000000001
}

///|
test "PerspectiveCamera zoom=2:投影元素与 three.cjs 逐位一致" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 0.1, 100.0)
  cam.zoom = 2.0
  cam.update_projection_matrix()
  let e = cam.projection_matrix.e
  // three.cjs 实跑:[2.859342561,0,0,0, 0,4.289013841,0,0,
  // 0,0,-1.001001001,-1, 0,0,-0.1001001001,0]
  debug_inspect(cam_close(e[0], 2.859342561), content="true")
  debug_inspect(cam_close(e[5], 4.289013841), content="true")
  debug_inspect(cam_close(e[10], -1.001001001), content="true")
  debug_inspect(e[11] == -1.0, content="true")
  debug_inspect(cam_close(e[14], -0.1001001001), content="true")
  // zoom=2 → 顶行缩放翻倍(zoom=1 时 e[0]=1.429671280,e[5]=2.144506921)
  cam.zoom = 1.0
  cam.update_projection_matrix()
  debug_inspect(
    cam_close(cam.projection_matrix.e[0], 1.429671280),
    content="true",
  )
  debug_inspect(
    cam_close(cam.projection_matrix.e[5], 2.144506921),
    content="true",
  )
}

///|
test "PerspectiveCamera projection_matrix_inverse:three.cjs 对拍 + 乘积单位阵" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 0.1, 100.0)
  cam.zoom = 2.0
  cam.update_projection_matrix()
  let e = cam.projection_matrix_inverse.e
  // three.cjs 实跑:[0.3497307436,0,0,0, 0,0.2331538291,0,0,
  // 0,0,0,-9.99, 0,0,-1,10]
  debug_inspect(cam_close(e[0], 0.3497307436), content="true")
  debug_inspect(cam_close(e[5], 0.2331538291), content="true")
  debug_inspect(cam_close(e[11], -9.99), content="true")
  debug_inspect(cam_close(e[14], -1.0), content="true")
  debug_inspect(cam_close(e[15], 10.0), content="true")
  // 投影×逆 = 单位阵(1e-9;three.cjs equals 因浮点误差为 false,
  // 数值面以逐元素近零判定)
  let prod = cam.projection_matrix.multiply(cam.projection_matrix_inverse).e
  let mut identity = true
  for i in 0..<16 {
    let expect = if i == 0 || i == 5 || i == 10 || i == 15 { 1.0 } else { 0.0 }
    if !cam_close(prod[i], expect) {
      identity = false
    }
  }
  debug_inspect(identity, content="true")
}

///|
test "PerspectiveCamera set_view_offset/clear_view_offset:投影与 three.cjs 一致" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 0.1, 100.0)
  // 3×2 拼 1920×1080 屏,取 B 屏(x=1920,y=0)
  cam.set_view_offset(1920.0 * 3.0, 1080.0 * 2.0, 1920.0, 0.0, 1920.0, 1080.0)
  // three.cjs 实跑:aspect 改写 5760/2160
  debug_inspect(
    cam_close(cam.aspect, 5760.0 / 2160.0),
    content="true",
  )
  let e = cam.projection_matrix.e
  // three.cjs 实跑(WebGPU 域):e[0]=2.412570286、e[5]=4.289013841、
  // e[8]=0(x 偏移平移左上角、子屏宽=整宽的 1/3 → x 视锥不偏斜)、
  // e[9]=1.0(y 子屏取上半:top 不动半高下收,(top+bottom)/(top-bottom)=1)
  debug_inspect(cam_close(e[0], 2.412570286), content="true")
  debug_inspect(cam_close(e[5], 4.289013841), content="true")
  debug_inspect(cam_close(e[8], 0.0), content="true")
  debug_inspect(cam_close(e[9], 1.0), content="true")
  debug_inspect(cam_close(e[10], -1.001001001), content="true")
  // view 结构六字段
  let view = cam.view.unwrap()
  debug_inspect(view.enabled, content="true")
  debug_inspect(view.full_width == 5760.0, content="true")
  debug_inspect(view.offset_x == 1920.0, content="true")
  debug_inspect(view.width == 1920.0, content="true")
  // clear:enabled=false、结构保留,投影按当前 aspect(不回滚)重建
  cam.clear_view_offset()
  debug_inspect(cam.view.unwrap().enabled, content="false")
  debug_inspect(
    cam_close(cam.projection_matrix.e[0], 0.8041900952),
    content="true",
  )
  debug_inspect(
    cam_close(cam.projection_matrix.e[5], 2.144506921),
    content="true",
  )
}

///|
test "OrthographicCamera zoom=0.5:半宽翻倍,投影与 three.cjs 一致" {
  let cam = @core.OrthographicCamera::new(-2.0, 2.0, 2.0, -2.0, 0.1, 100.0)
  cam.zoom = 0.5
  cam.update_projection_matrix()
  let e = cam.projection_matrix.e
  // three.cjs 实跑:[0.25,0,0,0, 0,0.25,0,0, 0,0,-0.01001001001,0,
  // 0,0,-0.001001001001,1] —— zoom=0.5 → 半宽 2→4,e[0]=2/(2·4)=0.25
  debug_inspect(cam_close(e[0], 0.25), content="true")
  debug_inspect(cam_close(e[5], 0.25), content="true")
  debug_inspect(cam_close(e[10], -0.01001001001), content="true")
  debug_inspect(cam_close(e[14], -0.001001001001), content="true")
  debug_inspect(e[15] == 1.0, content="true")
  // 逆矩阵乘积单位阵
  let prod = cam.projection_matrix.multiply(cam.projection_matrix_inverse).e
  debug_inspect(
    cam_close(prod[0], 1.0) && cam_close(prod[5], 1.0) && cam_close(prod[15], 1.0),
    content="true",
  )
  debug_inspect(
    cam_close(prod[1], 0.0) && cam_close(prod[12], 0.0),
    content="true",
  )
}

///|
test "OrthographicCamera set_view_offset/clear_view_offset:投影与 three.cjs 一致" {
  let cam = @core.OrthographicCamera::new(-2.0, 2.0, 2.0, -2.0, 0.1, 100.0)
  cam.zoom = 0.5
  cam.update_projection_matrix()
  // three.cjs 实跑 setViewOffset(400,200,100,50,200,100) →
  // l=-2,r=2,t=2,b=-2(scaleW=4/400/0.5=0.02:左平移100·0.02-4=-2、宽200·0.02)
  cam.set_view_offset(400.0, 200.0, 100.0, 50.0, 200.0, 100.0)
  let e = cam.projection_matrix.e
  debug_inspect(cam_close(e[0], 0.5), content="true")
  debug_inspect(cam_close(e[5], 0.5), content="true")
  debug_inspect(cam_close(e[12], 0.0), content="true")
  debug_inspect(cam_close(e[13], 0.0), content="true")
  // 非对称取 B 屏再验 e[12] 偏心:x=100、full=400、宽=400 → 左=-4+0.02·100·2
  let cam2 = @core.OrthographicCamera::new(-2.0, 2.0, 2.0, -2.0, 0.1, 100.0)
  cam2.set_view_offset(400.0, 200.0, 100.0, 0.0, 400.0, 200.0)
  // scaleW=(4)/400=0.01;l=-2+1=-1;r=-1+4=3 → e[12]=(l+r)/(l-r)·(-1)... 按
  // make_orthographic:e[12]=(l+r)·w,w=1/(l-r)=-0.25 → (2)·(-0.25)=-0.5
  debug_inspect(cam_close(cam2.projection_matrix.e[12], -0.5), content="true")
  cam.clear_view_offset()
  debug_inspect(cam.view.unwrap().enabled, content="false")
  debug_inspect(cam_close(cam.projection_matrix.e[0], 0.25), content="true")
}

///|
test "相机 get_world_direction:-Z 世界向(three.cjs 对拍;Object3D 为 +Z 互证)" {
  // three.cjs 实跑:cam (0,0,5) lookAt (1,0,0) → (0.1961161351,0,-0.9805806757)
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 100.0)
  cam.look_at(@math3d.Vector3::new(0.0, 0.0, 5.0), @math3d.Vector3::unit_x())
  let d = cam.get_world_direction()
  debug_inspect(cam_close(d.x, 0.1961161351), content="true")
  debug_inspect(cam_close(d.y, 0.0), content="true")
  debug_inspect(cam_close(d.z, -0.9805806757), content="true")
  // 与 Object3D 的 +Z 口径互证:取负相等
  let z_plus = cam.obj.get_world_direction()
  debug_inspect(
    cam_close(d.x, -z_plus.x) && cam_close(d.y, -z_plus.y) && cam_close(d.z, -z_plus.z),
    content="true",
  )
  // 正交相机同口径:默认朝向 -Z
  let oc = @core.OrthographicCamera::new(-1.0, 1.0, 1.0, -1.0, 0.1, 100.0)
  let od = oc.get_world_direction()
  debug_inspect(
    cam_close(od.x, 0.0) && cam_close(od.y, 0.0) && cam_close(od.z, -1.0),
    content="true",
  )
}

///|
test "ArrayCamera:主相机 + 子相机数组 + clear_view_offset 遍历" {
  let sub1 = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 100.0)
  let sub2 = @core.PerspectiveCamera::new(75.0, 1.0, 0.1, 100.0)
  sub1.set_view_offset(2.0, 2.0, 0.0, 0.0, 1.0, 1.0)
  let ac = @core.ArrayCamera::new(cameras=[sub1, sub2])
  debug_inspect(ac.cameras.length(), content="2")
  debug_inspect(ac.base.fov == 50.0, content="true")
  debug_inspect(ac.cameras[1].fov == 75.0, content="true")
  // 主相机与子相机各自偏移
  ac.base.set_view_offset(2.0, 2.0, 1.0, 0.0, 1.0, 1.0)
  debug_inspect(ac.base.view.unwrap().enabled, content="true")
  debug_inspect(ac.cameras[0].view.unwrap().enabled, content="true")
  // 遍历清除:主相机与全部子相机都 disabled
  ac.clear_view_offset()
  debug_inspect(ac.base.view.unwrap().enabled, content="false")
  debug_inspect(ac.cameras[0].view.unwrap().enabled, content="false")
  debug_inspect(
    ac.cameras[1].view is None,
    content="true",
  )
  // 空子数组构造(r186 默认 [])
  let empty = @core.ArrayCamera::new()
  debug_inspect(empty.cameras.length(), content="0")
  empty.clear_view_offset()
}
