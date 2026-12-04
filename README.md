# CMCC XR30 NAND 固件构建

基于 **ImmortalWrt 25.12**（内核 6.12）为 **CMCC XR30 NAND 版** 编译固件。

定制内容来自 [Ozero-top/CMCC-XR30-OpenWrt](https://github.com/Ozero-top/CMCC-XR30-OpenWrt)（MIT），
代理使用 [kenzok8/openwrt-daede](https://github.com/kenzok8/openwrt-daede)。

## 特性

| 项 | 说明 |
|---|---|
| 源码 | `immortalwrt/immortalwrt` @ `openwrt-25.12`（官方） |
| 内核 | 6.12，**已开 BTF**（daede 必需） |
| 管理地址 | `10.0.0.1` |
| root 密码 | `password` |
| 无线 | `ZeroWrt_2.4G` / `ZeroWrt_5G`，密码 `password` |
| 代理 | **daede**（eBPF，从源码编译） |
| 全锥形 NAT | ✅ 内核模块 + firewall4 补丁 |
| BBR | ✅ 默认开启 |
| 主题 | Argon + 中文 |
| 额外包 | 可在 workflow 参数里指定 |

## 使用方法

1. Fork 本仓库到你自己的账号
2. 进入 `Actions` 标签页
3. 左侧选 `Build XR30 NAND Firmware`
4. 点 `Run workflow`，可选参数：
   - `OP_IP`：管理 IP（默认 `192.168.2.1`，但 04_defaults 会覆盖成 `10.0.0.1`）
   - `CUSTOM_PLUGINS`：额外软件包，空格分隔（默认 `luci-app-ttyd`）
5. 等待约 2-3 小时
6. 在运行页面底部下载 `xr30-nand-firmware` artifact

## 产物

```
*mediatek-filogic-cmcc_xr30-squashfs-sysupgrade.bin   ← 用这个刷
*mediatek-filogic-cmcc_xr30-squashfs-factory.bin
```

## 刷写

路由器当前若为 `cmcc,xr30-nand` 标识，直接：

```sh
sysupgrade -n /tmp/firmware.bin
```

若标识不匹配（如 `cmcc,xr30`），加 `-F`：

```sh
sysupgrade -F -n /tmp/firmware.bin
```

## 目录说明

```
.github/workflows/build.yml    编译流程
config/zerowrt.config          ZeroWrt 的完整 .config（7973 行）
patches/                       对 ImmortalWrt 上游文件的修改补丁
diy/                           直接覆盖到源码树的定制文件
├─ target/linux/mediatek/dts/          XR30 设备树
├─ target/linux/mediatek/filogic/      网络初始化 / WiFi / 全锥形默认值
├─ package/kernel/nft-fullcone/        全锥形 NAT 内核模块（含 C 源码）
├─ package/network/config/firewall4/   防火墙补丁
├─ package/libs/libnftnl/              libnftnl 补丁
├─ package/network/utils/nftables/     nftables 补丁
├─ package/custom/zerowrt-accel/       加速默认值元包
├─ package/base-files/                 语言包默认值
└─ files/                              服务脚本（BBR）
```

## 注意事项

- **Actions 存储额度只有 0.5GB**，artifact 保留 1 天后自动删除
- **Compute 额度 $12**，编译一次约消耗 $1，够用 8-10 次
- 编译失败时看日志的 `=== 验证 ===` 部分，确认补丁是否应用成功

## License

MIT（定制部分）
