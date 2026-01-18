# Nokia N1 "lk2nd x86" 实现计划

**更新时间**: 2026-01-18 16:54  
**状态**: ✅ 基础环境已建立，RNDIS 网络工作！

---

## 目标架构

```
IFWI (ROM)
  ⬇
Bootstub (Second)
  ⬇
Android Kernel 3.10.62-x86_64_moor (当前 TWRP 的内核)
  ⬇
[我们的目标阶段] TWRP/Ramdisk 环境 (充当 Bootloader)
  ⬇ 1. 通过 kexec 加载新内核 ✅ 内核支持已确认
  ⬇ 2. 或者通过 USB 暴露存储让用户刷入新系统
  ⬇ 3. 提供 Telnet/SSH 救援终端 ✅ RNDIS 工作
  ⬇
Mainline Linux / Ubuntu / PostmarketOS
```

---

## 设备信息 (已验证)

| 项目 | 值 |
|------|-----|
| CPU | Intel Atom Z3580 @ 1.33GHz (4 cores, x86_64) |
| 内核 | 3.10.62-x86_64_moor |
| 用户空间 | 32-bit i386 |
| SELinux | Permissive ✅ |

---

## 当前 boot.img 状态

**文件**: `twrp_lk2nd.img` (16MB)  
**位置**: `/home/drie/n1_dev/images/twrp_lk2nd.img`  
**状态**: 已刷入设备 boot 分区

### 包含的组件

| 组件 | 路径 | 说明 |
|------|------|------|
| kexec-tools 2.0.28 | `/sbin/kexec` | 32-bit 静态 (174KB) ✅ |
| busybox with devmem | `/sbin/busybox` | 32-bit 静态 (1.1MB) ✅ |
| devmem | `/sbin/devmem` | → busybox 符号链接 ✅ |
| rndis_setup.sh | `/sbin/rndis_setup.sh` | USB 网络共享脚本 |
| init.rc | `/init.rc` | 添加了 RNDIS property 触发器 ✅ |

---

## 功能验证状态

### ✅ 已验证工作

| 功能 | 测试结果 |
|------|----------|
| **kexec 命令** | `/sbin/kexec --help` 正常输出 |
| **kexec 系统调用** | 内核支持 (30个符号, sysfs 接口存在) |
| **kexec 跳转** | ✅ 成功跳转! (需要 64-bit patched kexec) |
| **devmem** | 可以读取 `0x00000000 -> 0xC0001454` |
| **RNDIS USB 切换** | `setprop sys.usb.config rndis,adb` 工作 |
| **USB 以 RNDIS 枚举** | 主机看到 18D1:D001 |
| **设备网络接口** | rndis0: 192.168.100.1 |
| **Ping 测试** | 100% 成功 ✅ |
| **tcpsvd 控制台** | 端口 2525 可靠连接 shell ✅ |

### ⚠️ 需要进一步调试

| 功能 | 问题 |
|------|------|
| **新内核启动** | 跳转后黑屏，1分钟后看门狗重启 (Panic?) |
| **32-bit kexec** | 在 64-bit 内核上加载失败 (Failed to copy decompressed buf) |
| **Telnet 连接** | 已被 tcpsvd 替代 |

### 🔧 关键技术突破

#### 64-bit Kexec 修复
- 问题: 32-bit kexec 无法正确处理 64-bit 内核的某些内存操作。
- 解决: 编译 x86_64 静态链接版本。
- 问题: Zig/LLVM `-mcmodel=large` 生成了 `R_X86_64_PC64` (Type 24) 重定位，kexec-tools 不支持。
- 解决: 手动 Patch `kexec/arch/x86_64/kexec-elf-rel-x86_64.c` 添加 Type 24 支持。

### ❓ 待测试

| 功能 | 说明 |
|------|------|
| 主线 Linux 内核 | 需要获取/编译适配的内核 |
| UMS (USB 大容量存储) | 暴露 eMMC 分区 |

---

## RNDIS 使用指南

### 启用 RNDIS 网络

```bash
# 1. 通过 ADB 切换 USB 模式
adb shell setprop sys.usb.config rndis,adb

# 2. 等待几秒让 USB 重新枚举

# 3. 在主机上配置网络 (接口名可能不同)
#    查看接口: ip link show | grep -E "usb|rndis|enp"
sudo ip addr add 192.168.100.2/24 dev enp4s0f3u2u2
sudo ip link set enp4s0f3u2u2 up

# 4. 测试连接
ping 192.168.100.1
```

### 恢复到正常 USB 模式

```bash
adb shell setprop sys.usb.config mtp,adb
```

---

## Kexec 问题分析

### 观察到的行为
- 执行 `kexec -l` 后加载内核成功
- 执行 `kexec -e` 后设备关机而非重启

### 可能原因 (需要调试)

1. **看门狗超时** - SCU 看门狗在 kexec 期间未被喂狗
2. **IFWI 安全机制** - 检测到异常跳转
3. **Translation Table 锁定** - `UNSIGNED_OR_COMP OS` 限制
4. **缺少 boot_params** - Intel 平台需要特定参数

### 调试步骤 (待执行)

1. 检查 kexec 是否需要 `--noefi` 参数
2. 尝试 `--real-mode` 选项
3. 分析 dmesg 输出找线索
4. 测试禁用看门狗

---

## 目录结构

```
/home/drie/n1_dev/
├── images/
│   ├── twrp_lk2nd.img     # 当前刷入的 boot.img ✅
│   ├── twrp_baseline.img  # 原始 TWRP 备份
│   └── README.md
├── twrp_dev/
│   ├── kernel             # 原始 3.10 内核
│   ├── second             # Bootstub
│   ├── ramdisk_unpacked/  # 解压的 ramdisk
│   │   ├── init.rc        # 已修改添加 RNDIS 支持
│   │   ├── sbin/
│   │   │   ├── kexec      # 32-bit 静态 kexec
│   │   │   ├── busybox    # 带 devmem
│   │   │   ├── devmem     # -> busybox
│   │   │   └── rndis_setup.sh
│   │   └── ...
│   ├── twrp_lk2nd.img     # 最新编译的 boot.img
│   ├── LK2ND_IMPLEMENTATION.md  # 本文件
│   └── DEVELOPMENT_GUIDE.md
└── ifwi_analysis/
    ├── report.md          # IFWI 分析报告
    └── unlock_warning_mechanism.md
```

---

## 下一步计划

### 优先级 1: 调试 Telnet
- [ ] 检查 busybox telnetd 配置
- [ ] 测试不同的 telnetd 参数
- [ ] 验证 shell 路径问题

### 优先级 2: 调试 Kexec
- [ ] 尝试 `kexec -l --noefi --command-line="..."` 
- [ ] 检查内核 KASLR 设置
- [ ] 分析看门狗影响
- [ ] 测试最小化内核参数

### 优先级 3: 获取主线内核
- [ ] 从 postmarketOS 获取 Intel Atom 内核
- [ ] 或自己编译 mainline kernel

---

## 编译命令参考

### 重新打包 boot.img

```bash
cd /home/drie/n1_dev/twrp_dev

# 1. 打包 ramdisk
cd ramdisk_unpacked && find . | cpio -o -H newc 2>/dev/null | gzip > ../ramdisk_new.gz && cd ..

# 2. 创建 boot.img
mkbootimg \
    --kernel kernel \
    --ramdisk ramdisk_new.gz \
    --second second \
    --base 0x10000000 \
    --kernel_offset 0x00008000 \
    --ramdisk_offset 0x01000000 \
    --second_offset 0x00f00000 \
    --cmdline "init=/init pci=noearly loglevel=0 vmalloc=256M androidboot.hardware=mofd_v1 watchdog.watchdog_thresh=60 androidboot.spid=xxxx:xxxx:xxxx:xxxx:xxxx:xxxx androidboot.serialno=01234567890123456789 gpt bootboost=1" \
    --pagesize 2048 \
    -o twrp_lk2nd.img

# 3. 刷入
adb reboot bootloader
fastboot flash boot twrp_lk2nd.img
fastboot reboot
```

### 编译 kexec-tools

```bash
cd /home/drie/n1_dev/twrp_dev

# 下载源码
curl -LO https://mirrors.edge.kernel.org/pub/linux/utils/kernel/kexec/kexec-tools-2.0.28.tar.xz
tar xf kexec-tools-2.0.28.tar.xz
cd kexec-tools-2.0.28

# 添加缺失的头文件
sed -i '33 a #include <libgen.h>' kexec/arch/i386/x86-linux-setup.c
sed -i 's/-Wl,-Map=$(PURGATORY_MAP)//' purgatory/Makefile

# 编译
CC="zig cc -target x86-linux-musl -fuse-ld=lld" \
CFLAGS="-static -Os -Wno-shift-count-overflow" \
LDFLAGS="-static" \
./configure --host=i686-linux-musl --without-xen --without-lzma --without-zlib

make -j4

# 结果
file build/sbin/kexec  # 应该是 ELF 32-bit LSB executable, Intel i386
```

---

## 更新日志

### 2026-01-18

- ✅ 验证 kexec 系统调用支持 (30 符号, sysfs 接口)
- ✅ 编译 32-bit 静态 kexec-tools 2.0.28 (174KB) - **失败**: 无法加载 64 位内核
- ✅ 编译 64-bit 静态 kexec-tools - **失败**: 遇到未支持的重定位 R_X86_64_24
- ✅ **Patch & 编译 64-bit kexec (patched)** - **成功**: 完美加载并执行跳转！🚀
- ✅ 验证 devmem 工作正常
- ✅ 打包新的 twrp_lk2nd.img 包含 kexec
- ✅ 刷入并测试 kexec --help 正常
- ✅ 添加 RNDIS property 触发器到 init.rc
- ✅ RNDIS USB 网络配置成功 (Ping 100% 成功)
- ✅ 实现基于 `tcpsvd` 的可靠 shell 访问 (端口 2525)
- ⚠️ kexec 跳转后设备黑屏并在 1 分钟后重启 (Watchdog timeout)
