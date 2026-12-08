#!/usr/bin/env python3
"""不靠 Finder 產生 dmg 的 .DS_Store（視窗大小、圖示位置、背景圖），做法跟 dmgbuild 一樣。
Finder 寫出來的 .DS_Store 會夾帶這台機器的資訊（暫存路徑、磁碟名稱、volume UUID），這裡從零寫，
背景圖的 alias 只指向掛載後的 /Volumes/<名稱>/.background/background.tiff。
由 scripts/make-dmg.sh --update-template 呼叫（會建 venv 裝 ds_store、mac_alias），volume 要先掛載好。
  dmg-template.py <mount point> <輸出檔> <視窗寬> <視窗高> <app 名稱> <app x> <app y> <Applications x> <Applications y>
"""
import sys

from ds_store import DSStore
from mac_alias import Alias

mount, output, win_w, win_h, app_name, app_x, app_y, apps_x, apps_y = sys.argv[1:]
win_w, win_h, app_x, app_y, apps_x, apps_y = map(int, (win_w, win_h, app_x, app_y, apps_x, apps_y))
TITLE_BAR = 32  # 標題列不算在內容裡，跟 make-dmg.sh 一致

alias = Alias.for_file(f"{mount}/.background/background.tiff").to_bytes()

with DSStore.open(output, "w+") as d:
    d["."]["vSrn"] = ("long", 1)
    d["."]["icvl"] = ("type", b"icnv")
    d["."]["bwsp"] = {
        "ShowStatusBar": False,
        "ShowPathbar": False,
        "ShowToolbar": False,
        "ShowTabView": False,
        "ShowSidebar": False,
        "ContainerShowSidebar": False,
        "SidebarWidth": 0,
        "PreviewPaneVisibility": False,
        "WindowBounds": f"{{{{200, 120}}, {{{win_w}, {win_h + TITLE_BAR}}}}}",
    }
    d["."]["icvp"] = {
        "viewOptionsVersion": 1,
        "backgroundType": 2,
        "backgroundImageAlias": alias,
        "backgroundColorRed": 1.0,
        "backgroundColorGreen": 1.0,
        "backgroundColorBlue": 1.0,
        "gridOffsetX": 0.0,
        "gridOffsetY": 0.0,
        "gridSpacing": 100.0,
        "arrangeBy": "none",
        "showIconPreview": True,
        "showItemInfo": False,
        "labelOnBottom": True,
        "textSize": 13.0,
        "iconSize": 128.0,
        "scrollPositionX": 0.0,
        "scrollPositionY": 0.0,
    }
    d[app_name]["Iloc"] = (app_x, app_y)
    d["Applications"]["Iloc"] = (apps_x, apps_y)
    # 有開「顯示隱藏檔」的 Finder 會把這個排進視窗；移到視窗外。
    d[".background"]["Iloc"] = (win_w + 200, 100)
