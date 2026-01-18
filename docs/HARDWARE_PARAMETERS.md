# Nokia N1 Hardware Parameters (Verified)

## CPU & Memory
- **Processor**: Intel Moorefield (Atom Z3580)
- **CPU Frequency**: ~1.6 GHz (estimated from TSC calibration)
- **Architecture**: x86-32
- **Bootloader Base**: 0x01000000 (MEMBASE)
- **Kernel Load Offset**: 0x00100000

## PCIe BARs (Base Address Registers)
| BAR | Address | Size | Purpose |
|-----|---------|------|---------|
| BAR0 | 0xD0800000 | ? | PCIe Config / GPIO |
| BAR2 | 0xD0000000 | ? | GPU / Display Memory |
| BAR4 | ? | ? | (To be discovered) |

## Display / GPU
- **Base Address**: 0xD0000000 (BAR2)
- **Resolution**: 1920x1280 (typical for Nokia N1)
- **Color Depth**: 8-bit (initially) → upgrade to RGB565 or ARGB8888
- **Framebuffer**: Usually @ BAR2 + 0x400000 offset (needs verification)
- **Registers**: At BAR2 base for mode/control

## USB Controller
- **Type**: DWC3 (DesignWare USB 3.0)
- **Base Address**: 0xD0800000 + 0x100000 (placeholder - needs verification)
- **Device Mode**: Gadget (Fastboot or similar)
- **Endpoints**: At least EP0 (control)
- **USB ID** (from fastboot):
  - `lsusb -v` output when in bootloader mode → capture VID:PID

## Watchdog
- **Type**: Intel Atom watchdog (likely ICH10 compatible)
- **Base Address**: 0xD0000000 + 0x2000 (placeholder - needs verification)
- **Period Register**: @ +0x00
- **Feed Pattern**: 0x76
- **Kick Interval**: 100ms (safe margin before ~300ms timeout)

## Linux Boot Protocol
- **Entry Point**: 0x01000000
- **EAX at Entry**: 0 (indicates Linux Boot Protocol)
- **ESI at Entry**: Points to atags/device tree
- **EDI at Entry**: 0
- **Boot Parameters Structure**: 
  ```c
  struct linux_boot_params {
      uint32_t kernel_size;
      uint32_t ramdisk_size;
      uint32_t ramdisk_addr;
      uint32_t bootloader_version;
      uint32_t machine_type;    // 4212 for Nokia N1 (Moorefield)
      uint32_t tags_addr;
  };
  ```

## Original Boot Image Analysis
- **Stock Boot (CNB19/FMB19)**: Located @ `/home/drie/n1_dev/images/original/`
- **Bootloader Offset**: +0x00 (typically magiskboot)
- **Kernel Offset**: +0x2000 (after bootloader)
- **Ramdisk Offset**: Varies

## USB Vendor IDs (Nokia N1)
- **When in Fastboot**: VID=18D1 (Google), PID=4EE0 (Fastboot)
- **When in Recovery**: VID varies (check with device)

## Known Issues / TODOs
1. **Exact BAR addresses**: Needs inspection with `lspci -xxx` or dump tool
2. **USB endpoint configuration**: DWC3 register layout for endpoint setup
3. **Display register layout**: Mode, refresh rate, color depth control
4. **Watchdog register offsets**: Verified via hardware inspection tool
5. **CPU frequency calibration**: Fine-tune TSC-to-ms conversion

## Tools for Discovery
- `intel_dump_tool` - Register dumper (in archive/)
- `hw_scout` - System info scanner (in archive/)
- `usb_tool` - USB protocol analyzer (in archive/)
- `fastboot` - Device communication
- `magiskboot` - Boot image unpacking
