# Nokia N1 Boot Image Packaging Guide

## 概述 (Overview)

Nokia N1 使用 Droidboot 作为一级引导程序。它期望接收一个标准的 **Android Boot Image (boot.img)** 格式的文件。

即使你的内核是"裸机"程序（Zig Unikernel），Droidboot 也会检查：
1. ✅ Boot image magic (`ANDROID!`)
2. ✅ 内存加载地址
3. ✅ 命令行参数（特别是 `androidboot.hardware=mofd_v1`）

**package.sh** 脚本自动处理所有打包工作。

---

## 快速开始 (Quick Start)

### 1️⃣ 编译内核

```bash
cd /home/drie/n1_dev/src/n1_bootloader
zig build

# 输出文件:
# zig-cache/bin/n1_bootloader
# zig-cache/bin/n1_bootloader.bin (裸二进制)
```

### 2️⃣ 打包成 boot.img

```bash
cd /home/drie/n1_dev
./package.sh

# 输出:
# images/new_boot.img
```

### 3️⃣ 测试或刷入

```bash
# 临时测试 (重启后消失)
fastboot boot images/new_boot.img

# 永久刷入
fastboot flash boot images/new_boot.img
fastboot reboot
```

---

## 工作原理 (How It Works)

### Boot Image 布局

```
┌─────────────────────────────────────┐
│  Boot Header (2048 bytes, page 0)   │  <- Magic "ANDROID!"
│  - Kernel size, address             │     Kernel offset, etc.
│  - Ramdisk size, address            │
│  - Command line                     │
└─────────────────────────────────────┘
│  Kernel (padded to page boundary)   │  <- Your Zig binary
├─────────────────────────────────────┤
│  Ramdisk (padded to page boundary)  │  <- Empty (Nokia N1 不需要)
├─────────────────────────────────────┤
│  Second bootloader (optional)       │  <- Not used for N1
└─────────────────────────────────────┘
```

### package.sh 的工作流程

```
1. 验证 Zig 编译输出
   ↓
2. 创建空 ramdisk（gzip 格式）
   ↓
3. 调用 bin/mkbootimg.py
   ↓
4. 填入地址和参数
   ↓
5. 生成 images/new_boot.img
   ↓
6. 显示验证信息 (Magic, Size 等)
```

---

## 关键参数解释 (Critical Parameters)

### 📍 内存地址计算

从 **HARDWARE_SPECS.md** Section 1:

```
BASE_ADDR        = 0x01000000  (基准地址，由 Droidboot 设置)
KERNEL_OFFSET    = 0x00100000  (偏移，来自 boot_defs.zig)
─────────────────────────────
KERNEL_LOAD_ADDR = 0x01100000  (最终加载地址)
```

**⚠️ 关键验证**: 这个 0x01100000 必须与以下地方一致：

| 地点 | 值 | 文件 | 行 |
|------|-----|------|-----|
| 启动参数常量 | `KERNEL_LOAD_ADDR = 0x01100000` | `src/boot_defs.zig` | Line 4 |
| 链接脚本 | `. = 0x01100000;` | `src/n1_bootloader/linker.ld` | Line 4 |
| 打包脚本计算 | `0x01000000 + 0x00100000` | `package.sh` | Line 31-32 |

**如果三者不一致，内核会跳到虚空里去！**

### 📝 命令行参数

```
androidboot.hardware=mofd_v1   ← 必须！告诉 Droidboot 初始化 Moorefield
watchdog.watchdog_thresh=60    ← 看门狗超时 60 秒
console=tty0                    ← 输出到屏幕
vmalloc=256M                    ← 虚拟内存大小
```

**⚠️ 必须保留 `androidboot.hardware=mofd_v1`**，否则某些硬件初始化会被跳过。

### 🔧 Page Size

Nokia N1 使用标准的 **2048 字节页面大小**（Android 的常见配置）。

```
Page 0: Boot Header (offset 0x0000)
Page 1+: Kernel binary (offset 0x0800)
Page N: Ramdisk (offset 0x0800 + kernel_padded_size)
```

---

## 脚本配置 (Script Configuration)

编辑 `package.sh` 的配置部分（第 18-33 行）：

```bash
# 1. Kernel binary location
KERNEL_BIN="src/n1_bootloader/zig-cache/bin/n1_bootloader.bin"
# 如果用 LK，改为:
# KERNEL_BIN="src/lk/build-nokia-n1/lk.bin"

# 2. Output location
OUTPUT_IMG="images/new_boot.img"

# 3. 地址参数（通常不需要改）
BASE_ADDR="0x01000000"
KERNEL_OFFSET="0x00100000"
RAMDISK_OFFSET="0x02000000"
TAGS_OFFSET="0x00000100"

# 4. 命令行（可根据需要调整）
CMDLINE="init=/init androidboot.hardware=mofd_v1 ..."
```

---

## 常见问题 (FAQ)

### Q1: "为什么需要空 ramdisk？"

**A**: Droidboot 的 boot.img 解析器要求 ramdisk 字段存在且有效的数据。即使你的内核（Unikernel）不需要加载文件系统，我们也给它一个最小的空 gzip 文件来骗过检查。

### Q2: "编译后得到的是 .elf 还是 .bin？"

**A**: Zig 默认生成 ELF 可执行文件。但 mkbootimg 需要裸二进制。脚本期望：
- 输入: `zig-cache/bin/n1_bootloader.bin` (裸二进制)
- 如果没有 .bin，build.zig 需要配置 objcopy 生成

修改 `build.zig` 以自动生成 .bin：
```zig
const objcopy = b.addObjCopy(exe.getEmittedBin(), .{
    .format = .binary,
});
const binary = objcopy.getOutput();
b.getInstallStep().dependOn(&b.addInstallFile(binary, "n1_bootloader.bin").step);
```

### Q3: "如何调试地址不匹配问题？"

**A**: 使用 `readelf` 检查编译输出：

```bash
# 查看 ELF 文件的加载地址
readelf -l zig-cache/bin/n1_bootloader | grep LOAD

# 应该显示:
# Type     Offset   VirtAddr   PhysAddr   FileSiz MemSiz Flg Align
# LOAD     0x001000 0x01100000 0x01100000 ...
```

### Q4: "刷入后黑屏怎么办？"

**A**: 按优先级检查：

1. **验证加载地址** (最常见)
   ```bash
   # 确认 0x01100000 在三个地方都一致
   grep "KERNEL_LOAD" src/boot_defs.zig
   grep "^\\s*\\.\\s*=" src/n1_bootloader/linker.ld
   grep "BASE_ADDR\|KERNEL_OFFSET" package.sh
   ```

2. **检查 Droidboot 是否工作**
   ```bash
   # 用原厂 boot.img 测试
   fastboot boot images/original/stock_boot_cnb19.img
   ```

3. **验证 GPU 初始化** (如果代码在 display.init())
   ```bash
   # 检查 BAR2 地址
   grep "GPU_BAR2_BASE" hw/pci_ids.zig
   # 应该是 0x80000000 (或根据 intel_dump_tool 的结果调整)
   ```

4. **检查看门狗** (无限重启)
   ```bash
   # 确认喂狗间隔
   grep "watchdog.kick()" src/main.zig
   # 应该每 100ms 执行一次
   ```

### Q5: "生成的 boot.img 大小是多少？"

**A**: 

```
Boot Header        : 2 KB (固定)
Kernel             : ~100-500 KB (Zig Unikernel 通常很小)
Ramdisk (empty)    : ~100 B (最小)
─────────────────────
Total              : ~2-5 MB (典型)
```

比 Android 系统 boot.img (~20-50 MB) 小得多。

---

## 高级用法 (Advanced)

### 生成多个变体

创建 `package_variants.sh`:

```bash
#!/bin/bash

# 调试版本（带 log）
CMDLINE="loglevel=7 ..." ./package.sh
mv images/new_boot.img images/boot_debug.img

# 发布版本（无 log）
CMDLINE="loglevel=0 ..." ./package.sh
mv images/new_boot.img images/boot_release.img
```

### 检查生成的镜像

```bash
# 查看完整的 boot header
xxd -l 512 images/new_boot.img

# 验证 Kernel 区域的内容
xxd -s 2048 -l 256 images/new_boot.img  # 应该看到内核二进制内容
```

### 与 magiskboot 集成

如果你想用 Magisk，可以用 magiskboot 打包：

```bash
magiskboot unpack images/original/stock_boot_cnb19.img
cp zig-cache/bin/n1_bootloader.bin kernel
magiskboot repack boot.img new_boot_magisk.img
fastboot flash boot new_boot_magisk.img
```

---

## 工作流程总结 (Workflow Summary)

```
修改代码 (src/main.zig 等)
       ↓
zig build
       ↓
./package.sh
       ↓
fastboot boot images/new_boot.img (测试)
或
fastboot flash boot images/new_boot.img (生产)
       ↓
观察屏幕 / 日志
       ↓
如果问题:
  ├─ 地址不匹配 → 更新 boot_defs.zig + linker.ld
  ├─ 黑屏 → 检查 BAR2 地址 (hw/pci_ids.zig)
  ├─ 无限重启 → 检查看门狗 (hw/watchdog.zig)
  └─ USB 不通 → 检查 DWC3 初始化 (hw/usb/regs.zig)
       ↓
重新编译、打包、测试
```

---

## 参考 (References)

- **Boot Image Format**: Android Open Source Project (AOSP)
- **Moorefield**: Intel Atom Z3580 datasheet
- **Droidboot**: Nokia N1 firmware analysis
- **Hardware Parameters**: `docs/HARDWARE_SPECS.md` Section 1 & 3

---

**最后更新**: 2026-01-17  
**维护者**: System Engineer
