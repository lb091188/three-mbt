// lights 包黑盒测试:LightShadow 数据层(计划 §2.4 ①,r186 LightShadow +
// 三薄层直译;默认值按 three.cjs 0.186.0 实跑,update_matrices 视图/阴影
// 矩阵按 three.cjs WebGPU 域实跑对拍 —— 方向光 position(3,4,5) target 原点)。

///| 元素级对拍容差
fn shadow_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000000001
}

///|
test "LightShadow 三构造:默认值锁(three.cjs 实跑同值)" {
  let d = @lights.LightShadow::directional()
  // three.cjs new DirectionalLight().shadow 实跑:bias=0/normalBias=0/
  // radius=1/intensity=1/mapSize=(512,512)/autoUpdate=true/needsUpdate=false
  debug_inspect(d.kind, content="0")
  debug_inspect(d.bias == 0.0, content="true")
  debug_inspect(d.normal_bias == 0.0, content="true")
  debug_inspect(d.radius == 1.0, content="true")
  debug_inspect(d.intensity == 1.0, content="true")
  debug_inspect(d.map_size.x == 512.0 && d.map_size.y == 512.0, content="true")
  debug_inspect(d.auto_update, content="true")
  debug_inspect(d.needs_update, content="false")
  // 正交相机默认视锥 -5/5/5/-5/0.5/500(three.cjs 实跑)
  match d.camera {
    Ortho(c) => {
      debug_inspect(c.left == -5.0, content="true")
      debug_inspect(c.right == 5.0, content="true")
      debug_inspect(c.top == 5.0, content="true")
      debug_inspect(c.bottom == -5.0, content="true")
      debug_inspect(c.near == 0.5, content="true")
      debug_inspect(c.far == 500.0, content="true")
    }
    Persp(_) => debug_inspect("ortho expected", content="fail")
  }
  // 聚光:透视相机 fov50/aspect1/0.5/500 + focus=1/aspect=1
  let s = @lights.LightShadow::spot()
  debug_inspect(s.kind, content="1")
  match s.camera {
    Persp(c) => {
      debug_inspect(c.fov == 50.0, content="true")
      debug_inspect(c.aspect == 1.0, content="true")
      debug_inspect(c.near == 0.5, content="true")
      debug_inspect(c.far == 500.0, content="true")
    }
    Ortho(_) => debug_inspect("persp expected", content="fail")
  }
  debug_inspect(s.focus == 1.0, content="true")
  debug_inspect(s.aspect == 1.0, content="true")
  // 点光:透视相机 fov90(three.cjs 实跑)+ 六面相机最小形态
  let p = @lights.LightShadow::point()
  debug_inspect(p.kind, content="2")
  match p.camera {
    Persp(c) => {
      debug_inspect(c.fov == 90.0, content="true")
      debug_inspect(c.aspect == 1.0, content="true")
      debug_inspect(c.near == 0.5, content="true")
      debug_inspect(c.far == 500.0, content="true")
    }
    Ortho(_) => debug_inspect("persp expected", content="fail")
  }
  debug_inspect(p.cube_cameras.length(), content="6")
  debug_inspect(p.cube_cameras[0].fov == 90.0, content="true")
}

///|
test "DirectionalLight update_matrices:视图/阴影矩阵与 three.cjs 逐位一致" {
  // three.cjs 实跑(WebGPU 域):light(3,4,5) → target(0,0,0)
  let light = @lights.DirectionalLight::new()
  light.obj.position = @math3d.Vector3::new(3.0, 4.0, 5.0)
  light.obj.update_matrix()
  light.obj.update_matrix_world(true)
  light.target.update_matrix_world(true)
  let s = @lights.LightShadow::directional()
  s.update_matrices(light.obj, light.target)
  // 视图矩阵(阴影相机 matrixWorldInverse;three.cjs 实跑元素):
  //   [0.8574929257,-0.2910427500,0.4242640687,0, 0,0.8246211251,0.5656854249,0,
  //    -0.5144957554,-0.4850712501,0.7071067812,0, ~0,~0,-7.071067812,1]
  match s.camera {
    Ortho(c) => {
      let v = c.matrix_world_inverse.e
      debug_inspect(shadow_close(v[0], 0.8574929257), content="true")
      debug_inspect(shadow_close(v[1], -0.2910427500), content="true")
      debug_inspect(shadow_close(v[2], 0.4242640687), content="true")
      debug_inspect(shadow_close(v[5], 0.8246211251), content="true")
      debug_inspect(shadow_close(v[6], 0.5656854249), content="true")
      debug_inspect(shadow_close(v[8], -0.5144957554), content="true")
      debug_inspect(shadow_close(v[9], -0.4850712501), content="true")
      debug_inspect(shadow_close(v[10], 0.7071067812), content="true")
      debug_inspect(shadow_close(v[14], -7.071067812), content="true")
      debug_inspect(v[15] == 1.0, content="true")
      // 相机就位 = 光源世界位置(three.cjs 实跑 camera.position = (3,4,5))
      debug_inspect(c.obj.position.x == 3.0, content="true")
      debug_inspect(c.obj.position.y == 4.0, content="true")
      debug_inspect(c.obj.position.z == 5.0, content="true")
    }
    Persp(_) => debug_inspect("ortho expected", content="fail")
  }
  // 阴影矩阵 = 0.5 缩放 uv 偏置(z 行恒等,WebGPU 分支)× proj×view;
  // three.cjs 实跑:e[0]=0.08574929257、e[5]=0.08246211251、
  // e[10]=-0.001415629192、e[12]=0.5、e[13]=0.5、e[14]=0.01315529091
  let m = s.matrix.e
  debug_inspect(shadow_close(m[0], 0.0857492926), content="true")
  debug_inspect(shadow_close(m[1], -0.0291042750), content="true")
  debug_inspect(shadow_close(m[5], 0.0824621125), content="true")
  debug_inspect(shadow_close(m[10], -0.0014156292), content="true")
  debug_inspect(shadow_close(m[12], 0.5), content="true")
  debug_inspect(shadow_close(m[13], 0.5), content="true")
  debug_inspect(shadow_close(m[14], 0.0131552909), content="true")
  debug_inspect(m[15] == 1.0, content="true")
}

///|
test "SpotLightShadow update_matrices:fov=光锥角×2(three.cjs 对拍)" {
  // three.cjs 实跑:angle 默认 π/3、focus=1 → fov=RAD2DEG·2·π/3=120;
  // distance=0 → far 保持相机 500;投影 e[0]=e[5]=0.5773502692(WebGPU 域)
  let light = @lights.SpotLight::new()
  light.obj.position = @math3d.Vector3::new(0.0, 5.0, 0.0)
  light.obj.update_matrix()
  light.obj.update_matrix_world(true)
  light.target.update_matrix_world(true)
  let s = @lights.LightShadow::spot()
  s.update_matrices_for_spot(light)
  match s.camera {
    Persp(c) => {
      debug_inspect(shadow_close(c.fov, 120.0), content="true")
      debug_inspect(c.aspect == 1.0, content="true")
      debug_inspect(c.far == 500.0, content="true")
      debug_inspect(
        shadow_close(c.projection_matrix.e[0], 0.5773502692),
        content="true",
      )
      debug_inspect(
        shadow_close(c.projection_matrix.e[5], 0.5773502692),
        content="true",
      )
      // distance>0 时 far 切到 light.distance(r186 `||` 语义:0 取相机 far)
      light.distance = 50.0
      s.update_matrices_for_spot(light)
      debug_inspect(c.far == 50.0, content="true")
      // focus<1 收窄:fov=120×0.5=60
      s.focus = 0.5
      s.update_matrices_for_spot(light)
      debug_inspect(shadow_close(c.fov, 60.0), content="true")
    }
    Ortho(_) => debug_inspect("persp expected", content="fail")
  }
}

///|
test "LightShadow 参数面可写(bias/normal_bias/radius/map_size)" {
  let s = @lights.LightShadow::directional()
  s.bias = 0.0001
  s.normal_bias = 0.02
  s.radius = 4.0
  s.map_size = @math3d.Vector2::new(1024.0, 1024.0)
  s.needs_update = true
  debug_inspect(shadow_close(s.bias, 0.0001), content="true")
  debug_inspect(shadow_close(s.normal_bias, 0.02), content="true")
  debug_inspect(shadow_close(s.radius, 4.0), content="true")
  debug_inspect(s.map_size.x == 1024.0, content="true")
  debug_inspect(s.needs_update, content="true")
}
