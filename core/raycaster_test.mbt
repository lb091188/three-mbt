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
    @core.BufferGeometry::make(
      positions=[
        -1.0, -1.0, -5.0, 0.0, -1.0, -5.0, 0.0, 1.0, -5.0, 1.0, -1.0, -5.0,
      ],
      indices=[0, 1, 2, 3, 2, 1],
    ),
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


///| 线段方向(行内复用;与文件头 dir 同式)
fn dir2(x : Double, y : Double, z : Double) -> @math3d.Vector3 {
  @math3d.Vector3::new(x, y, z).normalize()
}

///| 浮点近似(分量逐一容差)
fn ray_close(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-9
}

///|
test "Raycaster layers 过滤:门语义与默认全开(three.cjs 对拍)" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 默认全开:既有行为零变化(迁 Layers 前完全不过滤)
  let box = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  box.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  box.update_matrix_world(true)
  debug_inspect(rc.intersect_object(box, true).length(), content="2")
  // mesh 层 1(mask 2)vs raycaster 层 2(mask 4):0 命中
  box.layers.set(1)
  rc.layers.set(2)
  debug_inspect(rc.intersect_object(box, true).length(), content="0")
  // raycaster 放开层 1:命中恢复(three.cjs mesh layers=1 vs rc layers 1
  // 实跑 count=2)
  rc.layers.set(1)
  debug_inspect(rc.intersect_object(box, true).length(), content="2")
  // raycaster 多层(层 0|1):同样命中(掩码相交语义)
  rc.layers.enable(0)
  debug_inspect(rc.intersect_object(box, true).length(), content="2")
  // 父层 2、子层 1,raycaster 层 1:layers 门只跳本对象,子树仍递归
  // (three.cjs parent layer2 + child layer1, rc layer1 count=2)
  let parent = @core.Object3D::new()
  parent.layers.set(2)
  let child = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  child.layers.set(1)
  child.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  parent.add(child)
  parent.update_matrix_world(true)
  let rc2 = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  rc2.layers.set(1)
  debug_inspect(rc2.intersect_object(parent, true).length(), content="2")
  // 反向:raycaster 层 2 只匹配父(父无 mesh),子被门跳过 → 0 命中
  // (three.cjs same, rc layer2 count=0)
  rc2.layers.disable_all()
  rc2.layers.enable(2)
  debug_inspect(rc2.intersect_object(parent, true).length(), content="0")
}

///|
test "Raycaster intersect_line:LineSegments 阈值逐段求交(three.cjs 对拍)" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 两段独立线段:段1 y=-0.5(z=-5 平面)、段2 沿 -Z 轴
  let seg = @core.LineSegments::from_positions(
    [
      -1.0, -0.5, -5.0, 1.0, -0.5, -5.0,
      0.0, 0.0, -5.0, 0.0, 0.0, -7.0,
    ],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  seg.update_matrix_world(true)
  // threshold=0.5:段1 距离 0.5 ≤ 0.5(≤ 语义)命中、段2 距离 0 命中
  let hits = rc.intersect_line(seg, false, 0.5)
  debug_inspect(hits.length(), content="2")
  // three.cjs 实跑:首命中 dist=5、point=(0,-0.5,-5);次 dist=7
  debug_inspect(ray_close(hits[0].distance, 5.0), content="true")
  debug_inspect(ray_close(hits[0].point.y, -0.5), content="true")
  debug_inspect(ray_close(hits[0].point.z, -5.0), content="true")
  debug_inspect(ray_close(hits[1].distance, 7.0), content="true")
  // 线段命中无面法线(three.js face=null):零向量
  debug_inspect(hits[0].face_normal.equals(@math3d.Vector3::zero()), content="true")
  // threshold=0.25:段1 距离 0.5 > 0.25 不中,段2 仍命中
  let hits2 = rc.intersect_line(seg, false, 0.25)
  debug_inspect(hits2.length(), content="1")
  debug_inspect(ray_close(hits2[0].distance, 7.0), content="true")
  // threshold=0:段2 零距离 ≤ 0 仍命中(three.cjs thr=0 count=1)
  let hits0 = rc.intersect_line(seg, false, 0.0)
  debug_inspect(hits0.length(), content="1")
  // near/far 窗口 [6,7]:只留 dist=7(≤ 边界含)
  rc.near = 6.0
  rc.far = 7.0
  let hitsw = rc.intersect_line(seg, false, 0.5)
  debug_inspect(hitsw.length(), content="1")
  debug_inspect(ray_close(hitsw[0].distance, 7.0), content="true")
  rc.near = 0.0
  rc.far = 1.0 / 0.0
  // layers 门:线段对象挪到层 1,raycaster 层 2 → 0
  seg.layers.set(1)
  rc.layers.set(2)
  debug_inspect(rc.intersect_line(seg, false, 0.5).length(), content="0")
  rc.layers.set(1)
  debug_inspect(rc.intersect_line(seg, false, 0.5).length(), content="2")
}

///|
test "Raycaster intersect_line:折线条带/索引几何/缩放/父链(three.cjs 对拍)" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 折线三段点(-2,0.25,-4)→(0,0.25,-6)→(2,0.25,-8):两段
  let strip = @core.Line::from_positions(
    [-2.0, 0.25, -4.0, 0.0, 0.25, -6.0, 2.0, 0.25, -8.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  strip.update_matrix_world(true)
  // threshold=0.5:两段最近点都在共享顶点 (0,0.25,-6) 附近(距离 0.25)
  // → 两段都命中(three.cjs strip thr=0.5 count=2)
  let hits = rc.intersect_line(strip, false, 0.5)
  debug_inspect(hits.length(), content="2")
  debug_inspect(ray_close(hits[0].distance, 6.0), content="true")
  debug_inspect(ray_close(hits[1].distance, 6.0), content="true")
  debug_inspect(ray_close(hits[0].point.y, 0.25), content="true")
  // threshold=0.2:距离 0.25 > 0.2 全不中(three.cjs count=0)
  debug_inspect(rc.intersect_line(strip, false, 0.2).length(), content="0")
  // 非线拓扑不经此路径:Mesh 与粒子返回 0
  let mesh = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  mesh.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  mesh.update_matrix_world(true)
  debug_inspect(rc.intersect_line(mesh, false, 1.0).length(), content="0")
  // 缩放节点:段本地 y=-0.5、scale 2 → 世界 (0,-1,-10);
  // threshold=0.5 → local 0.25 < 0.5 本地距离 → 0;
  // threshold=1 → local 0.5 ≥ 0.5 → 命中(three.cjs scaled thr=1 count=1)
  let seg2 = @core.LineSegments::from_positions(
    [-1.0, -0.5, -5.0, 1.0, -0.5, -5.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  seg2.scale = @math3d.Vector3::new(2.0, 2.0, 2.0)
  seg2.update_matrix_world(true)
  debug_inspect(rc.intersect_line(seg2, false, 0.5).length(), content="0")
  let hits2 = rc.intersect_line(seg2, false, 1.0)
  debug_inspect(hits2.length(), content="1")
  debug_inspect(ray_close(hits2[0].distance, 10.0), content="true")
  debug_inspect(ray_close(hits2[0].point.y, -1.0), content="true")
  // 索引化线段对:索引 (0,2)(1,2) —— 几何 3 顶点
  let seg_idx = @core.LineSegments::new(
    @core.BufferGeometry::make(
      positions=[0.0, 0.5, -5.0, 2.0, -0.5, -5.0, 1.0, 0.0, -5.0],
      indices=[0, 2, 1, 2],
    ),
    @core.Material::line_basic(@math3d.Color::white()),
  )
  seg_idx.update_matrix_world(true)
  // 阈值 0.5:段 (0,2) 最近距离 √0.2≈0.447 ≤ 0.5 命中(命中点
  // (0.2,0.4,-5));段 (1,2) 最近距离 1 > 0.5 不中 —— 与 three.cjs
  // 同输入实跑一致(count=1)
  let hits_idx = rc.intersect_line(seg_idx, false, 0.5)
  debug_inspect(hits_idx.length(), content="1")
  debug_inspect(ray_close(hits_idx[0].distance, 5.0), content="true")
  debug_inspect(ray_close(hits_idx[0].point.x, 0.2), content="true")
  debug_inspect(ray_close(hits_idx[0].point.y, 0.4), content="true")
  // 阈值 1.0:两段都命中(second hit point=(1,0,-5),three.cjs 一致)
  let hits_idx2 = rc.intersect_line(seg_idx, false, 1.0)
  debug_inspect(hits_idx2.length(), content="2")
  debug_inspect(ray_close(hits_idx2[1].point.x, 1.0), content="true")
  // 父链递归:组平移 (1,0,0),子线段 z=-6;射线从 (1,0,0) 沿 -Z 命中
  let grp = @core.Object3D::new()
  grp.position = @math3d.Vector3::new(1.0, 0.0, 0.0)
  let seg3 = @core.LineSegments::from_positions(
    [-1.0, 0.0, -6.0, 1.0, 0.0, -6.0],
    @core.Material::line_basic(@math3d.Color::white()),
  )
  grp.add(seg3)
  grp.update_matrix_world(true)
  let rc_x = @core.Raycaster::new(
    @math3d.Vector3::new(1.0, 0.0, 0.0),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  let hits_grp = rc_x.intersect_line(grp, true, 0.25)
  debug_inspect(hits_grp.length(), content="1")
  debug_inspect(ray_close(hits_grp[0].distance, 6.0), content="true")
  debug_inspect(ray_close(hits_grp[0].point.x, 1.0), content="true")
  debug_inspect(ray_close(hits_grp[0].point.z, -6.0), content="true")
  // recursive=false:组自身无 mesh,不进子树
  debug_inspect(rc_x.intersect_line(grp, false, 0.25).length(), content="0")
}

///|
test "Raycaster intersect_billboard:粒子世界空间四角三角求交" {
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 粒子系统:一活粒子(0,0,-5) 尺寸 1 + 一死粒子(折叠退化)
  let ps = @core.ParticleSystem::new(2, @core.Material::particle(@math3d.Color::white()))
  ignore(ps.spawn(0.0, 0.0, -5.0, 0.0, 0.0, 0.0, 10.0, 1.0))
  ps.rebuild_geometry(@math3d.Vector3::unit_x(), @math3d.Vector3::unit_y())
  ps.obj.update_matrix_world(true)
  let hits = rc.intersect_billboard(ps.obj, true)
  debug_inspect(hits.length(), content="2")
  // 两三角同距(共享对角线过命中点):dist=5、point=(0,0,-5)
  debug_inspect(ray_close(hits[0].distance, 5.0), content="true")
  debug_inspect(ray_close(hits[1].distance, 5.0), content="true")
  debug_inspect(ray_close(hits[0].point.z, -5.0), content="true")
  // 命中三角面法线 +Z(朝相机一侧)
  debug_inspect(
    hits[0].face_normal.equals(@math3d.Vector3::unit_z()) ||
      hits[1].face_normal.equals(@math3d.Vector3::unit_z()),
    content="true",
  )
  // 死粒子折叠为退化四角:零面积不命中(总数仍 2)
  // 偏离射线:世界 (0,0,-5) 粒子、射线从 (1,0,0) 出发(象限外)→ 0
  let rc_miss = @core.Raycaster::new(
    @math3d.Vector3::new(3.0, 0.0, 0.0),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  debug_inspect(rc_miss.intersect_billboard(ps.obj, true).length(), content="0")
  // layers 门同样作用于公告板路径
  ps.obj.layers.set(1)
  rc.layers.set(2)
  debug_inspect(rc.intersect_billboard(ps.obj, true).length(), content="0")
  rc.layers.set(1)
  debug_inspect(rc.intersect_billboard(ps.obj, true).length(), content="2")
  // Mesh 不经公告板路径
  rc.layers.enable_all()
  let mesh = @core.Mesh::new(
    @core.BufferGeometry::box(2.0, 2.0, 2.0),
    @core.Material::basic(@math3d.Color::white()),
  )
  mesh.position = @math3d.Vector3::new(0.0, 0.0, -5.0)
  mesh.update_matrix_world(true)
  debug_inspect(rc.intersect_billboard(mesh, true).length(), content="0")
}

///|
test "Raycaster intersect_billboard:Sprite 相机朝向四角(three.cjs 对拍)" {
  // 相机 (0,0,5) 看原点;精灵 (0,0,0) 2×2
  let cam = @core.PerspectiveCamera::new(60.0, 1.0, 0.1, 100.0)
  cam.look_at(@math3d.Vector3::new(0.0, 0.0, 5.0), @math3d.Vector3::zero())
  let sprite_mat = @core.Material::sprite(@math3d.Color::white())
  let sprite = @core.Mesh::new(
    @core.BufferGeometry::sprite_quad(),
    sprite_mat,
  )
  sprite.position = @math3d.Vector3::zero()
  sprite.scale = @math3d.Vector3::new(2.0, 2.0, 1.0)
  sprite.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  // 未置 camera:跳过(three.js 同要求,error 后 return)
  debug_inspect(rc.intersect_billboard(sprite, true).length(), content="0")
  // NDC (0,0):命中中心 (0,0,0),dist=5(three.cjs 实跑同值)
  rc.set_from_camera(@math3d.Vector2::zero(), cam)
  debug_inspect(rc.camera is Some(_), content="true")
  let hits = rc.intersect_billboard(sprite, true)
  debug_inspect(hits.length(), content="1")
  debug_inspect(ray_close(hits[0].distance, 5.0), content="true")
  debug_inspect(ray_close(hits[0].point.x, 0.0), content="true")
  debug_inspect(ray_close(hits[0].point.z, 0.0), content="true")
  // NDC (0.3,0):z=0 平面交点 x=0.3·5·tan30°=0.8660254037844386
  // (在四角 ±1 内)→ 命中(three.cjs 实跑 point.x=0.8660254037844388,
  // dist=5.0744457825461096,浮点末位容差 1e-9)
  rc.set_from_camera(@math3d.Vector2::new(0.3, 0.0), cam)
  let hits2 = rc.intersect_billboard(sprite, true)
  debug_inspect(hits2.length(), content="1")
  debug_inspect(
    ray_close(hits2[0].point.x, 0.8660254037844386) &&
      ray_close(hits2[0].distance, 5.0744457825461096),
    content="true",
  )
  // NDC (0.4,0):x=1.1547 出四角 → 0 命中(three.cjs 实跑 count=0)
  rc.set_from_camera(@math3d.Vector2::new(0.4, 0.0), cam)
  debug_inspect(rc.intersect_billboard(sprite, true).length(), content="0")
  // 手动写入相机节点(billboard_axes 只需相机世界矩阵)
  let rc2 = @core.Raycaster::new(
    @math3d.Vector3::zero(),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  rc2.camera = Some(cam.obj)
  debug_inspect(rc2.intersect_billboard(sprite, true).length(), content="1")
}

///|
/// Sprite 锚点射线探测助手:相机 (0,0,10) 看 -Z,精灵 (0,0,0) scale(2,2),
/// 自 (x,y,10) 沿 -Z 射线求交;命中返回 "hit 交点x,交点y",未命中 "miss"
fn sprite_anchor_probe(
  anchor : @math3d.Vector2,
  rotation : Double,
  x : Double,
  y : Double,
) -> String {
  let cam = @core.PerspectiveCamera::new(50.0, 1.0, 0.1, 100.0)
  cam.look_at(@math3d.Vector3::new(0.0, 0.0, 10.0), @math3d.Vector3::zero())
  let mat = @core.Material::sprite(@math3d.Color::white())
  mat.center = anchor
  mat.rotation = rotation
  let sprite = @core.Mesh::new(@core.BufferGeometry::sprite_quad(), mat)
  sprite.scale = @math3d.Vector3::new(2.0, 2.0, 1.0)
  sprite.update_matrix_world(true)
  let rc = @core.Raycaster::new(
    @math3d.Vector3::new(x, y, 10.0),
    dir2(0.0, 0.0, -1.0),
    0.0,
    1.0 / 0.0,
  )
  rc.camera = Some(cam.obj)
  let hits = rc.intersect_billboard(sprite, false)
  if hits.length() == 0 {
    "miss"
  } else {
    "hit \{hits[0].point.x},\{hits[0].point.y}"
  }
}

///|
test "Raycaster Sprite 锚点三态命中:three.cjs 实况对拍(D 批修正锁)" {
  // three.cjs 0.186.0 实跑(同构造逐点射线):anchor(0,0) 四边形占
  // [0,2]×[0,2](uv(0,0) 角钉在原点);anchor(1,1) 占 [-2,0]×[-2,0];
  // anchor(0.25,0.75) 占 x∈[-0.5,1.5]、y∈[-1.5,0.5]。
  // 旧实现方向镜像(anchor(0,0) 占 [-2,0]²),按实况锁
  let probe = sprite_anchor_probe
  // anchor (0,0)
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, 0.0, 0.0),
    content="\"hit 0,0\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, 1.0, 1.0),
    content="\"hit 1,1\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, -1.0, -1.0),
    content="\"miss\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, 0.5, 0.5),
    content="\"hit 0.5,0.5\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, -1.0, 1.0),
    content="\"miss\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 0.0, 1.0, -1.0),
    content="\"miss\"",
  )
  // anchor (1,1):镜像侧
  debug_inspect(
    probe(@math3d.Vector2::new(1.0, 1.0), 0.0, 0.0, 0.0),
    content="\"hit 0,0\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(1.0, 1.0), 0.0, 1.0, 1.0),
    content="\"miss\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(1.0, 1.0), 0.0, -1.0, -1.0),
    content="\"hit -1,-1\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(1.0, 1.0), 0.0, 0.5, 0.5),
    content="\"miss\"",
  )
  // anchor (0.25,0.75)
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, 0.0, 0.0),
    content="\"hit 0,0\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, 1.0, -1.0),
    content="\"hit 1,-1\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, -0.5, 0.5),
    content="\"hit -0.5,0.5\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, 0.5, 0.5),
    content="\"hit 0.5,0.5\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, 1.0, 1.0),
    content="\"miss\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.25, 0.75), 0.0, -1.0, 1.0),
    content="\"miss\"",
  )
}

///|
test "Raycaster Sprite 锚点+旋转绕锚点:three.cjs 实况对拍(D 批)" {
  // three.cjs 实跑:anchor(0,0)、rotation=π/2 → 四边形 [0,2]² 绕锚点
  // (原点)逆时针转 90° → x∈[-2,0]、y∈[0,2]:射线@(0,0) 命中(锚点)、
  // @(-1,1) 命中(旋转后中心)、@(1,1) 不命中(旋转前中心)。
  // 旧实现旋转绕四边形中心(中心转后仍在 (1,1)),@(-1,1) 不命中 —— 按
  // 实况锁"先锚点后旋转、绕锚点转"的 r186 transformVertex 次序
  let probe = sprite_anchor_probe
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 1.5707963267948966, 0.0, 0.0),
    content="\"hit 0,0\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 1.5707963267948966, -1.0, 1.0),
    content="\"hit -1,1\"",
  )
  debug_inspect(
    probe(@math3d.Vector2::new(0.0, 0.0), 1.5707963267948966, 1.0, 1.0),
    content="\"miss\"",
  )
  // 居中锚点旋转不变式:anchor(0.5,0.5) 旋转任意角四边形中心恒在原点
  debug_inspect(
    probe(@math3d.Vector2::new(0.5, 0.5), 0.7, 0.0, 0.0),
    content="\"hit 0,0\"",
  )
}
