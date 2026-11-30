local TRANSPARENCY_KEY = "transparency"
local DEFAULT_TRANSPARENCY = 75
local MAX_IMAGE_BYTES = 2 * 1024 * 1024
local imagePath = tern.plugin.data .. "/wallpaper.jpeg"
local selectingImage = false

local function transparency()
    local ok, value = pcall(tern.kv.get, TRANSPARENCY_KEY)
    if ok and type(value) == "number" and value >= 0 and value <= 100 then
        return value
    end
    return DEFAULT_TRANSPARENCY
end

local function applyWallpaper()
    local opacity = transparency()
    if opacity == 100 then
        tern.css("wallpaper-settings", ".tn-pane:not(.file) > .tn-body > .tv { background-image: none; }")
        return
    end

    local imageRule = ""
    if tern.fs.exists(imagePath) then
        local ok, jpeg = pcall(tern.fs.read, imagePath, MAX_IMAGE_BYTES)
        if ok and jpeg:sub(1, 3) == string.char(255, 216, 255) then
            imageRule = '--wallpaper-image: url("data:image/jpeg;base64,' .. tern.base64.encode(jpeg) .. '");'
        else
            tern.log.warn("Could not read the saved wallpaper JPEG")
        end
    end

    local sheet = string.format(
        ":root { --wallpaper-shade: rgb(from var(--tv-bg) r g b / %.2f%%); %s }",
        opacity,
        imageRule
    )
    tern.css("wallpaper-settings", sheet)
end

tern.command({
    id = "choose-image",
    title = "Wallpaper: Choose Image…",
    group = "Wallpaper",
    run = function(cx)
        if tern.runtime.os ~= "macos" then
            cx:toast("info", "Wallpaper file selection is available on macOS")
            return
        end
        if selectingImage then
            return
        end

        local ok, err = pcall(tern.process.run, {
            "/bin/sh",
            tern.plugin.dir .. "/choose-image.sh",
            tern.plugin.data,
        }, { timeout_ms = 300000 }, function(result, callbackCx)
            selectingImage = false
            if result.status == 2 then
                return
            end
            if result.status == 0 then
                applyWallpaper()
                callbackCx:toast("success", "Wallpaper image updated")
            else
                local detail = result.stderr:match("[^\r\n]+")
                callbackCx:toast("error", "Could not update wallpaper", detail)
            end
        end)
        if ok then
            selectingImage = true
        else
            cx:toast("error", "Could not open the image picker", tostring(err))
        end
    end,
})

tern.command({
    id = "set-transparency",
    title = "Wallpaper: Set Transparency…",
    group = "Wallpaper",
    run = function(cx)
        cx:prompt({
            value = tostring(transparency()),
            placeholder = "Wallpaper transparency (0–100%)",
            action = "apply",
        }):next(function(text, promptError, callbackCx)
            if promptError then
                callbackCx:toast("error", "Could not open transparency settings", promptError)
                return
            end
            if text == nil then
                return
            end

            local value = tonumber((text:gsub("%%%s*$", "")))
            if value == nil or not (value >= 0 and value <= 100) then
                callbackCx:toast("error", "Enter a transparency from 0 to 100")
                return
            end

            local ok, err = pcall(tern.kv.set, TRANSPARENCY_KEY, value)
            if not ok then
                callbackCx:toast("error", "Could not save wallpaper transparency", tostring(err))
                return
            end
            applyWallpaper()
        end)
    end,
})

applyWallpaper()
