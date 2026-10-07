// three.js PointLightHelper 迁移:点光源指示器 = 球线框。
// three.js 用 SphereGeometry(sphereSize, 4, 2) + MeshBasicMaterial({
// wireframe:true, fog:false});与 HemisphereLightHelper 同因(渲染器无
// wireframe 网格管线),按 wireframe 渲染语义展开为 LineSegments,
// 均匀材质色(无顶点色路径)。

///| 点光源指示器(three.js PointLightHelper)
pub(all) struct PointLightHelper {
  /// 线框球节点(挂到场景;TRS 跟随光源世界矩阵,需直挂场景根)
  obj : @core.Object3D
  /// 被可视化的光源
  light : @lights.PointLight
  /// 显式颜色(None=跟随光源颜色)
  color : @math3d.Color?
}

///| 构造(three.js 同式:SphereGeometry(size,4,2) —— 15 顶点 12 索引
///| 4 三角,逐面边展开 24 顶点)
pub fn PointLightHelper::new(
  light : @lights.PointLight,
  sphere_size~ : Double = 1.0,
  color? : @math3d.Color,
) -> PointLightHelper {
  let geometry = @geometries.sphere(
    sphere_size, 4, 2, 0.0, 2.0 * @math.PI, 0.0, @math.PI,
  )
  let edge_positions : Array[Double] = []
  helper_edge_positions(geometry, edge_positions, None)
  let material = @core.Material::line_basic(@math3d.Color::white())
  material.fog = false
  let obj = @core.LineSegments::new(
    @core.BufferGeometry::from_positions(edge_positions),
    material,
  )
  obj.name = "PointLightHelper"
  let helper : PointLightHelper = { obj, light, color }
  helper.update()
  helper
}

///| 更新(three.js update 同式:根 TRS 跟随光源世界矩阵,
///| 材质色 = 显式色或光源色)
pub fn PointLightHelper::update(self : PointLightHelper) -> Unit {
  self.light.obj.update_world_matrix(true, false)
  let (p, q, s) = self.light.obj.matrix_world.decompose()
  self.obj.position = p
  self.obj.rotation = q
  self.obj.scale = s
  self.obj.update_matrix()
  match self.color {
    Some(c) => self.obj.mesh.unwrap().material.color = c
    None => self.obj.mesh.unwrap().material.color = self.light.color
  }
}
