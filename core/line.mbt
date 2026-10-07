// three.js Line 迁移:折线与线段对(A7,瞄准线/弹道/血条的基础)。
// Line = 顶点依次相连的条带(WGPU LINE_STRIP);LineSegments = 两两一档的
// 独立线段(WGPU LINE_LIST),网格线等成对端点场景零重复顶点。
// 材质走 LineBasicMaterial + basic 族管线(mvp + 主色,顶点色可选乘)。
// Line/LineSegments 为零字段标记类型(静态构造器命名空间),与 Mesh::new
// 同构:构造产出场景图节点 Object3D,直接 scene.add 挂载。
// 本批(objects 直译批,计划 §2.9 ①)附加:LineLoop(闭合环,topology=3,
// 构造时几何尾部补首顶点闭合 —— wgpu 无 LINE_LOOP 原语,以 line_strip
// 管线承载;raycast 走 intersect_line 的 strip 步进,尾部重复顶点即
// r186 的闭合段 end-1→start,见记档)与 compute_line_distances
// (r186 Line/LineSegments 同名方法直译,逐段累积距离写
// geometry.line_distances 通道)。

///|
/// 折线标记类型(three.js Line;构造产出 Object3D 节点)
pub(all) struct Line {}

///|
/// 独立线段对标记类型(three.js LineSegments;构造产出 Object3D 节点)
pub(all) struct LineSegments {}

///|
/// 折线(three.js Line:几何顶点首尾相连;线不投/不收阴影——A5 阴影
/// 深度管线按三角面光栅化,three.js Line.castShadow 默认 false 同语义)
pub fn Line::new(geometry : BufferGeometry, material : Material) -> Object3D {
  let o = Object3D::new()
  o.mesh = Some({
    geometry,
    material,
    cast_shadow: false,
    receive_shadow: false,
    topology: 1,
  })
  o
}

///|
/// 折线从位置数组直接构建(xyz 连续;colors? 给出顶点色时写入几何
/// 并置材质 vertex_colors=true,渲染时乘进主色)
pub fn Line::from_positions(
  positions : Array[Double],
  material : Material,
  colors? : Array[Double],
) -> Object3D {
  let geo = BufferGeometry::from_positions(positions)
  match colors {
    Some(cs) => {
      geo.set_colors(cs)
      material.vertex_colors = true
    }
    None => ()
  }
  Line::new(geo, material)
}

///|
/// 独立线段对(three.js LineSegments:顶点两两一档,(v0,v1)(v2,v3)…;
/// 阴影语义同 Line,不投不收)
pub fn LineSegments::new(
  geometry : BufferGeometry,
  material : Material,
) -> Object3D {
  let o = Object3D::new()
  o.mesh = Some({
    geometry,
    material,
    cast_shadow: false,
    receive_shadow: false,
    topology: 2,
  })
  o
}

///|
/// 线段对从位置数组直接构建(端点对 xyz 连续;colors? 同 Line)
pub fn LineSegments::from_positions(
  positions : Array[Double],
  material : Material,
  colors? : Array[Double],
) -> Object3D {
  let geo = BufferGeometry::from_positions(positions)
  match colors {
    Some(cs) => {
      geo.set_colors(cs)
      material.vertex_colors = true
    }
    None => ()
  }
  LineSegments::new(geo, material)
}

///|
/// 闭合环标记类型(three.js LineLoop;构造产出 Object3D 节点)
pub(all) struct LineLoop {}

///|
/// 闭合环(three.js LineLoop:末顶点连回首顶点)。【承载记档】wgpu 无
/// LINE_LOOP 图元,以 line_strip 管线承载:构造时克隆源几何并在尾部
/// 追加首顶点(索引化则追加 indices[0])把闭合段物化为最后一段条带 ——
/// 绘制、raycast(strip 步进自然含末段→首段)、draw_range 三面同源,
/// 与 r186"主环段 + isLineLoop 追加闭合段"的命中集/次序逐段一致;
/// 代价=顶点数 n+1(r186 为 n,闭合由图元承担)。uv/colors 通道随
/// 追加同步(通道对齐),源几何不被改动
pub fn LineLoop::new(geometry : BufferGeometry, material : Material) -> Object3D {
  let o = Object3D::new()
  o.mesh = Some(
    {
      geometry: line_loop_close_geometry(geometry),
      material,
      cast_shadow: false,
      receive_shadow: false,
      topology: 3,
    },
  )
  o
}

///|
/// 闭合环从位置数组直接构建(xyz 连续;colors? 同 Line)
pub fn LineLoop::from_positions(
  positions : Array[Double],
  material : Material,
  colors? : Array[Double],
) -> Object3D {
  let geo = BufferGeometry::from_positions(positions)
  match colors {
    Some(cs) => {
      geo.set_colors(cs)
      material.vertex_colors = true
    }
    None => ()
  }
  LineLoop::new(geo, material)
}

// LineLoop 闭合几何:克隆源几何并尾部追加首顶点(非索引)/首索引(索引化)
fn line_loop_close_geometry(src : BufferGeometry) -> BufferGeometry {
  let g = src.clone()
  let vc = g.vertex_count()
  if vc < 2 {
    return g
  }
  if g.indices.length() > 0 {
    g.indices.push(g.indices[0])
  } else {
    for k in 0..<3 {
      g.positions.push(g.positions[k])
    }
    if g.uvs.length() == vc * 2 {
      for k in 0..<2 {
        g.uvs.push(g.uvs[k])
      }
    }
    if g.colors.length() == vc * 3 {
      for k in 0..<3 {
        g.colors.push(g.colors[k])
      }
    }
  }
  g
}

///| 折线逐顶点累积距离(r186 Line.computeLineDistances 直译:lineDistances
/// [0]=0,此后每顶点 += 前段欧氏距离;仅非索引几何,索引化几何静默不写
/// —— r186 走 warn,本仓无日志通道,行为面等价为不产出距离)。写入
/// geometry.line_distances;LineLoop 共用本式(r186 继承无覆写)
pub fn Line::compute_line_distances(object : Object3D) -> Unit {
  let mesh = match object.mesh {
    Some(m) => m
    None => return
  }
  if mesh.topology != 1 && mesh.topology != 3 {
    return
  }
  let geometry = mesh.geometry
  if geometry.indices.length() > 0 {
    return
  }
  line_accumulate_distances(geometry)
}

///| 线段对逐顶点距离(r186 LineSegments.computeLineDistances 直译:每对
/// (i,i+1) 计 —— i 取前对末值、i+1 取本段长度,各对独立起量)
pub fn LineSegments::compute_line_distances(
  object : Object3D,
) -> Unit {
  let mesh = match object.mesh {
    Some(m) => m
    None => return
  }
  if mesh.topology != 2 {
    return
  }
  let geometry = mesh.geometry
  if geometry.indices.length() > 0 {
    return
  }
  let positions = geometry.positions
  let vc = positions.length() / 3
  let out = geometry.line_distances
  out.clear()
  let mut i = 0
  while i + 1 < vc {
    let ax = positions[i * 3]
    let ay = positions[i * 3 + 1]
    let az = positions[i * 3 + 2]
    let bx = positions[(i + 1) * 3]
    let by = positions[(i + 1) * 3 + 1]
    let bz = positions[(i + 1) * 3 + 2]
    let seg = ((bx - ax) * (bx - ax) + (by - ay) * (by - ay) + (bz - az) * (bz - az)).sqrt()
    out.push(if i == 0 { 0.0 } else { out[i - 1] })
    out.push(out[i] + seg)
    i += 2
  }
}

///| 闭合环逐顶点累积距离(r186 LineLoop 继承 Line.computeLineDistances:
/// 沿顶点序累积;本仓闭合段已物化为尾部重复顶点,累积自然含末段→首段
/// 的长度 —— 对 LineDashedMaterial 的环虚线更自洽,记档)
pub fn LineLoop::compute_line_distances(object : Object3D) -> Unit {
  Line::compute_line_distances(object)
}

// 折线累积(Line/LineLoop 共用):out[k] = out[k-1] + |v_k - v_{k-1}|
fn line_accumulate_distances(geometry : BufferGeometry) -> Unit {
  let positions = geometry.positions
  let vc = positions.length() / 3
  let out = geometry.line_distances
  out.clear()
  if vc == 0 {
    return
  }
  out.push(0.0)
  let mut i = 1
  while i < vc {
    let dx = positions[i * 3] - positions[(i - 1) * 3]
    let dy = positions[i * 3 + 1] - positions[(i - 1) * 3 + 1]
    let dz = positions[i * 3 + 2] - positions[(i - 1) * 3 + 2]
    out.push(out[i - 1] + (dx * dx + dy * dy + dz * dz).sqrt())
    i += 1
  }
}
