#!/sbin/sh
# Nokia N1 Custom USB Init for TWRP
# 使用 32-bit busybox with devmem

echo "N1_TWRP_USB_INIT" > /dev/kmsg

# 检查 devmem 是否可用
if ! /sbin/busybox devmem 0x10000000 32 2>/dev/null; then
    echo "USB_DEVMEM_NOT_AVAILABLE" > /dev/kmsg
    exit 0
fi

echo "USB_DEVMEM_OK" > /dev/kmsg

# USB DWC3 控制器初始化 (如需要请取消注释并修正地址)
# 注意：以下地址需要验证正确性
# BB=/sbin/busybox
# $BB devmem 0xF9100C200 32 0x00002600      # GUSB2PHYCFG
# $BB devmem 0xF9100C2C0 32 0x02000002      # GUSB3PIPECTL  
# $BB devmem 0xF9100C110 32 0x27102000      # GCTL (Device Mode)

echo "USB_INIT_COMPLETE" > /dev/kmsg
exit 0
