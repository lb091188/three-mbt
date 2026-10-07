// three.js GridHelper 迁移:XZ 平面网格线(一次性 helper)。
// 中心线(i == divisions/2,整除时)用 color1,其余线 color2;
// 颜色入参按 three.js Color(hex) 语义(sRGB 输入转线性工作空间)。

///| 网格指示器标记类型(three.js GridHelper;构造产出 Object3D 节点)
pub(all) struct GridHelper {}

///| 构造网格(three.js 同式:每档 i 出两条线 —— 平行 X 轴的 (-h,0,k)→(h,0,k)
///| 与平行 Z 轴的 (k,0,-h)→(k,0,h),k 自 -halfSize 按 step=size/divisions 递进;
///| (divisions+1)×2 条线 = (divisions+1)×4 顶点;color1十六进制默认 0x444444、
///| color2 默认 0x888888,from_hex 走 sRGB→线性,与 r186 ColorManagement 默认一致)
pub fn GridHelper::new(
  size~ : Double = 10.0,
  divisions~ : Int = 10,
  color1~ : @math3d.Color = @math3d.Color::from_hex("444444").unwrap(),
  color2~ : @math3d.Color = @math3d.Color::from_hex("888888").unwrap(),
) -> @core.Object3D {
  let center = Double::from_int(divisions) / 2.0
  let step = size / Double::from_int(divisions)
  let half_size = size / 2.0
  let positions : Array[Double] = []
  let colors : Array[Double] = []
  let mut k = -half_size
  for i in 0..=divisions {
    // 平行 X 轴一条 + 平行 Z 轴一条
    positions.push(-half_size)
    positions.push(0.0)
    positions.push(k)
    positions.push(half_size)
    positions.push(0.0)
    positions.push(k)
    positions.push(k)
    positions.push(0.0)
    positions.push(-half_size)
    positions.push(k)
    positions.push(0.0)
    positions.push(half_size)
    // r186 用 i === center 严格相等:奇数 divisions 时 center 为 .5 永不相等
    let color = if Double::from_int(i) == center { color1 } else { color2 }
    for _ in 0..<4 {
      colors.push(color.r)
      colors.push(color.g)
      colors.push(color.b)
    }
    k += step
  }
  let material = @core.Material::line_basic(@math3d.Color::white())
  let o = @core.LineSegments::from_positions(positions, material, colors~)
  o.name = "GridHelper"
  o
}
