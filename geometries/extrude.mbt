// three.js r186 src/geometries/ExtrudeGeometry.js(910 行)直译:shape(+holes)
// 沿 +Z 挤出厚度(depth/steps),或沿 3D 曲线路径挤出(extrudePath,bevel
// 强制关闭),可选 bevel 锥形倒角。输出为非索引化三角汤 —— r186 从不
// setIndex,addVertex 逐三角角点压入 placeholder 副本,法线由
// computeVertexNormals(非索引分支:逐三角面法线)求得再逐顶点归一。
//
// 【入口取舍记档】r186 入口 `shapes` 接受 Shape 或 Array<Shape>(多 shape
// 时逐 shape addGroup 分材质组);本仓 BufferGeometry 无 groups 面,故提供
// 两个入口:extrude(多 shape 数组,无路径)与 extrude_along_path(沿 3D 曲线
// 路径)。r186 options 的 UVGenerator 自定义面未迁(WorldUVGenerator 为唯一
// 实现,见文件末),extrudePath 即 extrude_along_path 的 path 形参。
// 【默认值语义记档】r186 选项默认在 addShape 内按 shape 解析,值相同,
// 这里提至入口一次;bevelSize 默认 = 已解析的 bevelThickness − 0.1(r186
// `options.bevelSize !== undefined ? … : bevelThickness - 0.1`,依赖先行
// 解析的 bevelThickness,而非字面 0.1)。
// 【序列化裁剪】copy/toJSON/fromJSON 不在本批范围。

///| ExtrudeGeometry:shape(+holes)沿 +Z 挤出(r186 ExtrudeGeometry(shapes,
///| options)去掉 extrudePath 的形态;options 其余项以带默认值的标签参表达,
///| bevel_thickness/bevel_size 的 None 表示"走 r186 默认链")
pub fn extrude(
  shapes : Array[@extras.Shape],
  curve_segments~ : Int = 12,
  steps~ : Int = 1,
  depth~ : Double = 1.0,
  bevel_enabled~ : Bool = true,
  bevel_thickness~ : Double? = None,
  bevel_size~ : Double? = None,
  bevel_offset~ : Double = 0.0,
  bevel_segments~ : Int = 3,
) -> @core.BufferGeometry {
  extrude_impl(
    shapes,
    curve_segments,
    steps,
    depth,
    bevel_enabled,
    bevel_thickness,
    bevel_size,
    bevel_offset,
    bevel_segments,
    None,
  )
}

///| 沿 3D 曲线路径挤出(r186 options.extrudePath:形状随路径 TNB 标架摆放,
///| bevel 按 r186 "bevels are not supported for path extrusion" 强制关闭)
pub fn[T : @extras.Curve3] extrude_along_path(
  shapes : Array[@extras.Shape],
  path : T,
  curve_segments~ : Int = 12,
  steps~ : Int = 1,
  depth~ : Double = 1.0,
  bevel_enabled~ : Bool = true,
  bevel_thickness~ : Double? = None,
  bevel_size~ : Double? = None,
  bevel_offset~ : Double = 0.0,
  bevel_segments~ : Int = 3,
) -> @core.BufferGeometry {
  // SETUP TNB variables(r186 addShape 内 extrudePath 分支):等距采样点 +
  // Frenet 帧;isClosed 对 CatmullRomCurve3 取 closed 字段,其余 false
  let is_closed = if path.is_catmull_rom_curve3() {
    path.is_closed()
  } else {
    false
  }
  extrude_impl(
    shapes,
    curve_segments,
    steps,
    depth,
    // r186 在 addShape 内把 bevelEnabled 置 false,故传什么都无关紧要
    bevel_enabled,
    bevel_thickness,
    bevel_size,
    bevel_offset,
    bevel_segments,
    Some((path.get_spaced_points(steps), path.compute_frenet_frames(steps, is_closed))),
  )
}

///| extrude 两入口的共享实现(r186 构造函数主体 + addShape);
///| path_ctx = (extrudePts, splineTube):None 表示无 extrudePath
fn extrude_impl(
  shapes : Array[@extras.Shape],
  curve_segments : Int,
  steps : Int,
  depth : Double,
  bevel_enabled : Bool,
  bevel_thickness : Double?,
  bevel_size : Double?,
  bevel_offset : Double,
  bevel_segments : Int,
  path_ctx : (Array[@math3d.Vector3], @extras.FrenetFrames)?,
) -> @core.BufferGeometry {
  let vertices_array : Array[Double] = []
  let uv_array : Array[Double] = []
  // options 默认链(r186 addShape 内逐 shape 解析,值相同故提取)
  let bevel_thickness = match bevel_thickness {
    Some(v) => v
    None => 0.2
  }
  // r186:bevelSize 默认依赖已解析的 bevelThickness
  let bevel_size = match bevel_size {
    Some(v) => v
    None => bevel_thickness - 0.1
  }
  for i in 0..<shapes.length() {
    add_shape(
      shapes[i],
      curve_segments,
      steps,
      depth,
      bevel_enabled,
      bevel_thickness,
      bevel_size,
      bevel_offset,
      bevel_segments,
      path_ctx,
      vertices_array,
      uv_array,
    )
  }
  // build geometry:r186 setAttribute('position'/'uv') + computeVertexNormals()
  //(ExtrudeGeometry 无索引,走非索引三角汤分支)
  let normals : Array[Double] = compute_vertex_normals(vertices_array)
  @core.BufferGeometry::make(positions=vertices_array, normals=normals, uvs=uv_array)
}

///| extrude 内部的逐 shape 构建(r186 addShape)
fn add_shape(
  shape : @extras.Shape,
  curve_segments : Int,
  steps : Int,
  depth : Double,
  bevel_enabled : Bool,
  bevel_thickness : Double,
  bevel_size : Double,
  bevel_offset : Double,
  bevel_segments : Int,
  path_ctx : (Array[@math3d.Vector3], @extras.FrenetFrames)?,
  vertices_array : Array[Double],
  uv_array : Array[Double],
) -> Unit {
  let placeholder : Array[Double] = []

  // options(r186 addShape 内的局部解析;bevel 诸项可被路径/守卫覆写)
  let mut bevel_enabled = bevel_enabled
  let mut bevel_thickness = bevel_thickness
  let mut bevel_size = bevel_size
  let mut bevel_offset = bevel_offset
  let mut bevel_segments = bevel_segments

  // bevels are not supported for path extrusion(r186 addShape 内同式:
  // extrudePath 存在即把 bevelEnabled 置 false)
  match path_ctx {
    Some(_) => bevel_enabled = false
    None => ()
  }

  // Safeguards if bevels are not enabled
  if !bevel_enabled {
    bevel_segments = 0
    bevel_thickness = 0.0
    bevel_size = 0.0
    bevel_offset = 0.0
  }

  // Variables initialization
  let shape_points = shape.extract_points(curve_segments)
  let vertices = shape_points.shape
  let holes = shape_points.holes

  let reverse = !@extras.is_clock_wise(vertices)
  if reverse {
    reverse_in_place(vertices)
    // Maybe we should also check if holes are in the opposite direction,
    // just to be safe ...(r186 注释同式)
    for h in 0..<holes.length() {
      let ahole = holes[h]
      if @extras.is_clock_wise(ahole) {
        reverse_in_place(ahole)
      }
    }
  }

  merge_overlapping_points(vertices)
  for ahole in holes {
    merge_overlapping_points(ahole)
  }

  let num_holes = holes.length()

  // Vertices
  let contour = vertices // contour 只有外环点;vertices 还要串上孔点
  let all_vertices : Array[@math3d.Vector2] = []
  for v in contour {
    all_vertices.push(v)
  }
  for h in 0..<num_holes {
    let ahole = holes[h]
    for v in ahole {
      all_vertices.push(v)
    }
  }
  let vertices = all_vertices

  // Find directions for point movement(r186 getBevelVec + contourMovements)
  let contour_movements = compute_movements(contour)
  let holes_movements : Array[Array[@math3d.Vector2]] = []
  let vertices_movements : Array[@math3d.Vector2] = []
  for m in contour_movements {
    vertices_movements.push(m)
  }
  for h in 0..<num_holes {
    let one_hole_movements = compute_movements(holes[h])
    holes_movements.push(one_hole_movements)
    for m in one_hole_movements {
      vertices_movements.push(m)
    }
  }

  let vlen = vertices.length()

  // faces(带 bevel 时用收缩外环/扩张孔的 t=0 层做盖面)
  let faces : Array[Array[Int]] = if bevel_segments == 0 {
    @extras.triangulate_shape(contour, holes)
  } else {
    let contracted_contour_vertices : Array[@math3d.Vector2] = []
    let expanded_hole_vertices : Array[Array[@math3d.Vector2]] = []
    // Loop bevelSegments, 1 for the front, 1 for the back(r186 注释同式)
    for b in 0..<bevel_segments {
      let t = b.to_double() / bevel_segments.to_double()
      let z = bevel_thickness * @math.cos(t * @math.PI / 2.0)
      let bs = bevel_size * @math.sin(t * @math.PI / 2.0) + bevel_offset
      // contract shape
      for i in 0..<contour.length() {
        let vert = scale_pt2(contour[i], contour_movements[i], bs)
        placeholder_push(placeholder, vert.x, vert.y, -z)
        if t == 0.0 {
          contracted_contour_vertices.push(vert)
        }
      }
      // expand holes
      for h in 0..<num_holes {
        let ahole = holes[h]
        let one_hole_movements = holes_movements[h]
        let one_hole_vertices : Array[@math3d.Vector2] = []
        for i in 0..<ahole.length() {
          let vert = scale_pt2(ahole[i], one_hole_movements[i], bs)
          placeholder_push(placeholder, vert.x, vert.y, -z)
          if t == 0.0 {
            one_hole_vertices.push(vert)
          }
        }
        if t == 0.0 {
          expanded_hole_vertices.push(one_hole_vertices)
        }
      }
    }
    @extras.triangulate_shape(contracted_contour_vertices, expanded_hole_vertices)
  }

  let bs_lid = bevel_size + bevel_offset

  // Back facing vertices
  for i in 0..<vlen {
    let vert = if bevel_enabled {
      scale_pt2(vertices[i], vertices_movements[i], bs_lid)
    } else {
      vertices[i]
    }
    match path_ctx {
      None => placeholder_push(placeholder, vert.x, vert.y, 0.0)
      Some(ctx) => {
        // normal.copy( splineTube.normals[ 0 ] ).multiplyScalar( vert.x );
        // binormal.copy( splineTube.binormals[ 0 ] ).multiplyScalar( vert.y );
        // position2.copy( extrudePts[ 0 ] ).add( normal ).add( binormal );
        let normal = ctx.1.normals[0].multiply_scalar(vert.x)
        let binormal = ctx.1.binormals[0].multiply_scalar(vert.y)
        let position2 = ctx.0[0].add(normal).add(binormal)
        placeholder_push(placeholder, position2.x, position2.y, position2.z)
      }
    }
  }

  // Add stepped vertices...
  // Including front facing vertices
  for s in 1..=steps {
    for i in 0..<vlen {
      let vert = if bevel_enabled {
        scale_pt2(vertices[i], vertices_movements[i], bs_lid)
      } else {
        vertices[i]
      }
      match path_ctx {
        None =>
          // v( vert.x, vert.y, depth / steps * s )
          placeholder_push(
            placeholder,
            vert.x,
            vert.y,
            depth / steps.to_double() * s.to_double(),
          )
        Some(ctx) => {
          let normal = ctx.1.normals[s].multiply_scalar(vert.x)
          let binormal = ctx.1.binormals[s].multiply_scalar(vert.y)
          let position2 = ctx.0[s].add(normal).add(binormal)
          placeholder_push(placeholder, position2.x, position2.y, position2.z)
        }
      }
    }
  }

  // Add bevel segments planes(r186 注释保留的倒序循环:
  // for ( b = bevelSegments - 1; b >= 0; b -- ))
  let mut b = bevel_segments - 1
  while b >= 0 {
    let t = b.to_double() / bevel_segments.to_double()
    let z = bevel_thickness * @math.cos(t * @math.PI / 2.0)
    let bs = bevel_size * @math.sin(t * @math.PI / 2.0) + bevel_offset
    // contract shape
    for i in 0..<contour.length() {
      let vert = scale_pt2(contour[i], contour_movements[i], bs)
      // r186 外环恒走 depth + z(即使沿路径挤出;该路径下 bevel 已关闭)
      placeholder_push(placeholder, vert.x, vert.y, depth + z)
    }
    // expand holes
    for h in 0..<holes.length() {
      let ahole = holes[h]
      let one_hole_movements = holes_movements[h]
      for i in 0..<ahole.length() {
        let vert = scale_pt2(ahole[i], one_hole_movements[i], bs)
        match path_ctx {
          None => placeholder_push(placeholder, vert.x, vert.y, depth + z)
          Some(ctx) =>
            // v( vert.x, vert.y + extrudePts[ steps - 1 ].y,
            //   extrudePts[ steps - 1 ].x + z )
            placeholder_push(
              placeholder,
              vert.x,
              vert.y + ctx.0[steps - 1].y,
              ctx.0[steps - 1].x + z,
            )
        }
      }
    }
    b -= 1
  }

  let state = ExtrudeState::{ placeholder, vertices_array, uv_array, vlen }

  // Faces
  // Top and bottom faces
  build_lid_faces(state, faces, bevel_enabled, steps, bevel_segments)
  // Sides faces
  build_side_faces(state, contour, holes, steps, bevel_segments)
}

// ---------------------------------------------------------------------------
// extrude 内部状态(r186 addShape 闭包内的 placeholder/verticesArray/uvArray
// 与 vlen;以 struct 承载避免嵌套闭包捕获,数组 push 均为引用副作用)
// ---------------------------------------------------------------------------

///| extrude 逐 shape 的构建状态
priv struct ExtrudeState {
  ///| 顶点暂存(placeholder:每顶点 xyz 连续;f3/f4 按索引取)
  placeholder : Array[Double]
  ///| 输出顶点数组(verticesArray:每三角角点压一份副本,非索引)
  vertices_array : Array[Double]
  ///| 输出 uv 数组(uvArray)
  uv_array : Array[Double]
  ///| 本 shape 的点列长度(外环 + 孔;r186 vlen)
  vlen : Int
}

///| placeholder 压一个顶点(r186 addShape 内的 v( x, y, z ))
fn placeholder_push(
  placeholder : Array[Double],
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  placeholder.push(x)
  placeholder.push(y)
  placeholder.push(z)
}

///| 输出三角的一个角点(r186 addVertex:从 placeholder 拷贝到 verticesArray)
fn ExtrudeState::add_vertex(self : ExtrudeState, index : Int) -> Unit {
  self.vertices_array.push(self.placeholder[index * 3 + 0])
  self.vertices_array.push(self.placeholder[index * 3 + 1])
  self.vertices_array.push(self.placeholder[index * 3 + 2])
}

///| 输出一个 uv(r186 addUV)
fn ExtrudeState::add_uv(self : ExtrudeState, vector2 : @math3d.Vector2) -> Unit {
  self.uv_array.push(vector2.x)
  self.uv_array.push(vector2.y)
}

///| 输出一个盖面三角及其 uv(r186 f3;uv 走 WorldUVGenerator.generateTopUV)
fn ExtrudeState::f3(self : ExtrudeState, a : Int, b : Int, c : Int) -> Unit {
  self.add_vertex(a)
  self.add_vertex(b)
  self.add_vertex(c)
  let next_index = self.vertices_array.length() / 3
  let uvs = generate_top_uv(
    self.vertices_array,
    next_index - 3,
    next_index - 2,
    next_index - 1,
  )
  self.add_uv(uvs[0])
  self.add_uv(uvs[1])
  self.add_uv(uvs[2])
}

///| 输出一个侧面四边形(两三角)及其 uv(r186 f4;uv 走
///| WorldUVGenerator.generateSideWallUV,六角点序 (a,b,d,b,c,d))
fn ExtrudeState::f4(
  self : ExtrudeState,
  a : Int,
  b : Int,
  c : Int,
  d : Int,
) -> Unit {
  self.add_vertex(a)
  self.add_vertex(b)
  self.add_vertex(d)
  self.add_vertex(b)
  self.add_vertex(c)
  self.add_vertex(d)
  let next_index = self.vertices_array.length() / 3
  // nextIndex-6=a、-3=b(第二三角首角点)、-2=c、-1=d
  let uvs = generate_side_wall_uv(
    self.vertices_array,
    next_index - 6,
    next_index - 3,
    next_index - 2,
    next_index - 1,
  )
  // 三角一 (a,b,d) 取 uvs[0],[1],[3];三角二 (b,c,d) 取 [1],[2],[3]
  self.add_uv(uvs[0])
  self.add_uv(uvs[1])
  self.add_uv(uvs[3])
  self.add_uv(uvs[1])
  self.add_uv(uvs[2])
  self.add_uv(uvs[3])
}

///| 顶/底盖面(r186 buildLidFaces:bevel 时取首末 bevel 层,否则取首末
///| steps 层;addGroup 未迁 —— 本仓无 groups 面)
fn build_lid_faces(
  state : ExtrudeState,
  faces : Array[Array[Int]],
  bevel_enabled : Bool,
  steps : Int,
  bevel_segments : Int,
) -> Unit {
  let vlen = state.vlen
  if bevel_enabled {
    // let layer = 0; // steps + 1(r186 注释同式保留)
    let mut offset = vlen * 0
    // Bottom faces
    for i in 0..<faces.length() {
      let face = faces[i]
      state.f3(face[2] + offset, face[1] + offset, face[0] + offset)
    }
    // let layer = steps + bevelSegments * 2;
    offset = vlen * (steps + bevel_segments * 2)
    // Top faces
    for i in 0..<faces.length() {
      let face = faces[i]
      state.f3(face[0] + offset, face[1] + offset, face[2] + offset)
    }
  } else {
    // Bottom faces
    for i in 0..<faces.length() {
      let face = faces[i]
      state.f3(face[2], face[1], face[0])
    }
    // Top faces
    for i in 0..<faces.length() {
      let face = faces[i]
      state.f3(
        face[0] + vlen * steps,
        face[1] + vlen * steps,
        face[2] + vlen * steps,
      )
    }
  }
}

///| 侧面组(r186 buildSideFaces:外环 + 各孔依次 sidewalls,layeroffset
///| 按点列长度累进)
fn build_side_faces(
  state : ExtrudeState,
  contour : Array[@math3d.Vector2],
  holes : Array[Array[@math3d.Vector2]],
  steps : Int,
  bevel_segments : Int,
) -> Unit {
  let mut layeroffset = 0
  sidewalls(state, contour, layeroffset, steps, bevel_segments)
  layeroffset += contour.length()
  for h in 0..<holes.length() {
    let ahole = holes[h]
    sidewalls(state, ahole, layeroffset, steps, bevel_segments)
    //, true(r186 注释同式保留)
    layeroffset += ahole.length()
  }
}

///| 单个环的侧面条带(r186 sidewalls:`while ( -- i >= 0 )` 倒序,j=i、
///| k=i-1(回绕到环末点),逐层 s ∈ [0, steps + bevelSegments×2) 出 f4)
fn sidewalls(
  state : ExtrudeState,
  contour : Array[@math3d.Vector2],
  layeroffset : Int,
  steps : Int,
  bevel_segments : Int,
) -> Unit {
  let vlen = state.vlen
  let mut i = contour.length()
  while i > 0 {
    i -= 1
    let j = i
    let mut k = i - 1
    if k < 0 {
      k = contour.length() - 1
    }
    for s in 0..<(steps + bevel_segments * 2) {
      let slen1 = vlen * s
      let slen2 = vlen * (s + 1)
      let a = layeroffset + j + slen1
      let b = layeroffset + k + slen1
      let c = layeroffset + k + slen2
      let d = layeroffset + j + slen2
      state.f4(a, b, c, d)
    }
  }
}

// ---------------------------------------------------------------------------
// 几何辅助(r186 addShape 内的 getBevelVec/scalePt2/mergeOverlappingPoints)
// ---------------------------------------------------------------------------

///| 点的倒角位移向量(r186 getBevelVec:inPt 处相邻两边各自左移 1 单位后
///| 的交点方向;共线边特判 straight sequence / spike 两分支)
fn get_bevel_vec(
  in_pt : @math3d.Vector2,
  in_prev : @math3d.Vector2,
  in_next : @math3d.Vector2,
) -> @math3d.Vector2 {
  // good reading for geometry algorithms (here: line-line intersection)
  // http://geomalgorithms.com/a05-_intersect-1.html(r186 注释同式)
  let v_prev_x = in_pt.x - in_prev.x
  let v_prev_y = in_pt.y - in_prev.y
  let v_next_x = in_next.x - in_pt.x
  let v_next_y = in_next.y - in_pt.y
  let v_prev_lensq = v_prev_x * v_prev_x + v_prev_y * v_prev_y
  // check for collinear edges
  let collinear0 = v_prev_x * v_next_y - v_prev_y * v_next_x
  let mut v_trans_x = 0.0
  let mut v_trans_y = 0.0
  let mut shrink_by = 0.0
  if collinear0.abs() > 2.220446049250313e-16 {
    // Number.EPSILON
    // not collinear
    // length of vectors for normalizing
    let v_prev_len = v_prev_lensq.sqrt()
    let v_next_len = (v_next_x * v_next_x + v_next_y * v_next_y).sqrt()
    // shift adjacent points by unit vectors to the left
    let pt_prev_shift_x = in_prev.x - v_prev_y / v_prev_len
    let pt_prev_shift_y = in_prev.y + v_prev_x / v_prev_len
    let pt_next_shift_x = in_next.x - v_next_y / v_next_len
    let pt_next_shift_y = in_next.y + v_next_x / v_next_len
    // scaling factor for v_prev to intersection point
    let sf = ((pt_next_shift_x - pt_prev_shift_x) * v_next_y -
      (pt_next_shift_y - pt_prev_shift_y) * v_next_x) /
      (v_prev_x * v_next_y - v_prev_y * v_next_x)
    // vector from inPt to intersection point
    v_trans_x = pt_prev_shift_x + v_prev_x * sf - in_pt.x
    v_trans_y = pt_prev_shift_y + v_prev_y * sf - in_pt.y
    // Don't normalize!, otherwise sharp corners become ugly
    //  but prevent crazy spikes(r186 注释同式)
    let v_trans_lensq = v_trans_x * v_trans_x + v_trans_y * v_trans_y
    if v_trans_lensq <= 2.0 {
      return @math3d.Vector2::new(v_trans_x, v_trans_y)
    }
    shrink_by = (v_trans_lensq / 2.0).sqrt()
  } else {
    // handle special case of collinear edges
    let mut direction_eq = false // assumes: opposite
    if v_prev_x > 2.220446049250313e-16 {
      if v_next_x > 2.220446049250313e-16 {
        direction_eq = true
      }
    } else {
      if v_prev_x < -2.220446049250313e-16 {
        if v_next_x < -2.220446049250313e-16 {
          direction_eq = true
        }
      } else {
        if js_sign(v_prev_y) == js_sign(v_next_y) {
          direction_eq = true
        }
      }
    }
    if direction_eq {
      // log("Warning: lines are a straight sequence")(r186 注释同式)
      v_trans_x = -v_prev_y
      v_trans_y = v_prev_x
      shrink_by = v_prev_lensq.sqrt()
    } else {
      // log("Warning: lines are a straight spike")(r186 注释同式)
      v_trans_x = v_prev_x
      v_trans_y = v_prev_y
      shrink_by = (v_prev_lensq / 2.0).sqrt()
    }
  }
  @math3d.Vector2::new(v_trans_x / shrink_by, v_trans_y / shrink_by)
}

///| Math.sign(r186 getBevelVec 共线分支用;JS Math.sign(-0)=-0,与 0 相等)
fn js_sign(v : Double) -> Double {
  if v > 0.0 {
    1.0
  } else if v < 0.0 {
    -1.0
  } else {
    0.0
  }
}

///| 点沿位移向量平移(r186 scalePt2:pt.clone().addScaledVector(vec, size);
///| r186 的 `if ( ! vec ) error( … )` 恒不触发 —— contourMovements/
///| holesMovements 均为全量赋值,无空洞)
fn scale_pt2(
  pt : @math3d.Vector2,
  vec : @math3d.Vector2,
  size : Double,
) -> @math3d.Vector2 {
  pt.add(vec.multiply_scalar(size))
}

///| 合并相邻重复点(r186 mergeOverlappingPoints:距离在缩放阈值内的相邻点
///| 原地 splice 删除;THRESHOLD=1e-10 经验值,阈值按点坐标量级缩放)
fn merge_overlapping_points(points : Array[@math3d.Vector2]) -> Unit {
  // 空点列:r186 prevPos=undefined 但循环不进入,无副作用;这里防御越界
  if points.length() == 0 {
    return
  }
  let threshold = 1.0e-10
  let threshold_sq = threshold * threshold
  let mut prev_pos = points[0]
  let mut i = 1
  while i <= points.length() {
    // r186 `i % points.length` 每轮重取长度(splice 后变短)
    let current_index = i % points.length()
    let current_pos = points[current_index]
    let dx = current_pos.x - prev_pos.x
    let dy = current_pos.y - prev_pos.y
    let dist_sq = dx * dx + dy * dy
    let scaling_factor_sqrt = fmax(
      fmax(current_pos.x.abs(), current_pos.y.abs()),
      fmax(prev_pos.x.abs(), prev_pos.y.abs()),
    )
    let threshold_sq_scaled = threshold_sq * scaling_factor_sqrt * scaling_factor_sqrt
    if dist_sq <= threshold_sq_scaled {
      // points.splice( currentIndex, 1 )
      splice_at(points, current_index)
      i -= 1
    } else {
      prev_pos = current_pos
    }
    i += 1
  }
}

///| Math.max(r186 mergeOverlappingPoints 的缩放因子取最大坐标绝对值)
fn fmax(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///| Array.prototype.splice(index, 1) 的原地删除语义(后元素前移 + pop 末位)
fn splice_at(points : Array[@math3d.Vector2], index : Int) -> Unit {
  let n = points.length()
  let mut t = index
  while t < n - 1 {
    points[t] = points[t + 1]
    t += 1
  }
  ignore(points.pop())
}

///| 逐点计算 bevel 位移(r186 addShape 内的 j/k 环绕循环:
///| (j=i 前一点)---(i)---(k=i 后一点),j/k 到达 il 即回绕到 0)
fn compute_movements(
  ring : Array[@math3d.Vector2],
) -> Array[@math3d.Vector2] {
  let movements : Array[@math3d.Vector2] = []
  let il = ring.length()
  let mut i = 0
  let mut j = il - 1
  let mut k = i + 1
  while i < il {
    if j == il {
      j = 0
    }
    if k == il {
      k = 0
    }
    movements.push(get_bevel_vec(ring[i], ring[j], ring[k]))
    i += 1
    j += 1
    k += 1
  }
  movements
}

// ---------------------------------------------------------------------------
// UVGenerator(r186 WorldUVGenerator 逐字:默认且唯一的实现)
// ---------------------------------------------------------------------------

///| 盖面 uv(r186 WorldUVGenerator.generateTopUV:顶点 xy 原值)
fn generate_top_uv(
  vertices : Array[Double],
  index_a : Int,
  index_b : Int,
  index_c : Int,
) -> Array[@math3d.Vector2] {
  [
    @math3d.Vector2::new(vertices[index_a * 3], vertices[index_a * 3 + 1]),
    @math3d.Vector2::new(vertices[index_b * 3], vertices[index_b * 3 + 1]),
    @math3d.Vector2::new(vertices[index_c * 3], vertices[index_c * 3 + 1]),
  ]
}

///| 侧面 uv(r186 WorldUVGenerator.generateSideWallUV:按 ab 边主轴选
///| x 或 y 作 u、1 - z 作 v)
fn generate_side_wall_uv(
  vertices : Array[Double],
  index_a : Int,
  index_b : Int,
  index_c : Int,
  index_d : Int,
) -> Array[@math3d.Vector2] {
  let a_x = vertices[index_a * 3]
  let a_y = vertices[index_a * 3 + 1]
  let a_z = vertices[index_a * 3 + 2]
  let b_x = vertices[index_b * 3]
  let b_y = vertices[index_b * 3 + 1]
  let b_z = vertices[index_b * 3 + 2]
  let c_x = vertices[index_c * 3]
  let c_y = vertices[index_c * 3 + 1]
  let c_z = vertices[index_c * 3 + 2]
  let d_x = vertices[index_d * 3]
  let d_y = vertices[index_d * 3 + 1]
  let d_z = vertices[index_d * 3 + 2]
  if (a_y - b_y).abs() < (a_x - b_x).abs() {
    [
      @math3d.Vector2::new(a_x, 1.0 - a_z),
      @math3d.Vector2::new(b_x, 1.0 - b_z),
      @math3d.Vector2::new(c_x, 1.0 - c_z),
      @math3d.Vector2::new(d_x, 1.0 - d_z),
    ]
  } else {
    [
      @math3d.Vector2::new(a_y, 1.0 - a_z),
      @math3d.Vector2::new(b_y, 1.0 - b_z),
      @math3d.Vector2::new(c_y, 1.0 - c_z),
      @math3d.Vector2::new(d_y, 1.0 - d_z),
    ]
  }
}

// ---------------------------------------------------------------------------
// 法线(r186 BufferGeometry.computeVertexNormals 的非索引三角汤分支 +
// normalizeNormals;ExtrudeGeometry 未 setIndex,只走该分支)
// ---------------------------------------------------------------------------

///| 非索引三角汤的逐顶点法线(r186 computeVertexNormals 的
///| "non-indexed elements (unconnected triangle soup)" 分支:每三角
///| cb = (pC−pB) × (pA−pB),三个角点法线均置 cb,最后逐顶点归一)
fn compute_vertex_normals(positions : Array[Double]) -> Array[Double] {
  let normals : Array[Double] = []
  let count = positions.length() / 3
  let mut n = 0
  while n < count {
    normals.push(0.0)
    normals.push(0.0)
    normals.push(0.0)
    n += 1
  }
  let mut i = 0
  while i + 2 < count {
    // 三角 (i, i+1, i+2)(r186 for ( i; i < il; i += 3 ))
    let ax = positions[i * 3]
    let ay = positions[i * 3 + 1]
    let az = positions[i * 3 + 2]
    let bx = positions[(i + 1) * 3]
    let by = positions[(i + 1) * 3 + 1]
    let bz = positions[(i + 1) * 3 + 2]
    let cx = positions[(i + 2) * 3]
    let cy = positions[(i + 2) * 3 + 1]
    let cz = positions[(i + 2) * 3 + 2]
    // cb.subVectors( pC, pB ); ab.subVectors( pA, pB ); cb.cross( ab );
    let cb_x = cx - bx
    let cb_y = cy - by
    let cb_z = cz - bz
    let ab_x = ax - bx
    let ab_y = ay - by
    let ab_z = az - bz
    let fx = cb_y * ab_z - cb_z * ab_y
    let fy = cb_z * ab_x - cb_x * ab_z
    let fz = cb_x * ab_y - cb_y * ab_x
    for k in [i, i + 1, i + 2] {
      normals[k * 3] = fx
      normals[k * 3 + 1] = fy
      normals[k * 3 + 2] = fz
    }
    i += 3
  }
  // normalizeNormals(r186:逐顶点 Vector3.normalize)
  let mut k = 0
  while k < count {
    let x = normals[k * 3]
    let y = normals[k * 3 + 1]
    let z = normals[k * 3 + 2]
    let len = (x * x + y * y + z * z).sqrt()
    let d = if len == 0.0 { 1.0 } else { len }
    normals[k * 3] = x / d
    normals[k * 3 + 1] = y / d
    normals[k * 3 + 2] = z / d
    k += 1
  }
  normals
}
