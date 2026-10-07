// three.js Layers 迁移:32 位层掩码(位 i = 层 i,默认层 0)。
// 两个消费点:Object3D.layers(节点所属层)与 Raycaster.layers
// (拾取过滤层集),求交语义见 raycaster.mbt 的 layers 门。
// 位运算逐项对齐 r186 Layers.js:
//   set(layer)      this.mask = ( 1 << layer | 0 ) >>> 0
//   enable(layer)   this.mask |= 1 << layer | 0
//   enableAll()     this.mask = 0xffffffff | 0
//   toggle(layer)   this.mask ^= 1 << layer | 0
//   disable(layer)  this.mask &= ~ ( 1 << layer | 0 )
//   test(layers)    ( this.mask & layers.mask ) !== 0
//   isEnabled(layer)( this.mask & ( 1 << layer | 0 ) ) !== 0
// 【命名退避记档】MoonBit `test` 为保留字(test 块语法),three.js 的
// test(layers) 方法名退避为 test_layers,语义不变。

///| 层集合:32 位掩码(three.js Layers;层号 channel 0..31 对应位 0..31)
pub(all) struct Layers {
  /// 掩码(位 i 置起 = 属于层 i;three.js this.mask,1|0 起步即层 0)
  mut mask : UInt
}

///| 构造(three.js `this.mask = 1 | 0` —— 默认只属层 0)
pub fn Layers::new() -> Layers {
  { mask: 1U }
}

///| 单层掩码位:three.js `1 << layer | 0` 的 32 位回绕语义
///| (JS 移位计数按 ToInt32(count) & 31 取模:layer=-1/32/33 与
///| 31/0/1 同位;Int 为 32 位,1<<31 回绕成负数,位型重解释为无符号)
fn layers_bit(channel : Int) -> UInt {
  (1 << (channel & 31)).reinterpret_as_uint()
}

///| 设置:只属给定层,清除其他层(three.js set)
pub fn Layers::set(self : Layers, channel : Int) -> Unit {
  self.mask = layers_bit(channel)
}

///| 增加给定层的成员(three.js enable)
pub fn Layers::enable(self : Layers, channel : Int) -> Unit {
  self.mask = self.mask | layers_bit(channel)
}

///| 增加全部 32 层的成员(three.js enableAll:0xffffffff | 0)
pub fn Layers::enable_all(self : Layers) -> Unit {
  self.mask = 0xFFFFFFFFU
}

///| 切换给定层的成员状态(three.js toggle)
pub fn Layers::toggle(self : Layers, channel : Int) -> Unit {
  self.mask = self.mask ^ layers_bit(channel)
}

///| 移除给定层的成员(three.js disable:~ ( 1 << layer | 0 ))
pub fn Layers::disable(self : Layers, channel : Int) -> Unit {
  self.mask = self.mask & layers_bit(channel).lnot()
}

///| 移除全部层的成员(three.js disableAll:this.mask = 0)
pub fn Layers::disable_all(self : Layers) -> Unit {
  self.mask = 0U
}

///| 是否与给定层集有至少一个共同层(three.js test;MoonBit `test` 保留字
///| 退避为 test_layers,语义不变)
pub fn Layers::test_layers(self : Layers, layers : Layers) -> Bool {
  (self.mask & layers.mask) != 0U
}

///| 给定层是否已启用(three.js isEnabled)
pub fn Layers::is_enabled(self : Layers, channel : Int) -> Bool {
  (self.mask & layers_bit(channel)) != 0U
}
