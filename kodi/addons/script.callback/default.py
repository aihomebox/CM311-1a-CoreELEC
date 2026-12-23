import xbmc
import os
import subprocess
import sys

nandscript = '/usr/sbin/callback'

if os.path.exists(nandscript) and os.access(nandscript, os.X_OK):
    xbmc.executebuiltin('Notification(正在消除黑屏卡顿现象, 请稍等...)')
    # 后台跑，不阻塞 Kodi
    subprocess.Popen([nandscript], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.sync()
else:
    xbmc.executebuiltin('Notification(rebootfromnand, 不存在或无执行权限)')

sys.exit()

