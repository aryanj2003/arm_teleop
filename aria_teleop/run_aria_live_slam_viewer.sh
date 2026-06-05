#!/bin/bash
# Launch live Aria SLAM pointcloud workaround viewer with USB-NCM auto-configuration.
#
# Usage:
#   sudo bash run_aria_live_slam_viewer.sh
#   sudo bash run_aria_live_slam_viewer.sh --profile profile18 --stop-previous

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

REAL_USER="${SUDO_USER:-$(whoami)}"
EXTRA_ARGS="$*"

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Must run as root. Use: sudo bash $0"
    exit 1
fi

echo "=== Aria Live SLAM Viewer Launcher ==="
echo "Running as root, real user: $REAL_USER"
echo ""

echo "[0/2] Opening Linux firewall ports for DDS..."
iptables -C INPUT -p udp -m udp --dport 6000:9000 -j ACCEPT 2>/dev/null || \
    iptables -A INPUT -p udp -m udp --dport 6000:9000 -j ACCEPT
iptables -C INPUT -p tcp -m tcp --dport 6000:9000 -j ACCEPT 2>/dev/null || \
    iptables -A INPUT -p tcp --dport 6000:9000 -j ACCEPT
iptables -C INPUT -s 192.168.42.129 -p udp -j ACCEPT 2>/dev/null || \
    iptables -A INPUT -s 192.168.42.129 -p udp -j ACCEPT
iptables -C INPUT -s 192.168.42.129 -p tcp -j ACCEPT 2>/dev/null || \
    iptables -A INPUT -s 192.168.42.129 -p tcp -j ACCEPT

echo "[1/2] Starting NCM interface watcher in background..."
(
    declare -A LAST_LOGGED
    while true; do
        IFACES="$(ip -brief link 2>/dev/null | awk '{print $1}' | sed 's/@.*//')"
        if echo "$IFACES" | grep -qx "aria"; then
            CANDIDATES="aria"
        else
            CANDIDATES="$(echo "$IFACES" | grep -E '^(usb|enx)' || true)"
        fi

        for IFACE in $CANDIDATES; do
            STATE=$(cat /sys/class/net/$IFACE/operstate 2>/dev/null || echo "unknown")
            HAS_IP=$(ip -brief addr show "$IFACE" 2>/dev/null | grep -c '192.168.42' || true)
            CAN_PING=0
            if ping -c 1 -W 1 192.168.42.129 &>/dev/null; then
                CAN_PING=1
            fi

            if [ "$STATE" != "up" ] || [ "$HAS_IP" = "0" ] || [ "$CAN_PING" = "0" ]; then
                KEY="${STATE}-${HAS_IP}-${CAN_PING}"
                if [ "${LAST_LOGGED[$IFACE]:-}" != "$KEY" ]; then
                    echo "  [NCM-watcher] Configuring $IFACE (state=$STATE, has_ip=$HAS_IP, reachable=$CAN_PING)..."
                    LAST_LOGGED[$IFACE]="$KEY"
                fi
                ip link set dev "$IFACE" up 2>/dev/null || true
                ip -4 addr show dev "$IFACE" 2>/dev/null | awk '/inet /{print $2}' | while read -r CIDR; do
                    case "$CIDR" in
                        192.168.42.100/*) ;;
                        *) ip addr del "$CIDR" dev "$IFACE" 2>/dev/null || true ;;
                    esac
                done
                ip addr replace 192.168.42.100/24 dev "$IFACE" 2>/dev/null || true
                ip route replace 192.168.42.129 dev "$IFACE" src 192.168.42.100 2>/dev/null || true
                ip route flush cache 2>/dev/null || true
                sleep 0.4
                NEW_STATE=$(cat /sys/class/net/$IFACE/operstate 2>/dev/null || echo "?")
                NEW_IP=$(ip -brief addr show "$IFACE" 2>/dev/null)
                if ping -c 1 -W 1 192.168.42.129 &>/dev/null; then
                    echo "  [NCM-watcher] SUCCESS: $IFACE is reachable at 192.168.42.129 ($NEW_IP)"
                elif [ "$NEW_STATE" = "down" ]; then
                    echo "  [NCM-watcher] $IFACE is still DOWN after configure; will retry..."
                fi
            else
                LAST_LOGGED[$IFACE]="ok"
            fi
        done
        sleep 0.2
    done
) &
NCM_WATCHER_PID=$!
echo "  Watcher PID: $NCM_WATCHER_PID"

cat > "$SCRIPT_DIR/fastdds_aria_unicast.generated.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8" ?>
<dds xmlns="http://www.eprosima.com/XMLSchemas/fastRTPS_Profiles">
  <profiles>
    <participant profile_name="aria_wsl_participant" is_default_profile="true">
      <rtps>
        <builtin>
          <metatrafficUnicastLocatorList>
            <locator>
              <udpv4>
                <address>192.168.42.100</address>
              </udpv4>
            </locator>
          </metatrafficUnicastLocatorList>
          <metatrafficMulticastLocatorList>
            <locator>
              <udpv4>
                <address>239.255.0.1</address>
              </udpv4>
            </locator>
          </metatrafficMulticastLocatorList>
          <initialPeersList>
            <locator>
              <udpv4>
                <address>192.168.42.129</address>
              </udpv4>
            </locator>
          </initialPeersList>
        </builtin>
        <defaultUnicastLocatorList>
          <locator>
            <udpv4>
              <address>192.168.42.100</address>
            </udpv4>
          </locator>
        </defaultUnicastLocatorList>
      </rtps>
    </participant>
  </profiles>
</dds>
XML
export FASTRTPS_DEFAULT_PROFILES_FILE="$SCRIPT_DIR/fastdds_aria_unicast.generated.xml"
export FASTDDS_DEFAULT_PROFILES_FILE="$SCRIPT_DIR/fastdds_aria_unicast.generated.xml"
echo "Using generated FastDDS profile: $FASTRTPS_DEFAULT_PROFILES_FILE"

cleanup() {
    echo ""
    echo "Cleaning up..."
    kill $NCM_WATCHER_PID 2>/dev/null || true
    wait $NCM_WATCHER_PID 2>/dev/null || true
    echo "Done."
}
trap cleanup EXIT INT TERM

echo ""
echo "[2/2] Starting live SLAM map viewer as user $REAL_USER..."
echo ""

export DISPLAY=${DISPLAY:-:0}
export WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-0}
export MPLCONFIGDIR="/tmp/aria_matplotlib"
mkdir -p "$MPLCONFIGDIR"
chown "$REAL_USER":"$REAL_USER" "$MPLCONFIGDIR" 2>/dev/null || true

su - "$REAL_USER" -c "cd '$SCRIPT_DIR' && export DISPLAY='$DISPLAY' && export WAYLAND_DISPLAY='$WAYLAND_DISPLAY' && export MPLCONFIGDIR='$MPLCONFIGDIR' && export FASTRTPS_DEFAULT_PROFILES_FILE='$FASTRTPS_DEFAULT_PROFILES_FILE' && export FASTDDS_DEFAULT_PROFILES_FILE='$FASTDDS_DEFAULT_PROFILES_FILE' && source aria_env/bin/activate && python aria_pointcloud/live_slam_pointcloud_viewer.py --interface usb --ephemeral-certs $EXTRA_ARGS"
