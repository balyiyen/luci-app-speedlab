# SPDX-License-Identifier: MIT
include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-speedlab
PKG_VERSION:=1.0.3
PKG_RELEASE:=1
PKG_LICENSE:=MIT

LUCI_TITLE:=SpeedLab - platform and general speed tests
LUCI_DESCRIPTION:=Manual speed tests for YouTube, Instagram and TikTok CDNs plus a general line test. \
 Engines are downloaded on demand into RAM; nothing is written to flash while testing.
LUCI_DEPENDS:=+luci-base +curl
LUCI_PKGARCH:=all
LUCI_MAINTAINER:=balyiyen <balyiyen@users.noreply.github.com>
LUCI_URL:=https://github.com/balyiyen/luci-app-speedlab

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
