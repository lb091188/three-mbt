// Raycaster wbtest:命中/未命中、set_from_camera(按本库 z∈[0,1] 投影矩阵
// 验逆推)、世界矩阵变换后命中、距离排序与 near/far、边界三角形不漏、
// 拓扑/材质过滤与 visible 语义。

///| 单位方向
fn dir(x : Double, y : Double, z : Double) -> @math3d.Vector3 {
  @math3d.Vector3::new(x, y, z).normalize()
}

///|
test "Raycaster 命中/未命中(索引与非索引几何,face_normal/point)" {
  // 2×2×2 盒挂到 (0,0,-5):射线从原点沿 -Z,命中前表面 (0,0,-4)
  let obj = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::from_hex("#f59e0b").unwrap()),
  )
  obj.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  obj.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  let hits = rc.intersect_object(obj, true)
  // 盒前表面两三角同距,背面被 FrontSide 剔除:2 条同距命中
  debug_inspect(hits.length(), content="2")
  debug_inspect(hits[0].distance, content="4")
  debug_inspect(hits[1].distance, content="4")
  debug_inspect(hits[0].point.z, content="-4")
  debug_inspect(hits[0].point.x.abs() < 1.0e-12, content="true")
  // face_normal 世界空间 +Z(几何法线)
  debug_inspect(
    hits[0].face_normal.x.abs() < 1.0e-12 &&
    hits[0].face_normal.y.abs() < 1.0e-12 &&
    hits[0].face_normal.z == 1.0,
    content="true",
  )
  debug_inspect(hits[0].object.id == obj.id, content="true")
  // 未命中:射线偏到盒外
  let rc_miss = @core.Raycaster::new(
    @math3d.Vector3::new(10.0, 0.0, 0.0),
    dir(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc_miss.intersect_object(obj, true).length(), content="0")
  // 非索引几何:单位三角(非索引),命中斜面
  let tri = @core.Mesh::new(
    @core.BufferGeometry::from_positions([
      -1.0, -1.0, -5.0, 1.0, -1.0, -5.0, 0.0, 1.0, -5.0,
    ]),
    @core.Material::basic(@math3d.Color::from_hex("#22c55e").unwrap()),
  )
  tri.update_matrix_world(true)
  let hits_tri = rc.intersect_object(tri, true)
  debug_inspect(hits_tri.length(), content="1")
  debug_inspect(hits_tri[0].distance, content="5")
  debug_inspect(hits_tri[0].point.x.abs() < 1.0e-12, content="true")
  // 空几何:0 命中不崩
  let empty = @core.Mesh::new(
    @core.BufferGeometry::empty(),
    @core.Material::basic(@math3d.Color::white()),
  )
  empty.update_matrix_world(true)
  debug_inspect(rc.intersect_object(empty, true).length(), content="0")
  // 背面剔除开关:关掉后穿透盒,前后表面都报(4 条:两面 × 两三角)
  rc.backface_culling = false
  debug_inspect(rc.intersect_object(obj, true).length(), content="4")
}

///|
test "Raycaster set_from_camera 透视(中心轴/偏轴按投影矩阵验)" {
  let cam = @core.PerspectiveCamera::new(60.0, 4.0 / 3.0, 0.1, 100.0)
  // 相机在原点、无旋转:视轴 -Z,NDC 中心 → direction (0,0,-1)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  rc.set_from_camera(@math3d.Vector2::zero(), cam)
  debug_inspect(
    rc.ray.origin.x == 0.0 && rc.ray.origin.y == 0.0 && rc.ray.origin.z == 0.0,
    content="true",
  )
  debug_inspect(
    rc.ray.direction.x.abs() < 1.0e-12 &&
    rc.ray.direction.y.abs() < 1.0e-12 &&
    (rc.ray.direction.z + 1.0).abs() < 1.0e-12,
    content="true",
  )
  // 偏轴 NDC (0.5, 0):方向 ∝ (0.5·tan(fov/2)·aspect, 0, -1)(透视视锥
  // 线性映射,与深度域无关);tan(30°)=1/√3 取字面常量,独立于逆投影算式验证
  rc.set_from_camera(@math3d.Vector2::new(0.5, 0.0), cam)
  let t = 0.5773502691896258
  let expected = @math3d.Vector3::new(0.5 * t * (4.0 / 3.0), 0.0, -1.0).normalize()
  debug_inspect(
    (rc.ray.direction.x - expected.x).abs() < 1.0e-12 &&
    (rc.ray.direction.y - expected.y).abs() < 1.0e-12 &&
    (rc.ray.direction.z - expected.z).abs() < 1.0e-12,
    content="true",
  )
  // 深度域验证:该射线打 z=-5 平面的交点 x 应为 0.5·5·tan(fov/2)·aspect
  // (= NDC x 在任意视深处保持 0.5 的几何意义;make_perspective 为
  // z∈[0,1] WebGPU 口径)
  let plane = @math3d.Plane::set_components(0.0, 0.0, 1.0, 5.0)
  let at5 = rc.ray.intersect_plane(plane).unwrap()
  debug_inspect(
    (at5.x - 0.5 * 5.0 * t * (4.0 / 3.0)).abs() < 1.0e-9,
    content="true",
  )
  debug_inspect(at5.z, content="-5")
  // 带姿态相机:eye (5,0,0) 看向原点,NDC 中心 → direction (-1,0,0),
  // 打中 2×2×2 盒前表面 (1,0,0) —— 世界矩阵参与逆推
  let cam2 = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 100.0)
  cam2.look_at(
    @math3d.Vector3::new(5.0, 0.0, 0.0),
    @math3d.Vector3::zero(),
  )
  cam2.obj.update_matrix_world(true)
  rc.set_from_camera(@math3d.Vector2::zero(), cam2)
  debug_inspect(
    (rc.ray.direction.x + 1.0).abs() < 1.0e-12 &&
    rc.ray.direction.y.abs() < 1.0e-12 &&
    rc.ray.direction.z.abs() < 1.0e-12,
    content="true",
  )
  let box_obj = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  box_obj.update_matrix_world(true)
  let hits = rc.intersect_object(box_obj, true)
  debug_inspect(hits.length() > 0, content="true")
  // look_at 经四元数往返,允许 ~1.0e-9 级漂移(几何距离 4、命中面 x=1)
  debug_inspect(
    (hits[0].distance - 4.0).abs() < 1.0e-9 &&
    (hits[0].point.x - 1.0).abs() < 1.0e-9,
    content="true",
  )
}

///|
test "Raycaster set_from_orthographic_camera(相机平面 origin/常向)" {
  let cam = @core.OrthographicCamera::new(-2.0, 2.0, 1.5, -1.5, 0.1, 10.0)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 4×3 平面板挂到 z=-5(法线 +Z 朝相机)
  let panel = @core.Mesh::new(
    @core.BufferGeometry::plane(4.0, 3.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  panel.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  panel.update_matrix_world(true)
  // NDC 中心:origin (0,0,0)、direction (0,0,-1),命中 (0,0,-5)
  rc.set_from_orthographic_camera(@math3d.Vector2::zero(), cam)
  debug_inspect(
    rc.ray.origin.x == 0.0 &&
    rc.ray.origin.y == 0.0 &&
    rc.ray.origin.z.abs() < 1.0e-12,
    content="true",
  )
  debug_inspect(
    rc.ray.direction.x.abs() < 1.0e-12 &&
    rc.ray.direction.y.abs() < 1.0e-12 &&
    rc.ray.direction.z == -1.0,
    content="true",
  )
  let hits = rc.intersect_object(panel, true)
  debug_inspect(hits.length(), content="2")
  debug_inspect(hits[0].point.z, content="-5")
  debug_inspect(hits[0].distance, content="5")
  // NDC (0.9, 0):origin (1.8, 0, 0) 仍在面板内(|x|≤2,单侧三角内部
  // —— 面板对角线过 (0,0),此点不在其上故仅 1 条命中)
  rc.set_from_orthographic_camera(@math3d.Vector2::new(0.9, 0.0), cam)
  debug_inspect(
    rc.ray.origin.x == 1.8 &&
    rc.ray.origin.y == 0.0 &&
    rc.ray.origin.z.abs() < 1.0e-12,
    content="true",
  )
  let hits_off = rc.intersect_object(panel, true)
  debug_inspect(hits_off.length(), content="1")
  debug_inspect(hits_off[0].point.x, content="1.8")
  // NDC (1.5, 0):origin (3,0,0) 出面板 → 未命中
  rc.set_from_orthographic_camera(@math3d.Vector2::new(1.5, 0.0), cam)
  debug_inspect(rc.intersect_object(panel, true).length(), content="0")
}

///|
test "Raycaster 世界矩阵变换后命中(平移/旋转/父链递归)" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 平移盒:世界 (3,0,-5),射线从 (3,0,0) 打前表面
  let moved = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  moved.position = @math3d.Vector3::new(3.0, 0.0, -5.0)
  moved.update_matrix_world(true)
  let rc_moved = @core.Raycaster::new(
    @math3d.Vector3::new(3.0, 0.0, 0.0),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  let hits_moved = rc_moved.intersect_object(moved, true)
  debug_inspect(hits_moved.length(), content="2")
  debug_inspect(hits_moved[0].point.x, content="3")
  debug_inspect(hits_moved[0].point.z, content="-4")
  // 旋转面板:4×4 平面绕 Y 转 -90°(法线 (0,0,1)→(-1,0,0) 朝原点),
  // 挂到 (5,0,0):射线 +X 打中 (5,0,0),face_normal 世界空间 (-1,0,0)
  let turned = @core.Mesh::new(
    @core.BufferGeometry::plane(4.0, 4.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  turned.position = @math3d.Vector3::new(5.0, 0.0, 0.0)
  turned.rotation = @math3d.Quaternion::from_axis_angle(
    @math3d.Vector3::new(0.0, 1.0, 0.0),
    -3.141592653589793 / 2.0,
  )
  turned.update_matrix_world(true)
  let rc_x = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(1.0, 0.0, 0.0),
    0.0,
    1.0 / 0.0,
  )
  let hits_turned = rc_x.intersect_object(turned, true)
  // 1 条:旋转矩阵元素带 ~1e-16 舍入,逆变换后本地命中点落在面板对角线
  // (两三角共享边)单侧 —— 共享边双报仅在本地坐标精确落在共享边时成立
  debug_inspect(hits_turned.length(), content="1")
  debug_inspect(hits_turned[0].distance, content="5")
  debug_inspect(hits_turned[0].point.x, content="5")
  debug_inspect(
    (hits_turned[0].face_normal.x + 1.0).abs() < 1.0e-12 &&
    hits_turned[0].face_normal.y.abs() < 1.0e-12 &&
    hits_turned[0].face_normal.z.abs() < 1.0e-12,
    content="true",
  )
  // 父链:纯组节点(无 mesh)挂平移,子盒随父;递归遍历穿过组节点命中子
  let group = @core.Object3D::new()
  group.position = @math3d.Vector3::new(0.0, 0.0, -6.0)
  let child = @core.Mesh::new(
    @core.BufferGeometry::box(1.0, 1.0, 1.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  child.name = "child-box"
  group.add(child)
  group.update_matrix_world(true)
  let hits_child = rc.intersect_object(group, true)
  debug_inspect(hits_child.length(), content="2")
  debug_inspect(hits_child[0].object.name, content="\"child-box\"")
  debug_inspect(hits_child[0].distance, content="5.5")
  // recursive=false:组自身无 mesh,不进子树
  debug_inspect(rc.intersect_object(group, false).length(), content="0")
}

///|
test "Raycaster 距离升序排序与 near/far 过滤" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    @math3d.Vector3::new(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 三盒不同深度,故意乱序挂载
  let mk = fn(z : Double, name : String) -> @core.Object3D {
    let o = @core.Mesh::new(
      @core.BufferGeometry::box(1.0, 1.0, 1.0),
      @core.Material::basic(@math3d.Color::white()),
    )
    o.name = name
    o.position = @math3d.Vector3::new(0.0, 0.0, z)
    o
  }
  let far_box = mk(-7.0, "far")
  let near_box = mk(-3.0, "near")
  let mid_box = mk(-5.0, "mid")
  let root = @core.Object3D::new()
  root.add(far_box)
  root.add(near_box)
  root.add(mid_box)
  root.update_matrix_world(true)
  let hits = rc.intersect_object(root, true)
  // 三盒前表面各 2 三角同距,升序稳定
  debug_inspect(hits.length(), content="6")
  debug_inspect(hits[0].distance, content="2.5")
  debug_inspect(hits[0].object.name, content="\"near\"")
  debug_inspect(hits[2].object.name, content="\"mid\"")
  debug_inspect(hits[3].distance, content="4.5")
  debug_inspect(hits[3].object.name, content="\"mid\"")
  debug_inspect(hits[5].distance, content="6.5")
  debug_inspect(hits[5].object.name, content="\"far\"")
  // intersect_objects 多根并同样升序(单三角代理对象,距离 3/5/7)
  let tri = fn(z : Double) -> @core.Object3D {
    @core.Mesh::new(
      @core.BufferGeometry::from_positions([
        -2.0, -2.0, z, 2.0, -2.0, z, 0.0, 2.0, z,
      ]),
      @core.Material::basic(@math3d.Color::white()),
    )
  }
  let t3 = tri(-3.0)
  let t7 = tri(-7.0)
  let t5 = tri(-5.0)
  let merged = rc.intersect_objects([t7, t3, t5], true)
  debug_inspect(merged.length(), content="3")
  debug_inspect(merged[0].distance, content="3")
  debug_inspect(merged[1].distance, content="5")
  debug_inspect(merged[2].distance, content="7")
  // near/far 窗口 [4, 6]:只留 mid(4.5)
  rc.near = 4.0
  rc.far = 6.0
  let windowed = rc.intersect_object(root, true)
  debug_inspect(windowed.length(), content="2")
  debug_inspect(windowed[0].object.name, content="\"mid\"")
  // far 之内 near 之外:全无
  rc.near = 100.0
  debug_inspect(rc.intersect_object(root, true).length(), content="0")
}

///|
test "Raycaster 边界三角形不漏(共享边/顶点)+ 拓扑与 visible 语义" {
  // 共享边双三角:两 CCW 三角共享 x=0 竖直边,射线恰穿共享边中点;
  // watertight 求值下两侧都命中(朴素 Möller–Trumbore 会漏)
  let ray_dir = @math3d.Vector3::new(0.0, 0.0, -1.0)
  let both = @core.Mesh::new(
    @core.BufferGeometry::from_positions([
      // T1:(-1,-1) (0,-1) (0,1)
      -1.0, -1.0, -5.0, 0.0, -1.0, -5.0, 0.0, 1.0, -5.0,
      // T2:(1,-1) (0,1) (0,-1)
      1.0, -1.0, -5.0, 0.0, 1.0, -5.0, 0.0, -1.0, -5.0,
    ]),
    @core.Material::basic(@math3d.Color::white()),
  )
  both.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    ray_dir,
    0.0,
    1.0 / 0.0,
  )
  let hits_edge = rc.intersect_object(both, true)
  debug_inspect(hits_edge.length(), content="2")
  debug_inspect(hits_edge[0].distance, content="5")
  debug_inspect(hits_edge[1].distance, content="5")
  debug_inspect(hits_edge[0].point.z, content="-5")
  // 背面剔除开启下端点(共享顶点)同样不漏
  let corner = @core.Raycaster::new(
    @math3d.Vector3::new(0.0, -1.0, 0.0),
    ray_dir,
    0.0,
    1.0 / 0.0,
  )
  let hits_corner = corner.intersect_object(both, true)
  debug_inspect(hits_corner.length(), content="2")
  // 索引几何同款(共享两顶点)
  let both_indexed = @core.Mesh::new(
    {
      positions: [
        -1.0, -1.0, -5.0, 0.0, -1.0, -5.0, 0.0, 1.0, -5.0, 1.0, -1.0, -5.0,
      ],
      normals: [],
      uvs: [],
      colors: [],
      indices: [0, 1, 2, 3, 2, 1],
    },
    @core.Material::basic(@math3d.Color::white()),
  )
  both_indexed.update_matrix_world(true)
  debug_inspect(rc.intersect_object(both_indexed, true).length(), content="2")
  // 折线节点(topology=1)不参与三角拾取
  let line_obj = @core.Line::from_positions(
    [0.0, 0.0, -4.0, 0.0, 0.0, -6.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  line_obj.update_matrix_world(true)
  debug_inspect(rc.intersect_object(line_obj, true).length(), content="0")
  // visible=false 仍命中:与 three.js 同口径(raycast 不过滤可见性)
  let hidden = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  hidden.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  hidden.visible = false
  hidden.update_matrix_world(true)
  debug_inspect(rc.intersect_object(hidden, true).length(), content="2")
}

