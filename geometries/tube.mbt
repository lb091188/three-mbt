// three.js r186 src/geometries/TubeGeometry.js(253 行)直译:沿 3D 曲线
// 挤出圆管(tubular_segments × (radial_segments+1) 顶点网格),Frenet
// 标架由 extras/curve.mbt 的 Curve3.compute_frenet_frames 产出(首法向
// 取切向最小组件方向 + 逐段旋转传播,闭合曲线首尾法向均摊含扭转乘子)。
//
// 【泛型入口记档】MoonBit trait object 不支持,path 以 [T : Curve3]
// 泛形参表达"任何 3D 曲线"(LineCurve3/CubicBezierCurve3/
// CatmullRomCurve3/CurvePath 族…);r186 的默认 path(QuadraticBezierCurve3)
// 与默认参(tubularSegments=64/radius=1/radialSegments=8/closed=false)
// 按 MoonBit 无默认参数的仓库惯例由调用方显式传入,数值语义不变。
// 【裁剪记档】toJSON/fromJSON/copy 序列化面不在本批范围;r186 暴露的
// this.tangents/normals/binormals 仅供调试图元,由 frames 现取即等值,
// 不另设字段。

///| TubeGeometry:沿 3D 曲线挤出圆管(r186 TubeGeometry(path,
///| tubularSegments=64, radius=1, radialSegments=8, closed=false);
///| 参数均须显式传入,见文件头泛型入口记档)
pub fn[T : @extras.Curve3] tube(
  path : T,
  tubular_segments : Int,
  radius : Double,
  radial_segments : Int,
  closed : Bool,
) -> @core.BufferGeometry {
  // expose internals(r186 frames = path.computeFrenetFrames(…))
  let frames = path.compute_frenet_frames(tubular_segments, closed)
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []

  // create buffer data(r186 generateBufferData)
  for i in 0..<tubular_segments {
    generate_segment(
      path, frames, i, tubular_segments, radius, radial_segments, positions, normals,
    )
  }
  // if the geometry is not closed, generate the last row of vertices and
  // normals at the regular position on the given path;
  // if closed, duplicate the first row(uvs will differ)
  generate_segment(
    path,
    frames,
    if closed {
      0
    } else {
      tubular_segments
    },
    tubular_segments,
    radius,
    radial_segments,
    positions,
    normals,
  )
  // uvs are generated in a separate function. this makes it easy compute
  // correct values for closed geometries
  generate_uvs(tubular_segments, radial_segments, uvs)
  // finally create faces
  generate_indices(tubular_segments, radial_segments, indices)

  @core.BufferGeometry::make(positions=positions, normals=normals, uvs=uvs, indices=indices)
}

///| tube 内部:生成第 i 段环(每 radial_segments+1 个顶点/法线)
fn[T : @extras.Curve3] generate_segment(
  path : T,
  frames : @extras.FrenetFrames,
  i : Int,
  tubular_segments : Int,
  radius : Double,
  radial_segments : Int,
  positions : Array[Double],
  normals : Array[Double],
) -> Unit {
  // we use getPointAt to sample evenly distributed points from the given
  // path(r186 注释同式)
  let p = path.get_point_at(i.to_double() / tubular_segments.to_double())
  // retrieve corresponding normal and binormal
  let n = frames.normals[i]
  let b = frames.binormals[i]
  for j in 0..=radial_segments {
    let v = j.to_double() / radial_segments.to_double() * @math.PI * 2.0
    let sin = @math.sin(v)
    let cos = -@math.cos(v)
    // normal(r186:normal.set( cos*N + sin*B ).normalize())
    let mut nx = cos * n.x + sin * b.x
    let mut ny = cos * n.y + sin * b.y
    let mut nz = cos * n.z + sin * b.z
    // normalize:divideScalar( len || 1 )(zero 向量除以 1 保零)
    let len = (nx * nx + ny * ny + nz * nz).sqrt()
    let d = if len == 0.0 { 1.0 } else { len }
    nx = nx / d
    ny = ny / d
    nz = nz / d
    normals.push(nx)
    normals.push(ny)
    normals.push(nz)
    // vertex(r186:vertex.copy( P ).addScaledVector( normal, radius ))
    positions.push(p.x + radius * nx)
    positions.push(p.y + radius * ny)
    positions.push(p.z + radius * nz)
  }
}

///| tube 内部:索引(每 tubular 环 × radial 段两三角)
fn generate_indices(
  tubular_segments : Int,
  radial_segments : Int,
  indices : Array[UInt],
) -> Unit {
  for j in 1..=tubular_segments {
    for i in 1..=radial_segments {
      let a = (radial_segments + 1) * (j - 1) + (i - 1)
      let b = (radial_segments + 1) * j + (i - 1)
      let c = (radial_segments + 1) * j + i
      let d = (radial_segments + 1) * (j - 1) + i
      // faces
      indices.push(Int::reinterpret_as_uint(a))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(c))
      indices.push(Int::reinterpret_as_uint(d))
    }
  }
}

///| tube 内部:uv(u = i/tubularSegments、v = j/radialSegments)
fn generate_uvs(
  tubular_segments : Int,
  radial_segments : Int,
  uvs : Array[Double],
) -> Unit {
  for i in 0..=tubular_segments {
    for j in 0..=radial_segments {
      uvs.push(i.to_double() / tubular_segments.to_double())
      uvs.push(j.to_double() / radial_segments.to_double())
    }
  }
}
