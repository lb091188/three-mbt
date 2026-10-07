// three.js PolyhedronGeometry 迁移:多面体基座(细分 detail 级/投影球面/球面 UV 映射)。
// 输出为非索引几何(indices 恒空);四个薄壳(四面/八面/十二面/二十面体)共用本基座。

///| PolyhedronGeometry:多面体基座。参数对应 three.js PolyhedronGeometry:
///| vertices(xyz 连续的基形顶点)、indices(基形三角面索引)、radius(投影球半径)、
///| detail(细分级别,每面细分出 (detail+1)² 个三角);顶点先细分后归一投影到球面,
///| UV 取球面方位角/仰角映射(u=azimuth/2π+0.5,v=inclination/π+0.5),
///| 极点/缝线按 r186 correctUVs/correctSeam 同式修正;
///| 法线:detail=0 逐三角平面法线(computeVertexNormals 非索引路径同式),
///| detail>0 逐顶点归一(顶点即球面法向,normalizeNormals 同式)
pub fn polyhedron(
  vertices : Array[Double],
  indices : Array[UInt],
  radius : Double,
  detail : Int,
) -> @core.BufferGeometry {
  let vertex_buffer : Array[Double] = []
  let uv_buffer : Array[Double] = []
  // subdivide:逐基形面细分(detail=0 时每面 1 个三角直出)
  for f in 0..<(indices.length() / 3) {
    let a = polyhedron_vertex_by_index(vertices, indices[f * 3])
    let b = polyhedron_vertex_by_index(vertices, indices[f * 3 + 1])
    let c = polyhedron_vertex_by_index(vertices, indices[f * 3 + 2])
    polyhedron_subdivide_face(vertex_buffer, a, b, c, detail)
  }
  // applyRadius:全部顶点归一后乘 radius(落在同一概念球面上)
  for i in 0..<(vertex_buffer.length() / 3) {
    let v = @math3d.Vector3::new(
        vertex_buffer[i * 3],
        vertex_buffer[i * 3 + 1],
        vertex_buffer[i * 3 + 2],
      )
      .normalize()
      .multiply_scalar(radius)
    vertex_buffer[i * 3] = v.x
    vertex_buffer[i * 3 + 1] = v.y
    vertex_buffer[i * 3 + 2] = v.z
  }
  // generateUVs:球面映射 + 极点/缝线修正(r186 同式)
  for i in 0..<(vertex_buffer.length() / 3) {
    let x = vertex_buffer[i * 3]
    let y = vertex_buffer[i * 3 + 1]
    let z = vertex_buffer[i * 3 + 2]
    let u = polyhedron_azimuth(x, y, z) / 2.0 / @math.PI + 0.5
    let v = polyhedron_inclination(x, y, z) / @math.PI + 0.5
    uv_buffer.push(u)
    uv_buffer.push(1.0 - v)
  }
  polyhedron_correct_uvs(vertex_buffer, uv_buffer)
  polyhedron_correct_seam(uv_buffer)
  // 法线:detail=0 逐三角平面法线,否则逐顶点归一(normal buffer = position 副本起手)
  let normals : Array[Double] = []
  if detail == 0 {
    for i in 0..<(vertex_buffer.length() / 9) {
      let pa = @math3d.Vector3::new(
        vertex_buffer[i * 9],
        vertex_buffer[i * 9 + 1],
        vertex_buffer[i * 9 + 2],
      )
      let pb = @math3d.Vector3::new(
        vertex_buffer[i * 9 + 3],
        vertex_buffer[i * 9 + 4],
        vertex_buffer[i * 9 + 5],
      )
      let pc = @math3d.Vector3::new(
        vertex_buffer[i * 9 + 6],
        vertex_buffer[i * 9 + 7],
        vertex_buffer[i * 9 + 8],
      )
      // computeVertexNormals 非索引路径:normalize((c-b)×(a-b)),三顶点同法线
      let n = @math3d.Triangle::get_normal(pa, pb, pc)
      for _ in 0..<3 {
        normals.push(n.x)
        normals.push(n.y)
        normals.push(n.z)
      }
    }
  } else {
    for i in 0..<(vertex_buffer.length() / 3) {
      let n = @math3d.Vector3::new(
        vertex_buffer[i * 3],
        vertex_buffer[i * 3 + 1],
        vertex_buffer[i * 3 + 2],
      ).normalize()
      normals.push(n.x)
      normals.push(n.y)
      normals.push(n.z)
    }
  }
  @core.BufferGeometry::make(positions=vertex_buffer, normals=normals, uvs=uv_buffer)
}

///| TetrahedronGeometry:正四面体薄壳(4 面);radius/detail 直传 polyhedron
pub fn tetrahedron(radius : Double, detail : Int) -> @core.BufferGeometry {
  let vertices : Array[Double] = [
    1.0, 1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0, -1.0, 1.0, -1.0, -1.0,
  ]
  let indices : Array[UInt] = [
    2U, 1U, 0U, 0U, 3U, 2U, 1U, 3U, 0U, 2U, 3U, 1U,
  ]
  polyhedron(vertices, indices, radius, detail)
}

///| OctahedronGeometry:正八面体薄壳(8 面)
pub fn octahedron(radius : Double, detail : Int) -> @core.BufferGeometry {
  let vertices : Array[Double] = [
    1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0,
    1.0, 0.0, 0.0, -1.0,
  ]
  let indices : Array[UInt] = [
    0U, 2U, 4U, 0U, 4U, 3U, 0U, 3U, 5U, 0U, 5U, 2U, 1U, 2U, 5U, 1U, 5U, 3U,
    1U, 3U, 4U, 1U, 4U, 2U,
  ]
  polyhedron(vertices, indices, radius, detail)
}

///| DodecahedronGeometry:正十二面体薄壳(12 五边形面 → 36 三角);
///| t=(1+√5)/2 黄金比例、r=1/t,顶点表与 r186 逐字同序
pub fn dodecahedron(radius : Double, detail : Int) -> @core.BufferGeometry {
  let t = (1.0 + 5.0.sqrt()) / 2.0
  let r = 1.0 / t
  let vertices : Array[Double] = [
    // (±1, ±1, ±1)
    -1.0, -1.0, -1.0, -1.0, -1.0, 1.0, -1.0, 1.0, -1.0, -1.0, 1.0, 1.0,
    1.0, -1.0, -1.0, 1.0, -1.0, 1.0, 1.0, 1.0, -1.0, 1.0, 1.0, 1.0,
    // (0, ±1/φ, ±φ)
    0.0, -r, -t, 0.0, -r, t, 0.0, r, -t, 0.0, r, t,
    // (±1/φ, ±φ, 0)
    -r, -t, 0.0, -r, t, 0.0, r, -t, 0.0, r, t, 0.0,
    // (±φ, 0, ±1/φ)
    -t, 0.0, -r, t, 0.0, -r, -t, 0.0, r, t, 0.0, r,
  ]
  let indices : Array[UInt] = [
    3U, 11U, 7U, 3U, 7U, 15U, 3U, 15U, 13U, 7U, 19U, 17U, 7U, 17U, 6U, 7U,
    6U, 15U, 17U, 4U, 8U, 17U, 8U, 10U, 17U, 10U, 6U, 8U, 0U, 16U, 8U, 16U,
    2U, 8U, 2U, 10U, 0U, 12U, 1U, 0U, 1U, 18U, 0U, 18U, 16U, 6U, 10U, 2U,
    6U, 2U, 13U, 6U, 13U, 15U, 2U, 16U, 18U, 2U, 18U, 3U, 2U, 3U, 13U, 18U,
    1U, 9U, 18U, 9U, 11U, 18U, 11U, 3U, 4U, 14U, 12U, 4U, 12U, 0U, 4U, 0U,
    8U, 11U, 9U, 5U, 11U, 5U, 19U, 11U, 19U, 7U, 19U, 5U, 14U, 19U, 14U, 4U,
    19U, 4U, 17U, 1U, 12U, 14U, 1U, 14U, 5U, 1U, 5U, 9U,
  ]
  polyhedron(vertices, indices, radius, detail)
}

///| IcosahedronGeometry:正二十面体薄壳(20 面);
///| t=(1+√5)/2,12 顶点黄金比例坐标表与 r186 逐字同序
pub fn icosahedron(radius : Double, detail : Int) -> @core.BufferGeometry {
  let t = (1.0 + 5.0.sqrt()) / 2.0
  let vertices : Array[Double] = [
    -1.0, t, 0.0, 1.0, t, 0.0, -1.0, -t, 0.0, 1.0, -t, 0.0, 0.0, -1.0, t,
    0.0, 1.0, t, 0.0, -1.0, -t, 0.0, 1.0, -t, t, 0.0, -1.0, t, 0.0, 1.0,
    -t, 0.0, -1.0, -t, 0.0, 1.0,
  ]
  let indices : Array[UInt] = [
    0U, 11U, 5U, 0U, 5U, 1U, 0U, 1U, 7U, 0U, 7U, 10U, 0U, 10U, 11U, 1U, 5U,
    9U, 5U, 11U, 4U, 11U, 10U, 2U, 10U, 7U, 6U, 7U, 1U, 8U, 3U, 9U, 4U, 3U,
    4U, 2U, 3U, 2U, 6U, 3U, 6U, 8U, 3U, 8U, 9U, 4U, 9U, 5U, 2U, 4U, 11U, 6U,
    2U, 10U, 8U, 6U, 7U, 9U, 8U, 1U,
  ]
  polyhedron(vertices, indices, radius, detail)
}

///| subdivideFace 内部:单面细分(cols = detail+1),
///| 网格顶点 v[i][j] 由 a/b 向 c 的两族插值构造,再按三角带出顶点(r186 同序)
fn polyhedron_subdivide_face(
  vertex_buffer : Array[Double],
  a : @math3d.Vector3,
  b : @math3d.Vector3,
  c : @math3d.Vector3,
  detail : Int,
) -> Unit {
  let cols = detail + 1
  let v : Array[Array[@math3d.Vector3]] = []
  for i in 0..=cols {
    let aj = a.lerp(c, Double::from_int(i) / Double::from_int(cols))
    let bj = b.lerp(c, Double::from_int(i) / Double::from_int(cols))
    let rows = cols - i
    let row : Array[@math3d.Vector3] = Array::make(rows + 1, @math3d.Vector3::zero())
    for j in 0..=rows {
      if j == 0 && i == cols {
        row[j] = aj
      } else {
        row[j] = aj.lerp(bj, Double::from_int(j) / Double::from_int(rows))
      }
    }
    v.push(row)
  }
  for i in 0..<cols {
    for j in 0..<(2 * (cols - i) - 1) {
      let k = j / 2
      if j % 2 == 0 {
        polyhedron_push_vertex(vertex_buffer, v[i][k + 1])
        polyhedron_push_vertex(vertex_buffer, v[i + 1][k])
        polyhedron_push_vertex(vertex_buffer, v[i][k])
      } else {
        polyhedron_push_vertex(vertex_buffer, v[i][k + 1])
        polyhedron_push_vertex(vertex_buffer, v[i + 1][k + 1])
        polyhedron_push_vertex(vertex_buffer, v[i + 1][k])
      }
    }
  }
}

///| subdivide 内部:按索引取基形顶点
fn polyhedron_vertex_by_index(
  vertices : Array[Double],
  index : UInt,
) -> @math3d.Vector3 {
  let stride = index.reinterpret_as_int() * 3
  @math3d.Vector3::new(
    vertices[stride],
    vertices[stride + 1],
    vertices[stride + 2],
  )
}

///| pushVertex 内部
fn polyhedron_push_vertex(
  vertex_buffer : Array[Double],
  vertex : @math3d.Vector3,
) -> Unit {
  vertex_buffer.push(vertex.x)
  vertex_buffer.push(vertex.y)
  vertex_buffer.push(vertex.z)
}

///| correctUVs 内部:逐面按质心方位角修正缝线顶点(u==1 越缝回退)与
///| 极点顶点(x==0 && z==0 → u 取质心方位角,消除细分后极点 UV 支配单值)
fn polyhedron_correct_uvs(
  vertex_buffer : Array[Double],
  uv_buffer : Array[Double],
) -> Unit {
  let mut i = 0
  let mut j = 0
  while i < vertex_buffer.length() {
    let a = @math3d.Vector3::new(
      vertex_buffer[i],
      vertex_buffer[i + 1],
      vertex_buffer[i + 2],
    )
    let b = @math3d.Vector3::new(
      vertex_buffer[i + 3],
      vertex_buffer[i + 4],
      vertex_buffer[i + 5],
    )
    let c = @math3d.Vector3::new(
      vertex_buffer[i + 6],
      vertex_buffer[i + 7],
      vertex_buffer[i + 8],
    )
    let centroid = a.add(b).add(c).divide_scalar(3.0)
    let azi = polyhedron_azimuth(centroid.x, centroid.y, centroid.z)
    // r186 用严格相等判定(uv.x === 1 由方位角恰为 ±π 的浮点精确值导出)
    if azi < 0.0 && uv_buffer[j] == 1.0 {
      uv_buffer[j] = uv_buffer[j] - 1.0
    }
    if a.x == 0.0 && a.z == 0.0 {
      uv_buffer[j] = azi / 2.0 / @math.PI + 0.5
    }
    if azi < 0.0 && uv_buffer[j + 2] == 1.0 {
      uv_buffer[j + 2] = uv_buffer[j + 2] - 1.0
    }
    if b.x == 0.0 && b.z == 0.0 {
      uv_buffer[j + 2] = azi / 2.0 / @math.PI + 0.5
    }
    if azi < 0.0 && uv_buffer[j + 4] == 1.0 {
      uv_buffer[j + 4] = uv_buffer[j + 4] - 1.0
    }
    if c.x == 0.0 && c.z == 0.0 {
      uv_buffer[j + 4] = azi / 2.0 / @math.PI + 0.5
    }
    i += 9
    j += 6
  }
}

///| correctSeam 内部:跨缝面(最大 u>0.9 且最小 u<0.1)把 <0.2 的 u 分量 +1
fn polyhedron_correct_seam(uv_buffer : Array[Double]) -> Unit {
  let mut i = 0
  while i < uv_buffer.length() {
    let x0 = uv_buffer[i]
    let x1 = uv_buffer[i + 2]
    let x2 = uv_buffer[i + 4]
    let max = if x0 > x1 {
      if x0 > x2 { x0 } else { x2 }
    } else if x1 > x2 { x1 } else { x2 }
    let min = if x0 < x1 {
      if x0 < x2 { x0 } else { x2 }
    } else if x1 < x2 { x1 } else { x2 }
    // 0.9 为 r186 经验阈值(见 three.js #3269)
    if max > 0.9 && min < 0.1 {
      if x0 < 0.2 {
        uv_buffer[i] = x0 + 1.0
      }
      if x1 < 0.2 {
        uv_buffer[i + 2] = x1 + 1.0
      }
      if x2 < 0.2 {
        uv_buffer[i + 4] = x2 + 1.0
      }
    }
    i += 6
  }
}

///| 方位角:绕 +Y 轴逆时针(自上向下看),atan2(z, -x)
fn polyhedron_azimuth(x : Double, _y : Double, z : Double) -> Double {
  @math.atan2(z, -x)
}

///| 仰角:XZ 平面以上角度,atan2(-y, √(x²+z²))
fn polyhedron_inclination(x : Double, y : Double, z : Double) -> Double {
  @math.atan2(-y, (x * x + z * z).sqrt())
}
