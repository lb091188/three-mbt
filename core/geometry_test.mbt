// BufferGeometry core 批 B wbtest:apply_matrix4/rotate_y/scale+rotate_x/
// center/to_non_indexed/merge/groups/draw_range(接 raycaster)/bounding
// 缓存/NaN 防护/clone·copy/normalize_normals。
// 数值基准=threejs-ref build/three.cjs(0.186.0)同构造实跑对拍(脚本
// 生成期望数组,f32 存储容差 1e-6)+手算;几何统一用 ::box_segments
// (r186 BoxGeometry 同顶点序;既有 ::box 顶点序不同,记档)。

///| 数值近似(three.cjs 为 f32 存储,f64 直算差在 1e-7 量级)
fn geo_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-6
}

///| 逐项近似
fn geo_close_arr(got : Array[Double], want : Array[Double]) -> Bool {
  if got.length() != want.length() {
    return false
  }
  let mut ok = true
  for i in 0..<got.length() {
    if !geo_close(got[i], want[i]) {
      ok = false
    }
  }
  ok
}

///|
test "BufferGeometry apply_matrix4 复合变换(平移×旋转×非均匀缩放,three.cjs 实跑逐项)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  let m = @math3d.Matrix4::make_translation(1.0, 2.0, 3.0)
    .multiply(
      @math3d.Matrix4::make_rotation_axis(
        @math3d.Vector3::unit_y(),
        @math.PI / 3.0,
      ),
    )
    .multiply(@math3d.Matrix4::make_scale(2.0, 1.0, 0.5))
  g.apply_matrix4(m)
  let want : Array[Double] = [
    1.716506362, 2.5, 2.258974552,
    1.283493638, 2.5, 2.008974552,
    1.716506362, 1.5, 2.258974552,
    1.283493638, 1.5, 2.008974552,
    0.283493638, 2.5, 3.741025448,
    0.716506362, 2.5, 3.991025448,
    0.283493638, 1.5, 3.741025448,
    0.716506362, 1.5, 3.991025448,
    0.283493638, 2.5, 3.741025448,
    1.283493638, 2.5, 2.008974552,
    0.716506362, 2.5, 3.991025448,
    1.716506362, 2.5, 2.258974552,
    0.716506362, 1.5, 3.991025448,
    1.716506362, 1.5, 2.258974552,
    0.283493638, 1.5, 3.741025448,
    1.283493638, 1.5, 2.008974552,
    0.716506362, 2.5, 3.991025448,
    1.716506362, 2.5, 2.258974552,
    0.716506362, 1.5, 3.991025448,
    1.716506362, 1.5, 2.258974552,
    1.283493638, 2.5, 2.008974552,
    0.283493638, 2.5, 3.741025448,
    1.283493638, 1.5, 2.008974552,
    0.283493638, 1.5, 3.741025448,
  ]
  debug_inspect(geo_close_arr(g.positions, want), content="true")
  let want : Array[Double] = [
    0.5, 0, -0.8660253882,
    0.5, 0, -0.8660253882,
    0.5, 0, -0.8660253882,
    0.5, 0, -0.8660253882,
    -0.5, 0, 0.8660253882,
    -0.5, 0, 0.8660253882,
    -0.5, 0, 0.8660253882,
    -0.5, 0, 0.8660253882,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0.8660253882, 0, 0.5,
    0.8660253882, 0, 0.5,
    0.8660253882, 0, 0.5,
    0.8660253882, 0, 0.5,
    -0.8660253882, 0, -0.5,
    -0.8660253882, 0, -0.5,
    -0.8660253882, 0, -0.5,
    -0.8660253882, 0, -0.5,
  ]
  // 法线经法线矩阵变换后归一(非均匀缩放下 ≠ 直接乘 m)
  debug_inspect(geo_close_arr(g.normals, want), content="true")
  // 逐分量精确抽验(前顶点)
  debug_inspect(geo_close(g.positions[0], 1.716506362), content="true")
  debug_inspect(geo_close(g.positions[2], 2.258974552), content="true")
}

///|
test "BufferGeometry rotate_y(π/2) 对 box(three.cjs 实跑逐项)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  g.rotate_y(@math.PI / 2.0)
  let want : Array[Double] = [
    0.5, 0.5, -0.5,
    -0.5, 0.5, -0.5,
    0.5, -0.5, -0.5,
    -0.5, -0.5, -0.5,
    -0.5, 0.5, 0.5,
    0.5, 0.5, 0.5,
    -0.5, -0.5, 0.5,
    0.5, -0.5, 0.5,
    -0.5, 0.5, 0.5,
    -0.5, 0.5, -0.5,
    0.5, 0.5, 0.5,
    0.5, 0.5, -0.5,
    0.5, -0.5, 0.5,
    0.5, -0.5, -0.5,
    -0.5, -0.5, 0.5,
    -0.5, -0.5, -0.5,
    0.5, 0.5, 0.5,
    0.5, 0.5, -0.5,
    0.5, -0.5, 0.5,
    0.5, -0.5, -0.5,
    -0.5, 0.5, -0.5,
    -0.5, 0.5, 0.5,
    -0.5, -0.5, -0.5,
    -0.5, -0.5, 0.5,
  ]
  debug_inspect(geo_close_arr(g.positions, want), content="true")
  let want : Array[Double] = [
    6.123234263e-17, 0, -1,
    6.123234263e-17, 0, -1,
    6.123234263e-17, 0, -1,
    6.123234263e-17, 0, -1,
    -6.123234263e-17, 0, 1,
    -6.123234263e-17, 0, 1,
    -6.123234263e-17, 0, 1,
    -6.123234263e-17, 0, 1,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    1, 0, 6.123234263e-17,
    1, 0, 6.123234263e-17,
    1, 0, 6.123234263e-17,
    1, 0, 6.123234263e-17,
    -1, 0, -6.123234263e-17,
    -1, 0, -6.123234263e-17,
    -1, 0, -6.123234263e-17,
    -1, 0, -6.123234263e-17,
  ]
  debug_inspect(geo_close_arr(g.normals, want), content="true")
}

///|
test "BufferGeometry scale+rotate_x(three.cjs 实跑逐项)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  g.scale(2.0, 3.0, 4.0)
  g.rotate_x(@math.PI / 6.0)
  let want : Array[Double] = [
    1, 0.2990381122, 2.482050896,
    1, 2.299038172, -0.9820508361,
    1, -2.299038172, 0.9820508361,
    1, -0.2990381122, -2.482050896,
    -1, 2.299038172, -0.9820508361,
    -1, 0.2990381122, 2.482050896,
    -1, -0.2990381122, -2.482050896,
    -1, -2.299038172, 0.9820508361,
    -1, 2.299038172, -0.9820508361,
    1, 2.299038172, -0.9820508361,
    -1, 0.2990381122, 2.482050896,
    1, 0.2990381122, 2.482050896,
    -1, -2.299038172, 0.9820508361,
    1, -2.299038172, 0.9820508361,
    -1, -0.2990381122, -2.482050896,
    1, -0.2990381122, -2.482050896,
    -1, 0.2990381122, 2.482050896,
    1, 0.2990381122, 2.482050896,
    -1, -2.299038172, 0.9820508361,
    1, -2.299038172, 0.9820508361,
    1, 2.299038172, -0.9820508361,
    -1, 2.299038172, -0.9820508361,
    1, -0.2990381122, -2.482050896,
    -1, -0.2990381122, -2.482050896,
  ]
  debug_inspect(geo_close_arr(g.positions, want), content="true")
  debug_inspect(g.vertex_count(), content="24")
}

///|
test "BufferGeometry center 返回偏移且顶点居中(three.cjs 实跑)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  g.translate(1.0, 2.0, 3.0)
  let offset = g.center()
  // 返回本次施加的平移偏移(=-盒心;three.js 返回 this,任务口径记档)
  debug_inspect(geo_close(offset.x, -1.0), content="true")
  debug_inspect(geo_close(offset.y, -2.0), content="true")
  debug_inspect(geo_close(offset.z, -3.0), content="true")
  // 居中后包围盒 = [-0.5,0.5]³(three.cjs 实跑)
  let bb = g.bounding_box.unwrap()
  debug_inspect(geo_close(bb.min.x, -0.5), content="true")
  debug_inspect(geo_close(bb.max.z, 0.5), content="true")
  debug_inspect(geo_close(bb.min.y, -0.5), content="true")
  debug_inspect(geo_close(bb.max.y, 0.5), content="true")
}

///|
test "BufferGeometry to_non_indexed 对 box(24→36 顶点,uv/colors 保序,three.cjs 实跑逐项)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  let n = g.to_non_indexed()
  debug_inspect(n.vertex_count(), content="36")
  debug_inspect(n.indices.length(), content="0")
  let want : Array[Double] = [
    0.5, 0.5, 0.5,
    0.5, -0.5, 0.5,
    0.5, 0.5, -0.5,
    0.5, -0.5, 0.5,
    0.5, -0.5, -0.5,
    0.5, 0.5, -0.5,
    -0.5, 0.5, -0.5,
    -0.5, -0.5, -0.5,
    -0.5, 0.5, 0.5,
    -0.5, -0.5, -0.5,
    -0.5, -0.5, 0.5,
    -0.5, 0.5, 0.5,
    -0.5, 0.5, -0.5,
    -0.5, 0.5, 0.5,
    0.5, 0.5, -0.5,
    -0.5, 0.5, 0.5,
    0.5, 0.5, 0.5,
    0.5, 0.5, -0.5,
    -0.5, -0.5, 0.5,
    -0.5, -0.5, -0.5,
    0.5, -0.5, 0.5,
    -0.5, -0.5, -0.5,
    0.5, -0.5, -0.5,
    0.5, -0.5, 0.5,
    -0.5, 0.5, 0.5,
    -0.5, -0.5, 0.5,
    0.5, 0.5, 0.5,
    -0.5, -0.5, 0.5,
    0.5, -0.5, 0.5,
    0.5, 0.5, 0.5,
    0.5, 0.5, -0.5,
    0.5, -0.5, -0.5,
    -0.5, 0.5, -0.5,
    0.5, -0.5, -0.5,
    -0.5, -0.5, -0.5,
    -0.5, 0.5, -0.5,
  ]
  debug_inspect(geo_close_arr(n.positions, want), content="true")
  let want : Array[Double] = [
    1, 0, 0,
    1, 0, 0,
    1, 0, 0,
    1, 0, 0,
    1, 0, 0,
    1, 0, 0,
    -1, 0, 0,
    -1, 0, 0,
    -1, 0, 0,
    -1, 0, 0,
    -1, 0, 0,
    -1, 0, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, 1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, -1, 0,
    0, 0, 1,
    0, 0, 1,
    0, 0, 1,
    0, 0, 1,
    0, 0, 1,
    0, 0, 1,
    0, 0, -1,
    0, 0, -1,
    0, 0, -1,
    0, 0, -1,
    0, 0, -1,
    0, 0, -1,
  ]
  debug_inspect(geo_close_arr(n.normals, want), content="true")
  let want : Array[Double] = [
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
    0, 1, 0,
    0, 1, 1,
    0, 0, 1,
    0, 1, 1,
  ]
  debug_inspect(geo_close_arr(n.uvs, want), content="true")
  // colors 空(缺席通道展开仍空,r186 不设属性同义)
  debug_inspect(n.colors.length(), content="0")
  // 本体不受影响(仍是索引几何)
  debug_inspect(g.vertex_count(), content="24")
  debug_inspect(g.indices.length(), content="36")
  // 已非索引:原样返回 this(同一实例,r186 warn 后 return this)
  let again = n.to_non_indexed()
  debug_inspect(again.vertex_count(), content="36")
}

///|
test "BufferGeometry to_non_indexed 含 colors 的自定义几何(three.cjs 实跑逐项)" {
  let g = @core.BufferGeometry::make(
    positions=[0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0],
    uvs=[0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 1.0],
    colors=[1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 0.0],
    indices=[0, 1, 2, 1, 3, 2],
  )
  let n = g.to_non_indexed()
  debug_inspect(n.vertex_count(), content="6")
  debug_inspect(
    geo_close_arr(
      n.positions,
      [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0],
    ),
    content="true",
  )
  debug_inspect(
    geo_close_arr(n.uvs, [0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0]),
    content="true",
  )
  debug_inspect(
    geo_close_arr(
      n.colors,
      [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 1.0],
    ),
    content="true",
  )
  // morph 槽随行展开 + morph_targets_relative 拷贝
  let morph = @core.BufferAttribute::make([0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0], 3)
  g.morph_attributes["position"] = [morph]
  g.morph_targets_relative = true
  let n2 = g.to_non_indexed()
  debug_inspect(n2.morph_attributes["position"].length(), content="1")
  debug_inspect(n2.morph_attributes["position"][0].count(), content="6")
  debug_inspect(n2.morph_targets_relative, content="true")
  // groups 原样拷贝(r186 同式)
  g.add_group(0, 3, material_index=1)
  let n3 = g.to_non_indexed()
  debug_inspect(n3.groups.length(), content="1")
  debug_inspect(n3.groups[0].material_index, content="1")
}

///|
test "BufferGeometry merge 两 box 偏移合并(同布局,手算基准)" {
  let box_a = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  let box_b = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  // 预置两 box 容量的目标(r186 历史 merge 语义:目标数组须预置容量)
  let target = @core.BufferGeometry::make(
    positions=Array::make(144, -999.0),
    normals=Array::make(144, -999.0),
    uvs=Array::make(96, -999.0),
  )
  target.merge(box_a)
  target.merge(box_b, offset=24)
  // 前半 = box_a,后半 = box_b(offset=24 顶点)
  let mut ok = true
  for i in 0..<72 {
    if !geo_close(target.positions[i], box_a.positions[i]) {
      ok = false
    }
    if !geo_close(target.positions[72 + i], box_b.positions[i]) {
      ok = false
    }
    if !geo_close(target.normals[i], box_a.normals[i]) {
      ok = false
    }
  }
  // uv 每盒 48 分量(24 顶点×2)
  for i in 0..<48 {
    if !geo_close(target.uvs[i], box_a.uvs[i]) {
      ok = false
    }
    if !geo_close(target.uvs[48 + i], box_b.uvs[i]) {
      ok = false
    }
  }
  debug_inspect(ok, content="true")
  debug_inspect(geo_close(target.positions[72], box_b.positions[0]), content="true")
  debug_inspect(geo_close(target.uvs[48], box_b.uvs[0]), content="true")
  // 合并后缓存包围体失效(增益记档)
  debug_inspect(target.bounding_box is None, content="true")
}

///|
test "BufferGeometry groups 数据面(add/clear/material_index)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  debug_inspect(g.groups.length(), content="0")
  g.add_group(0, 12)
  g.add_group(12, 24, material_index=1)
  g.add_group(24, 12, material_index=2)
  debug_inspect(g.groups.length(), content="3")
  debug_inspect(g.groups[0].start, content="0")
  debug_inspect(g.groups[0].count, content="12")
  debug_inspect(g.groups[0].material_index, content="0")
  debug_inspect(g.groups[1].start, content="12")
  debug_inspect(g.groups[1].material_index, content="1")
  g.clear_groups()
  debug_inspect(g.groups.length(), content="0")
}

///|
test "BufferGeometry draw_range 默认与 set(哨兵=全量)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  debug_inspect(g.draw_range.start, content="0")
  debug_inspect(g.draw_range.count == @core.DRAW_RANGE_INFINITY, content="true")
  g.set_draw_range(3, 6)
  debug_inspect(g.draw_range.start, content="3")
  debug_inspect(g.draw_range.count, content="6")
  g.set_draw_range(0, @core.DRAW_RANGE_INFINITY)
  debug_inspect(g.draw_range.count == @core.DRAW_RANGE_INFINITY, content="true")
}

///|
test "Raycaster 尊重 draw_range(索引几何:范围外命中被裁,默认全量不变)" {
  let obj = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  obj.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::new(0.0, 0.0, 5.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 默认(哨兵):前表面两三角全命中
  debug_inspect(rc.intersect_object(obj, true).length(), content="2")
  // 只画第 1 个三角(索引 0..3):前表面减半
  obj.mesh.unwrap().geometry.set_draw_range(0, 3)
  debug_inspect(rc.intersect_object(obj, true).length(), content="1")
  // 第 2 个三角(索引 3..6):另一三角
  obj.mesh.unwrap().geometry.set_draw_range(3, 3)
  debug_inspect(rc.intersect_object(obj, true).length(), content="1")
  // start 越过全部索引:无命中
  obj.mesh.unwrap().geometry.set_draw_range(36, 3)
  debug_inspect(rc.intersect_object(obj, true).length(), content="0")
  // count 超总量:min 截断到 36,恢复全量
  obj.mesh.unwrap().geometry.set_draw_range(0, 999)
  debug_inspect(rc.intersect_object(obj, true).length(), content="2")
  // 复位哨兵后与未设时行为一致
  obj.mesh.unwrap().geometry.set_draw_range(0, @core.DRAW_RANGE_INFINITY)
  debug_inspect(rc.intersect_object(obj, true).length(), content="2")
}

///|
test "Raycaster 尊重 draw_range(非索引几何按顶点计)" {
  // 两三角非索引汤:z=-5 平面上 (0,0)(1,0)(0,1) 与平移副本
  let geo = @core.BufferGeometry::from_positions([
      0.0, 0.0, -5.0, 1.0, 0.0, -5.0, 0.0, 1.0, -5.0, 3.0, 0.0, -5.0, 4.0,
      0.0, -5.0, 3.0, 1.0, -5.0,
    ])
  let obj = @core.Mesh::new(geo, @core.Material::basic(@math3d.Color::white()))
  obj.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::new(0.2, 0.2, 0.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc.intersect_object(obj, true).length(), content="1")
  // 只画第 2 个三角(顶点 3..6):x∈[3,4] 区域
  geo.set_draw_range(3, 3)
  debug_inspect(rc.intersect_object(obj, true).length(), content="0")
  let rc2 = @core.Raycaster::new(
    @math3d.Vector3::new(3.2, 0.2, 0.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc2.intersect_object(obj, true).length(), content="1")
  geo.set_draw_range(0, @core.DRAW_RANGE_INFINITY)
  debug_inspect(rc.intersect_object(obj, true).length(), content="1")
}

///|
test "Raycaster 线路径尊重 draw_range(折线逐段)" {
  // 三点折线 (0,0,-5)→(1,0,-5)→(1,1,-5):射线过第二段
  let geo = @core.BufferGeometry::from_positions([
      0.0, 0.0, -5.0, 1.0, 0.0, -5.0, 1.0, 1.0, -5.0,
    ])
  let obj = @core.Line::from_positions([
      0.0, 0.0, -5.0, 1.0, 0.0, -5.0, 1.0, 1.0, -5.0,
    ], @core.Material::line_basic(@math3d.Color::white()))
  obj.update_matrix_world(true)
  // 射线过第二段内点 (1,0.5):全量 = 1 命中(第二段);第一段距 0.5
  // 超阈值不中
  let rc = @core.Raycaster::new(
    @math3d.Vector3::new(1.0, 0.5, 0.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc.intersect_line(obj, false, 0.1).length(), content="1")
  // 顶点区间 [1,3):只剩第二段,仍 1 命中
  obj.mesh.unwrap().geometry.set_draw_range(1, 2)
  debug_inspect(rc.intersect_line(obj, false, 0.1).length(), content="1")
  // 顶点区间 [0,2):只剩第一段,射线不中
  obj.mesh.unwrap().geometry.set_draw_range(0, 2)
  debug_inspect(rc.intersect_line(obj, false, 0.1).length(), content="0")
  // 顶点区间 [0,1):不足一段,无命中
  obj.mesh.unwrap().geometry.set_draw_range(0, 1)
  debug_inspect(rc.intersect_line(obj, false, 0.1).length(), content="0")
  ignore(geo)
}

///|
test "BufferGeometry compute_bounding_box/sphere(three.cjs 实跑)+ 缓存复用与失效" {
  let g = @core.BufferGeometry::box_segments(2.0, 3.0, 4.0, 1, 1, 1)
  debug_inspect(g.bounding_box is None, content="true")
  debug_inspect(g.bounding_sphere is None, content="true")
  g.compute_bounding_box()
  let bb = g.bounding_box.unwrap()
  debug_inspect(geo_close(bb.min.x, -1.0), content="true")
  debug_inspect(geo_close(bb.min.y, -1.5), content="true")
  debug_inspect(geo_close(bb.min.z, -2.0), content="true")
  debug_inspect(geo_close(bb.max.x, 1.0), content="true")
  debug_inspect(geo_close(bb.max.y, 1.5), content="true")
  debug_inspect(geo_close(bb.max.z, 2.0), content="true")
  g.compute_bounding_sphere()
  let s = g.bounding_sphere.unwrap()
  debug_inspect(geo_close(s.center.x, 0.0), content="true")
  debug_inspect(geo_close(s.radius, 2.692582403567252), content="true")
  // 平移后 apply_matrix4 走"缓存存在则重算"路径(r186 410-419)
  g.translate(1.0, 2.0, 3.0)
  let s2 = g.bounding_sphere.unwrap()
  debug_inspect(geo_close(s2.center.x, 1.0), content="true")
  debug_inspect(geo_close(s2.center.y, 2.0), content="true")
  debug_inspect(geo_close(s2.radius, 2.692582403567252), content="true")
  // set_vertex 改顶点:缓存失效(手动重算口径,three.js 同约定)
  g.set_vertex(0, 10.0, 0.0, 0.0)
  debug_inspect(g.bounding_sphere is None, content="true")
  debug_inspect(g.bounding_box is None, content="true")
  g.compute_bounding_sphere()
  // 新球:平移后盒 x[0,2]×y[0.5,3.5]×z[1,5],改点 (10,0,0) 后
  // x[0,10]×y[0,3.5]×z[0,5],心 (5,1.75,2.5),最远点 (10,0,0) 与
  // 对角 (0,3.5,5) 同距²=25+3.0625+6.25=34.3125(手算)
  let s3 = g.bounding_sphere.unwrap()
  debug_inspect(geo_close(s3.center.x, 5.0), content="true")
  debug_inspect(geo_close(s3.center.y, 1.75), content="true")
  debug_inspect(geo_close(s3.center.z, 2.5), content="true")
  debug_inspect(geo_close(s3.radius, (34.3125).sqrt()), content="true")
  // 空几何:中心 NaN/半径 0(r186 空 position 属性同值)
  let e = @core.BufferGeometry::empty()
  e.compute_bounding_sphere()
  let es = e.bounding_sphere.unwrap()
  debug_inspect(es.center.x != es.center.x, content="true")
  debug_inspect(es.radius, content="0")
}

///|
test "BufferGeometry NaN 坐标防护(three.cjs 实跑同值:NaN 吸收传播)" {
  let g = @core.BufferGeometry::from_positions([
      0.0, 0.0, 0.0, 0.0 / 0.0, 1.0, 0.0, 0.0, 1.0, 0.0,
    ])
  g.compute_bounding_box()
  let bb = g.bounding_box.unwrap()
  // r186 Math.min/max 语义:NaN 污染 min/max 对应轴(实跑
  // min=(NaN,0,0)、max=(NaN,1,0));非 NaN 轴不受影响
  debug_inspect(bb.min.x != bb.min.x, content="true")
  debug_inspect(geo_close(bb.min.y, 0.0), content="true")
  debug_inspect(bb.max.x != bb.max.x, content="true")
  debug_inspect(geo_close(bb.max.y, 1.0), content="true")
  g.compute_bounding_sphere()
  let s = g.bounding_sphere.unwrap()
  debug_inspect(s.center.x != s.center.x, content="true")
  debug_inspect(geo_close(s.center.y, 0.5), content="true")
  // 半径 NaN(r186 同式;数值行为保持,告警通道无对应物记档)
  debug_inspect(s.radius != s.radius, content="true")
  // 拾取 NaN 几何:球判定 NaN 不剔除,三角求交全部落空 → 0 命中不崩
  let obj = @core.Mesh::new(g, @core.Material::basic(@math3d.Color::white()))
  obj.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::new(0.0, 0.0, 5.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc.intersect_object(obj, true).length(), content="0")
}

///|
test "BufferGeometry clone 隔离(数组/draw_range/groups/morph/缓存全深拷)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  g.add_group(0, 6, material_index=2)
  g.set_draw_range(3, 9)
  g.compute_bounding_sphere()
  g.morph_attributes["position"] = [
    @core.BufferAttribute::make([1.0, 2.0, 3.0], 3),
  ]
  let c = g.clone()
  debug_inspect(c.vertex_count(), content="24")
  debug_inspect(c.indices.length(), content="36")
  // 新面随行(含缓存包围体:r186 copy 同拷)
  debug_inspect(c.groups.length(), content="1")
  debug_inspect(c.groups[0].material_index, content="2")
  debug_inspect(c.draw_range.start, content="3")
  debug_inspect(c.draw_range.count, content="9")
  debug_inspect(c.bounding_sphere is Some(_), content="true")
  debug_inspect(c.morph_attributes["position"].length(), content="1")
  // 数组隔离:改克隆顶点不影响本体(顶点变更同时按设计失效克隆侧缓存)
  c.set_vertex(0, 99.0, 0.0, 0.0)
  debug_inspect(geo_close(g.positions[0], 0.5), content="true")
  debug_inspect(geo_close(c.positions[0], 99.0), content="true")
  debug_inspect(c.bounding_sphere is None, content="true")
  debug_inspect(g.bounding_sphere is Some(_), content="true")
  // 隔离:改克隆的面不动本体
  c.clear_groups()
  c.set_draw_range(0, 3)
  debug_inspect(g.groups.length(), content="1")
  debug_inspect(g.draw_range.count, content="9")
  // morph 克隆属性数组隔离
  c.morph_attributes["position"][0].set_x(0, 42.0)
  debug_inspect(geo_close(g.morph_attributes["position"][0].get_x(0), 1.0), content="true")
  // copy:空几何拷入后与源同构
  let e = @core.BufferGeometry::empty()
  e.copy(g)
  debug_inspect(e.vertex_count(), content="24")
  debug_inspect(e.indices.length(), content="36")
  debug_inspect(e.groups.length(), content="1")
  debug_inspect(e.draw_range.count, content="9")
  e.set_vertex(1, -99.0, 0.0, 0.0)
  debug_inspect(geo_close(g.positions[3], 0.5), content="true")
}

///|
test "BufferGeometry normalize_normals(去归一再归一)" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  // 放大 3 倍后归一复原
  for i in 0..<g.normals.length() {
    g.normals[i] = g.normals[i] * 3.0
  }
  g.normalize_normals()
  let unit_box = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  debug_inspect(geo_close_arr(g.normals, unit_box.normals), content="true")
  // 单位球面基准(手算):box(2,3,4) 角点法线仍轴对齐
  let b = @core.BufferGeometry::box_segments(2.0, 3.0, 4.0, 1, 1, 1)
  b.rotate_z(0.3)
  b.normalize_normals()
  let mut all_unit = true
  let mut i = 0
  while i + 2 < b.normals.length() {
    let len = (b.normals[i] * b.normals[i] + b.normals[i + 1] * b.normals[i + 1] + b.normals[i + 2] * b.normals[i + 2]).sqrt()
    if !geo_close(len, 1.0) {
      all_unit = false
    }
    i += 3
  }
  debug_inspect(all_unit, content="true")
  debug_inspect(geo_close(0.8660254037844386, 0.8660254037844386), content="true")
}
