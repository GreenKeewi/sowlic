# Layout of the installer window, for dmgbuild. Keep in step with Installer in art/render.swift.
app = defines["app"]  # noqa: F821 (dmgbuild provides `defines`)
files = [app]
symlinks = {"Applications": "/Applications"}
icon = "assets/AppIcon.icns"
background = "assets/installer.tiff"
format = "ULFO"
window_rect = ((240, 180), (660, 400))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 112
text_size = 13
icon_locations = {"Sowlic.app": (180, 212), "Applications": (480, 212)}
