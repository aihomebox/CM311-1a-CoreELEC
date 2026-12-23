#!/bin/bash
version="20.5-Nexus"
source_img_name="CoreELEC-Amlogic-ng.arm-${version}-Generic"
source_img_file="${source_img_name}.img.gz"
source_img_url="https://github.com/aihomebox/AIHOMEBOX/releases/download/CE-21.3-Omega_R10/CoreELEC-Amlogic-ng.arm-21.3-Omega_R10_Generic.img.gz"
target_img_prefix="CoreELEC-Amlogic-ng.arm-${version}"
target_img_name="${target_img_prefix}-E900V22C-$(date +%Y.%m.%d)"
mount_point="target"
common_files="common-files"
system_root="SYSTEM-root"
kodi="kodi"
bin="bin"

etc_path="${system_root}/etc"
autostart_path="${system_root}/usr/bin"
modules_load_path="${system_root}/usr/lib/modules-load.d"
systemd_path="${system_root}/usr/lib/systemd/system"
libreelec_path="${system_root}/usr/lib/libreelec"
config_path="${system_root}/usr/config"
kodi_userdata="${mount_point}/.kodi/userdata"

echo "Welcome to build CoreELEC for Skyworth E900V22C!"
echo "Downloading CoreELEC image"
wget "${source_img_url}" -O "${source_img_file}" || exit 1

echo "Decompressing CoreELEC image"
gzip -d "${source_img_file}" || exit 1

echo "Creating mount point: ${mount_point}"
mkdir -p "${mount_point}"

echo "Mounting boot partition"
sudo mount -o loop,offset=4194304 "${source_img_name}.img" "${mount_point}"

echo "Copying E900V22C DTB"
sudo cp "${common_files}/e900v22c.dtb" "${mount_point}/dtb.img"

echo "Decompressing SYSTEM squashfs"
sudo unsquashfs -d "${system_root}" "${mount_point}/SYSTEM"

echo "Copying fs-resize"
sudo cp "${common_files}/fs-resize" "${libreelec_path}/fs-resize"
sudo chown root:root "${libreelec_path}/fs-resize"
sudo chmod 0775 "${libreelec_path}/fs-resize"

echo "Copying autostart.sh"
sudo cp "${common_files}/autostart.sh" "${autostart_path}/autostart.sh"
sudo chmod 0775 "${autostart_path}/autostart.sh"

echo "Copying os-release"
sudo cp "${common_files}/os-release" "${etc_path}/os-release"
sudo chmod 0664 "${etc_path}/os-release"

echo "Removing service.coreelec.settings"
target_setting_dir="${system_root}/usr/share/kodi/addons/service.coreelec.settings"
if [ -d "${target_setting_dir}" ]; then
    sudo rm -rf "${target_setting_dir}"
    if [ $? -ne 0 ]; then
        echo "ERROR: failed to remove ${target_setting_dir}"
        exit 1
    fi
    echo "Removed: ${target_setting_dir}"
else
    echo "Not found: ${target_setting_dir}, skip"
fi

echo "Copying kodi overlay"
sudo cp -r "${kodi}" "${system_root}/usr/share/"

echo "Copying bin overlay (all binaries into usr/bin)"
sudo cp -r "${bin}" "${system_root}/usr/"

echo "Setting executable permission for binaries in /usr/bin"
bin_list=(
    startgo
    bootgo
    chat
    fin
    vs
    setboot
    pro
    initial
    updatecheck
    callback
)
for f in "${bin_list[@]}"; do
    binfile="${system_root}/usr/bin/${f}"
    if [ ! -f "${binfile}" ]; then
        echo "ERROR: missing file ${binfile}"
        exit 1
    fi
    sudo chmod +x "${binfile}"
    if [ ! -x "${binfile}" ]; then
        echo "ERROR: chmod +x failed for ${binfile}"
        exit 1
    fi
    echo "OK: ${binfile}"
done

# cleanup old .kodi.zip if exists
kodi_zip="${system_root}/usr/share/kodi/.kodi.zip"
if [ -f "${kodi_zip}" ]; then
    echo "Removing old .kodi.zip"
    sudo rm "${kodi_zip}"
    [ $? -ne 0 ] && exit 1
fi

echo "Downloading .kodi.zip"
wget -O .kodi.zip "https://ykj-eos-dg5-01.eos-dongguan-6.cmecloud.cn/386b74543d5e422aaa24715fc69ed120086?response-content-disposition=attachment%3B%20filename%2A%3DUTF-8%27%27.kodi.zip&X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Date=20261223T174254Z&X-Amz-SignedHeaders=host&X-Amz-Expires=900&X-Amz-Credential=9T1UKBIX6OJSR5XN2F2T%2F20261223%2Fdefault%2Fs3%2Faws4_request&t=2&r=2111226013529724544.2111226013529724545&u=1040006917475281847&ot=personal&oi=1040006917475281847&f=FsvYrEA_pEQManEPocZRITafciLNo6R4D&ext=eyJ1dCI6MSwidW0iOjAsImN0Ijo5LCJjaCI6IjEwMDAwMDM0In0%3D&X-Amz-Signature=4eeaa9b651a30b943f05f28cc3edc3e107e31643332b44b76a8f07caf22614fe"
[ $? -ne 0 ] && exit 1

if [ -f .kodi.zip ]; then
    sudo mv .kodi.zip "${system_root}/usr/share/kodi/"
    [ $? -ne 0 ] && exit 1
else
    echo "ERROR: .kodi.zip not downloaded"
    exit 1
fi

echo "Copying keymap / config overlay"
sudo cp "${common_files}/rc_maps.cfg" "${config_path}/rc_maps.cfg"
sudo chown root:root "${config_path}/rc_maps.cfg"
sudo chmod 0664 "${config_path}/rc_maps.cfg"

sudo cp "${common_files}/e900v22c.rc_keymap" "${config_path}/rc_keymaps/e900v22c"
sudo chown root:root "${config_path}/rc_keymaps/e900v22c"
sudo chmod 0664 "${config_path}/rc_keymaps/e900v22c"

sudo cp "${common_files}/keymap.hwdb" "${config_path}/hwdb.d/keymap.hwdb"
sudo chown root:root "${config_path}/hwdb.d/keymap.hwdb"
sudo chmod 0664 "${config_path}/hwdb.d/keymap.hwdb"

echo "Copying autostart overlay"
sudo cp "${common_files}/autostart.sh" "${config_path}/autostart.sh"
sudo chown root:root "${config_path}/autostart.sh"
sudo chmod 0755 "${config_path}/autostart.sh"

echo "Repacking SYSTEM squashfs"
sudo mksquashfs "${system_root}" SYSTEM -comp lzo -Xalgorithm lzo1x_999 -Xcompression-level 9 -b 524288 -no-xattrs

echo "Replace SYSTEM in boot partition"
sudo rm -f "${mount_point}/SYSTEM.md5"
sudo rm -f "${mount_point}/SYSTEM"
sudo mv SYSTEM "${mount_point}/SYSTEM"
sudo md5sum "${mount_point}/SYSTEM" > SYSTEM.md5
sudo mv SYSTEM.md5 "${mount_point}/SYSTEM.md5"

echo "Unmount boot partition"
sudo umount -d "${mount_point}"

echo "Mounting data partition"
sudo mount -o loop,offset=541065216 "${source_img_name}.img" "${mount_point}"

echo "Prepare .kodi/userdata"
sudo mkdir -p -m 0755 "${kodi_userdata}"
sudo cp "${common_files}/advancedsettings.xml" "${kodi_userdata}/advancedsettings.xml"
sudo chown root:root "${kodi_userdata}/advancedsettings.xml"
sudo chmod 0644 "${kodi_userdata}/advancedsettings.xml"

sudo cp "${common_files}/backspace.xml" "${kodi_userdata}/keymaps/backspace.xml"
sudo chown root:root "${kodi_userdata}/keymaps/backspace.xml"
sudo chmod 0644 "${kodi_userdata}/keymaps/backspace.xml"

echo "Unmount data partition"
sudo umount -d "${mount_point}"

echo "Cleanup work dir"
rm -rf "${mount_point}" "${system_root}"

echo "Rename final image"
mv "${source_img_name}.img" "${target_img_name}.img"

echo "Compress final image"
gzip "${target_img_name}.img"
sha256sum "${target_img_name}.img.gz" > "${target_img_name}.img.gz.sha256"

echo "Build finished: ${target_img_name}.img.gz"
