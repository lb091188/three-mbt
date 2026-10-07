// three.js BufferGeometry 迁移:顶点属性与索引(interleaved 后续按需)。
// core 批 B 附加数据面(apply 家族/to_non_indexed/merge/groups/draw_range/
// morph 槽/bounding 缓存/clone·copy)—— 固定五通道(positions/normals/
// uvs/colors/indices)的字段名与语义不动,渲染器既有消费面不变。

///| draw_range.count 的"无限"哨兵:承载 three.js drawRange.count=Infinity
///| 默认语义(Int 无 Infinity,取上限;消费端 clamp 后使用)
pub const DRAW_RANGE_INFINITY : Int = 2147483647

///| 绘制范围(three.js drawRange {start,count}:非索引几何按顶点计、
///| 索引几何按索引计;raycaster 消费,渲染器暂不消费)
pub(all) struct DrawRange {
  /// 起始顶点/索引
  start : Int
  /// 数量(DRAW_RANGE_INFINITY=不限)
  count : Int
}

///| 全量绘制范围(three.js 默认 {0, Infinity})
pub fn DrawRange::full() -> DrawRange {
  { start: 0, count: DRAW_RANGE_INFINITY }
}

///| 几何分组(three.js BufferGeometry.groups 元素:多材质多次绘制的
///| 数据面;渲染器暂不消费,记档)
pub(all) struct GeometryGroup {
  /// 本组起始元素(非索引=顶点,索引化=索引)
  start : Int
  /// 本组元素数
  count : Int
  /// 材质数组下标(three.js materialIndex)
  material_index : Int
}

///|
/// 顶点几何(position/normals/uvs/colors 交错前为独立数组)
pub(all) struct BufferGeometry {
  /// 顶点位置 xyz 连续
  positions : Array[Double]
  /// 法线 xyz 连续(可选,长度与 positions 相等或为空)
  normals : Array[Double]
  /// 纹理坐标 uv 连续(可选,长度为顶点数×2 或为空;lit 管线缺省补 (0,0))
  uvs : Array[Double]
  /// 顶点色 rgb 连续(可选,长度为顶点数×3 或为空;材质 vertex_colors=true 时乘进主色,
  /// 管线侧缺省补 (1,1,1) 白 —— 与 three.js 默认顶点色语义一致)
  colors : Array[Double]
  /// 顶点索引(空 = 非索引化绘制)
  indices : Array[UInt]
  /// 线逐顶点累积距离(three.js 'lineDistance' 属性,r186 Line/
  /// LineSegments.computeLineDistances 写入;固定通道风格第六槽:每顶点
  /// 1 分量、长度=顶点数或空;LineDashedMaterial 的着色消费留阶段 2 记档)
  line_distances : Array[Double]
  // —— core 批 B 附加数据面(见文件头)——
  /// 多材质分组(three.js groups;数据面,渲染器暂不消费)
  groups : Array[GeometryGroup]
  /// 绘制范围(three.js drawRange;默认全量,raycaster 消费;set_draw_range
  /// 整体替换)
  mut draw_range : DrawRange
  /// morph 目标数据槽(three.js morphAttributes:每通道名一组目标属性,
  /// 值为 BufferAttribute 数组 —— r186 实况(morphAttributes.position=
  /// [BufferAttribute…],computeBounding* 逐属性消费);动画阶段消费,
  /// 本批纯数据面;copy/clone 整体替换故 mut
  mut morph_attributes : Map[String, Array[BufferAttribute]]
  /// morph 目标是否相对偏移(three.js morphTargetsRelative)
  mut morph_targets_relative : Bool
  /// 包围盒缓存(None=未算;compute_bounding_box 落缓存;
  /// set_positions/set_vertex 变更后失效,直改数组需手动重算 —— three.js 同口径)
  mut bounding_box : @math3d.Box3?
  /// 包围球缓存(None=未算;compute_bounding_sphere 落缓存,raycaster
  /// 优先取;失效口径同 bounding_box)
  mut bounding_sphere : @math3d.Sphere?
}

///| 通用构造(五通道均可缺省;core 批 B 前的裸结构字面量构造统一收口到
///| 此,新增数据面取默认)
pub fn BufferGeometry::make(
  positions~ : Array[Double] = [],
  normals~ : Array[Double] = [],
  uvs~ : Array[Double] = [],
  colors~ : Array[Double] = [],
  indices~ : Array[UInt] = [],
  line_distances~ : Array[Double] = [],
) -> BufferGeometry {
  {
    positions,
    normals,
    uvs,
    colors,
    indices,
    line_distances,
    groups: [],
    draw_range: DrawRange::full(),
    morph_attributes: {},
    morph_targets_relative: false,
    bounding_box: None,
    bounding_sphere: None,
  }
}

///|
/// 空几何
pub fn BufferGeometry::empty() -> BufferGeometry {
  BufferGeometry::make()
}

///|
/// 从位置数组构建非索引化几何(xyz 连续;线几何等按顶点序绘制的场景)
pub fn BufferGeometry::from_positions(
  positions : Array[Double],
) -> BufferGeometry {
  BufferGeometry::make(positions=positions)
}

///| 运行时替换位置数组(内容覆写;顶点数变化后由渲染层 update_vertices

///|
/// 检测尺寸失配并按新数组重建 GPU 缓冲)
pub fn BufferGeometry::set_positions(
  self : BufferGeometry,
  positions : Array[Double],
) -> Unit {
  self.positions.clear()
  for p in positions {
    self.positions.push(p)
  }
  // 位置整体替换:缓存包围体失效(r186 无此受控入口 —— 直改数组需手动
  // 重算;本仓 set_* 为受控变更面,顺带失效防陈旧剔除,记档)
  self.bounding_box = None
  self.bounding_sphere = None
}

///|
/// 运行时设置单个顶点位置(动态折线每帧改端点;越界静默忽略)
pub fn BufferGeometry::set_vertex(
  self : BufferGeometry,
  index : Int,
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  let n = self.vertex_count()
  if index >= 0 && index < n {
    self.positions[index * 3] = x
    self.positions[index * 3 + 1] = y
    self.positions[index * 3 + 2] = z
    // 顶点位置变更:缓存包围体失效(同 set_positions 记档)
    self.bounding_box = None
    self.bounding_sphere = None
  }
}

///|
/// 运行时替换顶点色数组(rgb 连续,长度应为顶点数×3)
pub fn BufferGeometry::set_colors(
  self : BufferGeometry,
  colors : Array[Double],
) -> Unit {
  self.colors.clear()
  for c in colors {
    self.colors.push(c)
  }
}

///|
/// 顶点数
pub fn BufferGeometry::vertex_count(self : BufferGeometry) -> Int {
  self.positions.length() / 3
}

///|
/// 索引数(三角形数 ×3)
pub fn BufferGeometry::index_count(self : BufferGeometry) -> Int {
  self.indices.length()
}

///| BoxGeometry:轴对齐立方体(three.js BoxGeometry 同拓扑,24 顶点/36 索引;

///|
/// 每面 UV 与 three.js 同布局:四角 (0,1)(1,1)(1,0)(0,0) 对应顶点顺序)
pub fn BufferGeometry::box(
  w : Double,
  h : Double,
  d : Double,
) -> BufferGeometry {
  let x = w / 2.0
  let y = h / 2.0
  let z = d / 2.0
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  // 每面:4 顶点(两三角)——(法线, 四角)
  let faces : Array[(Double, Double, Double, Array[(Double, Double, Double)])] = [
    (0.0, 0.0, 1.0, [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]), // 前 +Z
    (0.0, 0.0, -1.0, [(x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)]), // 后 -Z
    (1.0, 0.0, 0.0, [(x, -y, z), (x, -y, -z), (x, y, -z), (x, y, z)]), // 右 +X
    (-1.0, 0.0, 0.0, [(-x, -y, -z), (-x, -y, z), (-x, y, z), (-x, y, -z)]), // 左 -X
    (0.0, 1.0, 0.0, [(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)]), // 上 +Y
    (0.0, -1.0, 0.0, [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z)]), // 下 -Y
  ]
  // 每面四角 UV(three.js buildPlane:左下→右下→右上→左上 的 (u,v) 组)
  let face_uvs : Array[(Double, Double)] = [
    (0.0, 0.0),
    (1.0, 0.0),
    (1.0, 1.0),
    (0.0, 1.0),
  ]
  let mut base : UInt = 0U
  for i, face in faces {
    let (nx, ny, nz, quad) = face
    for j, corner in quad {
      let (px, py, pz) = corner
      positions.push(px)
      positions.push(py)
      positions.push(pz)
      normals.push(nx)
      normals.push(ny)
      normals.push(nz)
      let (u, v) = face_uvs[j]
      uvs.push(u)
      uvs.push(v)
    }
    ignore(i)
    indices.push(base)
    indices.push(base + 1)
    indices.push(base + 2)
    indices.push(base)
    indices.push(base + 2)
    indices.push(base + 3)
    base = base + 4
  }
  BufferGeometry::make(
    positions=positions,
    normals=normals,
    uvs=uvs,
    indices=indices,
  )
}

///| PlaneGeometry:XY 平面(朝 +Z),seg 1×1;

///|
/// UV 与 three.js 同布局:四顶点 (0,0)(1,0)(1,1)(0,1)
pub fn BufferGeometry::plane(w : Double, h : Double) -> BufferGeometry {
  let x = w / 2.0
  let y = h / 2.0
  {
    positions: [-x, -y, 0.0, x, -y, 0.0, x, y, 0.0, -x, y, 0.0],
    normals: [0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0],
    uvs: [0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
    colors: [],
    indices: [0, 1, 2, 0, 2, 3],
    line_distances: [],
    groups: [],
    draw_range: DrawRange::full(),
    morph_attributes: {},
    morph_targets_relative: false,
    bounding_box: None,
    bounding_sphere: None,
  }
}

///| BoxGeometry 分段构造:与 three.js BoxGeometry(width/height/depthSegments)
///| 网格布局逐字同式(六面各经 buildPlane 轴置换生成,px/nx/py/ny/pz/nz 顺序,
///| 每面 (gx+1)×(gy+1) 顶点、每格两三角,uv=(ix/gx, 1-iy/gy),
///| 法线取面法向;nz/nx/ny 面传负 depth 抵消绕序)。
///| 既有 ::box 为 segments=1 的固定拓扑(顶点序不同),保持不动;
///| 本构造 1×1×1 分段时顶点/索引数与 ::box 相同(24/36)
pub fn BufferGeometry::box_segments(
  w : Double,
  h : Double,
  d : Double,
  width_segments : Int,
  height_segments : Int,
  depth_segments : Int,
) -> BufferGeometry {
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  // 六面配置:(u轴, v轴, w轴, udir, vdir, 面宽, 面高, 面深偏移, gx, gy)
  // 轴编号 0=x/1=y/2=z,与 r186 buildPlane('z','y','x',…) 的字符串轴一致
  let faces : Array[(Int, Int, Int, Double, Double, Double, Double, Double, Int, Int)] = [
    (2, 1, 0, -1.0, -1.0, d, h, w, depth_segments, height_segments), // px
    (2, 1, 0, 1.0, -1.0, d, h, -w, depth_segments, height_segments), // nx
    (0, 2, 1, 1.0, 1.0, w, d, h, width_segments, depth_segments), // py
    (0, 2, 1, 1.0, -1.0, w, d, -h, width_segments, depth_segments), // ny
    (0, 1, 2, 1.0, -1.0, w, h, d, width_segments, height_segments), // pz
    (0, 1, 2, -1.0, -1.0, w, h, -d, width_segments, height_segments), // nz
  ]
  let mut number_of_vertices = 0
  for face in faces {
    let (u, v, w_axis, udir, vdir, fw, fh, fd, gx, gy) = face
    number_of_vertices = number_of_vertices +
      box_build_plane(
        positions, normals, uvs, indices, u, v, w_axis, udir, vdir, fw, fh, fd, gx, gy,
        number_of_vertices,
      )
  }
  BufferGeometry::make(
    positions=positions,
    normals=normals,
    uvs=uvs,
    indices=indices,
  )
}

///| box_segments 内部:r186 buildPlane 同式 —— 在 (u,v) 平面网格生成顶点/法线/uv,
///| 沿 w 轴偏移 depth/2,返回本面新增顶点数
fn box_build_plane(
  positions : Array[Double],
  normals : Array[Double],
  uvs : Array[Double],
  indices : Array[UInt],
  u : Int,
  v : Int,
  w : Int,
  udir : Double,
  vdir : Double,
  width : Double,
  height : Double,
  depth : Double,
  grid_x : Int,
  grid_y : Int,
  number_of_vertices : Int,
) -> Int {
  let segment_width = width / Double::from_int(grid_x)
  let segment_height = height / Double::from_int(grid_y)
  let width_half = width / 2.0
  let height_half = height / 2.0
  let depth_half = depth / 2.0
  let grid_x1 = grid_x + 1
  let grid_y1 = grid_y + 1
  // 三分量暂存器:按轴置换写入(u/v/w 为 0=x/1=y/2=z 的轴编号)
  let vec : Array[Double] = [0.0, 0.0, 0.0]
  for iy in 0..<grid_y1 {
    let y = Double::from_int(iy) * segment_height - height_half
    for ix in 0..<grid_x1 {
      let x = Double::from_int(ix) * segment_width - width_half
      vec[u] = x * udir
      vec[v] = y * vdir
      vec[w] = depth_half
      positions.push(vec[0])
      positions.push(vec[1])
      positions.push(vec[2])
      vec[u] = 0.0
      vec[v] = 0.0
      // 面法向:负 depth 面(传 -width/-height/-depth)法向翻转
      vec[w] = if depth > 0.0 { 1.0 } else { -1.0 }
      normals.push(vec[0])
      normals.push(vec[1])
      normals.push(vec[2])
      uvs.push(Double::from_int(ix) / Double::from_int(grid_x))
      uvs.push(1.0 - Double::from_int(iy) / Double::from_int(grid_y))
    }
  }
  for iy in 0..<grid_y {
    for ix in 0..<grid_x {
      let a = number_of_vertices + ix + grid_x1 * iy
      let b = number_of_vertices + ix + grid_x1 * (iy + 1)
      let c = number_of_vertices + (ix + 1) + grid_x1 * (iy + 1)
      let d = number_of_vertices + (ix + 1) + grid_x1 * iy
      indices.push(Int::reinterpret_as_uint(a))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(c))
      indices.push(Int::reinterpret_as_uint(d))
    }
  }
  grid_x1 * grid_y1
}

///| PlaneGeometry 分段构造:与 three.js PlaneGeometry(widthSegments/heightSegments)
///| 网格布局逐字同式((ws+1)×(hs+1) 顶点、uv=(ix/ws, 1-iy/hs)、法线恒 +Z,
///| 顶点 y 取网格行高的负值翻转 —— 首行为顶边)。
///| 既有 ::plane 为 segments=1 固定拓扑(顶点序不同),保持不动;
///| 本构造 1×1 分段时与 ::plane 顶点/索引数相同(4/6)
pub fn BufferGeometry::plane_segments(
  w : Double,
  h : Double,
  width_segments : Int,
  height_segments : Int,
) -> BufferGeometry {
  let width_half = w / 2.0
  let height_half = h / 2.0
  let grid_x1 = width_segments + 1
  let grid_y1 = height_segments + 1
  let segment_width = w / Double::from_int(width_segments)
  let segment_height = h / Double::from_int(height_segments)
  let positions : Array[Double] = []
  let normals : Array[Double] = []
  let uvs : Array[Double] = []
  let indices : Array[UInt] = []
  for iy in 0..<grid_y1 {
    let y = Double::from_int(iy) * segment_height - height_half
    for ix in 0..<grid_x1 {
      let x = Double::from_int(ix) * segment_width - width_half
      positions.push(x)
      positions.push(-y)
      positions.push(0.0)
      normals.push(0.0)
      normals.push(0.0)
      normals.push(1.0)
      uvs.push(Double::from_int(ix) / Double::from_int(width_segments))
      uvs.push(1.0 - Double::from_int(iy) / Double::from_int(height_segments))
    }
  }
  for iy in 0..<height_segments {
    for ix in 0..<width_segments {
      let a = ix + grid_x1 * iy
      let b = ix + grid_x1 * (iy + 1)
      let c = ix + 1 + grid_x1 * (iy + 1)
      let d = ix + 1 + grid_x1 * iy
      indices.push(Int::reinterpret_as_uint(a))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(d))
      indices.push(Int::reinterpret_as_uint(b))
      indices.push(Int::reinterpret_as_uint(c))
      indices.push(Int::reinterpret_as_uint(d))
    }
  }
  BufferGeometry::make(
    positions=positions,
    normals=normals,
    uvs=uvs,
    indices=indices,
  )
}

///| HeightfieldGeometry:XZ 细分地形网格(水平放置,朝 +Y)。

///| 顶点 (segs_x+1)×(segs_z+1) 个,网格节点 (i,j) 的位置为

///| x = -width/2 + i/segs_x*width、z = -depth/2 + j/segs_z*depth、

///| y = sample(i, j) —— sample 由调用方提供(高程图双线性采样、程序地形皆可);

///| 顶点法线 = 邻面法线累积平均(逐三角面法线求和后归一,共点三角加权同

///| three.js computeVertexNormals 语义);

///| UV = 世界坐标 / uv_scale(u=x/scale, v=z/scale),配 Repeat 环绕平铺。

///| 三角绕序 (i,j)→(i,j+1)→(i+1,j) / (i+1,j)→(i,j+1)→(i+1,j+1),

///|
/// CCW 朝上,与 lit 管线 back-cull 配合可见面为上表面。
pub fn BufferGeometry::heightfield(
  width : Double,
  depth : Double,
  segs_x : Int,
  segs_z : Int,
  sample : (Int, Int) -> Double,
  uv_scale : Double,
) -> BufferGeometry {
  let nx = segs_x + 1
  let nz = segs_z + 1
  let positions : Array[Double] = []
  let uvs : Array[Double] = []
  // 网格节点世界 Y 先采一遍(法线累积与角点校验共用)
  let ys : Array[Double] = Array::make(nx * nz, 0.0)
  for j in 0..<nz {
    for i in 0..<nx {
      ys[j * nx + i] = sample(i, j)
    }
  }
  for j in 0..<nz {
    for i in 0..<nx {
      let x = -width / 2.0 +
        Double::from_int(i) / Double::from_int(segs_x) * width
      let z = -depth / 2.0 +
        Double::from_int(j) / Double::from_int(segs_z) * depth
      positions.push(x)
      positions.push(ys[j * nx + i])
      positions.push(z)
      uvs.push(x / uv_scale)
      uvs.push(z / uv_scale)
    }
  }
  // 索引(两三角/格)与法线累积
  let indices : Array[UInt] = []
  let acc : Array[Double] = Array::make(nx * nz * 3, 0.0)
  for j in 0..<segs_z {
    for i in 0..<segs_x {
      let v00 = j * nx + i
      let v01 = (j + 1) * nx + i
      let v10 = j * nx + i + 1
      let v11 = (j + 1) * nx + i + 1
      indices.push(v00.to_uint())
      indices.push(v01.to_uint())
      indices.push(v10.to_uint())
      indices.push(v10.to_uint())
      indices.push(v01.to_uint())
      indices.push(v11.to_uint())
      heightfield_accumulate(positions, acc, v00, v01, v10)
      heightfield_accumulate(positions, acc, v10, v01, v11)
    }
  }
  let normals : Array[Double] = []
  for k in 0..<(nx * nz) {
    let x = acc[k * 3]
    let y = acc[k * 3 + 1]
    let z = acc[k * 3 + 2]
    let len = (x * x + y * y + z * z).sqrt()
    if len < 0.0000001 {
      normals.push(0.0)
      normals.push(1.0) // 退化面(共线)兜底朝上
      normals.push(0.0)
    } else {
      normals.push(x / len)
      normals.push(y / len)
      normals.push(z / len)
    }
  }
  BufferGeometry::make(
    positions=positions,
    normals=normals,
    uvs=uvs,
    indices=indices,
  )
}

///| heightfield 内部:三角 (a,b,c) 的未归一面法线(叉积,面积加权)

///|
/// 累加到三顶点的法线累加器 acc(行主序 xyz 连排)
fn heightfield_accumulate(
  positions : Array[Double],
  acc : Array[Double],
  a : Int,
  b : Int,
  c : Int,
) -> Unit {
  let ax = positions[a * 3]
  let ay = positions[a * 3 + 1]
  let az = positions[a * 3 + 2]
  let e1x = positions[b * 3] - ax
  let e1y = positions[b * 3 + 1] - ay
  let e1z = positions[b * 3 + 2] - az
  let e2x = positions[c * 3] - ax
  let e2y = positions[c * 3 + 1] - ay
  let e2z = positions[c * 3 + 2] - az
  // 叉积 e1×e2 = 未归一面法线(除以 2 对后续归一无关)
  let fx = e1y * e2z - e1z * e2y
  let fy = e1z * e2x - e1x * e2z
  let fz = e1x * e2y - e1y * e2x
  for k in [a, b, c] {
    acc[k * 3] += fx
    acc[k * 3 + 1] += fy
    acc[k * 3 + 2] += fz
  }
}

// ================= core 批 B:BufferGeometry 补全(r186 BufferGeometry.js
// 直译;固定五通道与生成器面不动,以下全部为附加) =================

///| 施加 4x4 变换(r186 applyMatrix4):positions 逐点全变换(含 w 除);
///| normals 经法线矩阵(4x4 左上 3x3 逆转置)变换后归一;tangent 通道
///| 本仓未设(r186 的 tangent.transformDirection 分支无对应面,记档);
///| r186 置 attribute.needsUpdate —— 本仓固定通道为裸数组无 version 载体
///| (渲染器按数组引用即时读),不设版本号,记档;缓存包围体存在则重算
pub fn BufferGeometry::apply_matrix4(
  self : BufferGeometry,
  m : @math3d.Matrix4,
) -> Unit {
  let mut i = 0
  while i + 2 < self.positions.length() {
    let v = @math3d.Vector3::new(
      self.positions[i],
      self.positions[i + 1],
      self.positions[i + 2],
    )
    let r = m.apply_point(v)
    self.positions[i] = r.x
    self.positions[i + 1] = r.y
    self.positions[i + 2] = r.z
    i += 3
  }
  let nm = @math3d.Matrix3::normal_from_matrix4(m)
  let mut k = 0
  while k + 2 < self.normals.length() {
    let v = @math3d.Vector3::new(
      self.normals[k],
      self.normals[k + 1],
      self.normals[k + 2],
    )
    let r = nm.apply(v).normalize()
    self.normals[k] = r.x
    self.normals[k + 1] = r.y
    self.normals[k + 2] = r.z
    k += 3
  }
  match self.bounding_box {
    Some(_) => self.compute_bounding_box()
    None => ()
  }
  match self.bounding_sphere {
    Some(_) => self.compute_bounding_sphere()
    None => ()
  }
}

///| 绕 X 轴旋转(r186 rotateX:makeRotationX 后 applyMatrix4;本仓经
///| make_rotation_axis 单位轴同值 —— Rodrigues 特例,浮点差在 1 ulp 级)
pub fn BufferGeometry::rotate_x(self : BufferGeometry, angle : Double) -> Unit {
  self.apply_matrix4(
    @math3d.Matrix4::make_rotation_axis(@math3d.Vector3::unit_x(), angle),
  )
}

///| 绕 Y 轴旋转(r186 rotateY 同式)
pub fn BufferGeometry::rotate_y(self : BufferGeometry, angle : Double) -> Unit {
  self.apply_matrix4(
    @math3d.Matrix4::make_rotation_axis(@math3d.Vector3::unit_y(), angle),
  )
}

///| 绕 Z 轴旋转(r186 rotateZ 同式)
pub fn BufferGeometry::rotate_z(self : BufferGeometry, angle : Double) -> Unit {
  self.apply_matrix4(
    @math3d.Matrix4::make_rotation_axis(@math3d.Vector3::unit_z(), angle),
  )
}

///| 平移(r186 translate;链式返回 this 改 Unit 副作用 —— 仓内既定约定)
pub fn BufferGeometry::translate(
  self : BufferGeometry,
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  self.apply_matrix4(@math3d.Matrix4::make_translation(x, y, z))
}

///| 缩放(r186 scale 同式)
pub fn BufferGeometry::scale(
  self : BufferGeometry,
  x : Double,
  y : Double,
  z : Double,
) -> Unit {
  self.apply_matrix4(@math3d.Matrix4::make_scale(x, y, z))
}

///| 按包围盒居中(r186 center:computeBoundingBox → 盒心取负平移)。
///| 【返回值偏差记档】three.js 返回 this(链式);本仓返回本次施加的
///| 平移偏移(=-盒心),供调用方回记位移(居中变换的位移补偿口径)。空几何:r186 盒心
///| NaN 会污染顶点,本仓 math3d get_center 空盒守卫得零向量 → 无操作,
///| 记档
pub fn BufferGeometry::center(self : BufferGeometry) -> @math3d.Vector3 {
  self.compute_bounding_box()
  let offset = match self.bounding_box {
    Some(b) => b.get_center().negate()
    None => @math3d.Vector3::zero()
  }
  self.translate(offset.x, offset.y, offset.z)
  offset
}

///| 逐法线归一(r186 normalizeNormals:每条法线单位化;零向量保持零)
pub fn BufferGeometry::normalize_normals(self : BufferGeometry) -> Unit {
  let mut i = 0
  while i + 2 < self.normals.length() {
    let x = self.normals[i]
    let y = self.normals[i + 1]
    let z = self.normals[i + 2]
    let len = (x * x + y * y + z * z).sqrt()
    if len > 0.0 {
      self.normals[i] = x / len
      self.normals[i + 1] = y / len
      self.normals[i + 2] = z / len
    }
    i += 3
  }
}

///| 索引展开为非索引几何(r186 toNonIndexed):逐索引整条目拷贝
///| (positions/normals/uvs/colors 同步展开,空通道保持空 —— r186 缺席
///| 属性即不设);morph 槽逐键展开、morphTargetsRelative 随行;groups
///| 原样拷贝(r186 同式,start/count 计量差异由调用方自理);索引清空;
///| drawRange 不拷(r186 新建几何取默认,记档)。
///| 已是非索引几何:r186 warn 后原样返回 this(同一实例),记档
pub fn BufferGeometry::to_non_indexed(self : BufferGeometry) -> BufferGeometry {
  if self.indices.length() == 0 {
    return self
  }
  let g = BufferGeometry::make(
    positions=geometry_expand_indexed(self.positions, self.indices, 3),
    normals=geometry_expand_indexed(self.normals, self.indices, 3),
    uvs=geometry_expand_indexed(self.uvs, self.indices, 2),
    colors=geometry_expand_indexed(self.colors, self.indices, 3),
    line_distances=geometry_expand_indexed(
      self.line_distances,
      self.indices,
      1,
    ),
  )
  for kv in self.morph_attributes {
    let expanded : Array[BufferAttribute] = []
    for attr in kv.1 {
      expanded.push(
        BufferAttribute::make(
          geometry_expand_indexed(attr.array, self.indices, attr.item_size),
          attr.item_size,
          normalized=attr.normalized,
        ),
      )
    }
    g.morph_attributes[kv.0] = expanded
  }
  g.morph_targets_relative = self.morph_targets_relative
  for group in self.groups {
    g.groups.push(group)
  }
  g
}

// to_non_indexed 内部:r186 convertBufferAttribute —— 按 indices 逐条目
// 拷贝 src 分量;越界索引得 NaN(r186 读 undefined 落 typed array 即 NaN,
// 同式;正常几何不触发)
fn geometry_expand_indexed(
  src : Array[Double],
  indices : Array[UInt],
  item_size : Int,
) -> Array[Double] {
  let out : Array[Double] = []
  if src.length() == 0 {
    return out
  }
  for idx in indices {
    let base = idx.reinterpret_as_int() * item_size
    for j in 0..<item_size {
      let v = if base + j >= 0 && base + j < src.length() {
        src[base + j]
      } else {
        0.0 / 0.0
      }
      out.push(v)
    }
  }
  out
}

///| 同布局合并(r186 已移除 BufferGeometry.merge —— 上移 BufferGeometryUtils,
///| 本仓按其历史语义落数据层版:source 与 this 同时具备的通道,source
///| 数组元素原样续拷到 this 数组 offset×本通道 item_size 起 —— 目标侧
///| 须预置容量;索引不参与(历史 merge 即不并 index,索引化合批按需
///| 另立 mergeGeometries 语义,记档);JS TypedArray.set 越界抛
///| RangeError,MoonBit 侧防御性截断,记档;合并后缓存包围体失效
///| (r186 无对应面,本仓增益防陈旧剔除)。与 geometries 包关系:该包
///| 无手工合批面(生成器各自独立产几何),无重叠
pub fn BufferGeometry::merge(
  self : BufferGeometry,
  geometry : BufferGeometry,
  offset~ : Int = 0,
) -> Unit {
  geometry_merge_channel(self.positions, geometry.positions, offset * 3)
  if self.normals.length() > 0 && geometry.normals.length() > 0 {
    geometry_merge_channel(self.normals, geometry.normals, offset * 3)
  }
  if self.uvs.length() > 0 && geometry.uvs.length() > 0 {
    geometry_merge_channel(self.uvs, geometry.uvs, offset * 2)
  }
  if self.colors.length() > 0 && geometry.colors.length() > 0 {
    geometry_merge_channel(self.colors, geometry.colors, offset * 3)
  }
  self.bounding_box = None
  self.bounding_sphere = None
}

// merge 内部:src 元素从 start 起覆写 dst,越界静默截断
fn geometry_merge_channel(
  dst : Array[Double],
  src : Array[Double],
  start : Int,
) -> Unit {
  for i, v in src {
    let d = start + i
    if d >= 0 && d < dst.length() {
      dst[d] = v
    }
  }
}

///| 加分组(three.js addGroup:多材质分组数据面;渲染器暂不消费)
pub fn BufferGeometry::add_group(
  self : BufferGeometry,
  start : Int,
  count : Int,
  material_index~ : Int = 0,
) -> Unit {
  self.groups.push({ start, count, material_index })
}

///| 清分组(three.js clearGroups)
pub fn BufferGeometry::clear_groups(self : BufferGeometry) -> Unit {
  self.groups.clear()
}

///| 设置绘制范围(three.js setDrawRange:非索引按顶点计、索引化按索引
///| 计;count 取 DRAW_RANGE_INFINITY 表不限)
pub fn BufferGeometry::set_draw_range(
  self : BufferGeometry,
  start : Int,
  count : Int,
) -> Unit {
  self.draw_range = { start, count }
}

// r186 Box3.expandByPoint 经 Vector3.min/max(Math.min/Math.max)—— NaN
// 吸收传播;math3d Box3::set_from_array 为比较式(NaN 不入盒),数值面
// 不同,故此处按 r186 实况手写 NaN 语义的逐分量取小/取大
fn geometry_nan_min(a : Double, b : Double) -> Double {
  if a != a || b != b {
    0.0 / 0.0
  } else if a < b {
    a
  } else {
    b
  }
}

fn geometry_nan_max(a : Double, b : Double) -> Double {
  if a != a || b != b {
    0.0 / 0.0
  } else if a > b {
    a
  } else {
    b
  }
}

// r186 setFromBufferAttribute+expandByPoint 语义的空盒起步逐点扩展
// (尾部不足三分量的余量忽略,与 math3d Box3::set_from_array 同口径)
fn geometry_box_from_positions(
  positions : Array[Double],
) -> @math3d.Box3 {
  let mut min_x = 1.0 / 0.0
  let mut min_y = 1.0 / 0.0
  let mut min_z = 1.0 / 0.0
  let mut max_x = -1.0 / 0.0
  let mut max_y = -1.0 / 0.0
  let mut max_z = -1.0 / 0.0
  let mut i = 0
  while i + 2 < positions.length() {
    let x = positions[i]
    let y = positions[i + 1]
    let z = positions[i + 2]
    min_x = geometry_nan_min(min_x, x)
    min_y = geometry_nan_min(min_y, y)
    min_z = geometry_nan_min(min_z, z)
    max_x = geometry_nan_max(max_x, x)
    max_y = geometry_nan_max(max_y, y)
    max_z = geometry_nan_max(max_z, z)
    i += 3
  }
  @math3d.Box3::new(
    @math3d.Vector3::new(min_x, min_y, min_z),
    @math3d.Vector3::new(max_x, max_y, max_z),
  )
}

// r186 Math.max 语义:任一 NaN 即 NaN(粘滞);比较式写法不传播,手写
fn geometry_js_max(a : Double, b : Double) -> Double {
  if a != a || b != b {
    0.0 / 0.0
  } else if b > a {
    b
  } else {
    a
  }
}

// r186 computeBoundingSphere 算体:盒心(空盒得 NaN 中心 —— r186
// getCenter 的 min+max 半和,与 math3d get_center 的空盒零向量守卫不同)
// + 最远顶点距离;本函数为 compute_bounding_sphere 与 raycaster 现算
// (不落缓存)共用的单源
fn geometry_fresh_bounding_sphere(
  positions : Array[Double],
) -> @math3d.Sphere {
  let box = geometry_box_from_positions(positions)
  let cx = (box.min.x + box.max.x) * 0.5
  let cy = (box.min.y + box.max.y) * 0.5
  let cz = (box.min.z + box.max.z) * 0.5
  let mut max_radius_sq = 0.0
  let mut i = 0
  while i + 2 < positions.length() {
    let dx = positions[i] - cx
    let dy = positions[i + 1] - cy
    let dz = positions[i + 2] - cz
    max_radius_sq = geometry_js_max(
      max_radius_sq,
      dx * dx + dy * dy + dz * dz,
    )
    i += 3
  }
  @math3d.Sphere::new(
    @math3d.Vector3::new(cx, cy, cz),
    max_radius_sq.sqrt(),
  )
}

///| 计算并缓存包围盒(r186 computeBoundingBox:position 直读,空数组得
///| 空盒;morphAttributes 参与扩展的面不迁 —— morph 消费属动画阶段,
///| 记档;NaN 坐标:r186 有 error() 日志 —— 本仓无日志通道,数值行为
///| 保持(min/max 吸收 NaN),记档)
pub fn BufferGeometry::compute_bounding_box(self : BufferGeometry) -> Unit {
  self.bounding_box = Some(geometry_box_from_positions(self.positions))
}

///| 计算并缓存包围球(r186 computeBoundingSphere:盒心 + 最远顶点距;
///| morph 参与面同上不迁;NaN 坐标 → 半径 NaN(r186 同式仅告警),
///| 空几何 → 中心 NaN/半径 0(r186 空 position 属性同值)
pub fn BufferGeometry::compute_bounding_sphere(
  self : BufferGeometry,
) -> Unit {
  self.bounding_sphere = Some(geometry_fresh_bounding_sphere(self.positions))
}

///| 拷入源几何全部面(r186 copy:五通道/morph 槽/groups 深拷,缓存
///| 包围体随拷(Box3/Sphere 为不可变值 struct,共享即等价)、drawRange
///| /morphTargetsRelative 随行)
pub fn BufferGeometry::copy(
  self : BufferGeometry,
  source : BufferGeometry,
) -> Unit {
  self.positions.clear()
  for v in source.positions {
    self.positions.push(v)
  }
  self.normals.clear()
  for v in source.normals {
    self.normals.push(v)
  }
  self.uvs.clear()
  for v in source.uvs {
    self.uvs.push(v)
  }
  self.colors.clear()
  for v in source.colors {
    self.colors.push(v)
  }
  self.indices.clear()
  for v in source.indices {
    self.indices.push(v)
  }
  self.line_distances.clear()
  for v in source.line_distances {
    self.line_distances.push(v)
  }
  self.groups.clear()
  for group in source.groups {
    self.groups.push(group)
  }
  self.draw_range = {
    start: source.draw_range.start,
    count: source.draw_range.count,
  }
  self.morph_attributes = {}
  for kv in source.morph_attributes {
    let cloned : Array[BufferAttribute] = []
    for attr in kv.1 {
      cloned.push(attr.clone())
    }
    self.morph_attributes[kv.0] = cloned
  }
  self.morph_targets_relative = source.morph_targets_relative
  self.bounding_box = source.bounding_box
  self.bounding_sphere = source.bounding_sphere
}

///| 克隆(r186 clone:新几何 + copy;数组/morph 槽全隔离)
pub fn BufferGeometry::clone(self : BufferGeometry) -> BufferGeometry {
  let g = BufferGeometry::empty()
  g.copy(self)
  g
}
