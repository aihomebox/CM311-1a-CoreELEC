import os
import socket
import threading
import urllib.request

import xbmc
import xbmcgui
import xbmcvfs

from http_server import (
    get_cloud_tips,
    check_md5,
    run_http_server,
    stop_http_server,
)


def check_internet():
    try:
        response = os.system(
            "ping -c 1 -W 2 www.baidu.com >/dev/null 2>&1"
        )
        return response == 0
    except Exception as e:
        print(f"check_internet failed: {e}")
        return False


def get_local_ip():
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.connect(("8.8.8.8", 80))
        local_ip = sock.getsockname()[0]
        sock.close()
        return local_ip
    except Exception as e:
        print(f"Error getting local IP address: {e}")
        return "127.0.0.1"


def read_vkey_from_config():
    config_path = xbmcvfs.translatePath(
        "special://userdata/userconfig/npc.conf"
    )
    try:
        with open(config_path, "r", encoding="utf-8") as f:
            for line in f.readlines():
                if line.startswith("vkey="):
                    return line.split("=", 1)[1].strip()
    except Exception as e:
        print(f"Error reading vkey config: {e}")
    return None


def read_cd2_from_config():
    config_path = xbmcvfs.translatePath("special://userdata/Version")
    try:
        with open(config_path, "r", encoding="utf-8") as f:
            for line in f.readlines():
                if line.startswith("cd2="):
                    return line.split("=", 1)[1].strip()
    except Exception as e:
        print(f"Error reading CD2 version: {e}")
    return None


def read_openlist_from_config():
    config_path = xbmcvfs.translatePath("special://userdata/Version")
    try:
        with open(config_path, "r", encoding="utf-8") as f:
            for line in f.readlines():
                if line.startswith("openlist="):
                    return line.split("=", 1)[1].strip()
    except Exception as e:
        print(f"Error reading OpenList version: {e}")
    return None


def read_path_from_config():
    config_path = xbmcvfs.translatePath(
        "special://userdata/cdisklist.txt"
    )
    try:
        with open(config_path, "r", encoding="utf-8") as f:
            for line in f.readlines():
                values = line.split()
                if values:
                    return values
    except Exception as e:
        print(f"Error reading cdisklist: {e}")
    return []


class CustomQRDialog(xbmcgui.WindowXMLDialog):
    def __init__(self, *args, **kwargs):
        super().__init__(*args)
        self.qr_code_url = kwargs.get("qr_code_url")
        self.cd2 = kwargs.get("cd2")
        self.openlist = kwargs.get("openlist")
        self.catalogue = kwargs.get("catalogue")
        self.local_ip = get_local_ip()

    def onInit(self):
        try:
            self.getControl(100).setImage(self.qr_code_url)
        except Exception as e:
            print(f"设置二维码图片失败: {e}")

        self.set_control_text(101, "扫描二维码登陆CD2（挂载云盘）")
        self.set_control_text(
            102,
            f"IP地址: {self.local_ip}",
        )
        self.set_control_text(
            103,
            "或者浏览器输入IP地址（登录设备需在同一网段）",
        )
        self.set_control_text(
            104,
            f"CD2版本号：{self.cd2 or '未知'}\n",
        )
        self.set_control_text(
            105,
            f"OpenList版本号：{self.openlist or '未知'}",
        )
        self.set_control_text(
            106,
            f"OpenList地址：{self.local_ip}:5244\n"
            "    用户名：admin 密码：1234",
        )
        self.set_control_text(
            108,
            f"已挂载的云盘：{' '.join(self.catalogue or [])}",
        )

    def set_control_text(self, control_id, text):
        try:
            self.getControl(control_id).setLabel(text)
        except Exception as e:
            print(f"设置控件 {control_id} 失败: {e}")


def get_qr_code_url():
    local_ip = get_local_ip()
    if not local_ip:
        return None

    base_url = f"http://{local_ip}"

    qr_services = [
        f"https://qun.qq.com/qrcode/index?data={base_url}",
        f"https://api.pwmqr.com/qrcode/create/?url={base_url}",
        f"https://api.qrserver.com/v1/create-qr-code/?size=150x150&data={base_url}",
    ]

    for qr_code_url in qr_services:
        try:
            request = urllib.request.Request(
                qr_code_url,
                headers={"User-Agent": "Mozilla/5.0"},
            )
            with urllib.request.urlopen(request, timeout=8) as response:
                if response.getcode() == 200:
                    return qr_code_url
        except Exception as e:
            print(f"二维码接口失败: {qr_code_url}, {e}")

    return None


def main():
    server_thread = None

    try:
        server_thread = threading.Thread(
            target=run_http_server,
            name="plugin-clouddrive-http",
            daemon=True,
        )
        server_thread.start()

        dialog = xbmcgui.Dialog()

        if not check_internet():
            local_ip = get_local_ip()
            dialog.ok(
                "网络问题",
                f"您的设备未联网，设备IP：{local_ip}",
            )
            return

        qr_code_url = get_qr_code_url()
        if not qr_code_url:
            dialog.ok(
                "二维码获取失败",
                "无法获取二维码，请检查网络和接口设置。",
            )
            return

        vkey = read_vkey_from_config()
        cd2 = read_cd2_from_config()
        openlist = read_openlist_from_config()
        catalogue = read_path_from_config()

        if check_md5():
            get_cloud_tips()
        else:
            print("文件的MD5值不匹配，停止执行网盘状态检测。")

        script_path = xbmcvfs.translatePath(
            "special://home/addons/plugin.clouddrive/"
        )
        xml_filename = "dialog_layout.xml"
        default_skin = "Default"
        default_res = "1080i"

        dialog_window = CustomQRDialog(
            xml_filename,
            script_path,
            default_skin,
            default_res,
            qr_code_url=qr_code_url,
            vkey=vkey,
            cd2=cd2,
            openlist=openlist,
            catalogue=catalogue,
        )
        dialog_window.doModal()
        del dialog_window

    except Exception as e:
        print(f"plugin.clouddrive main error: {e}")
        xbmcgui.Dialog().ok(
            "云盘插件异常",
            str(e),
        )
    finally:
        try:
            stop_http_server()
        except Exception as e:
            print(f"停止 HTTP 服务失败: {e}")

        if server_thread and server_thread.is_alive():
            server_thread.join(timeout=3)


if __name__ == "__main__":
    main()
