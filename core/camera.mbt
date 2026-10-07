// three.js PerspectiveCamera/OrthographicCamera 迁移:fov 度数制,投影与
// 视图矩阵。
// 本批(cameras 一档,计划 §2.3)附加:zoom(投影按 r186 除 zoom 语义)、
// view 子结构 + set_view_offset/clear_view_offset(多窗口/多显示器子相机
// 偏移裁切)、projection_matrix_inverse(update_projection_matrix 同步求逆,
// r186 同式)、get_world_direction(相机 -Z 世界向,与 Object3D 的 +Z 口径
// 互证见方法注释)、OrthographicCamera::look_at(此前仅透视版,阴影相机
// lookAt 需要)、ArrayCamera(子相机数组数据层)。
// film/focalLength 族与 focus 除 StereoCamera 消费的最小面外不迁,记档。

///| 视窗偏移(three.js camera.view:r186 PerspectiveCamera/OrthographicCamera
///| 共用 {enabled,fullWidth,fullHeight,offsetX,offsetY,width,height};不应
///| 直接编辑,经 set_view_offset/clear_view_offset 维护)
pub(all) struct ViewOffset {
  /// 是否生效(clear 后保留结构但置 false,r186 同式)
  mut enabled : Bool
  /// 大视窗全宽
  mut full_width : Double
  /// 大视窗全高
  mut full_height : Double
  /// 子相机水平偏移
  mut offset_x : Double
  /// 子相机垂直偏移
  mut offset_y : Double
  /// 子相机宽
  mut width : Double
  /// 子相机高
  mut height : Double
}

///| 透视相机
pub(all) struct PerspectiveCamera {
  /// 相机自身节点(变换挂这里)
  obj : Object3D
  /// 垂直视场角(度)
  mut fov : Double
  /// 宽高比
  mut aspect : Double
  mut near : Double
  mut far : Double
  /// 缩放因子(投影半宽半高除以本值,r186 同语义;默认 1)
  mut zoom : Double
  /// 聚焦距离(立体视觉/景深用;StereoCamera 消费,默认 10,r186 同)
  mut focus : Double
  /// 视窗偏移(None=无 setViewOffset;r186 view=null)
  mut view : ViewOffset?
  /// 投影矩阵(参数变化后调 update_projection_matrix 重建)
  mut projection_matrix : @math3d.Matrix4
  /// 投影矩阵的逆(update_projection_matrix 同步维护,r186 同式)
  mut projection_matrix_inverse : @math3d.Matrix4
  /// 视图矩阵的逆(camera 世界矩阵)
  mut matrix_world_inverse : @math3d.Matrix4
}

///| 构造并立即计算投影矩阵
pub fn PerspectiveCamera::new(
  fov : Double,
  aspect : Double,
  near : Double,
  far : Double,
) -> PerspectiveCamera {
  let c : PerspectiveCamera = {
    obj: Object3D::new(),
    fov,
    aspect,
    near,
    far,
    zoom: 1.0,
    focus: 10.0,
    view: None,
    projection_matrix: @math3d.Matrix4::identity(),
    projection_matrix_inverse: @math3d.Matrix4::identity(),
    matrix_world_inverse: @math3d.Matrix4::identity(),
  }
  c.update_projection_matrix()
  c
}

///| 重建投影矩阵(r186 updateProjectionMatrix 直译:top=near·tan(fov/2)/zoom,
///| height=2·top、width=aspect·height;view 生效时按 offsetX/offsetY 平移
///| 左上角并按子视窗占比收缩宽高,再经视锥六面式落投影 —— 与 three.cjs
///| 0.186.0 实跑逐位对拍);同步维护 projection_matrix_inverse
pub fn PerspectiveCamera::update_projection_matrix(
  self : PerspectiveCamera,
) -> Unit {
  let near = self.near
  let mut top = near * @math.tan(
      @math3d.MathUtils::deg_to_rad(self.fov * 0.5),
    ) / self.zoom
  let mut height = 2.0 * top
  let mut width = self.aspect * height
  let mut left = -0.5 * width
  match self.view {
    Some(view) =>
      if view.enabled {
        left += view.offset_x * width / view.full_width
        top -= view.offset_y * height / view.full_height
        width *= view.width / view.full_width
        height *= view.height / view.full_height
      }
    None => ()
  }
  self.projection_matrix = @math3d.Matrix4::make_perspective_frustum(
    left,
    left + width,
    top,
    top - height,
    near,
    self.far,
  )
  self.projection_matrix_inverse = self.projection_matrix.invert()
}

///| 设置视窗偏移(多窗口/多显示器子相机裁切;r186 setViewOffset 同式:
///| aspect 改写为 fullWidth/fullHeight,view 结构建立/覆写后重建投影)
pub fn PerspectiveCamera::set_view_offset(
  self : PerspectiveCamera,
  full_width : Double,
  full_height : Double,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  self.aspect = full_width / full_height
  match self.view {
    Some(_) => ()
    None =>
      self.view = Some(
        {
          enabled: false,
          full_width: 1.0,
          full_height: 1.0,
          offset_x: 0.0,
          offset_y: 0.0,
          width: 1.0,
          height: 1.0,
        },
      )
  }
  let view = self.view.unwrap()
  view.enabled = true
  view.full_width = full_width
  view.full_height = full_height
  view.offset_x = x
  view.offset_y = y
  view.width = width
  view.height = height
  self.update_projection_matrix()
}

///| 清除视窗偏移(r186 clearViewOffset:结构保留仅置 enabled=false —— aspect
///| 已被 set_view_offset 改写,不回滚,r186 同式)
pub fn PerspectiveCamera::clear_view_offset(
  self : PerspectiveCamera,
) -> Unit {
  match self.view {
    Some(view) => view.enabled = false
    None => ()
  }
  self.update_projection_matrix()
}

///| 相机世界朝向(-Z 世界单位向量;r186 Camera.getWorldDirection 覆写
///| Object3D 版后取负 —— 相机看向自身局部 -Z,Object3D::get_world_direction
///| 返回 +Z 列,本方法 = 其取负,两口径注释互证)
pub fn PerspectiveCamera::get_world_direction(
  self : PerspectiveCamera,
) -> @math3d.Vector3 {
  self.obj.get_world_direction().negate()
}

///| 相机视图矩阵(matrix_world 的逆;scale≠1 时按 glTF 一致语义剔除缩放,
///| three.js Camera.updateMatrixWorld 同式;渲染前调 update_matrix_world 后取)
pub fn PerspectiveCamera::view_matrix(
  self : PerspectiveCamera,
) -> @math3d.Matrix4 {
  self.obj.update_matrix_world(false)
  let (pos, quat, scale) = self.obj.matrix_world.decompose()
  self.matrix_world_inverse = if scale.x == 1.0 &&
    scale.y == 1.0 &&
    scale.z == 1.0 {
    self.obj.matrix_world.invert()
  } else {
    // compose(pos, quat, (1,1,1)) 再求逆 = T*R 的逆
    @math3d.Matrix4::make_translation(
        pos.x,
        pos.y,
        pos.z,
      ).multiply(quat.to_matrix4()).invert()
  }
  self.matrix_world_inverse
}

///| 相机朝向:把相机摆到 eye 看向 target(eye/target 按世界坐标,相机
///| 最终世界位置=eye、世界朝向指向 target;挂在带变换的父节点下时旋转
///| 与位置都剔除父变换,three.js Object3D.lookAt 相机分支同语义;
///| eye==target、up 与视线共线等边界由 make_look_at 内的 three.js 同式
///| 回退分支处理)
pub fn PerspectiveCamera::look_at(
  self : PerspectiveCamera,
  eye : @math3d.Vector3,
  target : @math3d.Vector3,
) -> Unit {
  camera_look_at(self.obj, eye, target)
}

///| 正交相机:物体渲染尺寸与视距无关,适合渲染 2D 场景与 UI 元素
pub(all) struct OrthographicCamera {
  /// 相机自身节点(变换挂这里)
  obj : Object3D
  /// 视锥左平面
  mut left : Double
  /// 视锥右平面
  mut right : Double
  /// 视锥上平面
  mut top : Double
  /// 视锥下平面
  mut bottom : Double
  /// 近裁剪面(正交相机允许取 0,与透视相机不同)
  mut near : Double
  /// 远裁剪面(须大于 near)
  mut far : Double
  /// 缩放因子(半宽半高除以本值,r186 同语义;默认 1)
  mut zoom : Double
  /// 视窗偏移(None=无 setViewOffset;r186 view=null)
  mut view : ViewOffset?
  /// 投影矩阵(参数变化后调 update_projection_matrix 重建)
  mut projection_matrix : @math3d.Matrix4
  /// 投影矩阵的逆(update_projection_matrix 同步维护,r186 同式)
  mut projection_matrix_inverse : @math3d.Matrix4
  /// 视图矩阵的逆(camera 世界矩阵)
  mut matrix_world_inverse : @math3d.Matrix4
}

///| 构造并立即计算投影矩阵(three.js 参数序 left/right/top/bottom/near/far,
///| 其默认值 -1/1/1/-1/0.1/2000 由调用方显式传入)
pub fn OrthographicCamera::new(
  left : Double,
  right : Double,
  top : Double,
  bottom : Double,
  near : Double,
  far : Double,
) -> OrthographicCamera {
  let c : OrthographicCamera = {
    obj: Object3D::new(),
    left,
    right,
    top,
    bottom,
    near,
    far,
    zoom: 1.0,
    view: None,
    projection_matrix: @math3d.Matrix4::identity(),
    projection_matrix_inverse: @math3d.Matrix4::identity(),
    matrix_world_inverse: @math3d.Matrix4::identity(),
  }
  c.update_projection_matrix()
  c
}

///| 重建投影矩阵(r186 updateProjectionMatrix 直译:dx/dy=(跨距)/(2·zoom),
///| 中心±半宽式;view 生效时按子视窗占比 scaleW/scaleH 平移并收缩边界
///| —— 与 three.cjs 0.186.0 实跑逐位对拍);同步维护
///| projection_matrix_inverse
pub fn OrthographicCamera::update_projection_matrix(
  self : OrthographicCamera,
) -> Unit {
  let dx = (self.right - self.left) / (2.0 * self.zoom)
  let dy = (self.top - self.bottom) / (2.0 * self.zoom)
  let cx = (self.right + self.left) / 2.0
  let cy = (self.top + self.bottom) / 2.0
  let mut left = cx - dx
  let mut right = cx + dx
  let mut top = cy + dy
  let mut bottom = cy - dy
  match self.view {
    Some(view) =>
      if view.enabled {
        let scale_w = (self.right - self.left) / view.full_width / self.zoom
        let scale_h = (self.top - self.bottom) / view.full_height / self.zoom
        left += scale_w * view.offset_x
        right = left + scale_w * view.width
        top -= scale_h * view.offset_y
        bottom = top - scale_h * view.height
      }
    None => ()
  }
  self.projection_matrix = @math3d.Matrix4::make_orthographic(
    left,
    right,
    top,
    bottom,
    self.near,
    self.far,
  )
  self.projection_matrix_inverse = self.projection_matrix.invert()
}

///| 设置视窗偏移(r186 setViewOffset 同式;与透视版差异:正交不写 aspect)
pub fn OrthographicCamera::set_view_offset(
  self : OrthographicCamera,
  full_width : Double,
  full_height : Double,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Unit {
  match self.view {
    Some(_) => ()
    None =>
      self.view = Some(
        {
          enabled: false,
          full_width: 1.0,
          full_height: 1.0,
          offset_x: 0.0,
          offset_y: 0.0,
          width: 1.0,
          height: 1.0,
        },
      )
  }
  let view = self.view.unwrap()
  view.enabled = true
  view.full_width = full_width
  view.full_height = full_height
  view.offset_x = x
  view.offset_y = y
  view.width = width
  view.height = height
  self.update_projection_matrix()
}

///| 清除视窗偏移(r186 clearViewOffset 同式)
pub fn OrthographicCamera::clear_view_offset(
  self : OrthographicCamera,
) -> Unit {
  match self.view {
    Some(view) => view.enabled = false
    None => ()
  }
  self.update_projection_matrix()
}

///| 相机世界朝向(-Z 世界单位向量;口径同 PerspectiveCamera 版)
pub fn OrthographicCamera::get_world_direction(
  self : OrthographicCamera,
) -> @math3d.Vector3 {
  self.obj.get_world_direction().negate()
}

///| 相机视图矩阵(scale 剔除语义同透视版;r186 Camera.updateMatrixWorld
///| 两类相机同式)
pub fn OrthographicCamera::view_matrix(
  self : OrthographicCamera,
) -> @math3d.Matrix4 {
  self.obj.update_matrix_world(false)
  let (pos, quat, scale) = self.obj.matrix_world.decompose()
  self.matrix_world_inverse = if scale.x == 1.0 &&
    scale.y == 1.0 &&
    scale.z == 1.0 {
    self.obj.matrix_world.invert()
  } else {
    @math3d.Matrix4::make_translation(
        pos.x,
        pos.y,
        pos.z,
      ).multiply(quat.to_matrix4()).invert()
  }
  self.matrix_world_inverse
}

///| 相机朝向(语义同透视版;LightShadow 阴影相机的 lookAt 消费)
pub fn OrthographicCamera::look_at(
  self : OrthographicCamera,
  eye : @math3d.Vector3,
  target : @math3d.Vector3,
) -> Unit {
  camera_look_at(self.obj, eye, target)
}

// 两类相机 look_at 共用实现:先沿父链刷新世界矩阵,世界姿态转局部
// (父旋转求逆左乘、位置经父逆变换),写 position/rotation 后重建局部矩阵
fn camera_look_at(
  obj : Object3D,
  eye : @math3d.Vector3,
  target : @math3d.Vector3,
) -> Unit {
  obj.update_world_matrix(true, false)
  let m1 = @math3d.Matrix4::make_look_at(
    eye,
    target,
    @math3d.Vector3::unit_y(),
  )
  let mut q = m1.to_quaternion()
  let mut pos = eye
  match obj.parent {
    Some(p) => {
      let (_, pq, _) = p.matrix_world.decompose()
      q = pq.invert().multiply(q)
      pos = p.matrix_world.invert().apply_point(eye)
    }
    None => ()
  }
  obj.position = pos
  obj.rotation = q
  obj.update_matrix()
}

///| 数组相机(three.js ArrayCamera:r186 本体即"继承 PerspectiveCamera 的
///| cameras 数组",无自有方法;本仓组合承载 —— base 为主相机(视锥/变换
///| 挂点),cameras 为子相机数组)。【渲染器消费记档】r186 WebGLRenderer
///| 按 subCamera.viewport 逐子相机切视口绘制,该消费路径属渲染器阶段不迁,
///| 本批仅数据层;clear_view_offset 为遍历清偏移的数据面便利(r186 无此
///| 遍历,仅继承单相机版)
pub(all) struct ArrayCamera {
  /// 主相机(本体;ArrayCamera extends PerspectiveCamera 的组合式对应)
  base : PerspectiveCamera
  /// 子相机数组(每个子相机自带 viewport 语义由消费方约定)
  cameras : Array[PerspectiveCamera]
}

///| 构造(子相机数组可空;r186 默认 [])
pub fn ArrayCamera::new(
  cameras? : Array[PerspectiveCamera] = [],
) -> ArrayCamera {
  { base: PerspectiveCamera::new(50.0, 1.0, 0.1, 2000.0), cameras }
}

///| 清除视窗偏移:主相机 + 遍历全部子相机(数据层便利,见结构体记档)
pub fn ArrayCamera::clear_view_offset(self : ArrayCamera) -> Unit {
  self.base.clear_view_offset()
  for cam in self.cameras {
    cam.clear_view_offset()
  }
}
