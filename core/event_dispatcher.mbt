// three.js EventDispatcher 迁移(计划 §2.2 core 缺口:EventDispatcher 为
// 五类共同基类,MoonBit 无继承需组合式重设计)。
// 【取舍记档】求事件总线能力,不求 API 对齐:
//   ①three.js 以混入基类让 Object3D/Material/Texture/AnimationMixer 等
//     共享 addEventListener/dispatchEvent 面;MoonBit 无对象模型与原型
//     继承,落地为可嵌入(组合)struct 总线 —— 消费类型持一个
//     EventDispatcher 字段,经方法转发暴露事件面(动画/销毁回调等
//     场景按需组合,不在 Object3D 上强挂 —— 每节点一个 Map 的场景图
//     分配成本与 three.js 惰性建 _listeners 的勤俭口径都不取)。
//   ②事件载荷 {event_type, target}:three.js dispatchEvent 回写
//     event.target = this(派发者)后置 null;此处 target 即派发总线
//     自身引用(three.js 的 this 同为 EventDispatcher 子类)。
//   ③函数同一性:MoonBit 闭包无 Eq,physical_equal 引用相等对应
//     three.js indexOf 去重(同一函数对象)。

///| 事件对象(three.js dispatchEvent({type, target}) 子集;
///| target 由 dispatch_event 回写为派发总线自身,派毕置空)。
///| 【命名退避记档】①three.js 事件对象的 type 字段在 MoonBit 为保留字,
///| 退避为 event_type,语义不变;②target 取 EventDispatcher?(本工具链
///| 无 Any 顶类型) —— 派发者即总线自身,与 three.js 的 target=this
///| (this 必为 EventDispatcher 子类)同口径
pub(all) struct Event {
  /// 事件类型(听众注册与分发按此键匹配;three.js event.type)
  event_type : String
  /// 事件目标(three.js event.target;派发中被回写为总线自身)
  mut target : EventDispatcher?
}

///| 最小组合式事件总线(three.js EventDispatcher)
pub(all) struct EventDispatcher {
  /// 类型 → 听众数组(three.js this._listeners 字典;数组为注册序)
  listeners : @hashmap.HashMap[String, Array[(Event) -> Unit]]
}

///| 构造空总线
pub fn EventDispatcher::new() -> EventDispatcher {
  { listeners: @hashmap.HashMap([], capacity=8) }
}

///| 注册听众(three.js addEventListener:同型同函数去重 —— 同一闭包
///| 重复注册只入队一次)
pub fn EventDispatcher::add_event_listener(
  self : EventDispatcher,
  event_type : String,
  listener : (Event) -> Unit,
) -> Unit {
  match self.listeners.get(event_type) {
    Some(arr) => {
      for existing in arr {
        if physical_equal(existing, listener) {
          return
        }
      }
      arr.push(listener)
    }
    None => {
      self.listeners.set(event_type, [listener])
    }
  }
}

///| 是否已注册(three.js hasEventListener)
pub fn EventDispatcher::has_event_listener(
  self : EventDispatcher,
  event_type : String,
  listener : (Event) -> Unit,
) -> Bool {
  match self.listeners.get(event_type) {
    Some(arr) => {
      for existing in arr {
        if physical_equal(existing, listener) {
          return true
        }
      }
      false
    }
    None => false
  }
}

///| 移除听众(three.js removeEventListener:未注册的类型/函数无操作)
pub fn EventDispatcher::remove_event_listener(
  self : EventDispatcher,
  event_type : String,
  listener : (Event) -> Unit,
) -> Unit {
  match self.listeners.get(event_type) {
    Some(arr) => {
      let mut i = 0
      while i < arr.length() {
        if physical_equal(arr[i], listener) {
          ignore(arr.remove(i))
        } else {
          i += 1
        }
      }
    }
    None => ()
  }
}

///| 派发事件(three.js dispatchEvent:回写 target 为总线自身,按注册序
///| 遍历听众数组副本(分发中移除听众不炸),派毕 target 置空;
///| 未注册的类型静默返回)
pub fn EventDispatcher::dispatch_event(
  self : EventDispatcher,
  event : Event,
) -> Unit {
  match self.listeners.get(event.event_type) {
    Some(arr) => {
      event.target = Some(self)
      // 副本遍历:three.js listenerArray.slice(0) 同意图
      let snapshot : Array[(Event) -> Unit] = []
      for listener in arr {
        snapshot.push(listener)
      }
      for listener in snapshot {
        listener(event)
      }
      event.target = None
    }
    None => ()
  }
}
