// three.js LatheGeometry 迁移:母线点列(points,Vector2 数组)绕 +Y 轴旋转扫掠。
// 法线按母线切向计算:法向 = (dy, -dx) 旋转到当前经度;首末点特殊处理
// (末行沿用未归一的切向法线,与 r186 现行实现逐字一致——上游自带的量纲瑕疵)。

///| LatheGeometry:旋转扫掠面。参数对应 three.js LatheGeometry:
///| points(母线点列,x 为半径、y 为高度,需 ≥2 个点且 x ≥ 0)、
///| segments(圆周段数,默认 12)、phi_start(默认 0)、phi_length(默认 2π,
///| 钳制到 [0,2π]);顶点 (x·sinφ, y, x·cosφ),uv=(i/segments, j/(len-1)),
///| 法线在初始经线上预计算后随 φ 旋转变换;
///| 注意:r186 末行法线取未归一的 prevNormal(长度可 ≠1),此处同式保留
pub fn lathe(
  points : Array[@math3d.Vector2],
  segments : Int,
  phi_start : Double,
  phi_length : Double,
) -> @core.BufferGeometry {
  // clamp(phiLength, 0, 2π),r186 MathUtils.clamp 同式
  let phi_length = @math3d.MathUtils::clamp(phi_length, 0.0, @math.PI * 2.0)
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  let point_count = points.length()
  let inverse_segments = 1.0 / Double::from_int(segments)
  // 初始经线(φ=0 平面)上的法线预计算
  let init_normals : Array[Double] = []
  // prev_normal 保存未归一的切向法线(r186 在 normalize 前拷贝,末行直接沿用)
  let mut prev_normal = @math3d.Vector3::zero()
  for j in 0..<point_count {
    if j == 0 {
      // 首点:取与下一点的方向差
      let dx = points[1].x - points[0].x
      let dy = points[1].y - points[0].y
      let normal = @math3d.Vector3::new(dy, -dx, 0.0)
      prev_normal = normal
      let n = normal.normalize()
      init_normals.push(n.x)
      init_normals.push(n.y)
      init_normals.push(n.z)
    } else if j == point_count - 1 {
      // 末点:沿用上一段切向(未归一,r186 同式)
      init_normals.push(prev_normal.x)
      init_normals.push(prev_normal.y)
      init_normals.push(prev_normal.z)
    } else {
      // 中间点:当前段切向与上一段切向求和后归一
      let dx = points[j + 1].x - points[j].x
      let dy = points[j + 1].y - points[j].y
      let cur_normal = @math3d.Vector3::new(dy, -dx, 0.0)
      let n = cur_normal.add(prev_normal).normalize()
      init_normals.push(n.x)
      init_normals.push(n.y)
      init_normals.push(n.z)
      prev_normal = cur_normal
    }
  }
  // 顶点/uv/法线:经度环 × 母线点
  for i in 0..=segments {
    let phi = phi_start +
      Double::from_int(i) * inverse_segments * phi_length
    let sin = @math.sin(phi)
    let cos = @math.cos(phi)
    for j in 0..<point_count {
      positions.push(points[j].x * sin)
      positions.push(points[j].y)
      positions.push(points[j].x * cos)
      uvs.push(Double::from_int(i) / Double::from_int(segments))
      uvs.push(Double::from_int(j) / Double::from_int(point_count - 1))
      // 初始经线法线旋到当前 φ:x 分量展成 (sin, cos) 对
      normals.push(init_normals[j * 3] * sin)
      normals.push(init_normals[j * 3 + 1])
      normals.push(init_normals[j * 3] * cos)
    }
  }
  // 索引:四边形拆两三角 (a,b,d)+(c,d,b)
  for i in 0..<segments {
    for j in 0..<(point_count - 1) {
      let base = j + i * point_count
      let a = base
      let b = base + point_count
      let c = base + point_count + 1
      let d = base + 1
      indices.push(Int::reinterpret_as_uint(a))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(c))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(b))
    }
  }
  @core.BufferGeometry::make(positions=positions, normals=normals, uvs=uvs, indices=indices)
}
