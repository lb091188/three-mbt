// three.js RingGeometry 迁移:XY 平面圆环(内半径到外半径的扇环)。

///| RingGeometry:二维圆环。参数对应 three.js RingGeometry:
///| inner_radius(默认 0.5)、outer_radius(默认 1)、theta_segments(默认 32,下限 3)、
///| phi_segments(默认 1,下限 1,环带向分段)、theta_start(默认 0)、
///| theta_length(默认 2π);顶点由内环向外生成,法线恒 +Z,
///| UV 按外半径归一映射(u=(x/outer+1)/2,v=(y/outer+1)/2,越内圈越聚中心)
pub fn ring(
  inner_radius : Double,
  outer_radius : Double,
  theta_segments : Int,
  phi_segments : Int,
  theta_start : Double,
  theta_length : Double,
) -> @core.BufferGeometry {
  let theta_segments = if theta_segments < 3 { 3 } else { theta_segments }
  let phi_segments = if phi_segments < 1 { 1 } else { phi_segments }
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  let mut radius = inner_radius
  let radius_step = (outer_radius - inner_radius) / Double::from_int(phi_segments)
  // 顶点/法线/uv:内环行 → 外环行(j 为半径向,i 为圆周向)
  for _j in 0..=phi_segments {
    for i in 0..=theta_segments {
      let segment = theta_start +
        Double::from_int(i) / Double::from_int(theta_segments) * theta_length
      let x = radius * @math.cos(segment)
      let y = radius * @math.sin(segment)
      positions.push(x)
      positions.push(y)
      positions.push(0.0)
      normals.push(0.0)
      normals.push(0.0)
      normals.push(1.0)
      uvs.push((x / outer_radius + 1.0) / 2.0)
      uvs.push((y / outer_radius + 1.0) / 2.0)
    }
    radius += radius_step
  }
  // 索引:四边形拆两三角(a,b,d)+(b,c,d),b/c 在下一半径行
  for j in 0..<phi_segments {
    let theta_segment_level = j * (theta_segments + 1)
    for i in 0..<theta_segments {
      let segment = i + theta_segment_level
      let a = segment
      let b = segment + theta_segments + 1
      let c = segment + theta_segments + 2
      let d = segment + 1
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
