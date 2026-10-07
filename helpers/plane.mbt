// three.js PlaneHelper 迁移:平面可视化 = 四角线框 Line + 半透明面片 Mesh。
// three.js 在 updateMatrixWorld 覆写里摆位(position=0、scale=(0.5size)²、
// lookAt(法线)、沿自身 -Z 平移 constant);本仓 TRS 重建式节点改为显式 update,
// lookAt 按 three.js Object3D.lookAt(非相机分支:局部 +Z 指向目标)等价实现。

///| 平面指示器(three.js PlaneHelper):线框 + 半透明面片组合,
///| update 按 plane 法线/常数摆位
pub(all) struct PlaneHelper {
  /// 根节点(线框 Line 本体;面片 Mesh 为其子节点)
  obj : @core.Object3D
  /// 被可视化的平面(换平面直接赋值后调 update)
  mut plane : @math3d.Plane
  /// 边长(three.js this.size,默认 1)
  mut size : Double
}

///| 构造(three.js 同式:线框 8 顶点两对角十字(单位 ±1),面片 6 顶点两三角、
///| Basic 材质 opacity=0.2/transparent/不写深;默认 hex=0xffff00;
///| 构造后立即 update 摆位)
pub fn PlaneHelper::new(
  plane : @math3d.Plane,
  size~ : Double = 1.0,
  color~ : @math3d.Color = @math3d.Color::from_hex("ffff00").unwrap(),
) -> PlaneHelper {
  // 线框:两对角线按 Line strip 顺序遍历((1,-1)→(-1,1)→(-1,-1)→(1,1)→回环)
  let positions : Array[Double] = [
    1.0, -1.0, 0.0, -1.0, 1.0, 0.0, -1.0, -1.0, 0.0, 1.0, 1.0, 0.0, -1.0,
    1.0, 0.0, -1.0, -1.0, 0.0, 1.0, -1.0, 0.0, 1.0, 1.0, 0.0,
  ]
  let line = @core.Line::new(
    @core.BufferGeometry::from_positions(positions),
    @core.Material::line_basic(color),
  )
  line.name = "PlaneHelper"
  // 面片:两三角覆盖单位四边形
  let positions2 : Array[Double] = [
    1.0, 1.0, 0.0, -1.0, 1.0, 0.0, -1.0, -1.0, 0.0, 1.0, 1.0, 0.0, -1.0,
    -1.0, 0.0, 1.0, -1.0, 0.0,
  ]
  let mesh_material = @core.Material::basic(color)
  mesh_material.opacity = 0.2
  mesh_material.transparent = true
  mesh_material.depth_write = false
  let mesh = @core.Mesh::new(
    @core.BufferGeometry::from_positions(positions2),
    mesh_material,
  )
  // three.js Mesh 阴影默认关;面片不应投影
  mesh.mesh.unwrap().cast_shadow = false
  mesh.mesh.unwrap().receive_shadow = false
  line.add(mesh)
  let helper : PlaneHelper = { obj: line, plane, size }
  helper.update()
  helper
}

///| 按平面摆位(three.js updateMatrixWorld 同式:位置归零、
///| scale=(0.5·size, 0.5·size, 1)、+Z 对准法线后沿自身 Z 平移 -constant;
///| lookAt 的父级旋转补偿按 three.js Object3D.lookAt 语义)
pub fn PlaneHelper::update(self : PlaneHelper) -> Unit {
  self.obj.position = @math3d.Vector3::zero()
  self.obj.scale = @math3d.Vector3::new(0.5 * self.size, 0.5 * self.size, 1.0)
  self.obj.update_world_matrix(true, false)
  // lookAt(plane.normal):非相机分支,+Z 指向目标;从当前世界位置出发
  let from_world = self.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  let target = self.plane.normal
  let q_world = @math3d.Matrix4::make_look_at(
      target,
      from_world,
      @math3d.Vector3::unit_y(),
    ).to_quaternion()
  let parent_q = match self.obj.parent {
    Some(p) => p.matrix_world.decompose().1
    None => @math3d.Quaternion::identity()
  }
  let q = parent_q.invert().multiply(q_world)
  self.obj.rotation = q
  // translateZ(-constant):沿新局部 +Z 平移 -constant
  self.obj.position = q.apply(@math3d.Vector3::new(
      0.0,
      0.0,
      1.0,
    )).multiply_scalar(-self.plane.constant)
  self.obj.update_matrix()
}
