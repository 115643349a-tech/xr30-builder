# xr30_inject.sh
# 直接改文件，不用补丁 —— 适配官方 ImmortalWrt 25.12
# 用法：在 OpenWrt 源码根目录运行

set -e

echo "############ XR30 INJECT START ############"

# ============ 1. 02_network: 注册 XR30 网络接口 ============
echo ""
echo "--- [1/4] 修改 02_network ---"
NET_FILE="target/linux/mediatek/filogic/base-files/etc/board.d/02_network"
if [ ! -f "$NET_FILE" ]; then
  echo "ERROR: $NET_FILE 不存在"
  exit 1
fi

if grep -q 'cmcc,xr30' "$NET_FILE"; then
  echo "  已存在 cmcc,xr30，跳过"
else
  # 找 mediatek_setup_interfaces 的 case 分支，在 cmcc,rax3000m 后面插入
  # 兼容两种可能：有 cmcc,rax3000m 或没有
  if grep -q 'cmcc,rax3000m' "$NET_FILE"; then
    # 在 cmcc,rax3000m| 行后插入
    sed -i '/cmcc,rax3000m|/a\	cmcc,xr30|\\\n\tcmcc,xr30-emmc|\\' "$NET_FILE"
    echo "  已在 cmcc,rax3000m 后插入"
  else
    # 退路：找 mediatek_setup_interfaces() 函数里的第一个 case，在 case 开头的模式行后插入
    # 找到 "mediatek_setup_interfaces()" 后的第一个 "	xxx|\\" 行
    awk '
      /mediatek_setup_interfaces\(\)/ { infn=1 }
      infn && !done && /^\t[a-z0-9_,.-]+\|\\$/ {
        print
        print "\tcmcc,xr30|\\"
        print "\tcmcc,xr30-emmc|\\"
        done=1
        next
      }
      { print }
    ' "$NET_FILE" > "$NET_FILE.tmp" && mv "$NET_FILE.tmp" "$NET_FILE"
    echo "  已在 case 分支开头插入"
  fi
fi
echo "  验证: $(grep -c 'cmcc,xr30' "$NET_FILE") 处"

# ============ 2. 04_defaults: 主机名/IP/WiFi/密码 ============
echo ""
echo "--- [2/4] 修改 04_defaults ---"
DEF_FILE="target/linux/mediatek/filogic/base-files/etc/board.d/04_defaults"
if [ ! -f "$DEF_FILE" ]; then
  echo "ERROR: $DEF_FILE 不存在"
  exit 1
fi

if grep -q 'cmcc,xr30' "$DEF_FILE"; then
  echo "  已存在 cmcc,xr30，跳过"
else
  # 在 board_config_flush 之前插入 xr30 分支
  # 找 ";;" 后面紧跟 "esac" 的位置（最后一个 case 分支结束）
  python3 - "$DEF_FILE" <<'PYEOF'
import sys, re
path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

block = '''cmcc,xr30|cmcc,xr30-emmc)
	ucidef_set_hostname "ZeroWrt"
	ucidef_set_interface lan ipaddr "10.0.0.1" netmask "255.255.255.0"
	ucidef_set_country "CN"
	ucidef_set_wireless 2g "ZeroWrt_2.4G" psk2 "password"
	ucidef_set_wireless 5g "ZeroWrt_5G" psk2 "password"
	ucidef_set_root_password_hash '$1$ZeroWrt$MC313HjcppnhMHfeiSzn1/'
	;;
'''

# 找到 esac 的位置（最后一个 case 结束）
idx = content.rfind('esac')
if idx < 0:
    print("  ERROR: 找不到 esac")
    sys.exit(1)

# 往上找最近的 ";;"
before = content[:idx]
last_dd = before.rfind(';;')
if last_dd < 0:
    print("  ERROR: 找不到 ';;'")
    sys.exit(1)

insert_pos = last_dd + 2
new = content[:insert_pos] + '\n' + block + content[insert_pos:]
with open(path, 'w', encoding='utf-8') as f:
    f.write(new)
print("  已插入 xr30 分支")
PYEOF
fi
echo "  验证: $(grep -c 'cmcc,xr30' "$DEF_FILE") 处"

# ============ 3. filogic.mk: 注册设备 ============
echo ""
echo "--- [3/4] 修改 filogic.mk ---"
MK_FILE="target/linux/mediatek/image/filogic.mk"
if [ ! -f "$MK_FILE" ]; then
  echo "ERROR: $MK_FILE 不存在"
  exit 1
fi

if grep -q 'Device/cmcc_xr30' "$MK_FILE"; then
  echo "  已存在 Device/cmcc_xr30，跳过"
else
  # 找 TARGET_DEVICES += cmcc_rax3000m 之后插入；没有就找第一个 TARGET_DEVICES +=
  if grep -q 'TARGET_DEVICES += cmcc_rax3000m' "$MK_FILE"; then
    ANCHOR='TARGET_DEVICES += cmcc_rax3000m'
  else
    ANCHOR=$(grep -m1 'TARGET_DEVICES +=' "$MK_FILE")
  fi
  echo "  锚点: $ANCHOR"

  DEVICE_BLOCK='
define Device/cmcc_xr30
  DEVICE_VENDOR := CMCC
  DEVICE_MODEL := XR30
  DEVICE_DTS := mt7981b-cmcc-xr30
  DEVICE_DTS_DIR := ../dts
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7981-firmware mt7981-wo-firmware kmod-usb3 \
	e2fsprogs f2fsck mkf2fs
  UBINIZE_OPTS := -E 5
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  IMAGE_SIZE := 116736k
  KERNEL_IN_UBI := 1
  IMAGES += factory.bin
  IMAGE/factory.bin := append-ubi | check-size $$$$(IMAGE_SIZE)
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
endef
TARGET_DEVICES += cmcc_xr30'

  # 用 awk 在锚点行后插入
  awk -v anchor="$ANCHOR" -v block="$DEVICE_BLOCK" '
    { print }
    $0 == anchor && !done { print block; done=1 }
  ' "$MK_FILE" > "$MK_FILE.tmp" && mv "$MK_FILE.tmp" "$MK_FILE"
  echo "  已插入 Device/cmcc_xr30"
fi
echo "  验证: $(grep -c 'Device/cmcc_xr30' "$MK_FILE") 处"

# ============ 4. 修正 config: 强制开启 BTF 和 daede ============
echo ""
echo "--- [4/4] 修正 .config ---"
if [ -f .config ]; then
  # 确保 kmod-nft-fullcone 关闭
  sed -i 's/^CONFIG_PACKAGE_kmod-nft-fullcone=y/# CONFIG_PACKAGE_kmod-nft-fullcone is not set/' .config

  # 确保 BTF 开启（之前 make defconfig 可能覆盖了）
  for cfg in CONFIG_KERNEL_DEBUG_INFO CONFIG_KERNEL_DEBUG_INFO_BTF; do
    if grep -q "^$cfg=y" .config; then
      echo "  $cfg 已开启"
    elif grep -q "^# $cfg is not set" .config; then
      sed -i "s/^# $cfg is not set/$cfg=y/" .config
      echo "  $cfg 已改为开启"
    else
      echo "$cfg=y" >> .config
      echo "  $cfg 已追加"
    fi
  done
else
  echo "  WARNING: .config 不存在"
fi

echo ""
echo "############ XR30 INJECT DONE ############"
echo ""
echo "===== 最终验证 ====="
echo "02_network:  $(grep -c 'cmcc,xr30' target/linux/mediatek/filogic/base-files/etc/board.d/02_network 2>/dev/null || echo 0) 处"
echo "04_defaults: $(grep -c 'cmcc,xr30' target/linux/mediatek/filogic/base-files/etc/board.d/04_defaults 2>/dev/null || echo 0) 处"
echo "filogic.mk:  $(grep -c 'Device/cmcc_xr30' target/linux/mediatek/image/filogic.mk 2>/dev/null || echo 0) 处"
echo "BTF:         $(grep -c '^CONFIG_KERNEL_DEBUG_INFO_BTF=y' .config 2>/dev/null || echo 0) 处"
echo "daed:        $(grep -c '^CONFIG_PACKAGE_daed=y' .config 2>/dev/null || echo 0) 处"
echo "ttyd:        $(grep -c '^CONFIG_PACKAGE_luci-app-ttyd=y' .config 2>/dev/null || echo 0) 处"
echo "fullcone:    $(grep -c '^CONFIG_PACKAGE_kmod-nft-fullcone=y' .config 2>/dev/null || echo 0) 处（应为 0）"
echo ""
echo "===== 关键行内容 ====="
echo "--- 02_network ---"
grep -n 'cmcc,xr30' target/linux/mediatek/filogic/base-files/etc/board.d/02_network 2>/dev/null || echo "  无"
echo "--- 04_defaults ---"
grep -n 'cmcc,xr30' target/linux/mediatek/filogic/base-files/etc/board.d/04_defaults 2>/dev/null || echo "  无"
echo "--- filogic.mk ---"
grep -n 'cmcc_xr30' target/linux/mediatek/image/filogic.mk 2>/dev/null | head -5 || echo "  无"
