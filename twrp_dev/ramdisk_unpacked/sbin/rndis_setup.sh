#!/sbin/sh
# Nokia N1 RNDIS/Network Setup Script v2
# 功能: 在 TWRP 环境中启用 USB 网络共享 + Telnet 控制台
#
# 使用方法:
#   adb push rndis_setup.sh /sbin/
#   adb shell chmod 755 /sbin/rndis_setup.sh
#   adb shell /sbin/rndis_setup.sh start
#
# 主机端配置 (Linux):
#   sudo ip link set usb0 up  # 或 enp0s20f0u* 等
#   sudo ip addr add 192.168.100.2/24 dev usb0
#   telnet 192.168.100.1

# 设备 IP 配置
DEVICE_IP="192.168.100.1"
NETMASK="255.255.255.0"
TELNET_PORT=23

# USB Gadget 路径
USB_GADGET="/sys/class/android_usb/android0"
RNDIS_F="$USB_GADGET/f_rndis"

# 生成随机 MAC 地址 (保留 02:00:00 前缀表示本地管理地址)
generate_mac() {
    # 使用基于时间和 /dev/urandom 的简单随机生成
    if [ -r /dev/urandom ]; then
        HEX=$(od -An -N3 -tx1 /dev/urandom | tr -d ' ')
        echo "02:00:00:${HEX:0:2}:${HEX:2:2}:${HEX:4:2}"
    else
        # 备用: 使用固定但有效的 MAC
        echo "02:00:00:12:34:56"
    fi
}

log() {
    echo "[RNDIS] $1"
    echo "N1_RNDIS: $1" > /dev/kmsg 2>/dev/null
}

start_rndis() {
    log "Starting RNDIS mode..."
    
    # 0. 检查 MAC 地址，必要时设置
    CURRENT_MAC=$(cat $RNDIS_F/ethaddr 2>/dev/null)
    if [ "$CURRENT_MAC" = "00:00:00:00:00:00" ] || [ -z "$CURRENT_MAC" ]; then
        NEW_MAC=$(generate_mac)
        log "Setting RNDIS MAC address: $NEW_MAC"
        echo "$NEW_MAC" > $RNDIS_F/ethaddr
    else
        log "Using existing MAC: $CURRENT_MAC"
    fi
    
    # 1. 禁用当前 USB 配置
    log "Disabling USB gadget..."
    echo 0 > $USB_GADGET/enable
    sleep 1
    
    # 2. 配置 RNDIS + ADB (保留 ADB 以便调试)
    log "Configuring RNDIS + ADB..."
    echo "18D1" > $USB_GADGET/idVendor   # Google
    echo "D001" > $USB_GADGET/idProduct  # RNDIS + ADB
    echo "rndis,adb" > $USB_GADGET/functions
    
    # 3. 等待一下让配置生效
    sleep 1
    
    # 4. 启用 USB Gadget
    log "Enabling USB gadget..."
    echo 1 > $USB_GADGET/enable
    
    log "USB Gadget enabled with rndis,adb"
    log "Waiting for USB enumeration (5s)..."
    
    # 5. 等待 USB 枚举完成
    sleep 5
    
    # 6. 查找并配置网络接口
    # 可能的接口名: usb0, rndis0, eth0
    IFACE=""
    for iface in usb0 rndis0 eth0; do
        if [ -d /sys/class/net/$iface ]; then
            IFACE=$iface
            log "Found interface: $IFACE"
            break
        fi
    done
    
    if [ -z "$IFACE" ]; then
        log "ERROR: No USB network interface found!"
        log "Available interfaces:"
        ls /sys/class/net/ 2>/dev/null
        log "Checking dmesg for RNDIS..."
        dmesg | tail -20 | grep -i rndis
        return 1
    fi
    
    log "Configuring $IFACE with IP $DEVICE_IP"
    busybox ifconfig $IFACE $DEVICE_IP netmask $NETMASK up
    
    if [ $? -ne 0 ]; then
        log "ERROR: Failed to configure interface"
        return 1
    fi
    
    # 7. 显示接口状态
    log "Interface status:"
    busybox ifconfig $IFACE
    
    # 8. 启动 Telnet 守护进程
    log "Starting telnetd on port $TELNET_PORT..."
    
    # 杀死已存在的 telnetd
    killall telnetd 2>/dev/null
    
    # 启动新的 telnetd (-l 指定登录 shell)
    busybox telnetd -l /sbin/sh -p $TELNET_PORT -b $DEVICE_IP
    
    if [ $? -eq 0 ]; then
        log "SUCCESS! Network console ready."
        log ""
        log "==================================="
        log " RNDIS Setup Complete!"
        log "==================================="
        log " Device IP: $DEVICE_IP"
        log " Telnet: telnet $DEVICE_IP $TELNET_PORT"
        log ""
        log " Host commands:"
        log "   sudo ip link set <iface> up"
        log "   sudo ip addr add 192.168.100.2/24 dev <iface>"
        log "   telnet $DEVICE_IP"
        log "==================================="
    else
        log "WARNING: Failed to start telnetd"
        log "Network may still work, try connecting..."
    fi
    
    return 0
}

stop_rndis() {
    log "Stopping RNDIS mode..."
    
    # 停止 telnetd
    killall telnetd 2>/dev/null
    
    # 恢复原始 USB 配置
    echo 0 > $USB_GADGET/enable
    sleep 1
    echo "mtp,adb" > $USB_GADGET/functions
    echo 1 > $USB_GADGET/enable
    
    log "Restored to mtp,adb mode"
}

status_rndis() {
    echo "=== USB Gadget Status ==="
    echo "Enable: $(cat $USB_GADGET/enable)"
    echo "Functions: $(cat $USB_GADGET/functions)"
    echo "RNDIS MAC: $(cat $RNDIS_F/ethaddr 2>/dev/null)"
    echo ""
    echo "=== Network Interfaces ==="
    busybox ifconfig -a 2>/dev/null
    echo ""
    echo "=== Telnetd Process ==="
    ps | grep telnetd | grep -v grep
}

# 主逻辑
case "$1" in
    start)
        start_rndis
        ;;
    stop)
        stop_rndis
        ;;
    status)
        status_rndis
        ;;
    restart)
        stop_rndis
        sleep 2
        start_rndis
        ;;
    *)
        echo "Usage: $0 {start|stop|status|restart}"
        echo ""
        echo "Nokia N1 RNDIS USB Network Setup"
        echo ""
        echo "Commands:"
        echo "  start   - Enable RNDIS and start telnetd"
        echo "  stop    - Disable RNDIS and restore ADB mode"
        echo "  status  - Show current status"
        echo "  restart - Restart RNDIS"
        exit 1
        ;;
esac
