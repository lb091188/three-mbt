// three.js SpotLightHelper 迁移:聚光灯锥角线框(struct 形态持 update)。
// three.js update 里 helper 的局部矩阵 = 父世界矩阵逆 × 光源世界矩阵
// (父感知,与 DirectionalLightHelper 的直挂约束不同);
// 锥线框按 light.distance(0 时兜底 1000)与 tan(angle) 缩放并 lookAt target。

///| 聚光灯指示器(three.js SpotLightHelper)
pub(all) struct SpotLightHelper {
  /// 根节点(挂到场景;局部 TRS = 父世界逆 × 光源世界)
  obj : @core.Object3D
  /// 被可视化的光源
  light : @lights.SpotLight
  /// 锥角线框子节点(5 条轴线 + 32 段口圈)
  cone : @core.Object3D
  /// 显式颜色(None=跟随光源颜色)
  color : @math3d.Color?
}

///| 构造(three.js 同式:5 条自原点到单位 z 平面边缘的轴线 +
///| 口圈 32 段,共 74 顶点;材质 fog=false)
pub fn SpotLightHelper::new(
  light : @lights.SpotLight,
  color? : @math3d.Color,
) -> SpotLightHelper {
  let positions : Array[Double] = [
    0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.0,
    0.0, -1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0,
    -1.0, 1.0,
  ]
  let l = 32
  for i in 0..<l {
    let j = i + 1
    let p1 = Double::from_int(i) / Double::from_int(l) * @math.PI * 2.0
    let p2 = Double::from_int(j) / Double::from_int(l) * @math.PI * 2.0
    positions.push(@math.cos(p1))
    positions.push(@math.sin(p1))
    positions.push(1.0)
    positions.push(@math.cos(p2))
    positions.push(@math.sin(p2))
    positions.push(1.0)
  }
  let material = @core.Material::line_basic(@math3d.Color::white())
  material.fog = false
  let cone = @core.LineSegments::new(
    @core.BufferGeometry::from_positions(positions),
    material,
  )
  let obj = @core.Object3D::new()
  obj.name = "SpotLightHelper"
  obj.add(cone)
  let helper : SpotLightHelper = { obj, light, cone, color }
  helper.update()
  helper
}

///| 更新(three.js update 同式:局部 TRS = 父世界逆 × 光源世界矩阵;
///| 锥长 = light.distance(JS 真值语义:0 兜底 1000)、锥宽 = 锥长·tan(angle);
///| 锥线框 lookAt target、材质色 = 显式色或光源色)
pub fn SpotLightHelper::update(self : SpotLightHelper) -> Unit {
  self.light.obj.update_world_matrix(true, false)
  self.light.target.update_world_matrix(true, false)
  // 局部矩阵:父感知(与 three.js 相同,helper 可挂在任意父下)
  let local_matrix = match self.obj.parent {
    Some(parent) => {
      parent.update_world_matrix(true, false)
      parent.matrix_world.invert().multiply(self.light.obj.matrix_world)
    }
    None => self.light.obj.matrix_world
  }
  let (p, q, s) = local_matrix.decompose()
  self.obj.position = p
  self.obj.rotation = q
  self.obj.scale = s
  self.obj.update_world_matrix(true, false)
  // 锥缩放与朝向
  let cone_length = if self.light.distance != 0.0 {
    self.light.distance
  } else {
    1000.0
  }
  let cone_width = cone_length * @math.tan(self.light.angle)
  self.cone.scale = @math3d.Vector3::new(cone_width, cone_width, cone_length)
  let light_pos = self.light.obj.matrix_world.apply_point(
    @math3d.Vector3::zero(),
  )
  let target_pos = self.light.target.matrix_world.apply_point(
    @math3d.Vector3::zero(),
  )
  let q_world = helper_look_at_quat(light_pos, target_pos)
  self.cone.rotation = helper_world_to_local_quat(
    self.obj.matrix_world,
    q_world,
  )
  self.cone.update_matrix()
  match self.color {
    Some(c) => self.cone.mesh.unwrap().material.color = c
    None => self.cone.mesh.unwrap().material.color = self.light.color
  }
}
