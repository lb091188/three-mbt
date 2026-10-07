// three.js AxesHelper 迁移:三轴彩色线段(一次性 helper,构造产出 LineSegments
// 节点直接 scene.add)。X 轴红、Y 轴绿、Z 轴蓝,轴向端点做 0.6 亮度渐变
// (r186 颜色数组为字面浮点直写,不经 sRGB→线性转换;本实现同式)。

///| 三轴指示器标记类型(three.js AxesHelper;构造产出 Object3D 节点)
pub(all) struct AxesHelper {}

///| 构造三轴线段(three.js 同式:6 顶点 3 条线段,原点→(size,0,0)/(0,size,0)/(0,0,size),
///| 顶点色自 (1,0,0)→(1,0.6,0)、(0,1,0)→(0.6,1,0)、(0,0,1)→(0,0.6,1) 渐变,
///| 材质 LineBasic + vertex_colors=true 走既有线管线顶点色通道)
pub fn AxesHelper::new(size~ : Double = 1.0) -> @core.Object3D {
  let positions : Array[Double] = [
    0.0, 0.0, 0.0, size, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, 0.0, 0.0, 0.0,
    0.0, 0.0, 0.0, size,
  ]
  let colors : Array[Double] = [
    1.0, 0.0, 0.0, 1.0, 0.6, 0.0, 0.0, 1.0, 0.0, 0.6, 1.0, 0.0, 0.0, 0.0,
    1.0, 0.0, 0.6, 1.0,
  ]
  let material = @core.Material::line_basic(@math3d.Color::white())
  let o = @core.LineSegments::from_positions(positions, material, colors~)
  o.name = "AxesHelper"
  o
}

///| 重设三轴颜色(three.js setColors 同式:x/y/z 各写两端点,共 6 组;
///| 颜色为线性工作空间分量直写,不做色彩空间转换)
pub fn AxesHelper::set_colors(
  self : @core.Object3D,
  x_axis_color : @math3d.Color,
  y_axis_color : @math3d.Color,
  z_axis_color : @math3d.Color,
) -> @core.Object3D {
  let m = self.mesh.unwrap()
  let cs = m.geometry.colors
  fn put(base : Int, c : @math3d.Color) -> Unit {
    cs[base] = c.r
    cs[base + 1] = c.g
    cs[base + 2] = c.b
  }
  put(0, x_axis_color)
  put(3, x_axis_color)
  put(6, y_axis_color)
  put(9, y_axis_color)
  put(12, z_axis_color)
  put(15, z_axis_color)
  self
}
