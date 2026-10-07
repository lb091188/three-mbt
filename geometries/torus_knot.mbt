// three.js TorusKnotGeometry 迁移:(p,q) 环面纽结(p/q 为互质绕数,非互质则成环面链)。
// 管圆心沿 calculatePositionOnCurve 的纽结曲线走,管截面经 P1/P2 两点构造的
// 正交基 (B,N) 定向(T = P2-P1 切向,N 先取 P2+P1 再与 B 叉积正交化)。

///| TorusKnotGeometry:环面纽结。参数对应 three.js TorusKnotGeometry:
///| radius(默认 1)、tube(管径,默认 0.4)、tubular_segments(默认 64)、
///| radial_segments(默认 8)、p(默认 2,绕对称轴圈数)、q(默认 3,绕内环圈数);
///| 曲线点 (x,y,z) = radius·(2+cos(q/p·u))·(cos u, sin u)·0.5 与
///| radius·sin(q/p·u)·0.5(u = i/tubular·p·2π),法线 = 顶点减曲线点后归一
pub fn torus_knot(
  radius : Double,
  tube : Double,
  tubular_segments : Int,
  radial_segments : Int,
  p : Int,
  q : Int,
) -> @core.BufferGeometry {
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  for i in 0..=tubular_segments {
    // u:当前管段在纽结曲线上的参数
    let u = Double::from_int(i) / Double::from_int(tubular_segments) *
      Double::from_int(p) * @math.PI * 2.0
    // P1 当前曲线点、P2 前移 0.01 的曲线点,两点构造正交坐标架
    let p1 = torus_knot_position_on_curve(u, Double::from_int(q), Double::from_int(p), radius)
    let p2 = torus_knot_position_on_curve(
      u + 0.01, Double::from_int(q), Double::from_int(p), radius,
    )
    let t_vec = p2.sub(p1)
    let mut n_vec = p2.add(p1)
    let b_vec = t_vec.cross(n_vec)
    n_vec = b_vec.cross(t_vec)
    // B/N 归一(T 只用于构造基,长度无关)
    let b = b_vec.normalize()
    let n = n_vec.normalize()
    for j in 0..=radial_segments {
      // 管截面在 B/N 平面内挤出
      let v = Double::from_int(j) / Double::from_int(radial_segments) *
        @math.PI * 2.0
      let cx = -tube * @math.cos(v)
      let cy = tube * @math.sin(v)
      let vertex = @math3d.Vector3::new(
        p1.x + (cx * n.x + cy * b.x),
        p1.y + (cx * n.y + cy * b.y),
        p1.z + (cx * n.z + cy * b.z),
      )
      positions.push(vertex.x)
      positions.push(vertex.y)
      positions.push(vertex.z)
      // 法线:顶点 - 曲线点(P1 为挤出原点)
      let normal = vertex.sub(p1).normalize()
      normals.push(normal.x)
      normals.push(normal.y)
      normals.push(normal.z)
      uvs.push(Double::from_int(i) / Double::from_int(tubular_segments))
      uvs.push(Double::from_int(j) / Double::from_int(radial_segments))
    }
  }
  // 索引:四边形拆两三角 (a,b,d)+(b,c,d)
  for j in 1..=tubular_segments {
    for i in 1..=radial_segments {
      let a = (radial_segments + 1) * (j - 1) + (i - 1)
      let b = (radial_segments + 1) * j + (i - 1)
      let c = (radial_segments + 1) * j + i
      let d = (radial_segments + 1) * (j - 1) + i
      indices.push(Int::reinterpret_as_uint(a))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(c))
      indices.push(Int::reinterpret_as_uint(d))
    }
  }
  @core.BufferGeometry::make(positions=positions, normals=normals, uvs=uvs, indices=indices)
}

///| calculatePositionOnCurve 同式:纽结曲线在参数 u 处的点
fn torus_knot_position_on_curve(
  u : Double,
  q : Double,
  p : Double,
  radius : Double,
) -> @math3d.Vector3 {
  let cu = @math.cos(u)
  let su = @math.sin(u)
  let qu_over_p = q / p * u
  let cs = @math.cos(qu_over_p)
  @math3d.Vector3::new(
    radius * (2.0 + cs) * 0.5 * cu,
    radius * (2.0 + cs) * su * 0.5,
    radius * @math.sin(qu_over_p) * 0.5,
  )
}
