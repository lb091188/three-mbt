// three.js LoaderUtils.js 迁移(计划 §2.12 loaders 框架层):两个纯字符串
// 工具,URL 基路径提取与相对 URL 解析;对照上游正则逐条承载:
//   extract_url_base:lastIndexOf('/') 无 → "./",有 → 含分隔符前缀
//   resolve_url:空 URL → "";绝对 http(s)/协议相对 //、data:、blob:
//   原样返回;宿主相对(url 以 / 开头且 path 为 http(s))先截 path 到
//   主机根;其余相对 → path + url
// 【裁剪记档】①JS 正则以 ASCII 码元忽略大小写比对的等价实现承载
// (equal_ignore_ascii_case/find/has_prefix),URL 场景语义等价;②data:
// URI 判定 ^data:.*,.*$ 以"data: 前缀且含逗号"近似(上游同要求逗号)。

///| http:// 或 https:// 前缀判定(上游 /^https?:\/\//i)
fn starts_with_http(s : String) -> Bool {
  match s.get_view(start=0, end=8) {
    Some(v) => if v.equal_ignore_ascii_case("https://") {
      return true
    }
    None => ()
  }
  match s.get_view(start=0, end=7) {
    Some(v) => v.equal_ignore_ascii_case("http://")
    None => false
  }
}

///| 截到主机根(上游 path.replace(/(^https?:\/\/[^\/]+).*/i, '$1')):
///| 保留 scheme://host,丢弃其后路径部分;无后续 / 时原样
fn strip_after_host(path : String) -> String {
  let host_start = match path.find("://") {
    Some(i) => i + 3
    None => return path
  }
  match path[host_start:].find("/") {
    Some(i) => path[0:host_start + i].to_owned()
    None => path
  }
}

///| data URI 判定(上游 /^data:.*,.*$/i 的等价实现)
fn is_data_uri(url : String) -> Bool {
  url.has_prefix("data:") && url.contains(",")
}

///| 提取 URL 基路径(three.js LoaderUtils.extractUrlBase):
///| "textures/land.jpg" → "textures/","a/b/" → "a/b/","land.jpg" → "./"
pub fn extract_url_base(url : String) -> String {
  match url.rev_find("/") {
    None => "./"
    Some(index) => url[0:index + 1].to_owned()
  }
}

///| 相对 URL 对基路径解析(three.js LoaderUtils.resolveURL):
///| 绝对 URL(http://、https://、协议相对 //)、data URI、blob URL 原样
///| 返回;url 以 / 开头且 path 为 http(s) 起点时,path 先截到主机根
///| ("http://h/a/b" + "/c" → "http://h/c");其余拼 path + url;
///| 空 url 返回 ""
pub fn resolve_url(url : String, path : String) -> String {
  // 无效 URL(three.js typeof url !== 'string' || url === '')
  if url.is_empty() {
    return ""
  }
  // 宿主相对 URL:path 为 http(s) 且 url 以 / 开头 → path 截到主机根
  let base = if starts_with_http(path) && url.has_prefix("/") {
    strip_after_host(path)
  } else {
    path
  }
  // 绝对 URL:http://、https://、//(上游 /^(https?:)?\/\//i)
  if starts_with_http(url) || url.has_prefix("//") {
    return url
  }
  // Data URI / Blob URL 原样
  if is_data_uri(url) || url.has_prefix("blob:") {
    return url
  }
  // 相对 URL
  base + url
}
