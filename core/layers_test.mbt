// Layers wbtest:32 位掩码位运算(set/test/toggle/enable/disable 族),
// 基准=threejs-ref build/three.cjs 同操作实跑对拍 + JS 位运算语义手算。

///|
test "Layers 构造默认层 0 + set/enable/toggle/disable 位运算(three.cjs 对拍)" {
  let l = @core.Layers::new()
  // three.js this.mask = 1 | 0 → 层 0
  debug_inspect(l.mask, content="1")
  // set:this.mask = (1 << layer | 0) >>> 0
  l.set(3)
  debug_inspect(l.mask, content="8")
  l.set(0)
  debug_inspect(l.mask, content="1")
  // enable |= 1 << layer
  l.enable(5)
  debug_inspect(l.mask, content="33")
  l.enable(0) // 已在层 0,幂等
  debug_inspect(l.mask, content="33")
  // toggle ^= 1 << layer
  l.toggle(5)
  debug_inspect(l.mask, content="1")
  l.toggle(31)
  debug_inspect(l.mask, content="2147483649")
  // disable &= ~(1 << layer)
  l.disable(31)
  debug_inspect(l.mask, content="1")
  l.disable(0)
  debug_inspect(l.mask, content="0")
  // is_enabled
  l.set(7)
  debug_inspect(l.is_enabled(7), content="true")
  debug_inspect(l.is_enabled(6), content="false")
  debug_inspect(l.is_enabled(0), content="false")
}

///|
test "Layers enable_all/disable_all 与极端位(three.cjs 对拍)" {
  let l = @core.Layers::new()
  l.enable_all()
  // three.js enableAll:this.mask = 0xffffffff | 0
  debug_inspect(l.mask, content="4294967295")
  debug_inspect(l.is_enabled(0), content="true")
  debug_inspect(l.is_enabled(31), content="true")
  l.disable(31)
  debug_inspect(l.mask, content="2147483647")
  l.disable_all()
  debug_inspect(l.mask, content="0")
  debug_inspect(l.is_enabled(0), content="false")
  // 单层 set(31)(JS 1<<31|0 = -2147483648,>>>0 回绕)
  l.set(31)
  debug_inspect(l.mask, content="2147483648")
  // toggle 自身两次回原值
  l.toggle(31)
  debug_inspect(l.mask, content="0")
  l.toggle(31)
  debug_inspect(l.mask, content="2147483648")
}

///|
test "Layers test 语义:掩码相交判定(three.cjs 对拍)" {
  let a = @core.Layers::new() // 层 0
  let b = @core.Layers::new() // 层 0
  debug_inspect(a.test_layers(b), content="true")
  b.set(1) // 层 1
  debug_inspect(a.test_layers(b), content="false")
  debug_inspect(b.test_layers(a), content="false")
  a.enable(1)
  debug_inspect(a.test_layers(b), content="true")
  debug_inspect(b.test_layers(a), content="true")
  // 多层相交:双方各含一个共同位
  a.enable_all()
  debug_inspect(a.test_layers(b), content="true")
  b.disable_all()
  debug_inspect(b.test_layers(a), content="false")
  // 空集 vs 空集
  let e1 = @core.Layers::new()
  let e2 = @core.Layers::new()
  e1.disable_all()
  e2.disable_all()
  debug_inspect(e1.test_layers(e2), content="false")
}

///|
test "Layers 移位计数回绕语义(JS ToInt32(count)&31,three.js 同式)" {
  let l = @core.Layers::new()
  // JS 1 << -1 === -2147483648,>>>0 = 2147483648;MoonBit Int &31
  // 取模同效(-1 & 31 = 31)
  l.set(-1)
  debug_inspect(l.mask, content="2147483648")
  // JS 1 << 32 === 1(32 & 31 = 0)
  l.set(32)
  debug_inspect(l.mask, content="1")
  // JS 1 << 33 === 2(33 & 31 = 1)
  l.set(33)
  debug_inspect(l.mask, content="2")
}
