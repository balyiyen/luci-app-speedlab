# SPDX-License-Identifier: MIT
include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-speedlab
PKG_VERSION:=1.0.14
PKG_RELEASE:=1
PKG_LICENSE:=MIT

LUCI_TITLE:=SpeedLab - platform and general speed tests
LUCI_DESCRIPTION:=Manual speed tests for YouTube, Instagram and TikTok CDNs plus a general line test. \
 An engine is downloaded once on first use and kept on the device; removing the package deletes it.
LUCI_DEPENDS:=+luci-base +curl
LUCI_PKGARCH:=all
LUCI_MAINTAINER:=balyiyen <balyiyen@users.noreply.github.com>
LUCI_URL:=https://github.com/balyiyen/luci-app-speedlab

# Uninstall must leave nothing behind. LuCI's "Remove" button and the in-app
# button both call the same package manager command, so both run these hooks.
#
# /etc/config/speedlab is a conffile so a modified config survives an upgrade;
# a real removal still deletes it below, which is what "no leftovers" means.
define Package/luci-app-speedlab/conffiles
/etc/config/speedlab
endef

define Package/luci-app-speedlab/prerm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
# Stop a test that is still writing to /tmp before the files disappear.
for pidfile in /tmp/speedlab/out/*.pid; do
	[ -f "$$pidfile" ] || continue
	kill "$$(cat "$$pidfile")" 2>/dev/null
done
exit 0
endef

define Package/luci-app-speedlab/postrm
#!/bin/sh
[ -n "$${IPKG_INSTROOT}" ] && exit 0
# Upgrades run this script too; keep user data when the core is still there.
case "$$1" in *upgrade*) exit 0 ;; esac
[ -x /usr/bin/speedlab ] && exit 0

rm -rf /tmp/speedlab
rm -f  /tmp/speedlab-update.*
rm -rf /tmp/ookla-home
rm -f  /etc/config/speedlab /etc/config/speedlab-opkg
rm -rf /etc/speedlab
# Only remove an Ookla CLI that this package installed (marker file).
[ -f /usr/share/speedlab/.ookla-cli ] && rm -f /usr/bin/speedtest
rm -rf /usr/share/speedlab
rm -rf /usr/lib/lua/luci/view/speedlab
rm -f  /etc/uci-defaults/40_luci-speedlab
rm -f  /tmp/luci-indexcache /tmp/luci-indexcache.*
rm -rf /tmp/luci-modulecache
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
