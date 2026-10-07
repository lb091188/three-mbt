// ShapeGeometry/ExtrudeGeometry/TubeGeometry 黑盒测试:与 threejs-ref
// build/three.cjs 同构造实跑对拍。基准值经 node 实跑取 17 位有效数字;
// 注意 three.cjs 的 BufferAttribute 存 Float32Array,长链浮点值有 ~1e-6
// 量级的 f32 舍入(如 -1.4142135381698608),此类比较用 1e-5 容差的
// loose;整值/解析值仍用 close(1e-9)。

///| 浮点近似相等辅助(1e-5,吸收 three.cjs 侧 Float32 舍入)
fn loose(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.00001
}

///| Vector3 全分量近似(1e-9,frames 为 JS double 全精度)
fn tclose3(
  v : @math3d.Vector3,
  x : Double,
  y : Double,
  z : Double,
) -> Bool {
  close(v.x, x) && close(v.y, y) && close(v.z, z)
}

///| 方形 shape(moveTo + 3×lineTo + 闭合 lineTo;wind<0 时反序 = CW)
fn square_shape(
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
) -> @extras.Shape {
  let s = @extras.Shape::new()
  s.move_to(x0, y0)
  s.line_to(x1, y0)
  s.line_to(x1, y1)
  s.line_to(x0, y1)
  s.line_to(x0, y0)
  s
}

test "ShapeGeometry:方形顶点-索引-uv-normal 全序(r186 实跑对拍)" {
  // CCW 方形 → addShape 内反转 CW 再 earcut
  let g = @geometries.shape_geometry(square_shape(0.0, 0.0, 10.0, 10.0), 12)
  debug_inspect(g.positions.length(), content="12")
  debug_inspect(g.indices.length(), content="6")
  debug_inspect(g.uvs.length(), content="8")
  // position:(0,0),(0,10),(10,10),(10,0) @z=0
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[3], 0.0) &&
    close(g.positions[4], 10.0) &&
    close(g.positions[6], 10.0) &&
    close(g.positions[7], 10.0) &&
    close(g.positions[9], 10.0) &&
    close(g.positions[10], 0.0),
    content="true",
  )
  // z 全 0、法线恒 +Z、uv = 顶点 xy 原值(world uvs)
  debug_inspect(
    close(g.positions[2], 0.0) &&
    close(g.positions[5], 0.0) &&
    close(g.positions[8], 0.0) &&
    close(g.positions[11], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) &&
    close(g.normals[1], 0.0) &&
    close(g.normals[2], 1.0) &&
    close(g.normals[9], 0.0) &&
    close(g.normals[10], 0.0) &&
    close(g.normals[11], 1.0),
    content="true",
  )
  debug_inspect(
    close(g.uvs[0], 0.0) &&
    close(g.uvs[1], 0.0) &&
    close(g.uvs[2], 0.0) &&
    close(g.uvs[3], 10.0) &&
    close(g.uvs[4], 10.0) &&
    close(g.uvs[5], 10.0) &&
    close(g.uvs[6], 10.0) &&
    close(g.uvs[7], 0.0),
    content="true",
  )
  // 索引 [1,0,3, 3,2,1]
  debug_inspect(g.indices[0] == 1U, content="true")
  debug_inspect(g.indices[1] == 0U, content="true")
  debug_inspect(g.indices[2] == 3U, content="true")
  debug_inspect(g.indices[3] == 3U, content="true")
  debug_inspect(g.indices[4] == 2U, content="true")
  debug_inspect(g.indices[5] == 1U, content="true")
}

test "ShapeGeometry:L 形与带孔 shape(r186 实跑对拍)" {
  // L 形(CW,免反转):6 顶点 4 三角
  let l = @extras.Shape::new()
  l.move_to(0.0, 0.0)
  l.line_to(0.0, 10.0)
  l.line_to(4.0, 10.0)
  l.line_to(4.0, 4.0)
  l.line_to(10.0, 4.0)
  l.line_to(10.0, 0.0)
  l.line_to(0.0, 0.0)
  let lg = @geometries.shape_geometry(l, 12)
  debug_inspect(lg.positions.length(), content="18")
  debug_inspect(lg.indices.length(), content="12")
  let lpx = [
    0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 4.0, 10.0, 0.0, 4.0, 4.0, 0.0, 10.0,
    4.0, 0.0, 10.0, 0.0, 0.0,
  ]
  let l_ok = {
    let mut ok = true
    for i in 0..<18 {
      if !close(lg.positions[i], lpx[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(l_ok, content="true")
  let lix = [0, 5, 4, 3, 2, 1, 0, 4, 3, 3, 1, 0]
  let li_ok = {
    let mut ok = true
    for i in 0..<12 {
      if lg.indices[i] != Int::reinterpret_as_uint(lix[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(li_ok, content="true")
  // 带孔:外 CW 反转 + 孔反转,顶点 = 外 4 + 孔 4,三角 8 个
  let hs = @extras.Shape::new()
  hs.move_to(-5.0, -5.0)
  hs.line_to(5.0, -5.0)
  hs.line_to(5.0, 5.0)
  hs.line_to(-5.0, 5.0)
  hs.line_to(-5.0, -5.0)
  let hole = @extras.Path::new()
  hole.move_to(-2.0, -2.0)
  hole.line_to(-2.0, 2.0)
  hole.line_to(2.0, 2.0)
  hole.line_to(2.0, -2.0)
  hole.line_to(-2.0, -2.0)
  hs.holes.push(hole)
  let hg = @geometries.shape_geometry(hs, 12)
  debug_inspect(hg.positions.length(), content="24")
  debug_inspect(hg.indices.length(), content="24")
  let hpx = [
    -5.0, -5.0, 0.0, -5.0, 5.0, 0.0, 5.0, 5.0, 0.0, 5.0, -5.0, 0.0, -2.0,
    -2.0, 0.0, 2.0, -2.0, 0.0, 2.0, 2.0, 0.0, -2.0, 2.0, 0.0,
  ]
  let hp_ok = {
    let mut ok = true
    for i in 0..<24 {
      if !close(hg.positions[i], hpx[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(hp_ok, content="true")
  let hix = [
    0, 4, 7, 5, 4, 0, 1, 0, 7, 5, 0, 3, 2, 1, 7, 6, 5, 3, 2, 7, 6, 6, 3, 2,
  ]
  let hi_ok = {
    let mut ok = true
    for i in 0..<24 {
      if hg.indices[i] != Int::reinterpret_as_uint(hix[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(hi_ok, content="true")
}

test "ShapeGeometry:absarc 圆形 earcut 扇面(r186 实跑对拍)" {
  let s = @extras.Shape::new()
  s.absarc(
    a_x=0.0,
    a_y=0.0,
    a_radius=5.0,
    a_start_angle=0.0,
    a_end_angle=6.283185307179586,
    a_clockwise=false,
  )
  // curveSegments=4:椭圆分辨率 4×2=8 → 9 顶点,7 三角
  let g = @geometries.shape_geometry(s, 4)
  debug_inspect(g.positions.length(), content="27")
  debug_inspect(g.indices.length(), content="21")
  debug_inspect(g.indices[0] == 1U, content="true")
  debug_inspect(g.indices[1] == 0U, content="true")
  debug_inspect(g.indices[2] == 8U, content="true")
  debug_inspect(g.indices[3] == 8U, content="true")
  debug_inspect(g.indices[4] == 7U, content="true")
  debug_inspect(g.indices[5] == 6U, content="true")
}

test "ExtrudeGeometry:depth 直方柱顶点数公式与盖/侧序列(r186 实跑对拍)" {
  let g = @geometries.extrude(
    [square_shape(0.0, 0.0, 10.0, 10.0)],
    depth=2.0,
    steps=1,
    bevel_enabled=false,
  )
  // 公式:盖 2×faces×3 + 侧 edges×(steps+2×bevelSegments)×6
  //    = 2×2×3 + 4×1×6 = 36 顶点(108 doubles),非索引(indices 空)
  debug_inspect(g.positions.length(), content="108")
  debug_inspect(g.uvs.length(), content="72")
  debug_inspect(g.indices.length(), content="0")
  // 底盖首三角 (v3,v0,v1) = (0,0,0),(0,10,0),(10,10,0),法线 -Z
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[3], 0.0) &&
    close(g.positions[4], 10.0) &&
    close(g.positions[6], 10.0) &&
    close(g.positions[7], 10.0) &&
    close(g.positions[2], 0.0) &&
    close(g.positions[5], 0.0) &&
    close(g.positions[8], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) &&
    close(g.normals[1], 0.0) &&
    close(g.normals[2], -1.0),
    content="true",
  )
  // 顶盖首三角 @z=2,法线 +Z
  debug_inspect(
    close(g.positions[18], 10.0) &&
    close(g.positions[19], 10.0) &&
    close(g.positions[20], 2.0) &&
    close(g.positions[21], 0.0) &&
    close(g.positions[22], 10.0) &&
    close(g.positions[23], 2.0) &&
    close(g.positions[24], 0.0) &&
    close(g.positions[25], 0.0) &&
    close(g.positions[26], 2.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[18], 0.0) &&
    close(g.normals[19], 0.0) &&
    close(g.normals[20], 1.0),
    content="true",
  )
  // 首个侧面 f4(i=3:j=3,k=2):(v3,v2,v3@L1),(v2,v2@L1,v3@L1),
  // 法线 (0,-1,0)(非索引分支逐面常值)
  debug_inspect(
    close(g.positions[36], 0.0) &&
    close(g.positions[37], 0.0) &&
    close(g.positions[38], 0.0) &&
    close(g.positions[39], 10.0) &&
    close(g.positions[40], 0.0) &&
    close(g.positions[41], 0.0) &&
    close(g.positions[42], 0.0) &&
    close(g.positions[43], 0.0) &&
    close(g.positions[44], 2.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[36], 0.0) &&
    close(g.normals[37], -1.0) &&
    close(g.normals[38], 0.0),
    content="true",
  )
  // 第三个侧面 f4(i=1:j=1,k=0)
  debug_inspect(
    close(g.positions[72], 10.0) &&
    close(g.positions[73], 10.0) &&
    close(g.positions[74], 0.0) &&
    close(g.positions[75], 0.0) &&
    close(g.positions[76], 10.0) &&
    close(g.positions[77], 0.0) &&
    close(g.positions[78], 10.0) &&
    close(g.positions[79], 10.0) &&
    close(g.positions[80], 2.0) &&
    close(g.positions[81], 0.0) &&
    close(g.positions[82], 10.0) &&
    close(g.positions[83], 0.0) &&
    close(g.positions[84], 0.0) &&
    close(g.positions[85], 10.0) &&
    close(g.positions[86], 2.0) &&
    close(g.positions[87], 10.0) &&
    close(g.positions[88], 10.0) &&
    close(g.positions[89], 2.0),
    content="true",
  )
}

test "ExtrudeGeometry:UV 与 WorldUVGenerator 一致(r186 实跑对拍)" {
  let g = @geometries.extrude(
    [square_shape(0.0, 0.0, 10.0, 10.0)],
    depth=2.0,
    steps=1,
    bevel_enabled=false,
  )
  // 盖 uv = 顶点 xy 原值:底 2 三角 + 顶 2 三角
  let lid_uv = [
    0.0, 0.0, 0.0, 10.0, 10.0, 10.0, 10.0, 10.0, 10.0, 0.0, 0.0, 0.0, 10.0,
    10.0, 0.0, 10.0, 0.0, 0.0, 0.0, 0.0, 10.0, 0.0, 10.0, 10.0,
  ]
  let lid_ok = {
    let mut ok = true
    for i in 0..<24 {
      if !close(g.uvs[i], lid_uv[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(lid_ok, content="true")
  // 首/次侧四边形 uv:x 分支(|Δy|<|Δx|),v = 1−z
  let side_uv = [
    0.0, 1.0, 10.0, 1.0, 0.0, -1.0, 10.0, 1.0, 10.0, -1.0, 0.0, -1.0, 0.0,
    1.0, 10.0, 1.0, 0.0, -1.0, 10.0, 1.0, 10.0, -1.0, 0.0, -1.0,
  ]
  let side_ok = {
    let mut ok = true
    for i in 0..<24 {
      if !close(g.uvs[24 + i], side_uv[i]) {
        ok = false
      }
    }
    ok
  }
  debug_inspect(side_ok, content="true")
  // 末侧四边形(y 主轴分支:|Δy|≥|Δx| → u 取 y)
  debug_inspect(close(g.uvs[48], 10.0) && close(g.uvs[49], 1.0), content="true")
  debug_inspect(close(g.uvs[50], 0.0) && close(g.uvs[51], 1.0), content="true")
  debug_inspect(close(g.uvs[52], 10.0) && close(g.uvs[53], -1.0), content="true")
}

test "ExtrudeGeometry:bevel 面数公式与收缩层顶点(r186 实跑对拍)" {
  // bevelSegments=2:侧 4×(1+2×2)×6=120 + 盖 12 = 132 顶点
  let g = @geometries.extrude(
    [square_shape(0.0, 0.0, 10.0, 10.0)],
    depth=2.0,
    steps=1,
    bevel_enabled=true,
    bevel_thickness=Some(0.4),
    bevel_size=Some(0.3),
    bevel_segments=2,
  )
  debug_inspect(g.positions.length(), content="396")
  debug_inspect(g.uvs.length(), content="264")
  // 首顶点 = 前置 bevel 层 b=0(t=0:bs=0,z=bt):contour 原点 (0,0) @z=-0.4
  debug_inspect(
    loose(g.positions[0], 0.0) &&
    loose(g.positions[1], 0.0) &&
    loose(g.positions[2], -0.4),
    content="true",
  )
  // 首侧四边形 (v3,v2,v3@层1):(0,0,-0.4),(10,0,-0.4),
  // (0.3×(−√2/2), 0.3×(−√2/2), −0.4×cos(π/4))
  debug_inspect(
    loose(g.positions[36], 0.0) &&
    loose(g.positions[37], 0.0) &&
    loose(g.positions[38], -0.4) &&
    loose(g.positions[39], 10.0) &&
    loose(g.positions[40], 0.0) &&
    loose(g.positions[41], -0.4),
    content="true",
  )
  debug_inspect(
    loose(g.positions[42], -0.2121320366859436) &&
    loose(g.positions[43], -0.2121320366859436) &&
    loose(g.positions[44], -0.2828427255153656),
    content="true",
  )
  // bevelSegments=3(bevel 面数公式:4×(1+6)×6+12=180 顶点)
  let g3 = @geometries.extrude(
    [square_shape(0.0, 0.0, 10.0, 10.0)],
    depth=2.0,
    steps=1,
    bevel_enabled=true,
    bevel_thickness=Some(0.2),
    bevel_size=Some(0.1),
    bevel_segments=3,
  )
  debug_inspect(g3.positions.length(), content="540")
  debug_inspect(g3.uvs.length(), content="360")
}

test "ExtrudeGeometry:沿曲线 path 挤出(r186 实跑对拍)" {
  let path = @extras.LineCurve3::new(
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(0.0, 10.0, 0.0),
  )
  let g = @geometries.extrude_along_path(
    [square_shape(-1.0, -1.0, 1.0, 1.0)],
    path,
    steps=2,
    bevel_enabled=false,
  )
  // 公式:盖 2×2×3 + 侧 4×2×6 = 60 顶点(bevel 沿路径强制关闭)
  debug_inspect(g.positions.length(), content="180")
  // 首顶点 = extrudePts[0] + n0×vert.x + b0×vert.y,直线 +Y 的
  // Frenet 首:n0=(0,0,−1)、b0=(−1,0,0) → vert(1,−1) ⇒ (1,0,1)
  debug_inspect(
    close(g.positions[0], 1.0) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 1.0),
    content="true",
  )
  debug_inspect(
    close(g.positions[3], -1.0) &&
    close(g.positions[4], 0.0) &&
    close(g.positions[5], 1.0),
    content="true",
  )
  debug_inspect(
    close(g.positions[6], -1.0) &&
    close(g.positions[7], 0.0) &&
    close(g.positions[8], -1.0),
    content="true",
  )
}

test "TubeGeometry:直线管顶点-索引-uv 公式锁(r186 实跑对拍)" {
  let path = @extras.LineCurve3::new(
    @math3d.Vector3::new(0.0, 0.0, 0.0),
    @math3d.Vector3::new(0.0, 10.0, 0.0),
  )
  let g = @geometries.tube(path, 8, 2.0, 8, false)
  // 公式:(tubular+1)×(radial+1)=81 顶点;tubular×radial×6=384 索引
  debug_inspect(g.positions.length(), content="243")
  debug_inspect(g.normals.length(), content="243")
  debug_inspect(g.uvs.length(), content="162")
  debug_inspect(g.indices.length(), content="384")
  // 首环:cos=−1/sin=0 起,逐 j 转 2π
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 2.0),
    content="true",
  )
  debug_inspect(
    loose(g.positions[3], -1.4142135623730951) &&
    close(g.positions[4], 0.0) &&
    loose(g.positions[5], 1.4142135623730951),
    content="true",
  )
  debug_inspect(
    loose(g.positions[6], -2.0) &&
    close(g.positions[7], 0.0) &&
    loose(g.positions[8], 1.2246467991473532e-16),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) &&
    close(g.normals[1], 0.0) &&
    close(g.normals[2], 1.0) &&
    loose(g.normals[3], -0.7071067811865476) &&
    close(g.normals[4], 0.0) &&
    loose(g.normals[5], 0.7071067811865476),
    content="true",
  )
  // uv:u=i/tubular、v=j/radial
  debug_inspect(
    close(g.uvs[0], 0.0) &&
    close(g.uvs[1], 0.0) &&
    close(g.uvs[2], 0.0) &&
    close(g.uvs[3], 0.125) &&
    close(g.uvs[4], 0.0) &&
    close(g.uvs[5], 0.25),
    content="true",
  )
  // 索引:首四边形 (a,b,d),(b,c,d) = (0,9,1),(9,10,1);末 (70,79,71),(79,80,71)
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 9U &&
    g.indices[2] == 1U &&
    g.indices[3] == 9U &&
    g.indices[4] == 10U &&
    g.indices[5] == 1U,
    content="true",
  )
  debug_inspect(
    g.indices[378] == 70U &&
    g.indices[379] == 79U &&
    g.indices[380] == 71U &&
    g.indices[381] == 79U &&
    g.indices[382] == 80U &&
    g.indices[383] == 71U,
    content="true",
  )
  // 第二环首顶点:P=getPointAt(1/8)=(0,1.25,0) + 2×(0,0,1)
  debug_inspect(
    close(g.positions[27], 0.0) &&
    close(g.positions[28], 1.25) &&
    close(g.positions[29], 2.0),
    content="true",
  )
}

test "TubeGeometry:closed 环管首末环复制(r186 实跑对拍)" {
  let pts : Array[@math3d.Vector3] = [
    @math3d.Vector3::new(-5.0, 0.0, -5.0),
    @math3d.Vector3::new(5.0, 0.0, -5.0),
    @math3d.Vector3::new(5.0, 0.0, 5.0),
    @math3d.Vector3::new(-5.0, 0.0, 5.0),
  ]
  let curve = @extras.CatmullRomCurve3::new(
    pts,
    closed=true,
    curve_type=@extras.CatmullRom,
    tension=0.5,
  )
  let g = @geometries.tube(curve, 16, 1.0, 6, true)
  // 公式同开管:(16+1)×(6+1)=119 顶点;16×6×6=576 索引
  debug_inspect(g.positions.length(), content="357")
  debug_inspect(g.indices.length(), content="576")
  // closed:末环复制首环顶点(uv 不同)
  debug_inspect(
    close(g.positions[0], -5.0) &&
    close(g.positions[1], 1.0) &&
    close(g.positions[2], -5.0),
    content="true",
  )
  debug_inspect(
    close(g.positions[354], -5.0) &&
    close(g.positions[355], 1.0) &&
    close(g.positions[356], -5.0),
    content="true",
  )
  // 末顶点 uv=(1,1) 而首顶点 uv=(0,0)
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 0.0), content="true")
  debug_inspect(close(g.uvs[236], 1.0) && close(g.uvs[237], 1.0), content="true")
}

test "TubeGeometry:CatmullRomCurve3 首帧与首顶点(r186 实跑对拍)" {
  let pts : Array[@math3d.Vector3] = [
    @math3d.Vector3::new(-5.0, 0.0, -5.0),
    @math3d.Vector3::new(5.0, 0.0, -5.0),
    @math3d.Vector3::new(5.0, 0.0, 5.0),
    @math3d.Vector3::new(-5.0, 0.0, 5.0),
  ]
  let curve = @extras.CatmullRomCurve3::new(
    pts,
    closed=false,
    curve_type=@extras.CatmullRom,
    tension=0.5,
  )
  // 首帧(开曲线):frames 为 JS double 全精度
  let frames = curve.compute_frenet_frames(8, false)
  debug_inspect(
    tclose3(frames.tangents[0], 0.9999999887601203, 0.0, -0.00014993251530503166),
    content="true",
  )
  debug_inspect(
    tclose3(frames.normals[0], 0.0, -1.0, 0.0),
    content="true",
  )
  debug_inspect(
    tclose3(
      frames.binormals[0],
      -0.00014993251530503166,
      0.0,
      -0.9999999887601203,
    ),
    content="true",
  )
  // 首顶点:P(−5,0,−5) + radius×normal(j=0:cos=−1 → normal=−n0=(0,1,0))
  let g = @geometries.tube(curve, 8, 2.0, 6, false)
  debug_inspect(
    close(g.positions[0], -5.0) &&
    close(g.positions[1], 2.0) &&
    close(g.positions[2], -5.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) && close(g.normals[1], 1.0) && close(g.normals[2], 0.0),
    content="true",
  )
  // 闭曲线帧:扭转乘子均摊后 n0 与 n_segments 同向对齐
  let closed_curve = @extras.CatmullRomCurve3::new(
    pts,
    closed=true,
    curve_type=@extras.CatmullRom,
    tension=0.5,
  )
  let fc = closed_curve.compute_frenet_frames(8, true)
  debug_inspect(tclose3(fc.normals[0], 0.0, -1.0, 0.0), content="true")
  debug_inspect(tclose3(fc.normals[8], 0.0, -1.0, 0.0), content="true")
}
