#!/bin/sh
set -eu

data_dir=$1
source_image=$(/usr/bin/osascript -l JavaScript <<'JXA'
ObjC.import("AppKit");

function run() {
    const application = $.NSApplication.sharedApplication;
    application.setActivationPolicy($.NSApplicationActivationPolicyAccessory);
    application.activateIgnoringOtherApps(true);

    const panel = $.NSOpenPanel.openPanel;
    panel.title = "Choose a Tern wallpaper";
    panel.allowedFileTypes = ["public.image"];
    panel.allowsMultipleSelection = false;
    panel.canChooseDirectories = false;

    return panel.runModal === $.NSModalResponseOK ? ObjC.unwrap(panel.URL.path) : "";
}
JXA
)
[ -n "$source_image" ] || exit 2

/bin/mkdir -p "$data_dir"
work_dir=$(/usr/bin/mktemp -d "$data_dir/.wallpaper.XXXXXX")
trap '/bin/rm -f "$work_dir/image.jpeg"; /bin/rmdir "$work_dir"' EXIT

jpeg="$work_dir/image.jpeg"
dimensions=$(/usr/bin/sips -g pixelWidth -g pixelHeight "$source_image")
if printf '%s\n' "$dimensions" | /usr/bin/awk '/pixel(Width|Height):/ && $2+0 > 2048 { oversized=1 } END { exit !oversized }'; then
    set -- -Z 2048
else
    set --
fi
/usr/bin/sips "$@" -s format jpeg -s formatOptions 80 "$source_image" --out "$jpeg" >/dev/null
size=$(/usr/bin/stat -f %z "$jpeg")
if [ "$size" -eq 0 ] || [ "$size" -gt 2097152 ]; then
    echo "Could not prepare the wallpaper. Choose a smaller image." >&2
    exit 1
fi

/bin/mv -f "$jpeg" "$data_dir/wallpaper.jpeg"
