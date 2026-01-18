# Nokia N1 TWRP lk2nd Boot Images

## twrp_lk2nd.img (推荐)

**创建日期**: 2026-01-18  
**大小**: 16MB  
**基于**: TWRP 2.8.7 for Nokia N1

### 新增功能

1. **kexec-tools 2.0.28** - 静态编译的 32-bit kexec 工具
   - 位置: `/sbin/kexec`
   - 大小: 174KB
   - 支持启动主线 Linux 内核 (bzImage, ELF, multiboot)

2. **busybox with devmem** - 包含 devmem 的 busybox
   - 位置: `/sbin/busybox`
   - `/sbin/devmem` -> busybox 符号链接
   - 支持直接读写硬件寄存器

3. **rndis_setup.sh** - USB 网络共享脚本
   - 位置: `/sbin/rndis_setup.sh`
   - 提供 RNDIS + Telnet 控制台功能

### 使用方法

```bash
# 刷入 boot 分区
fastboot flash boot twrp_lk2nd.img

# 或临时启动 (推荐先测试)
fastboot boot twrp_lk2nd.img
```

### 验证功能

启动后通过 ADB 验证：

```bash
adb shell /sbin/kexec --help     # 验证 kexec
adb shell /sbin/devmem 0 32      # 验证 devmem
adb shell /sbin/busybox --list   # 列出 busybox 功能
```

### Kexec 使用示例

```bash
# 加载新内核
adb shell /sbin/kexec -l /path/to/bzImage \
    --initrd=/path/to/initrd.img \
    --append="root=/dev/mmcblk0p11 console=tty0"

# 执行 kexec (重启到新内核)
adb shell /sbin/kexec -e
```

---

## twrp_baseline.img

原始 TWRP 备份，未做任何修改。

---

## 目录: original/

原始 boot.img 和其他备份文件。
