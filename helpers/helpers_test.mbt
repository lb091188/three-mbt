// helpers 包黑盒测试:与 three.js r186 参照实现同参数对拍(数值基准取自
// threejs-ref build/three.cjs 0.186.0 实跑输出 + 投影/包盒公式手算双重基准,
// 非自洽断言)。十六进制颜色参照值经 sRGB→线性(ColorManagement 默认开)。

///| 浮点近似相等(1e-9)
fn hclose(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000000001
}

///| 浮点近似相等(1e-6,与 three.js float32 参照输出对拍)
fn hclose32(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000001
}

///| 浮点近似相等(1e-3,含 three.js lookAt 上向量平行微扰 0.0001 的路径)
fn hclose_loose(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.001
}

///|
test "AxesHelper:6 顶点三线段,端点/顶点色 r186 字面值直写" {
  let o = @helpers.AxesHelper::new(size=2.0)
  let m = o.mesh.unwrap()
  debug_inspect(m.geometry.vertex_count(), content="6")
  debug_inspect(m.geometry.index_count(), content="0")
  debug_inspect(m.topology, content="2")
  debug_inspect(m.material.is_line_basic(), content="true")
  debug_inspect(m.material.vertex_colors, content="true")
  // x 轴:(0,0,0)→(size,0,0)
  debug_inspect(
    hclose(m.geometry.positions[3], 2.0) &&
    hclose(m.geometry.positions[4], 0.0) &&
    hclose(m.geometry.positions[5], 0.0),
    content="true",
  )
  // 首顶点色 = (1,0,0)、x 轴远端 = (1,0.6,0)(r186 字面浮点,不经线性转换)
  debug_inspect(
    hclose(m.geometry.colors[0], 1.0) &&
    hclose(m.geometry.colors[1], 0.0) &&
    hclose(m.geometry.colors[2], 0.0),
    content="true",
  )
  debug_inspect(
    hclose(m.geometry.colors[3], 1.0) &&
    hclose(m.geometry.colors[4], 0.6) &&
    hclose(m.geometry.colors[5], 0.0),
    content="true",
  )
  // z 轴远端色 = (0,0.6,1)
  debug_inspect(
    hclose(m.geometry.colors[15], 0.0) &&
    hclose(m.geometry.colors[16], 0.6) &&
    hclose(m.geometry.colors[17], 1.0),
    content="true",
  )
}

///|
test "AxesHelper::set_colors:三轴两端点逐组覆写" {
  let o = @helpers.AxesHelper::new()
  ignore(
    @helpers.AxesHelper::set_colors(
      o,
      @math3d.Color::new(1.0, 0.0, 0.0),
      @math3d.Color::new(0.0, 1.0, 0.0),
      @math3d.Color::new(0.0, 0.0, 1.0),
    ),
  )
  let cs = o.mesh.unwrap().geometry.colors
  debug_inspect(
    hclose(cs[0], 1.0) && hclose(cs[1], 0.0) && hclose(cs[2], 0.0),
    content="true",
  )
  // y 轴两端点(顶点 2/3)= 绿
  debug_inspect(
    hclose(cs[6], 0.0) && hclose(cs[7], 1.0) && hclose(cs[8], 0.0),
    content="true",
  )
  debug_inspect(
    hclose(cs[9], 0.0) && hclose(cs[10], 1.0) && hclose(cs[11], 0.0),
    content="true",
  )
  // z 轴远端(顶点 5)= 蓝
  debug_inspect(
    hclose(cs[15], 0.0) && hclose(cs[16], 0.0) && hclose(cs[17], 1.0),
    content="true",
  )
}

///|
test "GridHelper 默认参:44 顶点、首线端点、中心线/普通线色(0x444444/0x888888 线性)" {
  let o = @helpers.GridHelper::new()
  let m = o.mesh.unwrap()
  debug_inspect(m.geometry.vertex_count(), content="44")
  // 首线:i=0,k=-5 → (-5,0,-5)→(5,0,-5)
  debug_inspect(
    hclose(m.geometry.positions[0], -5.0) &&
    hclose(m.geometry.positions[1], 0.0) &&
    hclose(m.geometry.positions[2], -5.0) &&
    hclose(m.geometry.positions[3], 5.0) &&
    hclose(m.geometry.positions[5], -5.0),
    content="true",
  )
  // 普通行(i=0):0x888888 → linear = 0.2462013214826584(three.cjs 对拍)
  debug_inspect(
    hclose32(m.geometry.colors[0], 0.2462013214826584),
    content="true",
  )
  // 中心行(i=5,顶点 20..23):0x444444 → linear = 0.05780543014407158
  debug_inspect(
    hclose32(m.geometry.colors[60], 0.05780543014407158) &&
    hclose32(m.geometry.colors[63], 0.05780543014407158),
    content="true",
  )
  debug_inspect(m.material.vertex_colors, content="true")
}

///|
test "GridHelper 自定义 divisions=4:20 顶点,显式颜色直写无线性转换" {
  let o = @helpers.GridHelper::new(
    size=8.0,
    divisions=4,
    color1=@math3d.Color::new(0.1, 0.2, 0.3),
    color2=@math3d.Color::new(0.4, 0.5, 0.6),
  )
  let m = o.mesh.unwrap()
  debug_inspect(m.geometry.vertex_count(), content="20")
  // i=0 行(顶点 0..3)用 color2,i=2 行(顶点 8..11)用 color1(center=2)
  debug_inspect(hclose(m.geometry.colors[0], 0.4), content="true")
  debug_inspect(
    hclose(m.geometry.colors[24], 0.1) &&
    hclose(m.geometry.colors[25], 0.2) &&
    hclose(m.geometry.colors[26], 0.3),
    content="true",
  )
  // 首线:(-4,0,-4)→(4,0,-4)
  debug_inspect(
    hclose(m.geometry.positions[0], -4.0) &&
    hclose(m.geometry.positions[3], 4.0),
    content="true",
  )
}

///|
test "PolarGridHelper 默认参:1056 顶点,首扇区线与首环首点、奇偶配色" {
  let o = @helpers.PolarGridHelper::new()
  let m = o.mesh.unwrap()
  // sectors 16×2 + rings 8×64×2 = 1056
  debug_inspect(m.geometry.vertex_count(), content="1056")
  // 首扇区线:(0,0,0)→(sin0·10, 0, cos0·10) = (0,0,10)
  debug_inspect(
    hclose(m.geometry.positions[0], 0.0) &&
    hclose(m.geometry.positions[2], 0.0) &&
    hclose(m.geometry.positions[3], 0.0) &&
    hclose(m.geometry.positions[4], 0.0) &&
    hclose(m.geometry.positions[5], 10.0),
    content="true",
  )
  // 扇区 0(偶)→ color2=0x888888;扇区 1(奇)→ color1=0x444444
  debug_inspect(
    hclose32(m.geometry.colors[0], 0.2462013214826584),
    content="true",
  )
  debug_inspect(
    hclose32(m.geometry.colors[6], 0.05780543014407158),
    content="true",
  )
  // 首环(i=0,r=10)首点 = (0,0,10),起始顶点 32
  debug_inspect(
    hclose(m.geometry.positions[32 * 3], 0.0) &&
    hclose(m.geometry.positions[32 * 3 + 2], 10.0),
    content="true",
  )
}

///|
test "ArrowHelper 构造:锥几何 23 顶点/30 索引下移 0.5,默认杆/锥定位" {
  let a = @helpers.ArrowHelper::new()
  let line_m = a.line.mesh.unwrap()
  let cone_m = a.cone.mesh.unwrap()
  debug_inspect(line_m.geometry.vertex_count(), content="2")
  debug_inspect(cone_m.geometry.vertex_count(), content="23")
  debug_inspect(cone_m.geometry.index_count(), content="30")
  debug_inspect(cone_m.topology, content="0")
  // 锥体下移后占 y∈[-1,0]:torso 顶行 y=+0.5-0.5=0、底行 y=-0.5-0.5=-1
  let top_y = cone_m.geometry.positions[1]
  debug_inspect(hclose(top_y, 0.0), content="true")
  let has_bottom = {
    let mut found = false
    for i in 0..<cone_m.geometry.vertex_count() {
      if hclose(cone_m.geometry.positions[i * 3 + 1], -1.0) {
        found = true
      }
    }
    found
  }
  debug_inspect(has_bottom, content="true")
  // 默认:length=1 → 杆 scale.y = 1-0.2 = 0.8;锥 scale=(0.04,0.2,0.04)、pos.y=1
  debug_inspect(hclose(a.line.scale.y, 0.8), content="true")
  debug_inspect(
    hclose(a.cone.scale.x, 0.04) &&
    hclose(a.cone.scale.y, 0.2) &&
    hclose(a.cone.scale.z, 0.04),
    content="true",
  )
  debug_inspect(hclose(a.cone.position.y, 1.0), content="true")
  // 默认 dir=(0,0,1):axis=(1,0,0)、acos(0)=π/2 → 绕 X 转 90°(+Y 对到 +Z)
  debug_inspect(
    hclose(a.obj.rotation.x, 0.7071067811865476) &&
    hclose(a.obj.rotation.y, 0.0) &&
    hclose(a.obj.rotation.z, 0.0) &&
    hclose(a.obj.rotation.w, 0.7071067811865476),
    content="true",
  )
}

///|
test "ArrowHelper set_length:自定义头部与杆伸缩(#17458 下限 0.0001)" {
  let a = @helpers.ArrowHelper::new()
  a.set_length(2.0)
  debug_inspect(hclose(a.line.scale.y, 1.6), content="true")
  debug_inspect(hclose(a.cone.position.y, 2.0), content="true")
  debug_inspect(
    hclose(a.cone.scale.x, 0.08) &&
    hclose(a.cone.scale.y, 0.4),
    content="true",
  )
  a.set_length(3.0, head_length=0.5, head_width=0.1)
  debug_inspect(hclose(a.line.scale.y, 2.5), content="true")
  debug_inspect(
    hclose(a.cone.scale.x, 0.1) &&
    hclose(a.cone.scale.y, 0.5),
    content="true",
  )
  // 头长≥总长:杆缩到下限 0.0001
  a.set_length(1.0, head_length=1.0)
  debug_inspect(hclose(a.line.scale.y, 0.0001), content="true")
}

///|
test "ArrowHelper set_direction 三分支与锥尖世界位置 = origin+dir·length" {
  let a = @helpers.ArrowHelper::new(
    dir=@math3d.Vector3::unit_z(),
    origin=@math3d.Vector3::new(1.0, 2.0, 3.0),
    length=2.0,
  )
  // dir=(0,0,1):axis=(1,0,0)、acos(0)=π/2 → 绕 X 转 90°(+Y 对到 +Z)
  let r = a.obj.rotation
  debug_inspect(
    hclose(r.x, 0.7071067811865476) &&
    hclose(r.y, 0.0) &&
    hclose(r.z, 0.0) &&
    hclose(r.w, 0.7071067811865476),
    content="true",
  )
  // 锥尖世界位置 = origin + dir·length = (1,2,5)
  a.obj.update_matrix_world(false)
  let tip = a.cone.matrix_world.apply_point(@math3d.Vector3::zero())
  debug_inspect(
    hclose(tip.x, 1.0) && hclose(tip.y, 2.0) && hclose(tip.z, 5.0),
    content="true",
  )
  // dir.y>0.99999 → 单位四元数;dir.y<-0.99999 → (1,0,0,0) 绕 X 翻转
  a.set_direction(@math3d.Vector3::unit_y())
  debug_inspect(a.obj.rotation.w, content="1")
  a.set_direction(@math3d.Vector3::new(0.0, -1.0, 0.0))
  debug_inspect(a.obj.rotation.x, content="1")
  debug_inspect(a.obj.rotation.w, content="0")
  // dir=(1,0,0) 后几何随旋转变化:锥尖世界位置 → origin+(2,0,0)
  a.set_direction(@math3d.Vector3::unit_x())
  a.obj.update_matrix_world(false)
  let tip2 = a.cone.matrix_world.apply_point(@math3d.Vector3::zero())
  debug_inspect(
    hclose(tip2.x, 3.0) && hclose(tip2.y, 2.0) && hclose(tip2.z, 3.0),
    content="true",
  )
}

///|
test "ArrowHelper set_color:杆与锥两材质同色" {
  let a = @helpers.ArrowHelper::new()
  a.set_color(@math3d.Color::red())
  debug_inspect(
    a.line.mesh.unwrap().material.color.equals(@math3d.Color::red()),
    content="true",
  )
  debug_inspect(
    a.cone.mesh.unwrap().material.color.equals(@math3d.Color::red()),
    content="true",
  )
  // 默认色 0xffff00 → 线性 (1,1,0)
  let b = @helpers.ArrowHelper::new()
  debug_inspect(
    hclose(b.cone.mesh.unwrap().material.color.r, 1.0) &&
    hclose(b.cone.mesh.unwrap().material.color.g, 1.0) &&
    hclose(b.cone.mesh.unwrap().material.color.b, 0.0),
    content="true",
  )
}

///|
test "BoxHelper:球 r=2 的世界盒 8 角点与 24 索引(three.cjs 对拍)" {
  let sphere = @core.Mesh::new(
    @geometries.sphere(2.0, 8, 8, 0.0, 6.283185307179586, 0.0, 3.141592653589793),
    @core.Material::basic(@math3d.Color::white()),
  )
  let b = @helpers.BoxHelper::new(sphere)
  let g = b.obj.mesh.unwrap().geometry
  debug_inspect(g.vertex_count(), content="8")
  debug_inspect(g.index_count(), content="24")
  // 角 0 = (max,max,max) = (2,2,2);角 6 = (min,min,min)
  debug_inspect(
    hclose(g.positions[0], 2.0) &&
    hclose(g.positions[1], 2.0) &&
    hclose(g.positions[2], 2.0),
    content="true",
  )
  debug_inspect(
    hclose(g.positions[18], -2.0) &&
    hclose(g.positions[19], -2.0) &&
    hclose(g.positions[20], -2.0),
    content="true",
  )
  // 索引序列 r186 逐项锁
  let expect : Array[UInt] = [
    0U, 1U, 1U, 2U, 2U, 3U, 3U, 0U, 4U, 5U, 5U, 6U, 6U, 7U, 7U, 4U, 0U, 4U,
    1U, 5U, 2U, 6U, 3U, 7U,
  ]
  let same = {
    let mut ok = g.indices.length() == expect.length()
    for i in 0..<expect.length() {
      if g.indices[i] != expect[i] {
        ok = false
      }
    }
    ok
  }
  debug_inspect(same, content="true")
  // 默认色 0xffff00 → (1,1,0);线段对拓扑
  debug_inspect(b.obj.mesh.unwrap().topology, content="2")
}

///|
test "BoxHelper update/set_from_object:平移后重算、换对象、子树包含" {
  let sphere = @core.Mesh::new(
    @geometries.sphere(1.0, 8, 8, 0.0, 6.283185307179586, 0.0, 3.141592653589793),
    @core.Material::basic(@math3d.Color::white()),
  )
  let b = @helpers.BoxHelper::new(sphere)
  sphere.position = @math3d.Vector3::new(5.0, 0.0, 0.0)
  b.update()
  let g = b.obj.mesh.unwrap().geometry
  debug_inspect(
    hclose(g.positions[0], 6.0) && hclose(g.positions[18], 4.0),
    content="true",
  )
  // 子树:父组节点带 mesh 子节点也计入
  let group = @core.Object3D::new()
  let child = @core.Mesh::new(
    @core.BufferGeometry::from_positions([1.0, 1.0, 1.0, -1.0, -1.0, -1.0]),
    @core.Material::basic(@math3d.Color::white()),
  )
  group.add(child)
  ignore(b.set_from_object(group))
  let g2 = b.obj.mesh.unwrap().geometry
  debug_inspect(
    hclose(g2.positions[0], 1.0) &&
    hclose(g2.positions[1], 1.0) &&
    hclose(g2.positions[2], 1.0),
    content="true",
  )
}

///|
test "Box3Helper:单位立方体几何与按盒摆位、空盒不动" {
  let box = @math3d.Box3::set_from_center_and_size(
    @math3d.Vector3::new(1.0, 2.0, 3.0),
    @math3d.Vector3::new(2.0, 4.0, 6.0),
  )
  let h = @helpers.Box3Helper::new(box)
  let g = h.obj.mesh.unwrap().geometry
  debug_inspect(g.vertex_count(), content="8")
  debug_inspect(g.index_count(), content="24")
  debug_inspect(
    hclose(g.positions[0], 1.0) &&
    hclose(g.positions[1], 1.0) &&
    hclose(g.positions[2], 1.0) &&
    hclose(g.positions[3], -1.0),
    content="true",
  )
  // position=center、scale=size/2
  debug_inspect(
    hclose(h.obj.position.x, 1.0) &&
    hclose(h.obj.position.y, 2.0) &&
    hclose(h.obj.position.z, 3.0),
    content="true",
  )
  debug_inspect(
    hclose(h.obj.scale.x, 1.0) &&
    hclose(h.obj.scale.y, 2.0) &&
    hclose(h.obj.scale.z, 3.0),
    content="true",
  )
  // 空盒:update 提前返回,位置不动
  h.box = @math3d.Box3::empty()
  h.update()
  debug_inspect(hclose(h.obj.position.x, 1.0), content="true")
}

///|
test "PlaneHelper:8+6 顶点几何、面片材质半透明、update 摆到平面上" {
  let plane = @math3d.Plane::set_components(0.0, 1.0, 0.0, -2.0) // y=2
  let h = @helpers.PlaneHelper::new(plane, size=2.0)
  let line_m = h.obj.mesh.unwrap()
  debug_inspect(line_m.geometry.vertex_count(), content="8")
  debug_inspect(line_m.topology, content="1")
  debug_inspect(
    hclose(line_m.geometry.positions[0], 1.0) &&
    hclose(line_m.geometry.positions[1], -1.0) &&
    hclose(line_m.geometry.positions[2], 0.0),
    content="true",
  )
  let mesh = h.obj.children[0].mesh.unwrap()
  debug_inspect(mesh.geometry.vertex_count(), content="6")
  debug_inspect(hclose(mesh.material.opacity, 0.2), content="true")
  debug_inspect(mesh.material.transparent, content="true")
  debug_inspect(mesh.material.depth_write, content="false")
  // update:+Z 对准法线 (0,1,0)(绕 X 转 -90°,lookAt 上向量平行微扰容差),
  // 沿自身 Z 平移 -constant=2 → 位置 ≈ (0,2,0);scale=(0.5·size,0.5·size,1)
  debug_inspect(
    hclose(h.obj.position.x, 0.0) &&
    hclose_loose(h.obj.position.y, 2.0) &&
    hclose_loose(h.obj.position.z, 0.0),
    content="true",
  )
  debug_inspect(
    hclose_loose(h.obj.rotation.x, -0.7071067811865476) &&
    hclose(h.obj.rotation.y, 0.0) &&
    hclose(h.obj.rotation.z, 0.0) &&
    hclose_loose(h.obj.rotation.w, 0.7071067811865476),
    content="true",
  )
  debug_inspect(
    hclose(h.obj.scale.x, 1.0) &&
    hclose(h.obj.scale.y, 1.0) &&
    hclose(h.obj.scale.z, 1.0),
    content="true",
  )
}

///|
test "CameraHelper 构造:50 顶点、point_map 命名点索引序、五段配色" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 1.0, 100.0)
  let h = @helpers.CameraHelper::new(cam)
  let g = h.obj.mesh.unwrap().geometry
  debug_inspect(g.vertex_count(), content="50")
  debug_inspect(g.colors.length(), content="150")
  // point_map:22 个命名点;n1 出现 4 次(角+侧边+锥线)
  debug_inspect(h.point_map.length(), content="22")
  let n1 = h.point_map.get("n1").unwrap()
  debug_inspect(n1.length(), content="4")
  let same_n1 = {
    let expect = [0, 7, 16, 25]
    let mut ok = true
    for i in 0..<4 {
      if n1[i] != expect[i] {
        ok = false
      }
    }
    ok
  }
  debug_inspect(same_n1, content="true")
  // p 顶点:p→n1/n2/n3/n4 四线 + p→c
  debug_inspect(h.point_map.get("p").unwrap().length(), content="5")
  // 颜色分段(0xffaa00/0xff0000/0x00aaff/0xffffff/0x333333 线性值)
  debug_inspect(
    hclose(g.colors[0], 1.0) &&
    hclose(g.colors[1], 0.4019777798219466) &&
    hclose(g.colors[2], 0.0),
    content="true",
  )
  debug_inspect(
    hclose(g.colors[24 * 3], 1.0) &&
    hclose(g.colors[24 * 3 + 1], 0.0) &&
    hclose(g.colors[24 * 3 + 2], 0.0),
    content="true",
  )
  debug_inspect(
    hclose(g.colors[32 * 3], 0.0) &&
    hclose(g.colors[32 * 3 + 1], 0.4019777798219466) &&
    hclose(g.colors[32 * 3 + 2], 1.0),
    content="true",
  )
  debug_inspect(
    hclose(g.colors[38 * 3], 1.0) &&
    hclose(g.colors[38 * 3 + 1], 1.0) &&
    hclose(g.colors[38 * 3 + 2], 1.0),
    content="true",
  )
  debug_inspect(
    hclose(g.colors[40 * 3], 0.03310476616024971) &&
    hclose(g.colors[40 * 3 + 1], 0.03310476616024971),
    content="true",
  )
}

///|
test "CameraHelper 视锥解算:near/far 角点 = ±aspect·near·tan(fov/2)(three.cjs 对拍)" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 1.0, 100.0)
  let h = @helpers.CameraHelper::new(cam)
  let g = h.obj.mesh.unwrap().geometry
  fn pt(map : Map[String, Array[Int]], ps : Array[Double], id : String) -> @math3d.Vector3 {
    let i = map.get(id).unwrap()[0]
    @math3d.Vector3::new(ps[i * 3], ps[i * 3 + 1], ps[i * 3 + 2])
  }
  // tan(25°)=0.4663076581549986;n1 = (-1.5·t, -t, -1)
  let n1 = pt(h.point_map, g.positions, "n1")
  debug_inspect(
    hclose32(n1.x, -0.6994614872324979) &&
    hclose32(n1.y, -0.4663076581549986) &&
    hclose32(n1.z, -1.0),
    content="true",
  )
  let n4 = pt(h.point_map, g.positions, "n4")
  debug_inspect(
    hclose32(n4.x, 0.6994614872324979) &&
    hclose32(n4.y, 0.4663076581549986),
    content="true",
  )
  let f1 = pt(h.point_map, g.positions, "f1")
  debug_inspect(
    hclose32(f1.x, -69.94614872324979) &&
    hclose32(f1.y, -46.63076581549986) &&
    hclose32(f1.z, -100.0),
    content="true",
  )
  // 中心/目标:near/far 中轴点;up 三角顶点 u3 = (0, 2·t, -1)
  let c = pt(h.point_map, g.positions, "c")
  debug_inspect(hclose32(c.z, -1.0), content="true")
  let t = pt(h.point_map, g.positions, "t")
  debug_inspect(
    hclose32(t.x, 0.0) && hclose32(t.y, 0.0) && hclose32(t.z, -100.0),
    content="true",
  )
  let u3 = pt(h.point_map, g.positions, "u3")
  debug_inspect(
    hclose32(u3.x, 0.0) && hclose32(u3.y, 0.9326153163099972) && hclose32(u3.z, -1.0),
    content="true",
  )
  // cross:cn1 = (-1.5·t, 0, -1)、cf1 = (-150·t, 0, -100)
  let cn1 = pt(h.point_map, g.positions, "cn1")
  debug_inspect(
    hclose32(cn1.x, -0.6994614872324979) && hclose32(cn1.y, 0.0),
    content="true",
  )
  let cf1 = pt(h.point_map, g.positions, "cf1")
  debug_inspect(
    hclose32(cf1.x, -69.94614872324979) && hclose32(cf1.z, -100.0),
    content="true",
  )
}

///|
test "CameraHelper update 路径:fov 变化重解、根 TRS 跟随相机世界矩阵" {
  let cam = @core.PerspectiveCamera::new(50.0, 1.5, 1.0, 100.0)
  let h = @helpers.CameraHelper::new(cam)
  cam.obj.position = @math3d.Vector3::new(0.0, 0.0, 5.0)
  cam.fov = 70.0
  cam.update_projection_matrix()
  h.update()
  debug_inspect(
    hclose(h.obj.position.x, 0.0) &&
    hclose(h.obj.position.y, 0.0) &&
    hclose(h.obj.position.z, 5.0),
    content="true",
  )
  // fov 70°:tan(35°)=0.7002075382097097 → n1.x = -1.5·tan35·near
  let g = h.obj.mesh.unwrap().geometry
  let n1_i = h.point_map.get("n1").unwrap()[0]
  debug_inspect(
    hclose32(g.positions[n1_i * 3], -1.0503113073145647) &&
    hclose32(g.positions[n1_i * 3 + 1], -0.7002075382097097) &&
    hclose32(g.positions[n1_i * 3 + 2], -1.0),
    content="true",
  )
  // far 点随 fov 同比放大 → f4.x = +150·tan35
  let f4_i = h.point_map.get("f4").unwrap()[0]
  debug_inspect(
    hclose32(g.positions[f4_i * 3], 105.03113073145646),
    content="true",
  )
}

///|
test "DirectionalLightHelper:方形框/连线几何、update 摆位朝向与颜色" {
  let light = @lights.DirectionalLight::new()
  light.obj.position = @math3d.Vector3::new(0.0, 5.0, 0.0)
  let h = @helpers.DirectionalLightHelper::new(light)
  debug_inspect(h.light_plane.mesh.unwrap().geometry.vertex_count(), content="5")
  debug_inspect(
    h.target_line.mesh.unwrap().geometry.vertex_count(),
    content="2",
  )
  // 两子节点共享同一材质实例,fog=false
  debug_inspect(
    h.light_plane.mesh.unwrap().material.fog,
    content="false",
  )
  debug_inspect(
    h.target_line.mesh.unwrap().material.color.equals(
      h.light_plane.mesh.unwrap().material.color,
    ),
    content="true",
  )
  // 根 TRS = 光源世界矩阵;target 连线 scale.z = 光源到 target 距离 = 5
  debug_inspect(
    hclose(h.obj.position.y, 5.0),
    content="true",
  )
  debug_inspect(hclose(h.target_line.scale.z, 5.0), content="true")
  // 子节点 +Z 指向 target(0,0,0):绕 X 转 +90°(lookAt 微扰容差)
  let q = h.light_plane.rotation
  debug_inspect(
    hclose_loose(q.x, 0.7071067811865476) &&
    hclose_loose(q.y, 0.0) &&
    hclose_loose(q.z, 0.0) &&
    hclose_loose(q.w, 0.7071067811865476),
    content="true",
  )
  // 默认色跟随光源
  debug_inspect(
    h.light_plane.mesh.unwrap().material.color.equals(light.color),
    content="true",
  )
}

///|
test "DirectionalLightHelper 显式色:两子节点材质同置、不随光源色" {
  let light = @lights.DirectionalLight::new(
    color=@math3d.Color::from_hex("ff0000").unwrap(),
  )
  let h = @helpers.DirectionalLightHelper::new(
    light,
    size=2.0,
    color=@math3d.Color::blue(),
  )
  debug_inspect(
    h.light_plane.mesh.unwrap().material.color.equals(@math3d.Color::blue()),
    content="true",
  )
  // size=2:方形框首顶点 (-2,2,0)
  let ps = h.light_plane.mesh.unwrap().geometry.positions
  debug_inspect(
    hclose(ps[0], -2.0) && hclose(ps[1], 2.0) && hclose(ps[2], 0.0),
    content="true",
  )
}

///|
test "HemisphereLightHelper:八面体逐面边展开 48 顶点、sky/ground 双色分段" {
  let light = @lights.HemisphereLight::new(
    sky_color=@math3d.Color::from_hex("112233").unwrap(),
    ground_color=@math3d.Color::from_hex("445566").unwrap(),
  )
  let h = @helpers.HemisphereLightHelper::new(light, size=5.0)
  let m = h.mesh.mesh.unwrap()
  // 8 面 × 3 边 × 2 端点
  debug_inspect(m.geometry.vertex_count(), content="48")
  debug_inspect(m.material.vertex_colors, content="true")
  // 前 4 面(顶点 0..23)= sky 线性值、后 4 面(顶点 24..47)= ground
  debug_inspect(
    hclose32(m.geometry.colors[0], 0.005605391692370176) &&
    hclose32(m.geometry.colors[1], 0.01599629409611225) &&
    hclose32(m.geometry.colors[2], 0.03310476616024971),
    content="true",
  )
  debug_inspect(
    hclose32(m.geometry.colors[24 * 3], 0.05780543014407158) &&
    hclose32(m.geometry.colors[24 * 3 + 1], 0.09084171056747437) &&
    hclose32(m.geometry.colors[24 * 3 + 2], 0.13286831974983215),
    content="true",
  )
  // 根 TRS 跟随光源(默认 (0,1,0))
  debug_inspect(
    hclose(h.obj.position.x, 0.0) &&
    hclose(h.obj.position.y, 1.0) &&
    hclose(h.obj.position.z, 0.0),
    content="true",
  )
}

///|
test "HemisphereLightHelper 显式色:单色材质、不开顶点色" {
  let light = @lights.HemisphereLight::new()
  let h = @helpers.HemisphereLightHelper::new(
    light,
    size=1.0,
    color=@math3d.Color::green(),
  )
  let m = h.mesh.mesh.unwrap()
  debug_inspect(m.material.vertex_colors, content="false")
  debug_inspect(
    m.material.color.equals(@math3d.Color::green()),
    content="true",
  )
}

///|
test "PointLightHelper:球(4,2) 逐面边展开 24 顶点、TRS 跟随光源" {
  let light = @lights.PointLight::new(
    color=@math3d.Color::from_hex("ff8800").unwrap(),
  )
  light.obj.position = @math3d.Vector3::new(3.0, 4.0, 5.0)
  let h = @helpers.PointLightHelper::new(light, sphere_size=0.7)
  let m = h.obj.mesh.unwrap()
  // sphere(4,2):15 顶点 24 索引 8 三角 → 8×3×2 = 48
  debug_inspect(m.geometry.vertex_count(), content="48")
  debug_inspect(m.geometry.index_count(), content="0")
  debug_inspect(m.topology, content="2")
  debug_inspect(m.material.fog, content="false")
  // TRS 跟随光源世界矩阵
  debug_inspect(
    hclose(h.obj.position.x, 3.0) &&
    hclose(h.obj.position.y, 4.0) &&
    hclose(h.obj.position.z, 5.0),
    content="true",
  )
  // 材质色 = 光源色
  debug_inspect(
    m.material.color.equals(light.color),
    content="true",
  )
  // 显式色覆盖
  let h2 = @helpers.PointLightHelper::new(
    light,
    sphere_size=1.0,
    color=@math3d.Color::white(),
  )
  debug_inspect(
    h2.obj.mesh.unwrap().material.color.equals(@math3d.Color::white()),
    content="true",
  )
}

///|
test "SpotLightHelper:74 顶点锥线框、默认锥缩放(distance=0 兜底 1000)" {
  let light = @lights.SpotLight::new() // angle=π/3、distance=0
  let h = @helpers.SpotLightHelper::new(light)
  debug_inspect(h.cone.mesh.unwrap().geometry.vertex_count(), content="74")
  debug_inspect(h.cone.mesh.unwrap().material.fog, content="false")
  // coneWidth = 1000·tan(π/3) = 1732.0508075688767(three.cjs 对拍)
  debug_inspect(
    hclose(h.cone.scale.x, 1732.0508075688767) &&
    hclose(h.cone.scale.y, 1732.0508075688767) &&
    hclose(h.cone.scale.z, 1000.0),
    content="true",
  )
  // 默认光源 (0,1,0)→target(0,0,0):锥 +Z 指向 -Y(绕 X 转 +90°,微扰容差)
  let q = h.cone.rotation
  debug_inspect(
    hclose_loose(q.x, 0.7071067811865476) &&
    hclose_loose(q.w, 0.7071067811865476),
    content="true",
  )
}

///|
test "SpotLightHelper 自定义 distance/angle 与父感知局部摆位" {
  let light = @lights.SpotLight::new()
  light.obj.position = @math3d.Vector3::new(10.0, 1.0, 0.0)
  light.target.position = @math3d.Vector3::new(10.0, 0.0, 0.0)
  light.distance = 4.0
  light.angle = @math.PI / 6.0
  let h = @helpers.SpotLightHelper::new(light)
  // 父感知:未挂父 → 根 TRS = 光源世界矩阵
  debug_inspect(
    hclose(h.obj.position.x, 10.0) && hclose(h.obj.position.y, 1.0),
    content="true",
  )
  // 锥缩放 = (4·tan(π/6), ·, 4)
  debug_inspect(
    hclose(h.cone.scale.x, 2.309401076758503) &&
    hclose(h.cone.scale.z, 4.0),
    content="true",
  )
  // 挂到平移父节点 (10,0,0) 后:局部位置 = 父逆 × 光源世界 = (0,1,0)
  let parent = @core.Object3D::new()
  parent.position = @math3d.Vector3::new(10.0, 0.0, 0.0)
  parent.update_matrix_world(false)
  parent.add(h.obj)
  h.update()
  debug_inspect(
    hclose(h.obj.position.x, 0.0) &&
    hclose(h.obj.position.y, 1.0) &&
    hclose(h.obj.position.z, 0.0),
    content="true",
  )
  // 材质色跟随光源
  debug_inspect(
    h.cone.mesh.unwrap().material.color.equals(light.color),
    content="true",
  )
}
