// EventDispatcher wbtest:注册/分发/移除/未注册不炸/去重/分发中移除安全/
// target 回写。最小组合式总线(不求 API 对齐,见 event_dispatcher.mbt
// 头注释记档);行为基准为 three.js EventDispatcher.js 语义手算。

///|
test "EventDispatcher 注册/分发/移除/未注册不炸" {
  let bus = @core.EventDispatcher::new()
  let calls : Array[String] = []
  // 注册两个听众(按注册序分发)
  bus.add_event_listener("ping", fn(e) {
    calls.push("a:" + e.event_type)
  })
  bus.add_event_listener("ping", fn(e) {
    calls.push("b:" + e.event_type)
  })
  bus.add_event_listener("pong", fn(e) {
    calls.push("c:" + e.event_type)
  })
  bus.dispatch_event({ event_type: "ping", target: None })
  debug_inspect(calls.length(), content="2")
  debug_inspect(calls[0], content="\"a:ping\"")
  debug_inspect(calls[1], content="\"b:ping\"")
  // 未注册类型:静默不炸(three.js listeners === undefined return)
  bus.dispatch_event({ event_type: "nope", target: None })
  debug_inspect(calls.length(), content="2")
  // has_event_listener / remove_event_listener
  let l1 = fn(_e) { calls.push("l1") }
  bus.add_event_listener("x", l1)
  debug_inspect(bus.has_event_listener("x", l1), content="true")
  debug_inspect(bus.has_event_listener("x", fn(_e) { () }), content="false")
  bus.remove_event_listener("x", l1)
  debug_inspect(bus.has_event_listener("x", l1), content="false")
  bus.dispatch_event({ event_type: "x", target: None })
  debug_inspect(calls.length(), content="2")
  // 移除未注册的类型无操作不炸
  bus.remove_event_listener("ghost", l1)
  debug_inspect(calls.length(), content="2")
  // 移除未注册的函数无操作
  bus.remove_event_listener("pong", l1)
  bus.dispatch_event({ event_type: "pong", target: None })
  debug_inspect(calls.length(), content="3")
}

///|
test "EventDispatcher 同函数去重(three.js indexOf === -1 语义)" {
  let bus = @core.EventDispatcher::new()
  let hits : Ref[Int] = Ref(0)
  let listener = fn(_e) {
    hits.val += 1
  }
  bus.add_event_listener("tick", listener)
  bus.add_event_listener("tick", listener) // 同一函数对象:去重
  bus.dispatch_event({ event_type: "tick", target: None })
  debug_inspect(hits.val, content="1")
  bus.dispatch_event({ event_type: "tick", target: None })
  debug_inspect(hits.val, content="2")
  // 不同闭包实例:各自入队
  let listener2 = fn(_e) {
    hits.val += 10
  }
  bus.add_event_listener("tick", listener2)
  bus.dispatch_event({ event_type: "tick", target: None })
  debug_inspect(hits.val, content="13")
}

///|
test "EventDispatcher 分发中移除听众安全 + target 回写" {
  let bus = @core.EventDispatcher::new()
  let order : Array[String] = []
  // 第一个听众在分发中移除第二个(three.js slice(0) 副本遍历同意图)
  let second = fn(_e) {
    order.push("second")
  }
  bus.add_event_listener("go", fn(_e) {
    order.push("first")
    bus.remove_event_listener("go", second)
  })
  bus.add_event_listener("go", second)
  bus.dispatch_event({ event_type: "go", target: None })
  // 副本遍历:second 本次仍被调用(下一轮不再)
  debug_inspect(order.length(), content="2")
  debug_inspect(order[0], content="\"first\"")
  debug_inspect(order[1], content="\"second\"")
  bus.dispatch_event({ event_type: "go", target: None })
  debug_inspect(order.length(), content="3")
  debug_inspect(order[2], content="\"first\"")
  // target 回写:分发中 listener 看到 target=Some(总线),派毕置空
  let seen : Ref[Bool] = Ref(false)
  bus.add_event_listener("probe", fn(e) {
    seen.val = match e.target {
      Some(_t) => true
      None => false
    }
  })
  let ev : @core.Event = { event_type: "probe", target: None }
  bus.dispatch_event(ev)
  debug_inspect(seen.val, content="true")
  debug_inspect(ev.target is None, content="true")
  // target 即总线自身(three.js event.target = this)
  let same : Ref[Bool] = Ref(false)
  bus.add_event_listener("ident", fn(e) {
    match e.target {
      Some(t) => same.val = physical_equal(t, bus)
      None => same.val = false
    }
  })
  bus.dispatch_event({ event_type: "ident", target: None })
  debug_inspect(same.val, content="true")
}
