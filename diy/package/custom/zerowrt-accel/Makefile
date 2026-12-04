include $(TOPDIR)/rules.mk

PKG_NAME:=zerowrt-accel
PKG_VERSION:=1.0.0
PKG_RELEASE:=1
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/zerowrt-accel
  SECTION:=net
  CATEGORY:=Network
  TITLE:=ZeroWrt acceleration defaults (flow offload + BBR)
  DEPENDS:=+kmod-tcp-bbr +kmod-nft-offload +kmod-nf-flow
  PKGARCH:=all
endef

define Package/zerowrt-accel/description
  Enable nftables software flow offloading and BBR congestion control by default.
endef

define Build/Compile
endef

define Package/zerowrt-accel/install
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_BIN) ./files/90-zerowrt-accel $(1)/etc/uci-defaults/90-zerowrt-accel
endef

$(eval $(call BuildPackage,zerowrt-accel))
