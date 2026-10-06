// three.js Raycaster 迁移(A12):射线拾取。子集口径:
// Ray/near/far + setFromCamera(透视/正交)+ intersectObject(s) 的
// Mesh(三角面拓扑)路径;不做 Layers/InstancedMesh/骨骼/Line/Points。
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
//   官方过滤手段,本库未迁 Layers 故完全不过滤)。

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
}

///| 构造(three.js Raycaster(origin, direction, near=0, far=Infinity))
pub fn Raycaster::new(
  origin : @math3d.Vector3,
  direction : @math3d.Vector3,
  near : Double,
  far : Double,
) -> Raycaster {
  {
    ray: @math3d.Ray::new(origin, direction),
    near,
    far,
    backface_culling: true,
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

// 深度先序遍历(r186 Raycaster.intersect 同构;无 Layers,节点全走)
fn raycaster_walk(
  rc : Raycaster,
  object : Object3D,
  recursive : Bool,
  hits : Array[Intersection],
) -> Unit {
  raycast_mesh(rc, object, hits)
  if recursive {
    for child in object.children {
      raycaster_walk(rc, child, true, hits)
    }
  }
}

// Mesh 求交:Box3 两级预剔除(世界盒快筛 + 本地盒精筛)后逐三角求交。
// 只处理三角面拓扑(topology=0);Line(1/2)与公告板材质(Sprite/Particle,
// 本地几何非渲染几何)跳过 —— three.js 中它们走各自的 raycast,本库未迁。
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
  let geometry = mesh.geometry
  let positions = geometry.positions
  let indices = geometry.indices
  // 本地包围盒快筛(Box3::set_from_array 对空数组得空盒,直接剔除)
  let local_box = @math3d.Box3::set_from_array(positions)
  if local_box.is_empty() {
    return
  }
  let inverse_matrix = object.matrix_world.invert()
  let local_ray = rc.ray.apply_matrix4(inverse_matrix)
  if !local_ray.intersects_box(local_box) {
    return
  }
  // 三角遍历:索引几何按 index 三元组,非索引按顶点序三元组
  let indexed = indices.length() > 0
  let vertex_count = positions.length() / 3
  let count = if indexed {
    indices.length()
  } else {
    vertex_count
  }
  let mut i = 0
  while i + 2 < count {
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
