// Clock/Timer wbtest:get_delta/get_elapsed_time 序列(autoStart 语义)、
// autoStart=false、stop 收尾、Timer update/查询分离/timescale/reset。
// 基准=threejs-ref build/three.cjs 同序列实跑对拍(node 侧 patch
// performance.now 注入同一确定性毫秒序列,见提交信息记档值):
//   clock(1000→1016→1032.5→1048)
//   autoStart=false:startTime=1064
//   stop:T=1096 收尾
//   timer:startTime=1112,update(5000/5016/5032),timescale=0.5,reset,
//         update() 无参取源(T=5048)

///| 近似相等(浮点 repr 容差 1e-12)
fn near(a : Double, b : Double) -> Bool {
  (a - b).abs() < 1.0e-12
}

///|
test "Clock get_delta/get_elapsed_time 序列(autoStart=true,three.cjs 对拍)" {
  let t : Ref[Double] = Ref(1000.0)
  let c = @core.Clock::with_time_source(true, fn() { t.val })
  // 首次自启:start() 后返 0,oldTime=startTime=1000(three.cjs d1=0)
  debug_inspect(near(c.get_delta(), 0.0), content="true")
  debug_inspect(c.running, content="true")
  debug_inspect(near(c.start_time, 1000.0), content="true")
  debug_inspect(near(c.old_time, 1000.0), content="true")
  debug_inspect(near(c.get_elapsed_time(), 0.0), content="true")
  // three.cjs d2=0.016 / elapsed=0.016
  t.val = 1016.0
  debug_inspect(near(c.get_delta(), 0.016), content="true")
  debug_inspect(near(c.get_elapsed_time(), 0.016), content="true")
  // three.cjs d3=0.0165 / elapsed=0.0325
  t.val = 1032.5
  debug_inspect(near(c.get_delta(), 0.0165), content="true")
  debug_inspect(near(c.elapsed_time, 0.0325), content="true")
  // three.cjs d4=0.0155
  t.val = 1048.0
  debug_inspect(near(c.get_delta(), 0.0155), content="true")
}

///|
test "Clock autoStart=false:不自启,start 后推进(three.cjs 对拍)" {
  let t : Ref[Double] = Ref(1048.0)
  let c = @core.Clock::with_time_source(false, fn() { t.val })
  // 未启动且 autoStart=false:get_delta 恒 0 不推进(three.cjs d1/d2=0)
  debug_inspect(near(c.get_delta(), 0.0), content="true")
  debug_inspect(c.running, content="false")
  t.val = 1064.0
  debug_inspect(near(c.get_delta(), 0.0), content="true")
  debug_inspect(c.running, content="false")
  // 显式 start:startTime/oldTime=1064、elapsed 归零、running=true
  c.start()
  debug_inspect(near(c.start_time, 1064.0), content="true")
  debug_inspect(near(c.old_time, 1064.0), content="true")
  debug_inspect(near(c.elapsed_time, 0.0), content="true")
  debug_inspect(c.running, content="true")
  // three.cjs d3=0.016 / elapsed=0.016
  t.val = 1080.0
  debug_inspect(near(c.get_delta(), 0.016), content="true")
  debug_inspect(near(c.get_elapsed_time(), 0.016), content="true")
}

///|
test "Clock stop:收尾累计且停后恒 0(three.cjs 对拍)" {
  let t : Ref[Double] = Ref(1080.0)
  let c = @core.Clock::with_time_source(true, fn() { t.val })
  ignore(c.get_delta()) // 自启于 1080
  t.val = 1096.0
  ignore(c.get_delta()) // 累计 0.016
  c.stop()
  // three.cjs:running=false、autoStart=false、elapsed=0.016
  debug_inspect(c.running, content="false")
  debug_inspect(c.auto_start, content="false")
  debug_inspect(near(c.elapsed_time, 0.016), content="true")
  // 停后推进时间也恒 0(three.cjs d=0 / elapsed 不变)
  t.val = 1112.0
  debug_inspect(near(c.get_delta(), 0.0), content="true")
  debug_inspect(near(c.get_elapsed_time(), 0.016), content="true")
}

///|
test "Timer update/查询分离与 timescale(three.cjs 对拍)" {
  let t : Ref[Double] = Ref(1112.0)
  let timer = @core.Timer::with_time_source(fn() { t.val })
  // three.cjs 构造:_startTime=1112、初始状态全 0、timescale=1
  debug_inspect(near(timer.get_timescale(), 1.0), content="true")
  debug_inspect(near(timer.get_delta(), 0.0), content="true")
  debug_inspect(near(timer.get_elapsed(), 0.0), content="true")
  // u1:update(5000) → cur=5000-1112=3888、prev=0、delta=3888ms
  ignore(timer.update(timestamp=5000.0))
  debug_inspect(near(timer.current_time, 3888.0), content="true")
  debug_inspect(near(timer.previous_time, 0.0), content="true")
  debug_inspect(near(timer.get_delta(), 3.888), content="true")
  debug_inspect(near(timer.get_elapsed(), 3.888), content="true")
  // u2:update(5016) → delta=16ms、elapsed=3904ms
  ignore(timer.update(timestamp=5016.0))
  debug_inspect(near(timer.previous_time, 3888.0), content="true")
  debug_inspect(near(timer.get_delta(), 0.016), content="true")
  debug_inspect(near(timer.get_elapsed(), 3.904), content="true")
  // 一帧内多次查询同值(three.cjs u2 again 同结论)
  debug_inspect(near(timer.get_delta(), 0.016), content="true")
  debug_inspect(near(timer.get_elapsed(), 3.904), content="true")
  // timescale=0.5:u3 delta=(3920-3904)*0.5=8ms、elapsed=3912ms
  ignore(timer.set_timescale(0.5))
  ignore(timer.update(timestamp=5032.0))
  debug_inspect(near(timer.get_delta(), 0.008), content="true")
  debug_inspect(near(timer.get_elapsed(), 3.912), content="true")
  // reset:cur=now()-startTime=1112-1112=0(elapsed 不动,three.cjs 同)
  ignore(timer.reset())
  debug_inspect(near(timer.current_time, 0.0), content="true")
  debug_inspect(near(timer.get_elapsed(), 3.912), content="true")
  // update() 无参取内部源(T=5048):delta=(3936-0)*0.5=1968ms
  // (timescale 仍 0.5 —— set_timescale 持续生效)
  t.val = 5048.0
  ignore(timer.update())
  debug_inspect(near(timer.current_time, 3936.0), content="true")
  debug_inspect(near(timer.get_delta(), 1.968), content="true")
  debug_inspect(near(timer.get_elapsed(), 5.88), content="true")
}

///|
test "Clock/Timer 默认时间源冒烟(@env.now 墙钟,native/wasm-gc 双后端)" {
  // 默认源(未注入):autoStart 首帧 0、次帧非负且远小于 1s
  // (测试进程内耗时不设上界风险);证明 @env.now() 在两后端可用
  let c = @core.Clock::new()
  debug_inspect(near(c.get_delta(), 0.0), content="true")
  let d = c.get_delta()
  debug_inspect(d >= 0.0 && d < 1.0, content="true")
  // Timer 默认源:update() 无参加Internal 源,elapsed 非负
  let timer = @core.Timer::new()
  ignore(timer.update())
  debug_inspect(timer.get_elapsed() >= 0.0, content="true")
  debug_inspect(timer.get_delta() >= 0.0, content="true")
}
