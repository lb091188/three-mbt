// three.js StereoCamera 迁移(cameras 一档,计划 §2.3;r186 StereoCamera.js
// 149 行直译):off-axis 立体相机对(Paul Bourke 公式,
// http://paulbourke.net/stereographics/stereorender/)。
// update(camera) 为纯矩阵数学:投影以源相机投影为底改写 e[0](x 缩放)与
// e[8](x 偏心),两眼只差 eyeSepOnProjection 符号;位姿 = 源相机世界矩阵
// 右乘 ∓eyeSep/2 平移(左眼 -x、右眼 +x)。
// 【实况记档】r186 以 matrixAutoUpdate=false + matrix 直写、matrixWorld
// 按需刷新承载;本仓 Object3D::update_matrix_world 恒从 position/rotation
// 重建 matrix,故 update 直接同时写 obj.matrix 与 obj.matrix_world
// (相机无父节点,两者相等,r186 刷新后同值)。
// 【缺省记档】cameraL/cameraR 的 fov/aspect/near/far 字段不随源相机拷贝
// (r186 同式 —— 只覆写 projectionMatrix,渲染器消费投影矩阵而非这些字段)。

///| 立体相机缓存(r186 _cache:任一项与源相机现值不等才重算投影;
///| Option None = 首次必算,对应 r186 初值 null 的 !== 比较)
struct StereoCache {
  focus : Double
  fov : Double
  aspect : Double
  near : Double
  far : Double
  zoom : Double
  eye_sep : Double
}

///| off-axis 立体相机对:eye_sep 双目间距、focus 聚焦距离(aspect 为
///| 附加宽高比乘子,r186 同名同默认 1)
pub(all) struct StereoCamera {
  /// 附加宽高比(乘进源相机 aspect 参与投影;r186 同名,默认 1)
  mut aspect : Double
  /// 双目间距(米制,r186 默认 0.064 ≈ 人眼瞳距)
  mut eye_sep : Double
  /// 左眼相机(层 1:layers 掩码默认 3 = 层0|层1)
  camera_l : PerspectiveCamera
  /// 右眼相机(层 2:layers 掩码默认 5 = 层0|层2)
  camera_r : PerspectiveCamera
  /// 投影缓存(私有语义:r186 _cache)
  mut cache : StereoCache?
}

///| 构造(两眼相机按 r186:默认透视参数 + 层 1/2)
pub fn StereoCamera::new() -> StereoCamera {
  let l = PerspectiveCamera::new(50.0, 1.0, 0.1, 2000.0)
  l.obj.layers.enable(1)
  let r = PerspectiveCamera::new(50.0, 1.0, 0.1, 2000.0)
  r.obj.layers.enable(2)
  { aspect: 1.0, eye_sep: 0.064, camera_l: l, camera_r: r, cache: None }
}

///| 按源相机刷新两眼投影与位姿(r186 update 直译)。
///| 投影缓存比对 focus/fov/aspect·附加aspect/near/far/zoom/eyeSep,
///| 不一致才重算(r186 同式);位姿每调用都刷新(相机可能已移动)
pub fn StereoCamera::update(
  self : StereoCamera,
  camera : PerspectiveCamera,
) -> Unit {
  let eff_aspect = camera.aspect * self.aspect
  let needs_update = match self.cache {
    Some(c) =>
      c.focus != camera.focus ||
      c.fov != camera.fov ||
      c.aspect != eff_aspect ||
      c.near != camera.near ||
      c.far != camera.far ||
      c.zoom != camera.zoom ||
      c.eye_sep != self.eye_sep
    None => true
  }
  if needs_update {
    self.cache = Some(
      {
        focus: camera.focus,
        fov: camera.fov,
        aspect: eff_aspect,
        near: camera.near,
        far: camera.far,
        zoom: camera.zoom,
        eye_sep: self.eye_sep,
      },
    )
    let cache = self.cache.unwrap()
    // off-axis 立体:以源相机投影为底,只改 e[0]/e[8](r186 同式)
    let eye_sep_half = cache.eye_sep / 2.0
    let eye_sep_on_projection = eye_sep_half * cache.near / cache.focus
    let ymax = cache.near *
      @math.tan(@math3d.MathUtils::deg_to_rad(cache.fov * 0.5)) /
      cache.zoom
    // 左眼:xmin/xmax 同向 +eyeSepOnProjection 偏心
    let xmin_l = -ymax * cache.aspect + eye_sep_on_projection
    let xmax_l = ymax * cache.aspect + eye_sep_on_projection
    let proj_l = matrix4_clone(camera.projection_matrix)
    proj_l.e[0] = 2.0 * cache.near / (xmax_l - xmin_l)
    proj_l.e[8] = (xmax_l + xmin_l) / (xmax_l - xmin_l)
    self.camera_l.projection_matrix = proj_l
    self.camera_l.projection_matrix_inverse = proj_l.invert()
    // 右眼:反向 -eyeSepOnProjection 偏心
    let xmin_r = -ymax * cache.aspect - eye_sep_on_projection
    let xmax_r = ymax * cache.aspect - eye_sep_on_projection
    let proj_r = matrix4_clone(camera.projection_matrix)
    proj_r.e[0] = 2.0 * cache.near / (xmax_r - xmin_r)
    proj_r.e[8] = (xmax_r + xmin_r) / (xmax_r - xmin_r)
    self.camera_r.projection_matrix = proj_r
    self.camera_r.projection_matrix_inverse = proj_r.invert()
  }
  // 位姿:源相机世界矩阵 × ∓eyeSep/2 平移(左眼 -、右眼 +)
  let eye_left = @math3d.Matrix4::make_translation(-self.eye_sep / 2.0, 0.0, 0.0)
  let eye_right = @math3d.Matrix4::make_translation(self.eye_sep / 2.0, 0.0, 0.0)
  let mw_l = camera.obj.matrix_world.multiply(eye_left)
  self.camera_l.obj.matrix = mw_l
  self.camera_l.obj.matrix_world = mw_l
  let mw_r = camera.obj.matrix_world.multiply(eye_right)
  self.camera_r.obj.matrix = mw_r
  self.camera_r.obj.matrix_world = mw_r
}

// 深拷 16 元素(r186 projectionMatrix.copy 对应)
fn matrix4_clone(m : @math3d.Matrix4) -> @math3d.Matrix4 {
  let e = Array::make(16, 0.0)
  for i in 0..<16 {
    e[i] = m.e[i]
  }
  { e, }
}
