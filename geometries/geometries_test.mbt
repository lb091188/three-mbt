// geometries 包黑盒测试:与 three.js 参照实现逐数值核对(公式、常数、边界分支)。

///| 浮点近似相等辅助(1e-9)
fn close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 0.000000001
}

///|
test "cylinder(5,5,20,32,1) 拓扑:66 侧面顶点 + 上下端盖 65×2,索引 384" {
  let g = @geometries.cylinder(
    5.0, 5.0, 20.0, 32, 1, false, 0.0, 6.283185307179586,
  )
  debug_inspect(g.positions.length(), content="588")
  debug_inspect(g.normals.length(), content="588")
  debug_inspect(g.uvs.length(), content="392")
  debug_inspect(g.indices.length(), content="384")
}

///|
test "cylinder 侧面数值:顶点/法线/uv/索引首三角" {
  let g = @geometries.cylinder(
    5.0, 5.0, 20.0, 32, 1, false, 0.0, 6.283185307179586,
  )
  // 顶点 0:theta=0 → (0, 10, 5),normal = normalize(0,0,1),uv = (0,1)
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 10.0) &&
    close(g.positions[2], 5.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) && close(g.normals[1], 0.0) && close(g.normals[2], 1.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 1.0), content="true")
  // 顶点 33(底行 x=0):(0, -10, 5),uv = (0, 0)
  debug_inspect(
    close(g.positions[99], 0.0) &&
    close(g.positions[100], -10.0) &&
    close(g.positions[101], 5.0),
    content="true",
  )
  debug_inspect(close(g.uvs[66], 0.0) && close(g.uvs[67], 0.0), content="true")
  // 首三角 a,b,d = 0,33,1
  debug_inspect(g.indices[0] == 0U, content="true")
  debug_inspect(g.indices[1] == 33U, content="true")
  debug_inspect(g.indices[2] == 1U, content="true")
}

///|
test "cylinder 端盖:中心顶点 normal=(0,±1,0)、uv=(0.5,0.5)、扇面索引" {
  let g = @geometries.cylinder(
    5.0, 5.0, 20.0, 32, 1, false, 0.0, 6.283185307179586,
  )
  // 顶点 66 = 顶盖首中心顶点
  debug_inspect(
    close(g.positions[198], 0.0) &&
    close(g.positions[199], 10.0) &&
    close(g.positions[200], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[198], 0.0) &&
    close(g.normals[199], 1.0) &&
    close(g.normals[200], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[132], 0.5) && close(g.uvs[133], 0.5), content="true")
  // torso 192 索引后,顶盖首扇面 (i, i+1, c) = (98, 99, 66)
  debug_inspect(g.indices[192] == 98U, content="true")
  debug_inspect(g.indices[193] == 99U, content="true")
  debug_inspect(g.indices[194] == 66U, content="true")
}

///|
test "cone(1,1,4,1,open):顶半径 0 裁剪顶行三角,只余 b,c,d" {
  let g = @geometries.cone(
    1.0, 1.0, 4, 1, true, 0.0, 6.283185307179586,
  )
  debug_inspect(g.positions.length(), content="30")
  debug_inspect(g.uvs.length(), content="20")
  debug_inspect(g.indices.length(), content="12")
  // 顶点 0(尖):radius=0 → (0, 0.5, 0)
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.5) &&
    close(g.positions[2], 0.0),
    content="true",
  )
  // 顶点 5(底行 x=0):(0, -0.5, 1)
  debug_inspect(
    close(g.positions[15], 0.0) &&
    close(g.positions[16], -0.5) &&
    close(g.positions[17], 1.0),
    content="true",
  )
  // 底行法线:normalize(0, slope=1, 1) = (0, √2/2, √2/2)
  debug_inspect(
    close(g.normals[15], 0.0) &&
    close(g.normals[16], 0.7071067811865476) &&
    close(g.normals[17], 0.7071067811865476),
    content="true",
  )
  // 首三角 b,c,d = 5,6,1
  debug_inspect(g.indices[0] == 5U, content="true")
  debug_inspect(g.indices[1] == 6U, content="true")
  debug_inspect(g.indices[2] == 1U, content="true")
}

///|
test "sphere(1,4,2) 拓扑与极点 uv 偏移" {
  let g = @geometries.sphere(
    1.0, 4, 2, 0.0, 6.283185307179586, 0.0, 3.141592653589793,
  )
  debug_inspect(g.positions.length(), content="45")
  debug_inspect(g.uvs.length(), content="30")
  // iy=0 只出 b,c,d;iy=1(=height-1,thetaEnd=π)只出 a,b,d → 8 三角
  debug_inspect(g.indices.length(), content="24")
  // 顶点 0(北极):theta=0 → (0,1,0),uv=(0+0.5/4, 1)
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 1.0) &&
    close(g.positions[2], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.0) &&
    close(g.normals[1], 1.0) &&
    close(g.normals[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.125) && close(g.uvs[1], 1.0), content="true")
  // 顶点 5(赤道 ix=0):(-1,0,0),uv=(0,0.5)
  debug_inspect(
    close(g.positions[15], -1.0) &&
    close(g.positions[16], 0.0) &&
    close(g.positions[17], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[10], 0.0) && close(g.uvs[11], 0.5), content="true")
  // 顶点 10(南极):(0,-1,0),uv=(-0.125, 0)
  debug_inspect(
    close(g.positions[30], 0.0) &&
    close(g.positions[31], -1.0) &&
    close(g.positions[32], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[20], -0.125) && close(g.uvs[21], 0.0), content="true")
  // 首三角 b,c,d = 0,5,6;iy=1 首三角 a,b,d = 6,5,11
  debug_inspect(
    g.indices[0] == 0U && g.indices[1] == 5U && g.indices[2] == 6U,
    content="true",
  )
  debug_inspect(
    g.indices[12] == 6U && g.indices[13] == 5U && g.indices[14] == 11U,
    content="true",
  )
}

///|
test "sphere 段数下限钳制:width<3 → 3、height<2 → 2" {
  let g = @geometries.sphere(
    1.0, 1, 1, 0.0, 6.283185307179586, 0.0, 3.141592653589793,
  )
  // 3×2 钳制后顶点 3 行 × 4 列 = 12
  debug_inspect(g.positions.length(), content="36")
  debug_inspect(g.uvs.length(), content="24")
}

///|
test "circle(1,4,0,π/2) 扇形数值" {
  let g = @geometries.circle(
    1.0, 4, 0.0, 1.5707963267948966,
  )
  debug_inspect(g.positions.length(), content="18")
  debug_inspect(g.uvs.length(), content="12")
  debug_inspect(g.indices.length(), content="12")
  // 顶点 1:s=0 → (1, 0, 0)
  debug_inspect(
    close(g.positions[3], 1.0) &&
    close(g.positions[4], 0.0) &&
    close(g.positions[5], 0.0),
    content="true",
  )
  // 法线全 (0,0,1)
  debug_inspect(
    close(g.normals[3], 0.0) &&
    close(g.normals[4], 0.0) &&
    close(g.normals[5], 1.0),
    content="true",
  )
  // 顶点 2:s=1 → π/8:(cos π/8, sin π/8, 0),uv = ((x/r+1)/2, (y/r+1)/2)
  debug_inspect(
    close(g.positions[6], 0.9238795325112867) &&
    close(g.positions[7], 0.3826834323650898) &&
    close(g.positions[8], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.uvs[4], 0.9619397662556434) &&
    close(g.uvs[5], 0.6913417161825449),
    content="true",
  )
  // 顶点 5:s=4 → π/2:(0, 1, 0)
  debug_inspect(
    close(g.positions[15], 0.0) &&
    close(g.positions[16], 1.0) &&
    close(g.positions[17], 0.0),
    content="true",
  )
  // 索引:(i, i+1, 0),i = 1..4
  debug_inspect(
    g.indices[0] == 1U &&
    g.indices[1] == 2U &&
    g.indices[2] == 0U &&
    g.indices[9] == 4U &&
    g.indices[10] == 5U &&
    g.indices[11] == 0U,
    content="true",
  )
}

///|
test "circle 段数下限钳制:segments=2 → 3" {
  let g = @geometries.circle(
    1.0, 2, 0.0, 6.283185307179586,
  )
  // 中心 + 4 边 = 5 顶点
  debug_inspect(g.positions.length(), content="15")
}

///|
test "torus(1,0.4,3,4,π) 拓扑与数值" {
  let g = @geometries.torus(
    1.0, 0.4, 3, 4, 3.141592653589793, 0.0, 6.283185307179586,
  )
  debug_inspect(g.positions.length(), content="60")
  debug_inspect(g.uvs.length(), content="40")
  debug_inspect(g.indices.length(), content="72")
  // 顶点 0(j=0,i=0):v=0,u=0 → (1.4, 0, 0),normal=(1,0,0),uv=(0,0)
  debug_inspect(
    close(g.positions[0], 1.4) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 1.0) &&
    close(g.normals[1], 0.0) &&
    close(g.normals[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 0.0), content="true")
  // 顶点 1(j=0,i=1):u=π/4 → (1.4cos45°, 1.4sin45°, 0),normal=(cos45°, sin45°, 0),uv=(0.25, 0)
  debug_inspect(
    close(g.positions[3], 0.9899494936611666) &&
    close(g.positions[4], 0.9899494936611666) &&
    close(g.positions[5], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[3], 0.7071067811865476) &&
    close(g.normals[4], 0.7071067811865476) &&
    close(g.normals[5], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[2], 0.25) && close(g.uvs[3], 0.0), content="true")
  // 顶点 5(j=1,i=0):v=2π/3 → (0.8, 0, 0.4·sin(2π/3)),normal=(-0.5, 0, sin(2π/3)),uv=(0, 1/3)
  debug_inspect(
    close(g.positions[15], 0.8) &&
    close(g.positions[16], 0.0) &&
    close(g.positions[17], 0.34641016151377546),
    content="true",
  )
  debug_inspect(
    close(g.normals[15], -0.5) &&
    close(g.normals[16], 0.0) &&
    close(g.normals[17], 0.8660254037844386),
    content="true",
  )
  debug_inspect(close(g.uvs[10], 0.0) && close(g.uvs[11], 0.3333333333333333), content="true")
  // 首四边形(j=1,i=1):a=5,b=0,d=6 然后 b,c,d = 0,1,6
  debug_inspect(
    g.indices[0] == 5U &&
    g.indices[1] == 0U &&
    g.indices[2] == 6U &&
    g.indices[3] == 0U &&
    g.indices[4] == 1U &&
    g.indices[5] == 6U,
    content="true",
  )
}

///|
test "core 既有几何生成 uv(three.js 同布局;空几何无)" {
  // box:24 顶点 ×2 = 48;plane:4 顶点 ×2 = 8(A1 起带贴图管线,UV 必备)
  debug_inspect(@core.BufferGeometry::box(1.0, 1.0, 1.0).uvs.length(), content="48")
  debug_inspect(@core.BufferGeometry::plane(2.0, 2.0).uvs.length(), content="8")
  debug_inspect(@core.BufferGeometry::empty().uvs.length(), content="0")
  // 顶点色属性:生成器不产出,留空由管线层补白
  debug_inspect(@core.BufferGeometry::box(1.0, 1.0, 1.0).colors.length(), content="0")
}

///| 法线数组逐项归一断言辅助(|n|-1 < 1e-9)
fn all_unit_normals(normals : Array[Double]) -> Bool {
  let mut ok = true
  for i in 0..<(normals.length() / 3) {
    let x = normals[i * 3]
    let y = normals[i * 3 + 1]
    let z = normals[i * 3 + 2]
    if (x * x + y * y + z * z - 1.0).abs() > 0.000000001 {
      ok = false
      break
    }
  }
  ok
}

///| uv 值域断言辅助(全部分量落在 [lo,hi])
fn uvs_in_range(uvs : Array[Double], lo : Double, hi : Double) -> Bool {
  let mut ok = true
  for v in uvs {
    if v < lo || v > hi {
      ok = false
      break
    }
  }
  ok
}

///|
test "tetrahedron(1,0):4 面 12 顶点非索引,首面坐标/平面法线/球面 uv 数值锁" {
  let g = @geometries.tetrahedron(1.0, 0)
  debug_inspect(g.positions.length(), content="36")
  debug_inspect(g.uvs.length(), content="24")
  // 非索引几何:indices 恒空
  debug_inspect(g.indices.length(), content="0")
  // 首面推进序 (b,c,a) = v1,v0,v2;顶点 0 = (-1,-1,1)/√3
  debug_inspect(
    close(g.positions[0], -0.5773502691896258) &&
    close(g.positions[1], -0.5773502691896258) &&
    close(g.positions[2], 0.5773502691896258),
    content="true",
  )
  // detail=0 平面法线:normalize((c-b)×(a-b)) = (-1,1,1)/√3(末位 ulp 与直除略异)
  debug_inspect(
    close(g.normals[0], -0.5773502691896257) &&
    close(g.normals[1], 0.5773502691896257) &&
    close(g.normals[2], 0.5773502691896257),
    content="true",
  )
  // 球面 uv:azimuth=π/4→u=0.625;inclination=atan2(1,√2)/π → 1-v=0.3040867…
  debug_inspect(close(g.uvs[0], 0.625) && close(g.uvs[1], 0.3040867239846964), content="true")
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, 0.0, 1.0), content="true")
}

///|
test "octahedron(1,0):8 面 24 顶点,极点 uv 修正 0.875,首面法线 (1,1,1)/√3" {
  let g = @geometries.octahedron(1.0, 0)
  debug_inspect(g.positions.length(), content="72")
  debug_inspect(g.uvs.length(), content="48")
  debug_inspect(g.indices.length(), content="0")
  // 首面 (0,2,4) 推进 (b,c,a) = v2,v4,v0 → 顶点 0 = (0,1,0)(+Y 极点)
  debug_inspect(
    close(g.positions[0], 0.0) && close(g.positions[1], 1.0) && close(g.positions[2], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 0.5773502691896258) &&
    close(g.normals[1], 0.5773502691896258) &&
    close(g.normals[2], 0.5773502691896258),
    content="true",
  )
  // 极点 correctUV:x=z=0 → u 取面质心方位角 3π/4 → 0.875;v=1(极点即北纬)
  debug_inspect(close(g.uvs[0], 0.875) && close(g.uvs[1], 1.0), content="true")
  debug_inspect(all_unit_normals(g.normals), content="true")
}

///|
test "dodecahedron(1,0):12 面 36 三角 108 顶点,黄金比例首顶点/uv 数值锁" {
  let g = @geometries.dodecahedron(1.0, 0)
  debug_inspect(g.positions.length(), content="324")
  debug_inspect(g.uvs.length(), content="216")
  // 首面 (3,11,7) 推进 (b,c,a) → 顶点 0 = v11 = (0,r,t)/√3(r²+t²=3)
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.35682208977308993) &&
    close(g.positions[2], 0.9341723589627158),
    content="true",
  )
  // azimuth=atan2(t,r)=π/2→u=0.75;inclination 负(北纬)→ 1-v=0.6161397…
  debug_inspect(close(g.uvs[0], 0.75) && close(g.uvs[1], 0.616139763599385), content="true")
  debug_inspect(all_unit_normals(g.normals), content="true")
}

///|
test "icosahedron(1,0):20 面 60 顶点,黄金比例坐标/uv/平面法线锁" {
  let g = @geometries.icosahedron(1.0, 0)
  debug_inspect(g.positions.length(), content="180")
  debug_inspect(g.uvs.length(), content="120")
  // 首面 (0,11,5) 推进 (b,c,a) → 顶点 0 = v11 = (-t,0,1)/√(1+t²),t=φ=1.618…
  debug_inspect(
    close(g.positions[0], -0.85065080835204) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 0.5257311121191336),
    content="true",
  )
  // 单位球:|v0|=1
  debug_inspect(
    close(
      (g.positions[0] * g.positions[0] +
      g.positions[1] * g.positions[1] +
      g.positions[2] * g.positions[2]).sqrt(),
      1.0,
    ),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.5881040955873917) && close(g.uvs[1], 0.5), content="true")
  // 平面法线 ≈ (-1,1,1)/√3(叉积路径,末位 ulp 略异)
  debug_inspect(
    close(g.normals[0], -0.5773502691896257) &&
    close(g.normals[1], 0.5773502691896257) &&
    close(g.normals[2], 0.5773502691896257),
    content="true",
  )
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, 0.0, 2.0), content="true")
}

///|
test "icosahedron detail=1 细分 80 面 240 顶点光滑法线;radius=2 数值锁" {
  let g = @geometries.icosahedron(1.0, 1)
  // 20 面 ×(detail+1)² = 80 三角 × 3 顶点
  debug_inspect(g.positions.length(), content="720")
  debug_inspect(g.uvs.length(), content="480")
  // 首顶点 = 首面 (0,11,5) 细分首三角 (v[0][1],v[1][0],v[0][0]) 的 v[0][1]
  // = mid(a,b) = mid(v0,v11) = ((-1-t)/2, t/2, 0.5) 归一
  debug_inspect(
    close(g.positions[0], -0.8090169943749475) &&
    close(g.positions[1], 0.5) &&
    close(g.positions[2], 0.3090169943749474),
    content="true",
  )
  // detail>0 光滑法线 = 位置归一(normals == positions)
  debug_inspect(
    close(g.normals[0], g.positions[0]) &&
    close(g.normals[1], g.positions[1]) &&
    close(g.normals[2], g.positions[2]),
    content="true",
  )
  debug_inspect(all_unit_normals(g.normals), content="true")
  // radius=2:顶点 0 = (-t,0,1)/√(1+t²)×2
  let g2 = @geometries.icosahedron(2.0, 0)
  debug_inspect(
    close(g2.positions[0], -1.70130161670408) &&
    close(g2.positions[1], 0.0) &&
    close(g2.positions[2], 1.0514622242382672),
    content="true",
  )
}

///|
test "polyhedron 三入参直调与薄壳一致性(以八面体顶点/索引表直喂)" {
  let verts : Array[Double] = [
    1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0,
    1.0, 0.0, 0.0, -1.0,
  ]
  let tris : Array[UInt] = [
    0U, 2U, 4U, 0U, 4U, 3U, 0U, 3U, 5U, 0U, 5U, 2U, 1U, 2U, 5U, 1U, 5U, 3U,
    1U, 3U, 4U, 1U, 4U, 2U,
  ]
  let g = @geometries.polyhedron(verts, tris, 1.0, 0)
  let shell = @geometries.octahedron(1.0, 0)
  let mut same = g.positions.length() == shell.positions.length()
  if same {
    for i in 0..<g.positions.length() {
      if !close(g.positions[i], shell.positions[i]) {
        same = false
        break
      }
    }
  }
  debug_inspect(same, content="true")
  debug_inspect(g.positions.length(), content="72")
}

///|
test "ring(0.5,1,4,2,0,π/2):拓扑与内外半径顶点/uv 数值锁" {
  let g = @geometries.ring(0.5, 1.0, 4, 2, 0.0, 1.5707963267948966)
  // (θ+1)×(φ+1) = 5×3 顶点;φ×θ×2 三角
  debug_inspect(g.positions.length(), content="45")
  debug_inspect(g.uvs.length(), content="30")
  debug_inspect(g.indices.length(), content="48")
  // 顶点 0(内半径 θ=0):(0.5,0,0),uv=((0.5+1)/2,0.5)
  debug_inspect(
    close(g.positions[0], 0.5) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.75) && close(g.uvs[1], 0.5), content="true")
  // 顶点 1(内半径 θ=π/8):(0.5cos π/8, 0.5sin π/8, 0)
  debug_inspect(
    close(g.positions[3], 0.46193976625564337) &&
    close(g.positions[4], 0.1913417161825449) &&
    close(g.positions[5], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.uvs[2], 0.7309698831278217) && close(g.uvs[3], 0.5956708580912724),
    content="true",
  )
  // 顶点 5(j=1 行半径 0.75):(0.75,0,0),uv=0.875;顶点 10(外半径):(1,0,0),uv=1
  debug_inspect(
    close(g.positions[15], 0.75) &&
    close(g.positions[16], 0.0) &&
    close(g.positions[17], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[10], 0.875), content="true")
  debug_inspect(
    close(g.positions[30], 1.0) &&
    close(g.positions[31], 0.0) &&
    close(g.positions[32], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[20], 1.0) && close(g.uvs[21], 0.5), content="true")
  // 法线恒 +Z
  debug_inspect(
    close(g.normals[0], 0.0) && close(g.normals[1], 0.0) && close(g.normals[2], 1.0),
    content="true",
  )
  // 首四边形 (a,b,d)+(b,c,d) = 0,5,1,5,6,1
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 5U &&
    g.indices[2] == 1U &&
    g.indices[3] == 5U &&
    g.indices[4] == 6U &&
    g.indices[5] == 1U,
    content="true",
  )
  debug_inspect(uvs_in_range(g.uvs, 0.0, 1.0), content="true")
  // 段数下限钳制:theta<3→3、phi<1→1 → (3+1)×(1+1)=8 顶点
  let gc = @geometries.ring(1.0, 2.0, 2, 0, 0.0, 6.283185307179586)
  debug_inspect(gc.positions.length(), content="24")
}

///|
test "lathe 两点母线:顶点/切向法线/uv/索引数值锁 + phi_length 钳制" {
  let pts : Array[@math3d.Vector2] = [
    @math3d.Vector2::new(0.5, 0.0), @math3d.Vector2::new(1.0, 1.0),
  ]
  let g = @geometries.lathe(pts, 4, 0.0, 6.283185307179586)
  // (segments+1)×点数 = 5×2 顶点;segments×(点数-1)×2 三角
  debug_inspect(g.positions.length(), content="30")
  debug_inspect(g.uvs.length(), content="20")
  debug_inspect(g.indices.length(), content="24")
  // 顶点 0(φ=0,母线点 (0.5,0)):(0,0,0.5),uv=(0,0)
  debug_inspect(
    close(g.positions[0], 0.0) &&
    close(g.positions[1], 0.0) &&
    close(g.positions[2], 0.5),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 0.0), content="true")
  // 切向法线 (dy,-dx)/|(1,-0.5)| 旋到 φ=0:x 分量落 z → (0,-0.4472,0.8944)
  debug_inspect(
    close(g.normals[0], 0.0) &&
    close(g.normals[1], -0.4472135954999579) &&
    close(g.normals[2], 0.8944271909999159),
    content="true",
  )
  // φ=π/2 行(i=1)首顶点:(0.5,0,0)(cos π/2≈6.1e-17),uv=(0.25,0)
  debug_inspect(
    close(g.positions[6], 0.5) &&
    close(g.positions[7], 0.0) &&
    close(g.positions[8], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[4], 0.25) && close(g.uvs[5], 0.0), content="true")
  // 末行(j=点数-1)法线为未归一 prevNormal (1,-0.5,0) 的旋转变体,长度 √1.25
  // ——r186 现行实现自带的量纲瑕疵,同式保留(见 lathe.mbt 头注释)
  debug_inspect(
    close(g.normals[3], 0.0) &&
    close(g.normals[4], -0.5) &&
    close(g.normals[5], 1.0),
    content="true",
  )
  let last_len = (
    g.normals[3] * g.normals[3] +
    g.normals[4] * g.normals[4] +
    g.normals[5] * g.normals[5]
  ).sqrt()
  debug_inspect(close(last_len, 1.118033988749895), content="true")
  // 首四边形 (a,b,d)+(c,d,b) = 0,2,1,3,1,2
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 2U &&
    g.indices[2] == 1U &&
    g.indices[3] == 3U &&
    g.indices[4] == 1U &&
    g.indices[5] == 2U,
    content="true",
  )
  // phi_length>2π 钳到 2π:末环(i=segments)与首环坐标一致
  let gc = @geometries.lathe(pts, 4, 0.0, 10.0)
  debug_inspect(gc.positions.length(), content="30")
  debug_inspect(
    close(gc.positions[24], 0.0) &&
    close(gc.positions[25], 0.0) &&
    close(gc.positions[26], 0.5),
    content="true",
  )
}

///|
test "capsule(1,1,4,8,1):拓扑/极点/总高/弧长 v/uv 半格偏移锁" {
  let g = @geometries.capsule(1.0, 1.0, 4, 8, 1)
  // 行数 = cap×2+heightSeg = 9 → 10 行 ×(radial+1)=9 顶点
  debug_inspect(g.positions.length(), content="270")
  debug_inspect(g.uvs.length(), content="180")
  debug_inspect(g.indices.length(), content="432")
  // 底极点行:y=-h/2-r=-1.5,法线 (0,-1,0),uv u 偏移 +0.5/8
  debug_inspect(close(g.positions[1], -1.5), content="true")
  debug_inspect(
    close(g.normals[0], 0.0) && close(g.normals[1], -1.0) && close(g.normals[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0625) && close(g.uvs[1], 0.0), content="true")
  // 中段首行(iy=4,顶点 36):(-1,-0.5,0),v = (π/2)/(π+1)
  debug_inspect(
    close(g.positions[108], -1.0) &&
    close(g.positions[109], -0.5) &&
    close(g.positions[110], 0.0),
    content="true",
  )
  debug_inspect(
    close(g.normals[108], -1.0) &&
    close(g.normals[109], 0.0) &&
    close(g.normals[110], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[72], 0.0) && close(g.uvs[73], 0.37927349649738806), content="true")
  // 顶极点行(顶点 81):y=+1.5,uv u 偏移 -0.5/8、v=1;总高 = height+2r = 3
  debug_inspect(close(g.positions[244], 1.5), content="true")
  debug_inspect(close(g.uvs[162], -0.0625) && close(g.uvs[163], 1.0), content="true")
  debug_inspect(close(g.positions[244] - g.positions[1], 3.0), content="true")
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, -0.0625, 1.0625), content="true")
}

///|
test "torus_knot(1,0.4,4,2,2,3):拓扑与 t=0 曲线点/正交基数值锁" {
  let g = @geometries.torus_knot(1.0, 0.4, 4, 2, 2, 3)
  // (tubular+1)×(radial+1) = 5×3 顶点;tubular×radial×2 三角
  debug_inspect(g.positions.length(), content="45")
  debug_inspect(g.uvs.length(), content="30")
  debug_inspect(g.indices.length(), content="48")
  // t=0 曲线点 P1=(1.5,0,0);首顶点 = P1 - tube·N̂(N̂ 由 P1/P2 正交基定出)
  debug_inspect(
    close(g.positions[0], 1.1000122498441418) &&
    close(g.positions[1], -0.0027999514172262416) &&
    close(g.positions[2], -0.0013999990414200576),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], -0.9999693753896455) &&
    close(g.normals[1], -0.006999878543065604) &&
    close(g.normals[2], -0.003499997603550144),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 0.0), content="true")
  // 首四边形(j=1,i=1):a=0,b=3,d=1 / b,c,d=3,4,1
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 3U &&
    g.indices[2] == 1U &&
    g.indices[3] == 3U &&
    g.indices[4] == 4U &&
    g.indices[5] == 1U,
    content="true",
  )
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, 0.0, 1.0), content="true")
}

///| 手工双三角形夹具:共面对与直角折面对;两三角以一致绕序反向遍历共享边
///| (有向哈希配对的前提,同向遍历在 r186 同样配不上对)
fn tri_pair_positions(folded : Bool) -> Array[Double] {
  if folded {
    [
      0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, // A:+Z 平面,法线 (0,0,1)
      0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, // B:折起 90°,法线 (0,1,0);共享边反向遍历
    ]
  } else {
    [
      0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, // A:+Z 平面
      1.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0, // B:同平面,共享边 (1,0,0)-(0,1,0) 反向遍历
    ]
  }
}

///|
test "edges:共面共享边被默认阈值抑制,只出 4 条边界边(非索引路径)" {
  let g = @core.BufferGeometry::from_positions(tri_pair_positions(false))
  let e = @geometries.edges(g, 1.0)
  // 6 条有向边 - 共享边配对消费(点积 1 > cos1°) - 2 条重复登记 = 4 条边界边 ×2 端点 ×3 分量
  debug_inspect(e.positions.length(), content="24")
  debug_inspect(e.normals.length(), content="0")
  debug_inspect(e.indices.length(), content="0")
}

///|
test "edges:直角折面共享边过阈值输出(5 边);threshold 100° 抑制(4 边)、90° 恰达界输出" {
  let g = @core.BufferGeometry::from_positions(tri_pair_positions(true))
  // 两面法线 (0,0,1)·(0,1,0)=0 ≤ cos(1°) → 共享边输出:4 边界 + 1 共享 = 5 边
  debug_inspect(@geometries.edges(g, 1.0).positions.length(), content="30")
  // 阈值 100°:cos(100°)<0,点积 0 不满足 → 共享边抑制,4 边
  debug_inspect(@geometries.edges(g, 100.0).positions.length(), content="24")
  // 阈值 90°:cos(90°)≈6.1e-17,点积 0 ≤ 该值(r186 用 ≤)→ 边界情形仍输出
  debug_inspect(@geometries.edges(g, 90.0).positions.length(), content="30")
}

///|
test "edges:box 全 12 条棱输出;哈希重合退化三角跳过;索引化路径" {
  // box:12 棱均被两正交邻面共享(90°>1°)→ 全部输出,24 端点 ×3
  let box = @core.BufferGeometry::box(1.0, 1.0, 1.0)
  debug_inspect(@geometries.edges(box, 1.0).positions.length(), content="72")
  // 退化三角(重复顶点哈希重合):整体跳过,零输出
  let deg = @core.BufferGeometry::from_positions([
    0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0,
  ])
  debug_inspect(@geometries.edges(deg, 1.0).positions.length(), content="0")
}

///|
test "wireframe:box 18 条唯一边展开(12 棱+6 面对角线);plane 对角线共享 5 边;非索引路径" {
  // box:WireframeGeometry 输出全部三角边 —— 12 条棱(相邻面共享去重)+
  // 6 条面内对角线(每面 1 条)= 18 边 ×2 端点 ×3 分量
  // (只出 12 条棱的是 EdgesGeometry 的阈值语义,见上一测)
  debug_inspect(
    @geometries.wireframe(@core.BufferGeometry::box(1.0, 1.0, 1.0)).positions.length(),
    content="108",
  )
  // plane:两三角共享对角线 → 5 条唯一边(索引化路径)
  debug_inspect(
    @geometries.wireframe(@core.BufferGeometry::plane(2.0, 2.0)).positions.length(),
    content="30",
  )
  // 非索引:两三角共享一边 → 5 边;完全分离 → 6 边
  debug_inspect(
    @geometries.wireframe(
        @core.BufferGeometry::from_positions(tri_pair_positions(false)),
      ).positions.length(),
    content="30",
  )
  debug_inspect(
    @geometries.wireframe(@core.BufferGeometry::from_positions([
      0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 5.0, 0.0, 0.0, 6.0, 0.0, 0.0, 5.0,
      1.0, 0.0,
    ])).positions.length(),
    content="36",
  )
}

///|
test "box_segments(1,1,1,2,2,2):54 顶点 144 索引,px/nx/pz 面数值锁" {
  let g = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 2, 2, 2)
  // 六面各 (gx+1)(gy+1) = 9 顶点 → 54;六面各 4 格 ×6 索引 → 144
  debug_inspect(g.positions.length(), content="162")
  debug_inspect(g.normals.length(), content="162")
  debug_inspect(g.uvs.length(), content="108")
  debug_inspect(g.indices.length(), content="144")
  // px 面首顶点(ix=0,iy=0):(0.5, 0.5, 0.5),法线 +X,uv (0,1)
  debug_inspect(
    close(g.positions[0], 0.5) &&
    close(g.positions[1], 0.5) &&
    close(g.positions[2], 0.5),
    content="true",
  )
  debug_inspect(
    close(g.normals[0], 1.0) && close(g.normals[1], 0.0) && close(g.normals[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 1.0), content="true")
  // nx 面(顶点 9)传负 depth:法线 -X,x=-0.5
  debug_inspect(
    close(g.positions[27], -0.5) &&
    close(g.positions[28], 0.5) &&
    close(g.positions[29], -0.5),
    content="true",
  )
  debug_inspect(
    close(g.normals[27], -1.0) && close(g.normals[28], 0.0) && close(g.normals[29], 0.0),
    content="true",
  )
  // pz 面(第 5 面,顶点 36 起)首顶点 (-0.5,0.5,0.5);中心顶点 40:(0,0,0.5),uv (0.5,0.5)
  debug_inspect(
    close(g.positions[108], -0.5) &&
    close(g.positions[109], 0.5) &&
    close(g.positions[110], 0.5),
    content="true",
  )
  debug_inspect(
    close(g.positions[120], 0.0) &&
    close(g.positions[121], 0.0) &&
    close(g.positions[122], 0.5),
    content="true",
  )
  debug_inspect(close(g.uvs[80], 0.5) && close(g.uvs[81], 0.5), content="true")
  // 首四边形 (a,b,d)+(b,c,d) = 0,3,1,3,4,1
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 3U &&
    g.indices[2] == 1U &&
    g.indices[3] == 3U &&
    g.indices[4] == 4U &&
    g.indices[5] == 1U,
    content="true",
  )
  // 1×1×1 分段:顶点/索引数与既有 ::box 相同(24/36),既有 ::box 不回归
  let g1 = @core.BufferGeometry::box_segments(1.0, 1.0, 1.0, 1, 1, 1)
  debug_inspect(g1.positions.length(), content="72")
  debug_inspect(g1.indices.length(), content="36")
  debug_inspect(@core.BufferGeometry::box(1.0, 1.0, 1.0).positions.length(), content="72")
  debug_inspect(@core.BufferGeometry::box(1.0, 1.0, 1.0).indices.length(), content="36")
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, 0.0, 1.0), content="true")
}

///|
test "plane_segments(2,2,2,2):9 顶点 24 索引,首行顶边/中心 uv 数值锁" {
  let g = @core.BufferGeometry::plane_segments(2.0, 2.0, 2, 2)
  debug_inspect(g.positions.length(), content="27")
  debug_inspect(g.uvs.length(), content="18")
  debug_inspect(g.indices.length(), content="24")
  // 顶点 0(iy=0 行为顶边,y 取负翻正):(-1, 1, 0),uv (0,1)
  debug_inspect(
    close(g.positions[0], -1.0) &&
    close(g.positions[1], 1.0) &&
    close(g.positions[2], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[0], 0.0) && close(g.uvs[1], 1.0), content="true")
  // 中心顶点 4:(0,0,0),uv (0.5,0.5),法线 +Z
  debug_inspect(
    close(g.positions[12], 0.0) &&
    close(g.positions[13], 0.0) &&
    close(g.positions[14], 0.0),
    content="true",
  )
  debug_inspect(close(g.uvs[8], 0.5) && close(g.uvs[9], 0.5), content="true")
  debug_inspect(
    close(g.normals[12], 0.0) && close(g.normals[13], 0.0) && close(g.normals[14], 1.0),
    content="true",
  )
  // 首四边形 (a,b,d)+(b,c,d) = 0,3,1,3,4,1
  debug_inspect(
    g.indices[0] == 0U &&
    g.indices[1] == 3U &&
    g.indices[2] == 1U &&
    g.indices[3] == 3U &&
    g.indices[4] == 4U &&
    g.indices[5] == 1U,
    content="true",
  )
  // 1×1 分段:顶点/索引数与既有 ::plane 相同(4/6)
  let g1 = @core.BufferGeometry::plane_segments(2.0, 2.0, 1, 1)
  debug_inspect(g1.positions.length(), content="12")
  debug_inspect(g1.indices.length(), content="6")
  debug_inspect(@core.BufferGeometry::plane(2.0, 2.0).indices.length(), content="6")
  debug_inspect(all_unit_normals(g.normals), content="true")
  debug_inspect(uvs_in_range(g.uvs, 0.0, 1.0), content="true")
}
