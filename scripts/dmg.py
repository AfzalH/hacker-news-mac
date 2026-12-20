# Run from the project root using uvx dmgbuild -s scripts/dmg.py "Hacker News" dist/Hacker-News-1.0.dmg
app = "dist/Hacker News.app"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/Icon.icns"
format = "UDZO"
window_rect = ((180, 160), (640, 240))
icon_size = 108
text_size = 14
icon_locations = {"Hacker News.app": (150, 110), "Applications": (490, 110)}
background = "builtin-arrow"
show_toolbar = False
show_status_bar = False
show_sidebar = False
