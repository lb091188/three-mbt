// three.js LightShadow 族迁移(lights 批,计划 §2.4 ① 数据层扁平化直译;
// LightShadow.js 378 行 + DirectionalLightShadow/SpotLightShadow/
// PointLightShadow 三薄层):阴影参数与阴影相机持有、updateMatrices 的
// 纯矩阵部分(view/proj/阴影矩阵/视锥)。
// 扁平化取舍(对齐本仓 Material 单 struct+kind 风格):一个 LightShadow
// struct + kind 标记承载 r186 四类(基类+三子类),相机为正交/透视
// 二选一槽(枚举);SpotLightShadow 的 focus/aspect 字段全类平铺
// (仅 kind=1 消费),PointLightShadow 的六面相机以预建数组最小承载。
// 【接线记档】map/mapPass 渲染目标槽与渲染器消费(深度 pass/cube 六面)
// 属阶段 2;shader 侧集成属 T3;本批纯数据层,不接渲染器。
// 【VSM 裁剪记档】blurSamples/mapType(VSM 族)按计划裁剪不迁。
// 【并存记档】core.Scene 侧 A5 时代的 ShadowCamera 六参数平面结构
// (core/scene.mbt)仍被固定管线阴影消费,与本数据层并存,切换归阶段 2。

///| 阴影相机槽:方向光=正交、聚光/点光=透视(r186 各子类构造的相机类型)
pub enum LightShadowCamera {
  Ortho(@core.OrthographicCamera)
  Persp(@core.PerspectiveCamera)
}

///| 阴影配置(r186 LightShadow 数据面;kind:0=方向光/1=聚光/2=点光)
pub(all) struct LightShadow {
  /// 阴影类型标记(0=Directional/1=Spot/2=Point,对应三薄层)
  kind : Int
  /// 阴影相机(光源的世界观;构造时按 kind 定型)
  camera : LightShadowCamera
  /// 阴影强度(r186 intensity,默认 1,范围 [0,1])
  mut intensity : Double
  /// 深度偏移(r186 bias,默认 0;归一化深度的加/减量)
  mut bias : Double
  /// 沿法线偏移(r186 normalBias,默认 0;抑制大场景浅掠角 acne)
  mut normal_bias : Double
  /// 边缘模糊半径(r186 radius,默认 1;>1 时软化阴影边缘)
  mut radius : Double
  /// 阴影贴图尺寸(r186 mapSize,默认 (512,512),2 的幂)
  mut map_size : @math3d.Vector2
  /// 阴影矩阵:模型→阴影相机空间(r186 matrix;update_matrices 维护,
  /// 渲染器消费,含 [0,1]→[0,1] 的 0.5 uv 偏置 —— WebGPU 分支 z 行恒等)
  mut matrix : @math3d.Matrix4
  /// 是否自动更新(r186 autoUpdate,默认 true)
  mut auto_update : Bool
  /// 下一帧强制更新(r186 needsUpdate,默认 false)
  mut needs_update : Bool
  /// 阴影相机视锥(r186 _frustum;update_matrices 刷新,渲染剔除消费)
  mut frustum : @math3d.Frustum
  /// 聚光对焦(r186 SpotLightShadow.focus,默认 1:阴影 fov 占光锥
  /// fov 的比例,范围 [0,1];仅 kind=1 消费)
  mut focus : Double
  /// 纹理宽高比(r186 SpotLightShadow.aspect,默认 1;仅 kind=1 消费)
  mut aspect : Double
  /// 点光六面相机(r186 概念:立方体阴影六面各一透视相机,由渲染器
  /// (WebGLShadowMap)逐面 lookAt 现建 —— 本仓以预建 fov=90 六相机数组
  /// 最小承载,逐面朝向接线属阶段 2;仅 kind=2 消费)
  cube_cameras : Array[@core.PerspectiveCamera]
}

///| 方向光阴影(r186 DirectionalLightShadow:正交相机 -5/5/5/-5/0.5/500)
pub fn LightShadow::directional() -> LightShadow {
  {
    kind: 0,
    camera: Ortho(
      @core.OrthographicCamera::new(-5.0, 5.0, 5.0, -5.0, 0.5, 500.0),
    ),
    intensity: 1.0,
    bias: 0.0,
    normal_bias: 0.0,
    radius: 1.0,
    map_size: @math3d.Vector2::new(512.0, 512.0),
    matrix: @math3d.Matrix4::identity(),
    auto_update: true,
    needs_update: false,
    frustum: @math3d.Frustum::new(),
    focus: 1.0,
    aspect: 1.0,
    cube_cameras: [],
  }
}

///| 聚光阴影(r186 SpotLightShadow:透视相机 fov50/aspect1/0.5/500 +
/// focus/aspect 字段;update_matrices_for_spot 按光锥角改写 fov)
pub fn LightShadow::spot() -> LightShadow {
  {
    kind: 1,
    camera: Persp(@core.PerspectiveCamera::new(50.0, 1.0, 0.5, 500.0)),
    intensity: 1.0,
    bias: 0.0,
    normal_bias: 0.0,
    radius: 1.0,
    map_size: @math3d.Vector2::new(512.0, 512.0),
    matrix: @math3d.Matrix4::identity(),
    auto_update: true,
    needs_update: false,
    frustum: @math3d.Frustum::new(),
    focus: 1.0,
    aspect: 1.0,
    cube_cameras: [],
  }
}

///| 点光阴影(r186 PointLightShadow:透视相机 fov90/aspect1/0.5/500;
/// 六面相机数组为最小形态承载,见结构体记档)
pub fn LightShadow::point() -> LightShadow {
  let cube : Array[@core.PerspectiveCamera] = []
  for _i in 0..<6 {
    cube.push(@core.PerspectiveCamera::new(90.0, 1.0, 0.5, 500.0))
  }
  {
    kind: 2,
    camera: Persp(@core.PerspectiveCamera::new(90.0, 1.0, 0.5, 500.0)),
    intensity: 1.0,
    bias: 0.0,
    normal_bias: 0.0,
    radius: 1.0,
    map_size: @math3d.Vector2::new(512.0, 512.0),
    matrix: @math3d.Matrix4::identity(),
    auto_update: true,
    needs_update: false,
    frustum: @math3d.Frustum::new(),
    focus: 1.0,
    aspect: 1.0,
    cube_cameras: cube,
  }
}

///| 阴影相机就位并刷新阴影矩阵/视锥(r186 updateMatrices 的纯矩阵部分
///| 直译:相机摆到光源世界位置看向 target 世界位置,projScreen =
///| projection×matrixWorldInverse → 视锥(WebGPU 域)+ 阴影矩阵 =
///| 0.5 缩放 uv 偏置(z 行恒等,WebGPU 分支)× projScreen)。
///| light_obj/light_target 取光源节点与目标节点(方向光/聚光形态);
///| 点光的逐面 lookAt 属阶段 2,本式用于其主相机
pub fn LightShadow::update_matrices(
  self : LightShadow,
  light_obj : @core.Object3D,
  light_target : @core.Object3D,
) -> Unit {
  light_obj.update_world_matrix(true, false)
  light_target.update_world_matrix(true, false)
  let eye = light_obj.matrix_world.apply_point(@math3d.Vector3::zero())
  let target = light_target.matrix_world.apply_point(
    @math3d.Vector3::zero(),
  )
  // 阴影相机 lookAt + 世界矩阵/逆刷新(r186 shadowCamera.lookAt +
  // updateMatrixWorld;view 语义含 scale 剔除,三类相机一致)
  match self.camera {
    Ortho(c) => {
      c.look_at(eye, target)
      let _ = c.view_matrix()
    }
    Persp(c) => {
      c.look_at(eye, target)
      let _ = c.view_matrix()
    }
  }
  let proj_screen = shadow_camera_projection(self).multiply(
    shadow_camera_world_inverse(self),
  )
  self.frustum = @math3d.Frustum::set_from_projection_matrix(
    proj_screen,
    @math3d.WebGPU,
    false,
  )
  // 偏置矩阵(r186 _updateMatrix WebGPU 分支:xy 半缩放+半平移,z 行恒等
  // —— 投影已产 [0,1] 深度,列主序 e[12]=0.5/e[13]=0.5)
  let bias = @math3d.Matrix4::from_array(
    [
      0.5, 0.0, 0.0, 0.0,
      0.0, 0.5, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0,
      0.5, 0.5, 0.0, 1.0,
    ],
  )
  self.matrix = bias.multiply(proj_screen)
}

///| 聚光阴影矩阵刷新(r186 SpotLightShadow.updateMatrices 直译:先按
///| 光锥角/贴图比例/照射距离改写相机 fov/aspect/far 并重建投影,再走
///| 基类 update_matrices)
pub fn LightShadow::update_matrices_for_spot(
  self : LightShadow,
  light : SpotLight,
) -> Unit {
  match self.camera {
    Persp(c) => {
      let fov = @math3d.MathUtils::rad_to_deg(2.0 * light.angle * self.focus)
      let aspect = (self.map_size.x / self.map_size.y) * self.aspect
      // r186 far = light.distance || camera.far(distance=0 空串值取相机 far)
      let far = if light.distance != 0.0 { light.distance } else { c.far }
      if fov != c.fov || aspect != c.aspect || far != c.far {
        c.fov = fov
        c.aspect = aspect
        c.far = far
        c.update_projection_matrix()
      }
    }
    Ortho(_) => ()
  }
  self.update_matrices(light.obj, light.target)
}

// 阴影相机投影/世界逆矩阵取值(枚举槽分流)
fn shadow_camera_projection(s : LightShadow) -> @math3d.Matrix4 {
  match s.camera {
    Ortho(c) => c.projection_matrix
    Persp(c) => c.projection_matrix
  }
}

fn shadow_camera_world_inverse(s : LightShadow) -> @math3d.Matrix4 {
  match s.camera {
    Ortho(c) => c.matrix_world_inverse
    Persp(c) => c.matrix_world_inverse
  }
}
