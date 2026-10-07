// core 包测试:Line/LineSegments 几何构建与运行时更新(A7)。

///|
test "Line::from_positions:位置数组构建,拓扑与 LineBasic 材质默认值" {
  let mat = @core.Material::line_basic(@math3d.Color::red())
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0],
    mat,
  )
  let m = line.mesh.unwrap()
  debug_inspect(m.geometry.vertex_count(), content="3")
  // 非索引化:索引空
  debug_inspect(m.geometry.index_count(), content="0")
  // Line = 折线条带拓扑
  debug_inspect(m.topology, content="1")
  debug_inspect(mat.is_line_basic(), content="true")
  debug_inspect(mat.kind, content="5")
  // 线材质不受光照
  debug_inspect(mat.lit(), content="false")
  debug_inspect(mat.color.equals(@math3d.Color::red()), content="true")
  // 默认无顶点色
  debug_inspect(m.geometry.colors.length(), content="0")
  debug_inspect(mat.vertex_colors, content="false")
}

///|
test "Line::from_positions:顶点色可选,入几何并开材质 vertex_colors" {
  let mat = @core.Material::line_basic(@math3d.Color::white())
  let line = @core.Line::from_positions([0.0, 0.0, 0.0, 1.0, 0.0, 0.0], mat, colors=[
    1.0, 0.0, 0.0, 0.0, 0.0, 1.0,
  ])
  let m = line.mesh.unwrap()
  debug_inspect(m.geometry.colors.length(), content="6")
  debug_inspect(mat.vertex_colors, content="true")
}

///|
test "LineSegments::from_positions:线段对拓扑" {
  let mat = @core.Material::line_basic(
    @math3d.Color::from_hex("#8899aa").unwrap(),
  )
  let seg = @core.LineSegments::from_positions(
    [-1.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
    mat,
  )
  let m = seg.mesh.unwrap()
  // 2 档线段 = 4 顶点
  debug_inspect(m.geometry.vertex_count(), content="4")
  debug_inspect(m.topology, content="2")
}

///|
test "Line::new:显式几何带索引,索引保留;节点可挂场景遍历可见" {
  // 闭合折线:3 顶点 + 索引 0,1,2,0(末段回起点)
  let geo = @core.BufferGeometry::from_positions([
    0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.5, 1.0, 0.0,
  ])
  geo.indices.push(0U)
  geo.indices.push(1U)
  geo.indices.push(2U)
  geo.indices.push(0U)
  let line = @core.Line::new(
    geo,
    @core.Material::line_basic(@math3d.Color::green()),
  )
  debug_inspect(line.mesh.unwrap().geometry.index_count(), content="4")
  let scene = @core.Scene::new()
  scene.add(line)
  let mut visited = 0
  scene.root.traverse(fn(_o) {
    visited = visited + 1
    true
  })
  debug_inspect(visited, content="2")
}

///|
test "set_positions:等长更新(动态折线每帧改端点的路径)" {
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
    @core.Material::line_basic(@math3d.Color::from_hex("#00ffff").unwrap()),
  )
  let geo = line.mesh.unwrap().geometry
  geo.set_positions([0.0, 1.0, 2.0, 3.0, 4.0, 5.0])
  debug_inspect(geo.vertex_count(), content="2")
  debug_inspect(
    geo.positions[0] == 0.0 && geo.positions[5] == 5.0,
    content="true",
  )
}

///|
test "set_positions:变长更新,顶点数随新数组" {
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 2.0, 0.0, 0.0],
    @core.Material::line_basic(@math3d.Color::from_hex("#00ffff").unwrap()),
  )
  let geo = line.mesh.unwrap().geometry
  geo.set_positions([0.0, 0.0, 0.0, 1.0, 1.0, 1.0])
  debug_inspect(geo.vertex_count(), content="2")
  geo.set_positions([])
  debug_inspect(geo.vertex_count(), content="0")
}

///|
test "set_vertex:单顶点更新,越界静默忽略" {
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
    @core.Material::line_basic(@math3d.Color::from_hex("#00ffff").unwrap()),
  )
  let geo = line.mesh.unwrap().geometry
  geo.set_vertex(1, 7.0, 8.0, 9.0)
  debug_inspect(
    geo.positions[3] == 7.0 &&
    geo.positions[4] == 8.0 &&
    geo.positions[5] == 9.0,
    content="true",
  )
  // 首顶点不被波及
  debug_inspect(
    geo.positions[0] == 0.0 && geo.positions[1] == 0.0,
    content="true",
  )
  // 越界(负与超尾)不抛不改
  geo.set_vertex(-1, 99.0, 99.0, 99.0)
  geo.set_vertex(2, 99.0, 99.0, 99.0)
  debug_inspect(
    geo.positions[0] == 0.0 && geo.positions[5] == 9.0,
    content="true",
  )
}

///|
test "set_colors:顶点色运行时替换" {
  let line = @core.Line::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
    @core.Material::line_basic(@math3d.Color::white()),
    colors=[1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
  )
  let geo = line.mesh.unwrap().geometry
  geo.set_colors([1.0, 0.0, 0.0, 0.0, 0.0, 1.0])
  debug_inspect(geo.colors.length(), content="6")
  debug_inspect(geo.colors[0] == 1.0 && geo.colors[1] == 0.0, content="true")
  debug_inspect(geo.colors[5] == 1.0, content="true")
}

// ===== objects 直译批(计划 §2.9 ①):LineLoop + compute_line_distances =====

///|
test "LineLoop::new:闭合几何尾部补首顶点,源几何不动(topology=3)" {
  let src = @core.BufferGeometry::from_positions([
    1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0, 0.0, -1.0, 0.0,
  ])
  let mat = @core.Material::line_basic(@math3d.Color::white())
  let lnode = @core.LineLoop::new(src, mat)
  let m = lnode.mesh.unwrap()
  debug_inspect(m.topology, content="3")
  // 闭合几何:4 → 5 顶点,尾顶点 = 首顶点(1,0,0)
  debug_inspect(m.geometry.vertex_count(), content="5")
  debug_inspect(
    m.geometry.positions[12] == 1.0 &&
      m.geometry.positions[13] == 0.0 &&
      m.geometry.positions[14] == 0.0,
    content="true",
  )
  // 源几何不被改动(克隆承载)
  debug_inspect(src.vertex_count(), content="4")
  debug_inspect(src.positions.length(), content="12")
  // 带 uv/colors 的几何:通道随追加对齐(4→5)
  let src2 = @core.BufferGeometry::make(
    positions=[0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
    uvs=[0.0, 0.0, 1.0, 0.0],
    colors=[1.0, 0.0, 0.0, 0.0, 1.0, 0.0],
  )
  let lnode2 = @core.LineLoop::new(src2, mat)
  let g2 = lnode2.mesh.unwrap().geometry
  debug_inspect(g2.vertex_count(), content="3")
  debug_inspect(g2.uvs.length(), content="6")
  debug_inspect(g2.uvs[4] == 0.0 && g2.uvs[5] == 0.0, content="true")
  debug_inspect(g2.colors.length(), content="9")
  // 索引化几何:追加 indices[0]
  let src3 = @core.BufferGeometry::make(
    positions=[0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0],
    indices=[0U, 1U, 1U, 2U],
  )
  let lnode3 = @core.LineLoop::new(src3, mat)
  let g3 = lnode3.mesh.unwrap().geometry
  debug_inspect(g3.indices.length(), content="5")
  debug_inspect(g3.indices[4] == 0U, content="true")
  debug_inspect(g3.vertex_count(), content="3")
  // 退化:<2 顶点不闭合
  let single = @core.BufferGeometry::from_positions([1.0, 2.0, 3.0])
  let lnode4 = @core.LineLoop::new(single, mat)
  debug_inspect(lnode4.mesh.unwrap().geometry.vertex_count(), content="1")
}

///|
test "LineLoop raycast:闭合段(末点→首点)命中,普通 Line 不命中(r186 对拍)" {
  // 菱形环 (1,0)->(0,1)->(-1,0)->(0,-1);three.cjs 实跑:
  //   射线@(0.5,0.5) 命中主环段(0,1)->(1,0) 的 (0.5,0.5,0),dist=10;
  //   射线@(0.5,-0.5) 仅闭合段命中(r186 index=3 同段);
  //   射线@(0,0) 环内部 MISS;普通 Line 在 (0.5,-0.5) MISS
  let mat = @core.Material::line_basic(@math3d.Color::white())
  let lnode = @core.LineLoop::from_positions(
    [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0, 0.0, -1.0, 0.0],
    mat,
  )
  lnode.update_matrix_world(true)
  let mk_rc = fn(x : Double, y : Double) -> @core.Raycaster {
    @core.Raycaster::new(
      @math3d.Vector3::new(x, y, 10.0),
      @math3d.Vector3::new(0.0, 0.0, -1.0),
      0.0,
      1.0 / 0.0,
    )
  }
  // 主环段命中
  let h1 = mk_rc(0.5, 0.5).intersect_line(lnode, false, 0.01)
  debug_inspect(h1.length(), content="1")
  debug_inspect((h1[0].distance - 10.0).abs() < 0.000001, content="true")
  debug_inspect(
    (h1[0].point.x - 0.5).abs() < 0.000001 &&
      (h1[0].point.y - 0.5).abs() < 0.000001,
    content="true",
  )
  // 闭合段命中(LineLoop 专属)
  let h2 = mk_rc(0.5, -0.5).intersect_line(lnode, false, 0.01)
  debug_inspect(h2.length(), content="1")
  debug_inspect(
    (h2[0].point.x - 0.5).abs() < 0.000001 &&
      (h2[0].point.y + 0.5).abs() < 0.000001,
    content="true",
  )
  // 环内部不命中
  debug_inspect(mk_rc(0.0, 0.0).intersect_line(lnode, false, 0.01).length(), content="0")
  // 普通 Line 无闭合段
  let plain = @core.Line::from_positions(
    [1.0, 0.0, 0.0, 0.0, 1.0, 0.0, -1.0, 0.0, 0.0, 0.0, -1.0, 0.0],
    mat,
  )
  plain.update_matrix_world(true)
  debug_inspect(mk_rc(0.5, -0.5).intersect_line(plain, false, 0.01).length(), content="0")
}

///|
test "compute_line_distances:折线累积(three.cjs 对拍 0/5/10/10+√41)" {
  // 折线 (0,0,0)->(3,4,0)->(3,4,5)->(3,0,0):段长 5/5/√41。
  // three.cjs 实跑 16.40312386 为 Float32BufferAttribute 的 f32 舍入
  // (双精度真值 16.4031242374…,f32 精度 ~1.2e-6 落在 16.4031230..54),
  // 本仓 Double 存,按双精度真值 1e-9 断言
  let line = @core.Line::from_positions(
    [
      0.0, 0.0, 0.0, 3.0, 4.0, 0.0, 3.0, 4.0, 5.0, 3.0, 0.0, 0.0,
    ],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  @core.Line::compute_line_distances(line)
  let d = line.mesh.unwrap().geometry.line_distances
  debug_inspect(d.length(), content="4")
  debug_inspect(d[0] == 0.0, content="true")
  debug_inspect((d[1] - 5.0).abs() < 0.000000001, content="true")
  debug_inspect((d[2] - 10.0).abs() < 0.000000001, content="true")
  debug_inspect(
    (d[3] - (10.0 + (41.0).sqrt())).abs() < 0.000000001,
    content="true",
  )
  debug_inspect((d[3] - 16.40312386).abs() < 0.000002, content="true")
  // LineLoop:闭合段含进累积(尾部重复顶点拿到含闭合段的累计值)
  let lnode5 = @core.LineLoop::from_positions(
    [0.0, 0.0, 0.0, 3.0, 0.0, 0.0, 3.0, 4.0, 0.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  @core.LineLoop::compute_line_distances(lnode5)
  let dl = lnode5.mesh.unwrap().geometry.line_distances
  // 3 顶点环 → 闭合几何 4 顶点:[0, 3, 7, 12]
  // (段长 3、4、闭合段 |(3,4,0)→(0,0,0)|=5,末值含闭合段)
  debug_inspect(dl.length(), content="4")
  debug_inspect((dl[0] - 0.0).abs() < 0.000000001, content="true")
  debug_inspect((dl[1] - 3.0).abs() < 0.000000001, content="true")
  debug_inspect((dl[2] - 7.0).abs() < 0.000000001, content="true")
  debug_inspect((dl[3] - 12.0).abs() < 0.000000001, content="true")
}

///|
test "compute_line_distances:线段对逐段独立(three.cjs 对拍 0/1/1/4)" {
  // 两段 (0,0,0)-(1,0,0) 与 (0,0,0)-(0,3,0)
  let seg = @core.LineSegments::from_positions(
    [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 3.0, 0.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  @core.LineSegments::compute_line_distances(seg)
  let d = seg.mesh.unwrap().geometry.line_distances
  debug_inspect(d.length(), content="4")
  debug_inspect(d[0] == 0.0, content="true")
  debug_inspect((d[1] - 1.0).abs() < 0.000000001, content="true")
  debug_inspect((d[2] - 1.0).abs() < 0.000000001, content="true")
  debug_inspect((d[3] - 4.0).abs() < 0.000000001, content="true")
  // 索引化几何:r186 warn 不产出,本仓静默不写(记档)
  let indexed = @core.Line::new(
    @core.BufferGeometry::make(
      positions=[0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
      indices=[0U, 1U],
    ),
    @core.Material::line_basic(@math3d.Color::white()),
  )
  @core.Line::compute_line_distances(indexed)
  debug_inspect(
    indexed.mesh.unwrap().geometry.line_distances.length(),
    content="0",
  )
  // to_non_indexed/copy 携带 line_distances 通道
  let g = seg.mesh.unwrap().geometry
  let clone = @core.BufferGeometry::empty()
  clone.copy(g)
  debug_inspect(clone.line_distances.length(), content="4")
  debug_inspect((clone.line_distances[3] - 4.0).abs() < 0.000000001, content="true")
}
