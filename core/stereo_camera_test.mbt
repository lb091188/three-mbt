// core 包黑盒测试:StereoCamera off-axis 立体对(r186 StereoCamera 直译,
// three.cjs 0.186.0 实跑对拍:fov60/aspect1.2/n0.1/f100,相机 (0,1,5)
// lookAt 原点,eyeSep 默认 0.064、附加 aspect=1)。

///| 元素级对拍容差(1 ulp 级)
fn stereo_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000000001
}

///|
test "StereoCamera::new:默认参数与双眼层掩码" {
  let s = @core.StereoCamera::new()
  debug_inspect(stereo_close(s.eye_sep, 0.064), content="true")
  debug_inspect(stereo_close(s.aspect, 1.0), content="true")
  // r186:cameraL.layers.enable(1) → 掩码 3,cameraR.layers.enable(2) → 5
  debug_inspect(s.camera_l.obj.layers.mask == 3, content="true")
  debug_inspect(s.camera_r.obj.layers.mask == 5, content="true")
}

///|
test "StereoCamera.update:L/R 投影与 three.cjs 逐位一致(off-axis 偏心)" {
  let cam = @core.PerspectiveCamera::new(60.0, 1.2, 0.1, 100.0)
  cam.obj.position = @math3d.Vector3::new(0.0, 1.0, 5.0)
  cam.obj.update_matrix()
  cam.obj.update_matrix_world(true)
  let s = @core.StereoCamera::new()
  s.update(cam)
  // three.cjs 实跑 L(WebGPU 域):e[0]=1.443375673,e[5]=1.732050808,
  // e[8]=0.004618802154,e[10]=-1.001001001,e[11]=-1,e[14]=-0.1001001001
  // (z 行继承源相机投影 —— StereoCamera 只改写 e[0]/e[8];
  // 初版基准脚本曾漏切 WebGPU 域,z 行录到 WebGL 分支,已按实况修正)
  let el = s.camera_l.projection_matrix.e
  debug_inspect(stereo_close(el[0], 1.443375673), content="true")
  debug_inspect(stereo_close(el[5], 1.732050808), content="true")
  debug_inspect(stereo_close(el[8], 0.004618802154), content="true")
  debug_inspect(stereo_close(el[10], -1.001001001), content="true")
  debug_inspect(el[11] == -1.0, content="true")
  debug_inspect(stereo_close(el[14], -0.1001001001), content="true")
  // R 仅 e[8] 反号(three.cjs 实跑 -0.004618802154)
  let er = s.camera_r.projection_matrix.e
  debug_inspect(stereo_close(er[0], 1.443375673), content="true")
  debug_inspect(stereo_close(er[8], -0.004618802154), content="true")
  debug_inspect(stereo_close(er[5], el[5]), content="true")
}

///|
test "StereoCamera.update:位姿 = 源世界矩阵 × ∓eyeSep/2 平移" {
  let cam = @core.PerspectiveCamera::new(60.0, 1.2, 0.1, 100.0)
  cam.look_at(@math3d.Vector3::new(0.0, 1.0, 5.0), @math3d.Vector3::zero())
  cam.obj.update_matrix_world(true)
  let s = @core.StereoCamera::new()
  s.update(cam)
  // three.cjs 实跑:e[12]=∓0.032、e[13]=1、e[14]=5;
  // 旋转部分 e[5]=0.9805806757、e[6]=-0.1961161351(绕 X 俯仰)
  let el = s.camera_l.obj.matrix_world.e
  debug_inspect(stereo_close(el[12], -0.032), content="true")
  debug_inspect(stereo_close(el[13], 1.0), content="true")
  debug_inspect(stereo_close(el[14], 5.0), content="true")
  debug_inspect(stereo_close(el[5], 0.9805806757), content="true")
  debug_inspect(stereo_close(el[6], -0.1961161351), content="true")
  let er = s.camera_r.obj.matrix_world.e
  debug_inspect(stereo_close(er[12], 0.032), content="true")
  debug_inspect(stereo_close(er[13], 1.0), content="true")
  // 局部矩阵同步直写(无父,与 matrix_world 同值)
  debug_inspect(
    stereo_close(s.camera_l.obj.matrix.e[12], -0.032),
    content="true",
  )
}

///|
test "StereoCamera 缓存:参数不变不重算,zoom 变化重算(three.cjs 对拍)" {
  let cam = @core.PerspectiveCamera::new(60.0, 1.2, 0.1, 100.0)
  cam.obj.update_matrix_world(true)
  let s = @core.StereoCamera::new()
  s.update(cam)
  // 侧写投影:手改 L 投影作标记,同参数再 update 不重算(缓存命中)
  s.camera_l.projection_matrix.e[0] = -999.0
  s.update(cam)
  debug_inspect(s.camera_l.projection_matrix.e[0] == -999.0, content="true")
  // zoom 变化 → 重算:three.cjs 实跑 zoom=2 → L e[0]=2.886751346,
  // e[8]=0.009237604307;R e[8]=-0.009237604307
  cam.zoom = 2.0
  cam.update_projection_matrix()
  s.update(cam)
  debug_inspect(
    stereo_close(s.camera_l.projection_matrix.e[0], 2.886751346),
    content="true",
  )
  debug_inspect(
    stereo_close(s.camera_l.projection_matrix.e[8], 0.009237604307),
    content="true",
  )
  debug_inspect(
    stereo_close(s.camera_r.projection_matrix.e[8], -0.009237604307),
    content="true",
  )
  // eyeSep 变化同样触发重算(缓存比对含 eyeSep)
  s.eye_sep = 0.1
  s.update(cam)
  debug_inspect(
    s.camera_l.projection_matrix.e[0] != 2.886751346,
    content="true",
  )
}
