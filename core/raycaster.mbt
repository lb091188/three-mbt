// three.js Raycaster 迁移(A12):射线拾取。子集口径:
// Ray/near/far + setFromCamera(透视/正交)+ intersectObject(s) 的
// Mesh(三角面拓扑)路径;不做 InstancedMesh/骨骼/LOD。
// 求交链路照 r186 Mesh.raycast:世界包围盒预剔除 → 射线变换到对象本地
// 空间 → 本地包围盒再剔除 → 索引/非索引三角遍历(watertight
// intersectTriangle)→ 世界距离按 near/far 过滤 → 距离升序稳定排序。
// three.js 差异(有意为之,文档注明):
//   face_normal 输出世界空间(three.js face.normal 为对象本地;消费方
//   常用口径,经 matrix_world 旋转归一,非均匀缩放下与 three.js 本地
//   法线不同向);
//   背面剔除提为 Raycaster.backface_culling 开关(本库 Material 无
//   side 字段,默认 true 对应 three.js FrontSide 默认);
//   visible 不参与过滤(three.js 同口径,隐藏物仍可命中,Layers 才是
//   官方过滤手段)。
// 本批增量(Layers/线/公告板,均为附加式):
//   layers 字段 + intersect_object(s) 的 layers 门(r186 Raycaster
//   intersect 同语义:门不过只跳本对象,子树仍递归 —— propagate 恒真,
//   LOD 的 false 短路本仓无对应物);
//   intersect_line:Line/LineSegments 逐段求交(r186 Line.raycast 直译,
//   threshold 世界单位);
//   intersect_billboard:Particle 世界空间四角 / Sprite 相机朝向四角
//   的三角求交(公告板拓扑,r186 Points/Sprite raycast 的对应物)。
// core-B 接线(BufferGeometry 补全后,r186 正式实现替换 core-A 两处
// 实况适配,详见 intersect_line/raycast_triangles 记档):
//   Mesh/线求交遍历尊重 geometry.draw_range(start/count 覆盖索引/顶点
//   区间,默认哨兵=全量,既有行为不变);
//   预剔除优先用缓存 bounding_sphere(无则现算不落缓存,行为保持)。

///| 单次命中(three.js Intersection 子集:distance/point/face.normal/object)
pub(all) struct Intersection {
  /// 射线原点到命中点的世界距离(过滤 near/far 的同一口径)
  distance : Double
  /// 命中点(世界空间)
  point : @math3d.Vector3
  /// 命中三角面法线(世界空间,单位向量;几何法线,不因命中背面翻转)
  face_normal : @math3d.Vector3
  /// 命中的场景图节点
  object : Object3D
}

///| 射线投射器
pub(all) struct Raycaster {
  /// 拾取射线(direction 须为单位向量,距离口径才准确,three.js 同约定;
  /// math3d 不可变风格,set_from_camera 整条替换)
  mut ray : @math3d.Ray
  /// 近距过滤(命中世界距离 < near 剔除;three.js 默认 0)
  mut near : Double
  /// 远距过滤(命中世界距离 > far 剔除;three.js 默认 Infinity)
  mut far : Double
  /// 背面剔除(true 只命中正面朝向射线的三角面,three.js FrontSide 默认语义)
  mut backface_culling : Bool
  /// 层过滤集(intersect_object(s)/intersect_line/intersect_billboard
  /// 按 raycaster.layers.test(obj.layers) 门控,three.js 同语义)。
  /// 【默认值偏差记档】three.js 构造为 new Layers()(只含层 0);本仓
  /// 默认全开(enable_all) —— 迁入前本库拾取完全不过滤,默认全开保持
  /// 该行为零变化(默认层节点的 test 两口径都过),需要过滤时显式
  /// layers.set(n) 收窄
  layers : Layers
  /// 相机节点(three.js raycaster.camera 的轻量替身:公告板求交只需
  /// 相机世界矩阵的右/上轴,存 Object3D 节点而非绑定具体相机结构;
  /// set_from_camera / set_from_orthographic_camera 自动写入,也可
  /// 手动赋值)
  mut camera : Object3D?
}

///| 构造(three.js Raycaster(origin, direction, near=0, far=Infinity))
pub fn Raycaster::new(
  origin : @math3d.Vector3,
  direction : @math3d.Vector3,
  near : Double,
  far : Double,
) -> Raycaster {
  let layers = Layers::new()
  layers.enable_all()
  {
    ray: @math3d.Ray::new(origin, direction),
    near,
    far,
    backface_culling: true,
    layers,
    camera: None,
  }
}

///| 由 NDC 坐标设定射线(透视相机):origin 取相机世界位置,direction 由
///| NDC 点逆投影取世界点后归一。NDC z=0.5 在本库 WebGPU 深度域 z∈[0,1]
///| 为视深中点(three.js 的 [-1,1] 域同样取 0.5)—— 方向与所取深度值
///| 无关,只要求落在视锥内,已按本库 make_perspective(z∈[0,1])验证。
///| coords 为 NDC:x 右为正、y 上为正,均 ∈ [-1,1]。相机世界矩阵先沿
///| 父链刷新(three.js 由渲染循环保证,此处自行保证免踩陈旧矩阵)。
pub fn Raycaster::set_from_camera(
  self : Raycaster,
  coords : @math3d.Vector2,
  camera : PerspectiveCamera,
) -> Unit {
  camera.obj.update_world_matrix(true, false)
  let origin = camera.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  let ndc_point = camera.projection_matrix.invert().apply_point(
    @math3d.Vector3::new(coords.x, coords.y, 0.5),
  )
  let world_point = camera.obj.matrix_world.apply_point(ndc_point)
  self.ray = @math3d.Ray::new(
    origin,
    world_point.sub(origin).normalize(),
  )
  // three.js setFromCamera 同式:记录相机(公告板求交取右/上轴用)
  self.camera = Some(camera.obj)
}

///| 由 NDC 坐标设定射线(正交相机):origin 取 NDC (x,y) 在相机平面
///| (视图 z=0)上的世界点,direction 为相机 -Z 轴变换到世界(r186
///| 同式:NDC z 取投影矩阵 e[14],正交投影 ndc_z = e[10]*z_v + e[14],
///| 取 e[14] 即 z_v=0,深度域无关)。
pub fn Raycaster::set_from_orthographic_camera(
  self : Raycaster,
  coords : @math3d.Vector2,
  camera : OrthographicCamera,
) -> Unit {
  camera.obj.update_world_matrix(true, false)
  let ndc_point = camera.projection_matrix.invert().apply_point(
    @math3d.Vector3::new(coords.x, coords.y, camera.projection_matrix.e[14]),
  )
  let origin = camera.obj.matrix_world.apply_point(ndc_point)
  let direction = camera.obj.matrix_world.apply_direction(
    @math3d.Vector3::new(0.0, 0.0, -1.0),
  )
  self.ray = @math3d.Ray::new(origin, direction)
  // 记录相机节点(three.js setFromCamera 对正交相机同样记录)
  self.camera = Some(camera.obj)
}

///| 与单对象求交(recursive=true 含全部子孙节点),结果按 distance 升序。
///| 对象世界矩阵按当前 matrix_world 取(与 three.js 同口径,渲染循环
///| update_matrix_world 后拾取;本方法不代刷整棵树)。
pub fn Raycaster::intersect_object(
  self : Raycaster,
  object : Object3D,
  recursive : Bool,
) -> Array[Intersection] {
  let hits : Array[Intersection] = []
  raycaster_walk(self, object, recursive, hits)
  raycaster_sort_by_distance(hits)
  hits
}

///| 与多对象求交(recursive 对每个对象生效),结果全并按 distance 升序
pub fn Raycaster::intersect_objects(
  self : Raycaster,
  objects : Array[Object3D],
  recursive : Bool,
) -> Array[Intersection] {
  let hits : Array[Intersection] = []
  for object in objects {
    raycaster_walk(self, object, recursive, hits)
  }
  raycaster_sort_by_distance(hits)
  hits
}

// 深度先序遍历(r186 Raycaster.intersect 同构;layers 门不过只跳本
// 对象的求交,子树仍递归 —— r186 propagate 恒真,无 LOD 的 false 短路)
fn raycaster_walk(
  rc : Raycaster,
  object : Object3D,
  recursive : Bool,
  hits : Array[Intersection],
) -> Unit {
  if raycaster_layers_pass(rc, object) {
    raycast_mesh(rc, object, hits)
  }
  if recursive {
    for child in object.children {
      raycaster_walk(rc, child, true, hits)
    }
  }
}

// layers 门(three.js intersect:object.layers.test(raycaster.layers))
fn raycaster_layers_pass(rc : Raycaster, object : Object3D) -> Bool {
  object.layers.test_layers(rc.layers)
}

///| 线段求交(three.js Raycaster + Line.raycast:Line 折线 topology=1
///| 顶点依次相连、LineSegments topology=2 两两一档、LineLoop topology=3
///| 闭合环,逐段射线-线段最近距离 ≤ threshold 即命中;threshold 为世界
///| 单位,与 three.js raycaster.params.Line.threshold 同口径)。
///| r186 Line.raycast 直译。core-A 记档的两处实况适配已随 core-B 数据层
///| 落地改回正式实现(记档):drawRange 全量遍历 → 尊重 geometry.draw_range
///| (r186 Line.raycast drawRange 段同式);现算包含球预剔除 → 优先取缓存
///| bounding_sphere(无则现算 —— 盒心+最远顶点距,与 core-A 临时实现同
///| 算法)。【与 r186 的偏差记档】r186 球缺失时 computeBoundingSphere()
///| 会落缓存;本仓粒子/动态折线直接改 positions 数组(particles.mbt
///| 每帧直写),raycast 落缓存必致下一帧陈旧剔除 —— 故 raycast 侧现算
///| 不落缓存,显式 compute_bounding_sphere() 才落缓存(直改数组后需
///| 手动重算,three.js 同口径)。
///| 【LineLoop 记档】r186 对 LineLoop 在主环段后追加闭合段 end-1→start;
///| 本仓 LineLoop 构造时已把闭合段物化为尾部重复首顶点(line.mbt 记档),
///| strip 步进自然遍历到闭合段 —— 命中集/次序与 r186 逐段一致
///| 结果按 distance 升序;同距保持遍历序(共享线段端点双段命中双报)
pub fn Raycaster::intersect_line(
  self : Raycaster,
  object : Object3D,
  recursive : Bool,
  threshold : Double,
) -> Array[Intersection] {
  let hits : Array[Intersection] = []
  raycaster_walk_line(self, object, recursive, threshold, hits)
  raycaster_sort_by_distance(hits)
  hits
}

// 线段路径遍历(layers 门同 Mesh 路径)
fn raycaster_walk_line(
  rc : Raycaster,
  object : Object3D,
  recursive : Bool,
  threshold : Double,
  hits : Array[Intersection],
) -> Unit {
  if raycaster_layers_pass(rc, object) {
    raycast_line(rc, object, threshold, hits)
  }
  if recursive {
    for child in object.children {
      raycaster_walk_line(rc, child, true, threshold, hits)
    }
  }
}

///| 公告板求交(Points/Sprite 的公告板拓扑提法):
///|   Particle(材质 kind=4):几何 positions 即世界空间四角(渲染器
///|   同口径,节点变换恒等),按索引两三角逐面求交(watertight,命中
///|   四角对角线时两三角同距双报,与 Mesh 共享边口径一致)—— 与
///|   r186 Points.raycast 的点阈值语义对应不上(本仓粒子几何是四角
///|   而非点中心,逐点阈值会漏判),故按公告板三角路径,记档;
///|   Sprite(材质 kind=3):四角由相机右/上轴展开(渲染器 WGSL 同式:
///|   锚点平移折进 center、material.rotation 旋转原始角点),首三角
///|   命中即报一条(three.js Sprite.raycast 同式,单精灵单命中),需
///|   raycaster.camera 已写入(set_from_camera 自动写,或手动赋值) ——
///|   three.js Sprite.raycast 同样要求 raycaster.camera 非空,为空时
///|   跳过(three.js 报 error 后 continue,此处静默)。
///| 结果按 distance 升序;背面不剔除(公告板双面,渲染器同口径)
pub fn Raycaster::intersect_billboard(
  self : Raycaster,
  object : Object3D,
  recursive : Bool,
) -> Array[Intersection] {
  let hits : Array[Intersection] = []
  raycaster_walk_billboard(self, object, recursive, hits)
  raycaster_sort_by_distance(hits)
  hits
}

fn raycaster_walk_billboard(
  rc : Raycaster,
  object : Object3D,
  recursive : Bool,
  hits : Array[Intersection],
) -> Unit {
  if raycaster_layers_pass(rc, object) {
    raycast_billboard(rc, object, hits)
  }
  if recursive {
    for child in object.children {
      raycaster_walk_billboard(rc, child, true, hits)
    }
  }
}

// Mesh 求交:Box3 两级预剔除(世界盒快筛 + 本地盒精筛)后逐三角求交。
// 只处理三角面拓扑(topology=0);Line(1/2)走 intersect_line、公告板材质
// (Sprite/Particle)走 intersect_billboard,均不经本路径。
fn raycast_mesh(
  rc : Raycaster,
  object : Object3D,
  hits : Array[Intersection],
) -> Unit {
  let mesh = match object.mesh {
    Some(m) => m
    None => return
  }
  if mesh.topology != 0 || mesh.material.is_billboard() {
    return
  }
  raycast_triangles(rc, object, mesh.geometry, hits)
}

// 三角遍历(索引/非索引):Mesh 路径与粒子公告板(几何 positions 即世界
// 四角,节点变换恒等,matrix_world 乘恒等)共用同一套 watertight 求值。
// core-B 接线(r186 Mesh.raycast 正式实现):世界空间包围球快筛(取缓存,
// 无则现算不落缓存 —— 见 intersect_line 记档)→ 本地射线 → 本地包围盒
// 精筛(仅缓存存在时,r186 同式;无缓存时球筛已足,不再现算盒 —— 与
// core-A 旧实现相比为纯剔除时机差异,命中集不变)→ draw_range 尊重的
// 三角遍历(r186 _computeIntersections 同式:start=max(0,drawRange.start),
// end=min(总数,start+count),count 哨兵 DRAW_RANGE_INFINITY=全量,默认
// 行为与旧实现遍历区间一致)
fn raycast_triangles(
  rc : Raycaster,
  object : Object3D,
  geometry : BufferGeometry,
  hits : Array[Intersection],
) -> Unit {
  let positions = geometry.positions
  let indices = geometry.indices
  // 世界空间包围球快筛(空几何:球心 NaN/半径 0 → 不相交剔除,等价旧
  // 实现的空盒早退;NaN 顶点:r186 同式 NaN 半径不剔除,由三角求交兜底)
  let sphere = match geometry.bounding_sphere {
    Some(s) => s
    None => geometry_fresh_bounding_sphere(positions)
  }
  let world_sphere = sphere.apply_matrix4(object.matrix_world)
  if !rc.ray.intersects_sphere(world_sphere) {
    return
  }
  let inverse_matrix = object.matrix_world.invert()
  let local_ray = rc.ray.apply_matrix4(inverse_matrix)
  match geometry.bounding_box {
    Some(box) => if !local_ray.intersects_box(box) { return }
    None => ()
  }
  // 三角遍历:索引几何按 index 三元组,非索引按顶点序三元组;
  // draw_range 覆盖区间(索引化按索引计、非索引按顶点计)
  let indexed = indices.length() > 0
  let vertex_count = positions.length() / 3
  let total = if indexed {
    indices.length()
  } else {
    vertex_count
  }
  let (range_start, range_end) = raycast_draw_range(geometry.draw_range, total)
  let mut i = range_start
  while i + 2 < range_end {
    // UInt 索引 → Int:位型重解释(顶点数远小于 2^31,位型即数值;
    // to_int 已标弃用,为不加新告警改用 reinterpret)
    let a = if indexed {
      indices[i].reinterpret_as_int()
    } else {
      i
    }
    let b = if indexed {
      indices[i + 1].reinterpret_as_int()
    } else {
      i + 1
    }
    let c = if indexed {
      indices[i + 2].reinterpret_as_int()
    } else {
      i + 2
    }
    // 越界索引防御性跳过(three.js 无此防御,glTF 病态数据不炸拾取)
    if a >= 0 && b >= 0 && c >= 0 && a < vertex_count && b < vertex_count && c < vertex_count {
      let va = @math3d.Vector3::new(
        positions[a * 3],
        positions[a * 3 + 1],
        positions[a * 3 + 2],
      )
      let vb = @math3d.Vector3::new(
        positions[b * 3],
        positions[b * 3 + 1],
        positions[b * 3 + 2],
      )
      let vc = @math3d.Vector3::new(
        positions[c * 3],
        positions[c * 3 + 1],
        positions[c * 3 + 2],
      )
      match local_ray.intersect_triangle(va, vb, vc, rc.backface_culling) {
        Some(local_point) => {
          let world_point = object.matrix_world.apply_point(local_point)
          let distance = rc.ray.origin.distance_to(world_point)
          if distance >= rc.near && distance <= rc.far {
            // 面法线:本地几何法线经 matrix_world 旋转归一(世界空间)
            let local_normal = @math3d.Triangle::get_normal(va, vb, vc)
            let world_normal = object.matrix_world.apply_direction(
              local_normal,
            )
            hits.push({
              distance,
              point: world_point,
              face_normal: world_normal,
              object,
            })
          }
        }
        None => ()
      }
    }
    i += 3
  }
}

// 线段求交:r186 Line.raycast 直译(逐段 distanceSqToSegment ≤
// thresholdSq 即命中)。core-B 接线:球预剔除优先取缓存 bounding_sphere
// (无则现算不落缓存,见 intersect_line 记档;算体与 core-A 临时实现同
// —— 盒心+最远顶点距);遍历区间尊重 draw_range(r186 Line.raycast
// 同式:start=max(0,drawRange.start)、end=min(总数,start+count))。
// LineLoop(topology=3)构造时闭合段已物化为尾部重复首顶点,strip 步进
// 自然含末段→首段(见 intersect_line 记档)
fn raycast_line(
  rc : Raycaster,
  object : Object3D,
  threshold : Double,
  hits : Array[Intersection],
) -> Unit {
  let mesh = match object.mesh {
    Some(m) => m
    None => return
  }
  // 只处理线拓扑:1=折线条带(逐段)/ 2=独立线段对(两两一档)/
  // 3=闭合环(尾部重复首顶点,与 1 同步进);三角网格与公告板不经此路径
  if mesh.topology != 1 && mesh.topology != 2 && mesh.topology != 3 {
    return
  }
  let geometry = mesh.geometry
  let positions = geometry.positions
  let indices = geometry.indices
  let vertex_count = positions.length() / 3
  if vertex_count < 2 {
    return
  }
  // 包围球(缓存/现算)按世界矩阵变换后外扩 threshold 预剔除
  // (r186 Line.raycast:_sphere.radius += threshold 后 intersectsSphere)
  let sphere = match geometry.bounding_sphere {
    Some(s) => s
    None => geometry_fresh_bounding_sphere(positions)
  }
  let cull = sphere.apply_matrix4(object.matrix_world)
  if !rc.ray.intersects_sphere(
    @math3d.Sphere::new(cull.center, cull.radius + threshold),
  ) {
    return
  }
  // 射线变换到对象本地空间(r186 同式)
  let inverse_matrix = object.matrix_world.invert()
  let local_ray = rc.ray.apply_matrix4(inverse_matrix)
  // r186:localThreshold = threshold / ((scale.x+scale.y+scale.z)/3)
  // (非均匀缩放下阈值随均摊缩放换算;scale 全零得 Infinity ——
  // distSq > Infinity 恒 false,与 JS 除法语义一致)
  let scale = object.scale
  let avg_scale = (scale.x + scale.y + scale.z) / 3.0
  let local_threshold = threshold / avg_scale
  let local_threshold_sq = local_threshold * local_threshold
  // 步长:LineSegments 两两一档、Line 折线逐段(r186 step 同式)
  let step = if mesh.topology == 2 { 2 } else { 1 }
  let indexed = indices.length() > 0
  let total = if indexed {
    indices.length()
  } else {
    vertex_count
  }
  let (range_start, end) = raycast_draw_range(geometry.draw_range, total)
  let mut i = range_start
  while i + 1 < end {
    let a = if indexed {
      indices[i].reinterpret_as_int()
    } else {
      i
    }
    let b = if indexed {
      indices[i + 1].reinterpret_as_int()
    } else {
      i + 1
    }
    if a >= 0 && b >= 0 && a < vertex_count && b < vertex_count {
      let va = @math3d.Vector3::new(
        positions[a * 3],
        positions[a * 3 + 1],
        positions[a * 3 + 2],
      )
      let vb = @math3d.Vector3::new(
        positions[b * 3],
        positions[b * 3 + 1],
        positions[b * 3 + 2],
      )
      // (distSq, 射线上最近点, 线段上最近点)—— 本地空间求值
      let (dist_sq, point_on_ray, point_on_segment) = local_ray.distance_sq_to_segment_with_points(va, vb)
      if dist_sq <= local_threshold_sq {
        // r186:命中点世界距离按射线上最近点算(线段点报 point)
        let world_point_on_ray = object.matrix_world.apply_point(point_on_ray)
        let distance = rc.ray.origin.distance_to(world_point_on_ray)
        if distance >= rc.near && distance <= rc.far {
          hits.push({
            distance,
            point: object.matrix_world.apply_point(point_on_segment),
            // 线段命中无面(three.js face=null),法线置零向量
            face_normal: @math3d.Vector3::zero(),
            object,
          })
        }
      }
    }
    i += step
  }
}

// 公告板求交:Particle 世界空间四角三角路径 / Sprite 相机朝向四角
// 三角路径(渲染器绘制口径)
fn raycast_billboard(
  rc : Raycaster,
  object : Object3D,
  hits : Array[Intersection],
) -> Unit {
  let mesh = match object.mesh {
    Some(m) => m
    None => return
  }
  if !mesh.material.is_billboard() {
    return
  }
  if mesh.material.is_particle() {
    // 粒子:几何 positions 即世界空间四角(渲染器同口径,节点变换恒等),
    // 直接走三角遍历(matrix_world 乘恒等)
    raycast_triangles(rc, object, mesh.geometry, hits)
  } else {
    raycast_sprite(rc, object, mesh, hits)
  }
}

// Sprite 四角逐点求交(r186 Sprite.raycast 的 transformVertex 直译:
// 对齐偏移 aligned = corner − (anchor − 0.5) 先加进角点、再屏面内旋转
// 旋转角、最后加节点世界位置 —— 旋转绕节点位置(=锚点)转;渲染器 WGSL
// 自 D 批起同一口径[params.z/w 对齐通道+先对齐后旋转],所见即所拾。
// 背面不剔除 —— 公告板双面,渲染器 cull 模式同口径)。
// 【D 批修正记档】旧实现把锚点折进均匀中心 +(anchor−0.5)·size(方向与
// r186 相反,anchor≠0.5 时四边形镜像)且旋转绕四边形中心(旧记档的
// "先旋转后锚点"有界差),经 three.cjs 实跑复现锁后两处一并归到 r186 口径
fn raycast_sprite(
  rc : Raycaster,
  object : Object3D,
  mesh : Mesh,
  hits : Array[Intersection],
) -> Unit {
  // three.js 同要求:raycaster.camera 未置则不可求交(error 后 return)
  let cam = match rc.camera {
    Some(c) => c
    None => return
  }
  // 相机右/上轴(渲染器 billboard_axes 同式;世界矩阵先刷新)
  cam.update_world_matrix(true, false)
  let (right, up) = billboard_axes(cam.matrix_world)
  // 节点世界位置/尺寸(渲染器 uniform 填充同式:世界矩阵平移列 +
  // 右/上列长)
  object.update_world_matrix(true, false)
  let e = object.matrix_world.e
  let world_pos = @math3d.Vector3::new(e[12], e[13], e[14])
  let size_x = @math3d.Vector3::new(e[0], e[1], e[2]).length()
  let size_y = @math3d.Vector3::new(e[4], e[5], e[6]).length()
  // 锚点对齐偏移(0.5−anchor,r186 aligned = corner − (center−0.5))
  let anchor = mesh.material.center
  let align_x = 0.5 - anchor.x
  let align_y = 0.5 - anchor.y
  // 屏面内旋转(WGSL params.x 同式:作用于对齐后的角点)
  let rotation = mesh.material.rotation
  let cos_r = @math.cos(rotation)
  let sin_r = @math.sin(rotation)
  // 四角(左下/右下/右上/左上,与 sprite_quad 顶点序一致):
  // world = world_pos + right·(R(aligned).x·size_x) + up·(R(aligned).y·size_y)
  let corners : Array[@math3d.Vector3] = []
  for off in [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)] {
    let (ox, oy) = off
    let ax = ox + align_x
    let ay = oy + align_y
    let rx = ax * cos_r - ay * sin_r
    let ry = ax * sin_r + ay * cos_r
    corners.push(
      world_pos
      .add(right.multiply_scalar(rx * size_x))
      .add(up.multiply_scalar(ry * size_y)),
    )
  }
  // 两三角(0,1,2)优先、(0,2,3)兜底;背面不剔除(three.js
  // intersectTriangle 传 false 同式)。首三角命中即报一条并返回 ——
  // three.js Sprite.raycast 同式:单精灵单命中,不双报(区别于 Mesh
  // 共享边水tight 双报 —— 公告板是单一平面对象,一对角线命中不重复)
  let hit = match rc.ray.intersect_triangle(
    corners[0],
    corners[1],
    corners[2],
    false,
  ) {
    Some(point) => Some(point)
    None => rc.ray.intersect_triangle(corners[0], corners[2], corners[3], false)
  }
  match hit {
    Some(point) => {
      let distance = rc.ray.origin.distance_to(point)
      if distance >= rc.near && distance <= rc.far {
        hits.push({
          distance,
          point,
          // 公告板平面法线 = right × up(朝相机一侧)
          face_normal: right.cross(up).normalize(),
          object,
        })
      }
    }
    None => ()
  }
}

// 距离升序稳定排序(插入排序;three.js Array.sort 稳定,同距命中保持
// 遍历顺序 —— 共享边双命中双报的语义依赖此序)
fn raycaster_sort_by_distance(hits : Array[Intersection]) -> Unit {
  let n = hits.length()
  for i in 1..<n {
    let key = hits[i]
    let mut j = i - 1
    while j >= 0 && hits[j].distance > key.distance {
      hits[j + 1] = hits[j]
      j -= 1
    }
    hits[j + 1] = key
  }
}

// draw_range 遍历区间(r186 同式):start = max(0, drawRange.start),
// end = min(total, drawRange.start + drawRange.count)。count 取
// DRAW_RANGE_INFINITY 哨兵时 end=total(默认全量,与未迁 drawRange 前
// 行为一致);start+count 正向溢出守卫取 Int 上限(等价 JS Infinity 参与下
// min 的行为)
fn raycast_draw_range(dr : DrawRange, total : Int) -> (Int, Int) {
  let start = if dr.start > 0 { dr.start } else { 0 }
  let sum = if dr.count > 0 && dr.start > 2147483647 - dr.count {
    2147483647
  } else {
    dr.start + dr.count
  }
  let end = if sum > total {
    total
  } else if sum < 0 {
    0
  } else {
    sum
  }
  (start, end)
}
