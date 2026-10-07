// three.js LOD 迁移(objects 直译批,计划 §2.9 ①;LOD.js 329 行纯 CPU
// 直译):按相机视距在多层网格间切换。组合式承载 —— obj 为场景图节点
// (层级与 three.js LOD extends Object3D 同构),levels 为层数组。
// raycast 的按层代理(r186 LOD.raycast 委派当前层物体)不迁:本仓拾取
// 走 Raycaster::intersect_object(s) 的显式路径选择,记档。

///| LOD 层(three.js levels 元素:distance/hysteresis/object)
pub(all) struct LodLevel {
  /// 切入本层的视距阈值(distance 取绝对值,r186 同式)
  mut distance : Double
  /// 迟滞系数:该层物体可见时切换阈值按比例收窄,抑制边界抖动
  /// (r186 hysteresis,距离的百分比)
  mut hysteresis : Double
  /// 本层物体(构造时已挂为 LOD 节点子节点)
  object : Object3D
}

///| 细节层次物体:levels 按距离升序维护,update(camera) 按视距/zoom
/// 切换各层 visible
pub(all) struct LOD {
  /// LOD 节点(层物体挂其下;r186 extends Object3D)
  obj : Object3D
  /// 层数组(add_level 按距离升序插入,r186 levels)
  levels : Array[LodLevel]
  /// 是否由渲染器每帧自动 update(本仓渲染器无 LOD 钩子,由调用方在
  /// 渲染循环自调 update,r186 autoUpdate 数据面对齐保留)
  mut auto_update : Bool
  /// 当前层下标(update 后有效;r186 _currentLevel)
  mut current_level : Int
}

///| 构造(空层)
pub fn LOD::new() -> LOD {
  { obj: Object3D::new(), levels: [], auto_update: true, current_level: 0 }
}

///| 加层(r186 addLevel:distance 取绝对值,按距离升序插入首个大于位,
///| 物体挂为子节点)
pub fn LOD::add_level(
  self : LOD,
  object : Object3D,
  distance~ : Double = 0.0,
  hysteresis~ : Double = 0.0,
) -> Unit {
  let distance = if distance < 0.0 { -distance } else { distance }
  let mut l = 0
  while l < self.levels.length() {
    if distance < self.levels[l].distance {
      break
    }
    l += 1
  }
  self.levels.insert(l, { distance, hysteresis, object })
  self.obj.add(object)
}

///| 按距离移除层(r186 removeLevel:距离相等才删,返回是否删除)
pub fn LOD::remove_level(self : LOD, distance : Double) -> Bool {
  for i, level in self.levels {
    if level.distance == distance {
      let lv = self.levels.remove(i)
      self.obj.remove(lv.object)
      return true
    }
  }
  false
}

///| 当前层下标(r186 getCurrentLevel)
pub fn LOD::get_current_level(self : LOD) -> Int {
  self.current_level
}

///| 按距离取层物体(r186 getObjectForDistance:首个切换距离大于给距的
/// 前一层;层物体可见时阈值按 hysteresis 收窄)
pub fn LOD::get_object_for_distance(
  self : LOD,
  distance : Double,
) -> Object3D? {
  if self.levels.length() == 0 {
    return None
  }
  let mut i = 1
  while i < self.levels.length() {
    let mut level_distance = self.levels[i].distance
    if self.levels[i].object.visible {
      level_distance -= level_distance * self.levels[i].hysteresis
    }
    if distance < level_distance {
      break
    }
    i += 1
  }
  Some(self.levels[i - 1].object)
}

///| 按透视相机视距切层(r186 update 直译:distance = 相机距/zoom;
///| 首层恒可见,其后逐层 distance>=阈值(可见层按 hysteresis 收窄)即
///| 切入并熄灭前层,首个不足层起全部熄灭;current_level = 最后切入层)
pub fn LOD::update(self : LOD, camera : PerspectiveCamera) -> Unit {
  camera.obj.update_world_matrix(true, false)
  let eye = camera.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  lod_update_by_eye(self, eye, camera.zoom)
}

///| 按正交相机视距切层(同式;本仓双相机无继承,按 raycaster 的
///| set_from_orthographic_camera 命名约定分立)
pub fn LOD::update_orthographic(
  self : LOD,
  camera : OrthographicCamera,
) -> Unit {
  camera.obj.update_world_matrix(true, false)
  let eye = camera.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  lod_update_by_eye(self, eye, camera.zoom)
}

// 两类相机共用切层核(r186 update 主体)
fn lod_update_by_eye(
  lod : LOD,
  eye : @math3d.Vector3,
  zoom : Double,
) -> Unit {
  if lod.levels.length() <= 1 {
    return
  }
  lod.obj.update_world_matrix(true, false)
  let lod_pos = lod.obj.matrix_world.apply_point(@math3d.Vector3::zero())
  let distance = eye.distance_to(lod_pos) / zoom
  lod.levels[0].object.visible = true
  let mut i = 1
  while i < lod.levels.length() {
    let mut level_distance = lod.levels[i].distance
    if lod.levels[i].object.visible {
      level_distance -= level_distance * lod.levels[i].hysteresis
    }
    if distance >= level_distance {
      lod.levels[i - 1].object.visible = false
      lod.levels[i].object.visible = true
      i += 1
    } else {
      break
    }
  }
  lod.current_level = i - 1
  while i < lod.levels.length() {
    lod.levels[i].object.visible = false
    i += 1
  }
}
