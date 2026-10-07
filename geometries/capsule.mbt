// three.js CapsuleGeometry 迁移:胶囊(圆柱中段 + 上下半球端盖)。
// r187dev/r186 现行为弧长驱动的直构实现(半圆点列经 Lathe 构造是 r166 之前的
// 旧版形态,任务简报所述「由 Lathe 构造」系旧版口径——本文件按对照源码直译,
// 版本差异记档于此);v 坐标按子午弧长(π/2·r + height + π/2·r)归一,
// 两极 UV 半格偏移与 SphereGeometry 同式。

///| CapsuleGeometry:胶囊。参数对应 three.js CapsuleGeometry:
///| radius(默认 1)、height(中段圆柱高,默认 1,下限 0)、
///| cap_segments(每端盖曲线段数,默认 4,下限 1)、
///| radial_segments(圆周段数,默认 8,下限 3)、
///| height_segments(中段行数,默认 1,下限 1);
///| 总高 = height + 2·radius,总行数 = cap_segments·2 + height_segments,
///| v 按弧长归一(端盖弧 π/2·radius 各一段),极点行 u 偏移 ±0.5/radial_segments
pub fn capsule(
  radius : Double,
  height : Double,
  cap_segments : Int,
  radial_segments : Int,
  height_segments : Int,
) -> @core.BufferGeometry {
  let height = if height < 0.0 { 0.0 } else { height }
  let cap_segments = if cap_segments < 1 { 1 } else { cap_segments }
  let radial_segments = if radial_segments < 3 { 3 } else { radial_segments }
  let height_segments = if height_segments < 1 { 1 } else { height_segments }
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  let half_height = height / 2.0
  let cap_arc_length = (@math.PI / 2.0) * radius
  let cylinder_part_length = height
  let total_arc_length = 2.0 * cap_arc_length + cylinder_part_length
  let num_vertical_segments = cap_segments * 2 + height_segments
  let vertices_per_row = radial_segments + 1
  for iy in 0..=num_vertical_segments {
    let mut current_arc_length = 0.0
    let mut profile_y = 0.0
    let mut profile_radius = 0.0
    let mut normal_y_component = 0.0
    if iy <= cap_segments {
      // 底端盖:四分之一圆弧自极点向下... 自中段向外张
      let segment_progress = Double::from_int(iy) / Double::from_int(cap_segments)
      let angle = (segment_progress * @math.PI) / 2.0
      profile_y = -half_height - radius * @math.cos(angle)
      profile_radius = radius * @math.sin(angle)
      normal_y_component = -radius * @math.cos(angle)
      current_arc_length = segment_progress * cap_arc_length
    } else if iy <= cap_segments + height_segments {
      // 中段圆柱
      let segment_progress = Double::from_int(iy - cap_segments) /
        Double::from_int(height_segments)
      profile_y = -half_height + segment_progress * height
      profile_radius = radius
      normal_y_component = 0.0
      current_arc_length = cap_arc_length + segment_progress * cylinder_part_length
    } else {
      // 顶端盖
      let segment_progress = Double::from_int(iy - cap_segments - height_segments) /
        Double::from_int(cap_segments)
      let angle = (segment_progress * @math.PI) / 2.0
      profile_y = half_height + radius * @math.sin(angle)
      profile_radius = radius * @math.cos(angle)
      normal_y_component = radius * @math.sin(angle)
      current_arc_length = cap_arc_length +
        cylinder_part_length +
        segment_progress * cap_arc_length
    }
    let v = if current_arc_length / total_arc_length < 0.0 {
      0.0
    } else if current_arc_length / total_arc_length > 1.0 {
      1.0
    } else {
      current_arc_length / total_arc_length
    }
    // 极点行 UV 半格偏移(底极点右移、顶极点左移,SphereGeometry 同式)
    let mut u_offset = 0.0
    if iy == 0 {
      u_offset = 0.5 / Double::from_int(radial_segments)
    } else if iy == num_vertical_segments {
      u_offset = -0.5 / Double::from_int(radial_segments)
    }
    for ix in 0..=radial_segments {
      let u = Double::from_int(ix) / Double::from_int(radial_segments)
      let theta = u * @math.PI * 2.0
      let sin_theta = @math.sin(theta)
      let cos_theta = @math.cos(theta)
      let x = -profile_radius * cos_theta
      let z = profile_radius * sin_theta
      positions.push(x)
      positions.push(profile_y)
      positions.push(z)
      let normal = @math3d.Vector3::new(
        -profile_radius * cos_theta,
        normal_y_component,
        profile_radius * sin_theta,
      ).normalize()
      normals.push(normal.x)
      normals.push(normal.y)
      normals.push(normal.z)
      uvs.push(u + u_offset)
      uvs.push(v)
    }
    if iy > 0 {
      let prev_index_row = (iy - 1) * vertices_per_row
      for ix in 0..<radial_segments {
        let i1 = prev_index_row + ix
        let i2 = prev_index_row + ix + 1
        let i3 = iy * vertices_per_row + ix
        let i4 = iy * vertices_per_row + ix + 1
        indices.push(Int::reinterpret_as_uint(i1))
        indices.push(Int::reinterpret_as_uint(i2))
        indices.push(Int::reinterpret_as_uint(i3))
        indices.push(Int::reinterpret_as_uint(i2))
        indices.push(Int::reinterpret_as_uint(i4))
        indices.push(Int::reinterpret_as_uint(i3))
      }
    }
  }
  @core.BufferGeometry::make(positions=positions, normals=normals, uvs=uvs, indices=indices)
}
