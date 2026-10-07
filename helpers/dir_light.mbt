// three.js DirectionalLightHelper 迁移:方向光指示器 = 光源位置处方形线框
// + 指向 target 的连线(struct 形态持 update)。
// three.js 里 helper 的 matrix 直接引用 light.matrixWorld(matrixAutoUpdate=
// false);本仓局部矩阵恒由 TRS 重建,以 Matrix4::decompose 把光源世界矩阵
// 解成 TRS 等价落地(光源无缩放时逐位一致)。子节点 lookAt 按 three.js
// Object3D.lookAt 非相机分支(+Z 指向目标)并做父级旋转补偿。

///| 共享:非相机式朝向四元数(+Z 指向目标)。
///| three.js Object3D.lookAt 非 camera/light 分支:
///| m1.lookAt(_target, _position, up) → z 轴 = target - position
fn helper_look_at_quat(
  from_world : @math3d.Vector3,
  target_world : @math3d.Vector3,
) -> @math3d.Quaternion {
  @math3d.Matrix4::make_look_at(
      target_world,
      from_world,
      @math3d.Vector3::unit_y(),
    ).to_quaternion()
}

///| 共享:世界朝向四元数转某父节点下的局部朝向
///| (three.js lookAt 的 premultiply(parentQuat.invert()) 同式)
fn helper_world_to_local_quat(
  parent_world : @math3d.Matrix4,
  q_world : @math3d.Quaternion,
) -> @math3d.Quaternion {
  let (_, pq, _) = parent_world.decompose()
  pq.invert().multiply(q_world)
}

///| 方向光指示器(three.js DirectionalLightHelper)
pub(all) struct DirectionalLightHelper {
  /// 根节点(挂到场景;TRS 跟随光源世界矩阵,挂非恒等父下时与
  /// three.js 同受 matrix=light.matrixWorld 语义约束 —— 需直挂场景根)
  obj : @core.Object3D
  /// 被可视化的光源
  light : @lights.DirectionalLight
  /// 光源位置处的方形线框(three.js this.lightPlane)
  light_plane : @core.Object3D
  /// 指向 target 的连线(three.js this.targetLine,长度=到 target 距离)
  target_line : @core.Object3D
  /// 显式颜色(None=跟随光源颜色)
  color : @math3d.Color?
}

///| 构造(three.js 同式:size 默认 1,方形线框 5 顶点收口、target 连线
///| 单位 +Z 两顶点,两子节点共享一个 LineBasic 材质且 fog=false)
pub fn DirectionalLightHelper::new(
  light : @lights.DirectionalLight,
  size~ : Double = 1.0,
  color? : @math3d.Color,
) -> DirectionalLightHelper {
  let obj = @core.Object3D::new()
  obj.name = "DirectionalLightHelper"
  let plane_positions : Array[Double] = [
    -size, size, 0.0, size, size, 0.0, size, -size, 0.0, -size, -size, 0.0,
    -size, size, 0.0,
  ]
  let material = @core.Material::line_basic(@math3d.Color::white())
  material.fog = false
  let light_plane = @core.Line::new(
    @core.BufferGeometry::from_positions(plane_positions),
    material,
  )
  obj.add(light_plane)
  let target_line = @core.Line::new(
    @core.BufferGeometry::from_positions([0.0, 0.0, 0.0, 0.0, 0.0, 1.0]),
    material,
  )
  obj.add(target_line)
  let helper : DirectionalLightHelper = {
    obj,
    light,
    light_plane,
    target_line,
    color,
  }
  helper.update()
  helper
}

///| 更新(three.js update 同式:刷新光源与 target 世界矩阵,方形框与连线
///| lookAt 指向 target、连线 scale.z=到 target 距离;颜色 = 显式色或光源色)
pub fn DirectionalLightHelper::update(
  self : DirectionalLightHelper,
) -> Unit {
  self.light.obj.update_world_matrix(true, false)
  self.light.target.update_world_matrix(true, false)
  let v1 = self.light.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  let v2 = self.light.target.matrix_world.apply_point(@math3d.Vector3::zero())
  let v3 = v2.sub(v1)
  // 根 TRS = 光源世界矩阵(matrix=light.matrixWorld 的 TRS 等价式)
  let (p, q, s) = self.light.obj.matrix_world.decompose()
  self.obj.position = p
  self.obj.rotation = q
  self.obj.scale = s
  self.obj.update_world_matrix(true, false)
  // 两子节点 lookAt(target)(three.js 依赖各自 matrixWorld,此处取根世界
  // 矩阵即时重算,确定性等价):局部 +Z 指向 v2
  let q_world = helper_look_at_quat(v1, v2)
  let q_local = helper_world_to_local_quat(self.obj.matrix_world, q_world)
  self.light_plane.rotation = q_local
  self.target_line.rotation = q_local
  // 颜色:显式色或光源色(两子节点共享同一材质实例)
  let material = self.light_plane.mesh.unwrap().material
  match self.color {
    Some(c) => material.color = c
    None => material.color = self.light.color
  }
  self.target_line.scale = @math3d.Vector3::new(1.0, 1.0, v3.length())
  self.light_plane.update_matrix()
  self.target_line.update_matrix()
}
