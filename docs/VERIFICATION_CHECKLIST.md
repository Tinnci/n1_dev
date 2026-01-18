# Hardware Parameters Verification Checklist

这份文档用于追踪硬件参数在代码中的一致性和验证进度。

## 参数引用完整性检查 (Parameter Reference Completeness)

### Boot & Memory (Section 1)
- [x] KERNEL_LOAD_ADDR (0x01100000) → `src/boot_defs.zig`
- [x] STACK_BASE (0x01100000) → `src/boot_defs.zig`
- [x] RAM_BASE (0x00000000) → `src/boot_defs.zig`
- [x] LinuxBootParams struct → `src/boot_defs.zig`
- [x] Machine type (4212) → `src/boot_defs.zig`

### Display (Section 2)
- [x] GPU BAR2 (0x80000000) → `hw/pci_ids.zig`
- [x] BAR Size (512 MB) → `hw/pci_ids.zig`
- [x] Resolution (2048x1536) → `hw/display.zig`
- [x] Pixel Format (BGRA8888) → `hw/display.zig`
- [x] wbinvd() cache flush → `hw/mmio.zig`

### USB Controller (Section 3.1)
- [x] USB PCI ID (8086:119E) → `hw/pci_ids.zig`
- [x] USB BAR0 (0xF9100000) → `hw/pci_ids.zig`
- [x] DWC3 version (2.50a) → `hw/usb/regs.zig`

### USB Registers (Section 3.2)
- [x] GCTL offset (0xC110) → `hw/usb/regs.zig`
- [x] GCTL value (0x27102000) → `hw/usb/regs.zig`
- [x] GUSB2PHYCFG offset (0xC200) → `hw/usb/regs.zig`
- [x] GUSB2PHYCFG magic (0x00002600) → `hw/usb/regs.zig`
- [x] GUSB3PIPECTL offset (0xC2C0) → `hw/usb/regs.zig`
- [x] GUSB3PIPECTL value (0x02000002) → `hw/usb/regs.zig`
- [x] GSBUSCFG0/1 → `hw/usb/regs.zig`

### Platform (Section 4)
- [x] Watchdog timeout (~60s) → `hw/watchdog.zig`
- [x] TSC frequency (~2.33 GHz) → `hw/timer.zig`
- [x] Watchdog kick interval (100ms) → `src/main.zig`

## 硬件验证进度 (Hardware Verification Progress)

| 组件 | 状态 | 验证方法 | 备注 |
|------|------|---------|------|
| Boot parameters | ✅ Verified | Droidboot analysis | Machine type 4212 confirmed |
| Display BAR2 | ⚠️ Assumed | usb_dump | 0x80000000 from GPU inspection |
| USB controller | ✅ Verified | usb_dump + lspci | PCI 00:11.0 confirmed |
| DWC3 registers | ✅ Verified | Golden values | Values from usb_dump tool |
| Watchdog | ⚠️ Assumed | Hardware spec | ~60s timeout typical for Intel |
| TSC frequency | ⚠️ Estimated | CPU datasheet | 2.33 GHz for Z3580 nominal |

## 编译时验证 (Compile-time Verification)

所有参数引用需要通过以下检查：

```bash
# 1. 编译检查 (Compile Check)
zig build 2>&1 | grep -E "error|mismatch"

# 2. 符号检查 (Symbol Check)
nm zig-cache/bin/n1_bootloader | grep -E "KERNEL_LOAD|STACK_BASE|GPU_BAR2"

# 3. 二进制检查 (Binary Check)
objdump -x zig-cache/bin/n1_bootloader | grep -E "0x01100000|0x80000000|0xf9100000"
```

## 运行时验证 (Runtime Verification)

| 项目 | 检查方法 | 预期结果 |
|------|---------|---------|
| 屏幕初始化 | 观察输出 | 绿色矩形出现 (BGRA: 0x00FF00FF) |
| 看门狗喂狗 | 系统不重启 | > 5 minutes uptime |
| USB 枚举 | `lsusb` | `Bus 001 Device XXX: ID 8086:119e` |
| 内存基址 | readelf | `.text @ 0x01000000` |

## 未来更新项 (Future Updates)

- [ ] GPIO 寄存器地址（按键、指示灯）
- [ ] PMIC I2C 从地址
- [ ] Audio codec 地址
- [ ] Camera 传感器地址
- [ ] 触屏 I2C 地址

## 验证签核 (Sign-off)

**参数文档版本**: HARDWARE_SPECS.md v0.1  
**代码对应**: n1_bootloader commit (TBD)  
**验证日期**: 2026-01-17  
**验证人**: System Engineer  

---

**使用规则**:
1. 修改任何硬件参数前，**必须**先更新 `docs/HARDWARE_SPECS.md`
2. 所有参数修改都要在代码中添加注释指向源文档的"Section X.Y"
3. 运行编译前，检查这份清单是否全部 ✅
