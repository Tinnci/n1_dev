# Nokia N1 (Moorefield) 硬件参数参考手册

**版本**: 0.1 (Pre-Alpha)  
**状态**: 验证通过 (Verified via Bare-metal PoC)  
**架构**: x86 (IA-32) Silvermont / Intel Atom Z3580

---

## 1. 引导与内存布局 (Boot & Memory)

这是让内核跑起来而不崩溃的基础物理地址。

| 参数项 | 值 (Hex) | 来源/备注 |
|--------|---------|---------|
| Boot Protocol | Linux x86 Boot Proto | EAX=0, ESI=ptr_to_boot_params |
| CPU Mode | Protected Mode (32-bit) | 关中断 (CLI), GDT 由 Droidboot 提供 (建议重载) |
| Kernel Load Addr | 0x01100000 | 经验证的物理加载基址 (匹配 Droidboot 行为) |
| Stack Base | 0x01100000 (向下增长) | 建议在入口处立即重置 ESP，避开 Droidboot 栈 |
| RAM Base | 0x00000000 | 物理内存起始 |
| Cmdline Addr | In boot_params | 包含 `androidboot.hardware=mofd_v1` 等关键参数 |

### 代码实现提示 (src/boot_defs.zig)

```zig
pub const KERNEL_LOAD_ADDR = 0x01100000;
pub const STACK_BASE = 0x01100000;
pub const RAM_BASE = 0x00000000;
pub const BOOT_PROTOCOL = "linux-x86";
```

---

## 2. 显示子系统 (Graphics / Display)

用于调试输出和 UI 绘制。

| 参数项 | 值 | 备注 |
|--------|-----|------|
| GPU Device | PowerVR Rogue G6430 | PCI 00:02.0 (Vendor: 8086, Device: 1480) |
| Framebuffer BAR | BAR2 | 显存物理基址 (通常为 0x80000000) |
| BAR Size | 512 MB | 0x80000000 - 0x9FFFFFFF |
| Resolution | 2048 x 1536 | 原生分辨率 (需确认 boot_params 中的 stride) |
| Pixel Format | BGRA8888 | 32-bit (Standard Android Format) |
| Cache Policy | Write-Back | 必须使用 `wbinvd` 指令刷新缓存，否则黑屏 |
| Backlight | On | Droidboot 移交时背光默认开启 |

### 代码实现提示 (hw/display.zig)

```zig
const FB_BASE = 0x80000000;
const WIDTH = 2048;
const HEIGHT = 1536;
const PIXEL_SIZE = 4;  // BGRA8888

// 每次绘图后必须调用:
asm volatile("wbinvd" ::: "memory");
```

---

## 3. USB 子系统 (Connectivity)

用于 Fastboot 通信。这是通过 TWRP usb_dump 工具提取的"黄金配置"。

### 3.1 控制器信息

| 参数项 | 值 | 备注 |
|--------|-----|------|
| Controller | Intel/Synopsys DWC3 | DesignWare USB 3.0 Dual Role Controller |
| PCI Address | 00:11.0 | Bus 0, Slot 17, Func 0 |
| PCI ID | 8086:119E | Intel Moorefield USB xHCI |
| MMIO Base | 0xF9100000 | BAR0 (通过 usb_dump 确认) |
| IP Core ID | 0x5533250A | 寄存器 GSNPSID (ver 2.50a) |

### 3.2 关键寄存器快照 (Golden Values)

必须在初始化时写入这些值以复活 PHY。

| 寄存器偏移 | 寄存器名 | 抓取值 (Hex) | 含义 |
|----------|---------|------------|------|
| 0xC110 | GCTL | 0x27102000 | PRTCAPDIR=2 (Device Mode 强制设备模式) |
| 0xC200 | GUSB2PHYCFG | 0x00002600 | PHY 魔术值 (如果不写这个，USB 不通) |
| 0xC2C0 | GUSB3PIPECTL | 0x02000002 | PIPE 控制，可能涉及 USB3 PHY 挂起 |
| 0xC100 | GSBUSCFG0 | 0x00000006 | 总线配置 |
| 0xC104 | GSBUSCFG1 | 0x00000F00 | 总线突发传输配置 |

### 代码实现提示 (hw/usb/regs.zig)

```zig
pub const GCTL = 0xC110;
pub const GUSB2PHYCFG = 0xC200;
pub const GUSB3PIPECTL = 0xC2C0;
pub const GSBUSCFG0 = 0xC100;
pub const GSBUSCFG1 = 0xC104;

pub const GCTL_DEVICE_MODE = 0x27102000;
pub const GUSB2PHY_MAGIC = 0x00002600;
pub const GUSB3PIPE_DEFAULT = 0x02000002;

// 初始化序列
pub fn initDWC3(base_addr: usize) void {
    mmio.write32(base_addr + GUSB2PHYCFG, GUSB2PHY_MAGIC);
    mmio.write32(base_addr + GCTL, GCTL_DEVICE_MODE);
    // 之后进行 Soft Reset (DCTL.CSftRst)
}
```

---

## 4. 平台与杂项 (Platform Misc)

| 参数项 | 值 | 备注 |
|--------|-----|------|
| Watchdog | Intel TCO / SCU | 默认开启。不喂狗会在 ~60s 后重启。 |
| Timer | TSC (Time Stamp Counter) | 可用 `rdtsc` 指令读取，频率约 2.33 GHz (Z3580) |
| UART | None / HSU | 外部无引出，不要尝试往串口写 log (会卡死) |
| PCI Config | CF8 / CFC | 标准 x86 PCI 访问端口 |

---

## 5. 开发路线图与数据映射

在新的 Zig Unikernel 结构中，这些参数应映射到以下文件：

```
src/n1_bootloader/
├── src/boot_defs.zig           ← Section 1 的内存地址常量
├── hw/pci_ids.zig              ← Section 2, 3 的 PCI ID
├── hw/display.zig              ← Section 2 的显示参数
├── hw/usb/
│   └── regs.zig                ← Section 3.2 的寄存器偏移和魔术值
└── hw/timer.zig                ← Section 4 的计时器
```

### 引用规则

- **所有硬件地址必须从 boot_defs.zig 导入**，不允许硬编码
- **所有寄存器偏移必须从对应的 regs.zig 导入**
- **所有 PCI ID 必须从 pci_ids.zig 导入**
- **每次硬件修改都必须先更新本文档，再修改代码**

---

## 6. 已知问题与待验证项

| 项目 | 状态 | 优先级 | 备注 |
|------|------|--------|------|
| BAR2 基址确认 | ⚠️ 部分验证 | 高 | 需要 intel_dump_tool 再次确认 |
| DWC3 PHY 初始化序列 | ⚠️ 黄金值已获取 | 高 | 需要端点配置完整测试 |
| 显存 stride 计算 | ⚠️ 待测试 | 中 | 影响多分辨率支持 |
| GPIO / 按键地址 | ❌ 未知 | 低 | 可能存在于 PCIe 配置空间 |
| PMIC 寄存器 | ❌ 未知 | 低 | 电源管理相关 |

---

## 7. 参考工具与资源

- **usb_dump**: USB 设备/端点扫描（在 `/home/drie/n1_dev/archive/` 中）
- **intel_dump_tool**: 寄存器快照工具
- **magiskboot**: 引导镜像解包
- **fastboot**: 设备通信
- **lsusb/lspci**: Linux 工具确认硬件配置

---

**此文档应随新的硬件发现持续更新。最后更新**: 2026-01-17
