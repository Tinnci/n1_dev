# Nokia N1 Boot 开发项目

## 项目概述

Nokia N1 (Intel Moorefield Z3580) 平板的自定义启动镜像开发项目。

## 目录结构

```
/home/drie/n1_dev/
├── README.md                 # 本文件
├── docs/                     # 技术文档
├── droidboot_analysis/       # Droidboot 分析报告
├── ifwi_analysis/            # IFWI 固件分析报告
└── images/                   # Boot 镜像
    ├── original/             # 原始镜像备份
    │   ├── droidboot.img     # 原厂 droidboot
    │   ├── stock_boot_*.img  # 原厂 boot 镜像
    │   └── ifwi_boot1.bin    # IFWI 固件备份
    └── twrp_baseline.img     # TWRP 基线 (正常工作)
```

## 关键发现

### 1. Droidboot vs TWRP

| 特性 | Droidboot | TWRP |
|------|-----------|------|
| 用途 | 刷机模式 | 恢复模式 |
| 行为 | 完成后自动重启 | 持续运行 |
| init 架构 | 64-bit x86_64 | 32-bit i386 |
| 适合基线 | ❌ | ✅ |

### 2. IFWI 固件 (E123.2001)

- 平台: Intel Moorefield (ANN/TNG)
- 包含 Chaabi 安全处理器、SCU、PSH 等组件
- 详见 `ifwi_analysis/report.md`

### 3. 解锁机制

- AVB (Android Verified Boot) 实现
- 设备状态存储在 RPMB
- 详见 `ifwi_analysis/unlock_warning_mechanism.md`

## 下一步

基于 `twrp_baseline.img` 进行自定义修改。

## 原始镜像来源

- `/home/drie/rec_c/nokia_n1/` 中的固件文件
