// 本地文件 IO(native-only):extern "c" libc 直绑(照 steel-front gameapp
// 先例,零 C 桩),read/size/exists/write/remove 五面。FILE* 以 UInt64 承载
// (64 位宿主指针;0 即 NULL 判定打不开)。
// 【记档】fread 返回 0 视为 EOF(不区分 ferror——libc 读本地常规文件,
// 短读只发生在 EOF;gameapp 同口径)。

///|
#borrow(path, mode)
extern "c" fn c_fopen(path : Bytes, mode : Bytes) -> UInt64 = "fopen"

///|
extern "c" fn c_fseek(f : UInt64, off : UInt64, whence : Int) -> Int = "fseek"

///|
extern "c" fn c_ftell(f : UInt64) -> UInt64 = "ftell"

///|
extern "c" fn c_fclose(f : UInt64) -> Int = "fclose"

///|
#borrow(path)
extern "c" fn c_remove(path : Bytes) -> Int = "remove"

///|
#borrow(buf, f)
extern "c" fn c_fread(
  buf : Bytes,
  size : UInt64,
  n : UInt64,
  f : UInt64,
) -> UInt64 = "fread"

///|
#borrow(data, f)
extern "c" fn c_fwrite(
  data : Bytes,
  size : UInt64,
  n : UInt64,
  f : UInt64,
) -> UInt64 = "fwrite"

///|
/// C 字符串(UTF-8 补 \0;路径经 libc 传参的统一出口)
fn nul(s : String) -> Bytes {
  @utf8.encode(s) + b"\x00"
}

// stdio.h 常数:fseek whence SEEK_END=2(SEEK_SET=0/SEEK_CUR=1 未用)
const SEEK_END : Int = 2

///| 读整个文件,分块 64KB 读到 EOF 后拼接(块大小与规划文口径一致;
///| 大文件无整读内存峰值)。打开失败 raise;fread 返回 0 视为 EOF
pub fn read_bytes(path : String) -> Bytes raise {
  let f = c_fopen(nul(path), b"rb\x00")
  if f == 0 {
    raise Failure("file_io: 打不开 \{path}")
  }
  let chunk_size : Int = 65536 // 64KB
  let buf = Buffer(size_hint=chunk_size)
  let mut eof = false
  while !eof {
    let chunk = Bytes::make(chunk_size, b'\x00')
    let got = c_fread(chunk, 1UL, chunk_size.to_uint64(), f)
      .reinterpret_as_int64()
      .to_int()
    if got <= 0 {
      eof = true
    } else {
      buf.write_bytes(chunk[0:got])
    }
  }
  ignore(c_fclose(f))
  buf.to_bytes()
}

///| 文件字节数(fseek END + ftell;打开失败 raise)
pub fn file_size(path : String) -> Int raise {
  let f = c_fopen(nul(path), b"rb\x00")
  if f == 0 {
    raise Failure("file_io: 打不开 \{path}")
  }
  ignore(c_fseek(f, 0UL, SEEK_END))
  let len = c_ftell(f).reinterpret_as_int64().to_int()
  ignore(c_fclose(f))
  len
}

///| 文件是否存在(fopen 探测,成功即关)
pub fn exists(path : String) -> Bool {
  let f = c_fopen(nul(path), b"rb\x00")
  if f == 0 {
    return false
  }
  ignore(c_fclose(f))
  true
}

///| 写整个文件("wb" 覆盖写;打开失败/写不完整 raise。测试造夹具用)
pub fn write_bytes(path : String, data : Bytes) -> Unit raise {
  let f = c_fopen(nul(path), b"wb\x00")
  if f == 0 {
    raise Failure("file_io: 写不开 \{path}")
  }
  let n = data.length()
  let got = c_fwrite(data, 1UL, n.to_uint64(), f)
    .reinterpret_as_int64()
    .to_int()
  ignore(c_fclose(f))
  if got != n {
    raise Failure("file_io: 写不完整 \{path}(\{got}/\{n})")
  }
}

///| 删除文件(libc remove;失败 raise)
pub fn remove(path : String) -> Unit raise {
  if c_remove(nul(path)) != 0 {
    raise Failure("file_io: 删除失败 \{path}")
  }
}
