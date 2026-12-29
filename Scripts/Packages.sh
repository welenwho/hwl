#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

#安装和更新软件包
UPDATE_PACKAGE() {
	local PKG_NAME=$1
	local PKG_REPO=$2
	local PKG_BRANCH=$3
	local PKG_SPECIAL=$4
	local PKG_LIST=("$PKG_NAME" $5)  # 第5个参数为自定义名称列表
	local PKG_DIR=${6:-${PKG_REPO#*/}}
	local REPO_PATH="./package/$PKG_DIR"

	echo " "

	# 删除本地可能存在的不同名称的软件包
	for NAME in "${PKG_LIST[@]}"; do
		# 查找匹配的目录
		echo "Search directory: $NAME"
		local FOUND_DIRS=$(find ./feeds/luci/ ./feeds/packages/ ./package/feeds/ -maxdepth 4 \( -type d -o -type l \) -iname "*$NAME*" 2>/dev/null || true)

		# 删除找到的目录
		if [ -n "$FOUND_DIRS" ]; then
			while read -r DIR; do
				rm -rf "$DIR"
				echo "Delete directory: $DIR"
			done <<< "$FOUND_DIRS"
		else
			echo "Not fonud directory: $NAME"
		fi
	done

	# Review builds fetch and verify the exact revision, even if the branch moves.
	local PKG_URL="https://github.com/$PKG_REPO.git" PKG_REV
	if [[ -n ${WRT_PACKAGE_LOCK:-} ]]; then
		PKG_REV=$(awk -v url="$PKG_URL" '$1 == url { print $2 }' "$WRT_PACKAGE_LOCK") || exit 1
		[[ $PKG_REV =~ ^[0-9a-f]{40}$ ]] || { echo "Missing or ambiguous package lock: $PKG_URL" >&2; exit 1; }
		mkdir "$REPO_PATH" && git init -q "$REPO_PATH" && git -C "$REPO_PATH" remote add origin "$PKG_URL" &&
			git -C "$REPO_PATH" fetch --no-tags --depth=1 origin "$PKG_REV" &&
			git -C "$REPO_PATH" checkout -q --detach FETCH_HEAD &&
			[[ $(git -C "$REPO_PATH" rev-parse HEAD) == "$PKG_REV" ]] || exit 1
		printf '%s %s\n' "$PKG_URL" "$PKG_REV" >> "${WRT_PACKAGE_REVISIONS:?}" || exit 1
	else
		git clone --depth=1 --single-branch --branch "$PKG_BRANCH" "$PKG_URL" "$REPO_PATH" || exit 1
	fi

	# 处理克隆的仓库
	if [[ "$PKG_SPECIAL" == "pkg" ]]; then
		find $REPO_PATH/*/ -maxdepth 3 -type d -iname "*$PKG_NAME*" -prune -exec cp -rf {} ./package \;
		rm -rf $REPO_PATH
	fi
}

# OpenWrt 按最后一级目录名索引软件包，同名目录只保留 find 扫到的最后一个。
# immortalwrt main 与 owrt 的 package/ 目录布局不同，扫描顺序不稳定。
retain_package_source() {
	local NAME=$1
	local OWNER=$2
	local MARKER=$3
	local OWNER_ABS DIR ABS COUNT MAKEFILE

	[ -d "$OWNER" ] || {
		echo "Owned package directory is missing: $OWNER" >&2
		exit 1
	}
	OWNER_ABS="$(CDPATH= cd -- "$OWNER" && pwd)"

	while IFS= read -r DIR; do
		[ -n "$DIR" ] || continue
		[ -e "$DIR" ] || [ -L "$DIR" ] || continue
		if [ -d "$DIR" ] && ABS="$(CDPATH= cd -- "$DIR" && pwd)" && [[ "$ABS" == "$OWNER_ABS"/* ]]; then
			continue
		fi
		rm -rf "$DIR"
		echo "Remove competing package: $DIR"
	done < <(find ./package ./feeds -mindepth 1 -maxdepth 6 \( -type d -o -type l \) -iname "$NAME" 2>/dev/null || true)

	MAKEFILE="$OWNER_ABS/$NAME/Makefile"
	[ -f "$MAKEFILE" ] || {
		echo "Owned $NAME Makefile is missing: $MAKEFILE" >&2
		exit 1
	}
	if [ -n "$MARKER" ] && ! grep -F "$MARKER" "$MAKEFILE" >/dev/null; then
		echo "$NAME Makefile does not come from the owned source: $MAKEFILE" >&2
		exit 1
	fi

	COUNT="$(find ./package ./feeds -name Makefile -path "*/$NAME/Makefile" 2>/dev/null | wc -l | tr -d ' ')"
	[ "$COUNT" = 1 ] || {
		echo "Expected one $NAME Makefile, found $COUNT" >&2
		find ./package ./feeds -name Makefile -path "*/$NAME/Makefile" >&2
		exit 1
	}
	echo "Using $NAME from $MAKEFILE"
}

if [ "${PACKAGES_SH_SOURCE_ONLY:-0}" = 1 ]; then
	return 0
fi

# 调用示例
# UPDATE_PACKAGE "OpenAppFilter" "destan19/OpenAppFilter" "master" "" "custom_name1 custom_name2"
# UPDATE_PACKAGE "open-app-filter" "destan19/OpenAppFilter" "master" "" "luci-app-appfilter oaf" 这样会把原有的open-app-filter，luci-app-appfilter，oaf相关组件删除，不会出现coremark错误。

# UPDATE_PACKAGE "包名" "项目地址" "项目分支" "pkg，可选，从大杂烩中单独提取包名插件"
UPDATE_PACKAGE "argon" "sbwml/luci-theme-argon" "openwrt-25.12"
UPDATE_PACKAGE "aurora" "eamonxg/luci-theme-aurora" "master"
UPDATE_PACKAGE "aurora-config" "eamonxg/luci-app-aurora-config" "master"
UPDATE_PACKAGE "fluent" "LazuliKao/luci-theme-fluent" "main"
UPDATE_PACKAGE "footstrap" "VizzleTF/luci-theme-footstrap" "main"
UPDATE_PACKAGE "kucat" "sirpdboy/luci-theme-kucat" "master"
UPDATE_PACKAGE "kucat-config" "sirpdboy/luci-app-kucat-config" "master"
UPDATE_PACKAGE "shadcn" "eamonxg/luci-theme-shadcn" "main"
UPDATE_PACKAGE "vantage" "anothaDev/luci-theme-vantage" "main"

UPDATE_PACKAGE "momo" "nikkinikki-org/OpenWrt-momo" "main"
UPDATE_PACKAGE "nikki" "nikkinikki-org/OpenWrt-nikki" "main"
UPDATE_PACKAGE "openclash" "vernesong/OpenClash" "dev" "pkg"
UPDATE_PACKAGE "passwall" "Openwrt-Passwall/openwrt-passwall" "main" "pkg"
UPDATE_PACKAGE "passwall2" "Openwrt-Passwall/openwrt-passwall2" "main" "pkg"

UPDATE_PACKAGE "ddns-go" "sirpdboy/luci-app-ddns-go" "main"
UPDATE_PACKAGE "luci-app-lucky" "gdy666/luci-app-lucky" "main"
UPDATE_PACKAGE "diskman" "sbwml/luci-app-diskman" "main"
# destan19 整仓含 luci-app-oaf、appfilter、kmod-oaf。删掉源码里同名的旧应用过滤，避免和 coremark 撞目录。
UPDATE_PACKAGE "open-app-filter" "destan19/OpenAppFilter" "master" "" "luci-app-oaf luci-app-appfilter oaf appfilter"
# 上网时间控制只用 gaobin89。默认分支是 js。sirpdboy 的包目录也叫 luci-app-timecontrol，一起克隆会被盖掉。
UPDATE_PACKAGE "luci-app-timecontrol" "gaobin89/luci-app-timecontrol" "js" "" "timecontrol nft-timecontrol"
UPDATE_PACKAGE "netwizard" "sirpdboy/luci-app-netwizard" "main"
UPDATE_PACKAGE "easytier" "EasyTier/luci-app-easytier" "main"
UPDATE_PACKAGE "mosdns" "sbwml/luci-app-mosdns" "v5" "" "v2dat"
UPDATE_PACKAGE "netspeedtest" "sirpdboy/netspeedtest" "main" "" "homebox ookla-speedtest"
UPDATE_PACKAGE "openlist2" "sbwml/luci-app-openlist2" "main"
UPDATE_PACKAGE "partexp" "sirpdboy/luci-app-partexp" "main"
UPDATE_PACKAGE "qbittorrent" "sbwml/luci-app-qbittorrent" "master" "" "qt6base qt6tools rblibtorrent"
UPDATE_PACKAGE "qmodem" "FUjr/QModem" "main"
UPDATE_PACKAGE "quickfile" "sbwml/luci-app-quickfile" "main"
UPDATE_PACKAGE "welenwho" "welenwho/packages" "main" "" "sing-box luci-app-sbproxy" "sbproxy"
UPDATE_PACKAGE "viking" "VIKINGYFY/packages" "main" "" "axonhub diskmanager gecoosac miniupnpd homeproxy luci-app-timewol luci-app-upnp luci-app-wolplus luci-app-wolultra"

UPDATE_PACKAGE "natmapt" "muink/openwrt-natmapt" "master"
UPDATE_PACKAGE "stuntman" "muink/openwrt-stuntman" "master"
UPDATE_PACKAGE "luci-app-natmapt" "muink/luci-app-natmapt" "master"

UPDATE_PACKAGE "airpi3000m-fancontrol" "LianXia233/luci-app-airpi3000m-fancontrol" "main"
UPDATE_PACKAGE "chfs" "LianXia233/luci-app-chfs" "main"
UPDATE_PACKAGE "fm350" "LianXia233/luci-app-fm350" "main"
UPDATE_PACKAGE "h5000m-netmode" "LianXia233/luci-app-h5000m-netmode" "main"
UPDATE_PACKAGE "mt5700" "LianXia233/luci-app-mt5700" "main"
UPDATE_PACKAGE "mt5700m" "LianXia233/luci-app-mt5700m" "main"
UPDATE_PACKAGE "netmonitor" "LianXia233/luci-app-netmonitor" "main"
UPDATE_PACKAGE "qmodem-generic" "LianXia233/luci-app-qmodem-generic" "main"

# Migrate both imported packages and the real feed directories behind package/feeds.
MIGRATE_RUST_PACKAGE_HELPERS() {
	local makefile
	while IFS= read -r -d '' makefile; do
		if grep -Fq 'feeds/packages/lang/rust/rust-package.mk' "$makefile"; then
			# Dynamic Rust binaries also need the target libstd package.
			sed -i "s/\$(RUST_ARCH_DEPENDS)/\$(RUST_PKG_DEPENDS)/g" "$makefile"
			# In-tree sources with a lockfile but no vendor tree need registry access.
			if [[ -f ${makefile%/*}/src/Cargo.lock && ! -d ${makefile%/*}/src/vendor ]] && ! grep -q '^CARGO_PKG_ARGS' "$makefile"; then
				sed -i '/^include .*rust-package\.mk$/a CARGO_PKG_ARGS:=--locked' "$makefile"
			fi
		fi
		sed -i \
			-e "s|\$(TOPDIR)/feeds/packages/lang/rust/rust-package.mk|\$(TOPDIR)/include/rust-package.mk|g" \
			-e "s|\$(TOPDIR)/feeds/packages/lang/rust/rust-host-build.mk|\$(TOPDIR)/include/rust-host-build.mk|g" \
			-e "s|\$(TOPDIR)/feeds/packages/lang/rust/rust-values.mk|\$(TOPDIR)/include/rust-values.mk|g" \
			-e '/^PKG_BUILD_DEPENDS:=rust\/host$/d' \
			-e 's|^PKG_BUILD_DEPENDS:=rust/host[[:blank:]]\+|PKG_BUILD_DEPENDS:=|' \
			"$makefile"
	done < <(find ./package ./feeds -type f -name Makefile -exec grep -lZF \
		-e 'feeds/packages/lang/rust/' -e 'PKG_BUILD_DEPENDS:=rust/host' {} +)
}
# Older trees use the feed's rust/host and its helpers.
if [ -f ./include/rust-package.mk ] && [ -f ./include/rust-host-build.mk ] && [ -f ./include/rust-values.mk ]; then
	MIGRATE_RUST_PACKAGE_HELPERS
fi

#更新软件包版本
UPDATE_VERSION() {
	local PKG_NAME=$1
	local PKG_MARK=${2:-false}
	local PKG_FILES=$(find ./package/ ./feeds/packages/ -maxdepth 3 -type f -wholename "*/$PKG_NAME/Makefile")

	if [ -z "$PKG_FILES" ]; then
		echo "$PKG_NAME not found!"
		return
	fi

	echo -e "\n$PKG_NAME version update has started!"

	for PKG_FILE in $PKG_FILES; do
		local PKG_REPO=$(grep -Po "PKG_SOURCE_URL:=https://.*github.com/\K[^/]+/[^/]+(?=.*)" $PKG_FILE)
		local PKG_TAG=$(curl -sL "https://api.github.com/repos/$PKG_REPO/releases" | jq -r "map(select(.prerelease == $PKG_MARK)) | first | .tag_name")

		local OLD_VER=$(grep -Po "PKG_VERSION:=\K.*" "$PKG_FILE")
		local OLD_URL=$(grep -Po "PKG_SOURCE_URL:=\K.*" "$PKG_FILE")
		local OLD_FILE=$(grep -Po "PKG_SOURCE:=\K.*" "$PKG_FILE")
		local OLD_HASH=$(grep -Po "PKG_HASH:=\K.*" "$PKG_FILE")

		local PKG_URL=$([[ "$OLD_URL" == *"releases"* ]] && echo "${OLD_URL%/}/$OLD_FILE" || echo "${OLD_URL%/}")

		local NEW_VER=$(echo $PKG_TAG | sed -E 's/[^0-9]+/\./g; s/^\.|\.$//g')
		local NEW_URL=$(echo $PKG_URL | sed "s/\$(PKG_VERSION)/$NEW_VER/g; s/\$(PKG_NAME)/$PKG_NAME/g")
		local NEW_HASH=$(curl -sL "$NEW_URL" | sha256sum | cut -d ' ' -f 1)

		echo "old version: $OLD_VER $OLD_HASH"
		echo "new version: $NEW_VER $NEW_HASH"

		if [[ "$NEW_VER" =~ ^[0-9].* ]] && dpkg --compare-versions "$OLD_VER" lt "$NEW_VER"; then
			sed -i "s/PKG_VERSION:=.*/PKG_VERSION:=$NEW_VER/g" "$PKG_FILE"
			sed -i "s/PKG_HASH:=.*/PKG_HASH:=$NEW_HASH/g" "$PKG_FILE"
			echo "$PKG_FILE version has been updated!"
		else
			echo "$PKG_FILE version is already the latest!"
		fi
	done
}

#UPDATE_VERSION "软件包名" "测试版，true，可选，默认为否"

#引入私有扩展脚本
if [ -f "$GITHUB_WORKSPACE/Scripts/PRIVATE.sh" ]; then
	source "$GITHUB_WORKSPACE/Scripts/PRIVATE.sh"
fi

# VIKINGYFY/packages 整仓克隆会再次带入 sing-box。main/owrt 都必须只用 welenwho/packages 的核心。
retain_package_source "sing-box" "./package/sbproxy" "https://github.com/welenwho/packages/releases/download/"
