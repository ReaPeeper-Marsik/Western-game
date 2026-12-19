-- ==========================================
-- WESTERN GAME — GROUNDED, WIND & LIVING WORLD
-- ==========================================

local sw, sh = 1280, 720
local uiScale = 1
local fontTitle, fontUI
local musicSource
local floorShader

local skyImage
local imgCactus1, imgCactus2, imgStone, imgTumble
local fallbackCactus, fallbackRock, fallbackTumble

local worldSize = 48
local worldTime = 0

-- Цвет дымки на горизонте (песок и спрайты растворяются в нём)
local HAZE = { 0.86, 0.74, 0.56 }

-- Единое направление ветра (туда плывут облака, пыль и перекати-поле)
local wind = {
    x = 1.0,
    y = 0.35,
    skySpeed = 0.012 -- скорость дрейфа скайбокса
}
local skyScroll = 0

local player = {
    x = 24.0, y = 24.0,
    vx = 0, vy = 0,
    angle = 0.2,
    pitch = 0,
    maxPitch = math.rad(30),
    bobTimer = 0,
    bobAmount = 0,
    bobEnabled = false,
    moveSpeed = 3.4,
    -- accel = moveSpeed * friction, иначе из-за трения игрок
    -- никогда не разгоняется до moveSpeed (было ~1.3 вместо 3.4)
    accel = 3.4 * 18.0,
    friction = 18.0,
    turnSpeed = 1.85,
    pitchSpeed = 1.35,
    mouseSens = 0.0011,
    fov = math.rad(78)
}

local props = {}
local tumbleweeds = {}
local dustMotes = {}

-- Параметры камеры текущего кадра
local cam = { dirX = 1, dirY = 0, planeX = 0, planeY = 1, invDet = 1, horizonY = 0 }

local function clamp(v, a, b)
    return math.max(a, math.min(b, v))
end

-- ==========================================
-- ГЕНЕРАЦИЯ МИРА
-- ==========================================

local function seedDesert()
    props = {}

    local attempts = 0
    while #props < 40 and attempts < 800 do
        attempts = attempts + 1
        local x = 3 + math.random() * (worldSize - 6)
        local y = 3 + math.random() * (worldSize - 6)

        local ok = (x - player.x) ^ 2 + (y - player.y) ^ 2 > 14
        if ok then
            -- объекты не должны налезать друг на друга
            for _, q in ipairs(props) do
                if (x - q.x) ^ 2 + (y - q.y) ^ 2 < 1.5 then
                    ok = false
                    break
                end
            end
        end

        if ok then
            local roll = math.random()
            local kind = "cactus1"
            local radius = 0.35
            local scale = 0.85 + math.random() * 0.50

            if roll < 0.36 then
                kind = "cactus1"
            elseif roll < 0.72 then
                kind = "cactus2"
            else
                kind = "stone"
                radius = 0.55
                scale = 0.50 + math.random() * 0.75
            end

            props[#props + 1] = {
                x = x,
                y = y,
                kind = kind,
                scale = scale,
                radius = radius,
                flip = (math.random() > 0.5) and -1 or 1,
                swayOffset = math.random() * math.pi * 2
            }
        end
    end

    tumbleweeds = {}
    for i = 1, 8 do
        tumbleweeds[#tumbleweeds + 1] = {
            x = math.random() * worldSize,
            y = math.random() * worldSize,
            speed = 0.9 + math.random() * 0.8,
            rot = math.random() * math.pi * 2,
            spin = 2.6 + math.random() * 1.4,
            scale = 0.35 + math.random() * 0.25,
            hopPhase = math.random() * math.pi * 2
        }
    end

    -- Лёгкие пылинки/песчинки в воздухе
    dustMotes = {}
    for i = 1, 55 do
        dustMotes[#dustMotes + 1] = {
            x = math.random() * sw,
            y = math.random() * sh,
            size = 1 + math.random() * 2.2,
            speed = 35 + math.random() * 55,
            alpha = 0.14 + math.random() * 0.22
        }
    end
end

-- ==========================================
-- РЕСУРСЫ
-- ==========================================

local function safeLoadImage(path)
    if love.filesystem.getInfo(path) then
        local ok, img = pcall(love.graphics.newImage, path)
        if ok and img then
            img:setFilter("linear", "linear")
            return img
        end
    end
    return nil
end

local function buildFallbackSprites()
    fallbackCactus = love.graphics.newCanvas(128, 192)
    love.graphics.setCanvas(fallbackCactus)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setColor(0.18, 0.48, 0.22)
    love.graphics.rectangle("fill", 52, 16, 24, 168, 10)
    love.graphics.rectangle("fill", 24, 72, 18, 56, 8)
    love.graphics.rectangle("fill", 24, 114, 34, 14, 7)
    love.graphics.rectangle("fill", 86, 56, 18, 58, 8)
    love.graphics.rectangle("fill", 70, 100, 34, 14, 7)
    love.graphics.setCanvas()

    fallbackRock = love.graphics.newCanvas(128, 96)
    love.graphics.setCanvas(fallbackRock)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setColor(0.52, 0.39, 0.30)
    love.graphics.polygon("fill", 18, 82, 14, 56, 36, 26, 74, 22, 108, 42, 114, 76, 90, 86)
    love.graphics.setCanvas()

    fallbackTumble = love.graphics.newCanvas(64, 64)
    love.graphics.setCanvas(fallbackTumble)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setColor(0.62, 0.46, 0.26)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", 32, 32, 22)
    love.graphics.circle("line", 32, 32, 12)
    love.graphics.line(10, 32, 54, 32)
    love.graphics.line(32, 10, 32, 54)
    love.graphics.setLineWidth(1)
    love.graphics.setCanvas()

    love.graphics.setColor(1, 1, 1)
end

-- ==========================================
-- МУЗЫКА
-- ==========================================

local function generateCowboyMusic()
    local sampleRate = 44100
    local bpm = 108
    local beatDur = 60 / bpm
    local beats = 16
    local totalDur = beatDur * beats
    local totalSamples = math.floor(sampleRate * totalDur)
    local soundData = love.sound.newSoundData(totalSamples, sampleRate, 16, 1)

    local bassSeq = {82.41, 82.41, 123.47, 82.41, 98.00, 98.00, 146.83, 98.00, 110.00, 110.00, 164.81, 110.00, 123.47, 110.00, 98.00, 82.41}
    local leadSeq = {329.63, 0, 392.00, 440.00, 493.88, 0, 440.00, 392.00, 329.63, 293.66, 329.63, 0, 246.94, 293.66, 329.63, 0}

    for i = 0, totalSamples - 1 do
        local t = i / sampleRate
        local beatIdx = math.floor(t / beatDur) % beats + 1
        local localT = t % beatDur
        local sample = 0

        local bFreq = bassSeq[beatIdx]
        if bFreq > 0 then
            -- короткая атака убирает щелчок в начале каждой ноты
            local env = math.exp(-localT * 6.5) * math.min(1, localT * 200)
            sample = sample + (math.sin(2 * math.pi * bFreq * t) + 0.35 * math.sin(4 * math.pi * bFreq * t)) * env * 0.22
        end
        local lFreq = leadSeq[beatIdx]
        if lFreq > 0 then
            local env = math.exp(-localT * 4.0) * math.min(1, localT * 60)
            local vib = 1 + 0.005 * math.sin(2 * math.pi * 5.5 * t)
            sample = sample + (math.sin(2 * math.pi * lFreq * vib * t) + 0.25 * math.sin(4 * math.pi * lFreq * vib * t)) * env * 0.12
        end
        soundData:setSample(i, math.max(-0.9, math.min(0.9, sample)))
    end

    local source = love.audio.newSource(soundData, "static")
    source:setLooping(true)
    source:setVolume(0.5)
    return source
end

local function loadCustomMusic()
    local preferred = {
        "music/western.ogg", "music/western.mp3", "music/western.wav",
        "music/music.ogg",   "music/music.mp3",   "music/music.wav",
    }
    for _, path in ipairs(preferred) do
        if love.filesystem.getInfo(path) then
            local ok, src = pcall(love.audio.newSource, path, "stream")
            if ok and src then
                src:setLooping(true)
                src:setVolume(0.6)
                return src
            end
        end
    end
    if love.filesystem.getInfo("music") then
        for _, item in ipairs(love.filesystem.getDirectoryItems("music")) do
            local lower = item:lower()
            if lower:match("%.ogg$") or lower:match("%.mp3$") or lower:match("%.wav$") then
                local ok, src = pcall(love.audio.newSource, "music/" .. item, "stream")
                if ok and src then
                    src:setLooping(true)
                    src:setVolume(0.6)
                    return src
                end
            end
        end
    end
    return generateCowboyMusic()
end

-- ==========================================
-- ШРИФТЫ (PT Serif: поддерживает кириллицу)
-- ==========================================

local FONT_DIRS = { "font/", "fonts/", "" }

local function findFontFile(names)
    for _, dir in ipairs(FONT_DIRS) do
        for _, name in ipairs(names) do
            local path = dir .. name
            if love.filesystem.getInfo(path, "file") then
                return path
            end
        end
    end
    return nil
end

local function loadFonts()
    uiScale = math.max(0.8, sh / 720)

    local regular = findFontFile({ "PTSerif-Regular.ttf", "western.ttf", "font.ttf" })
    local bold = findFontFile({ "PTSerif-Bold.ttf" }) or regular

    local function make(path, size)
        size = math.floor(size * uiScale + 0.5)
        if path then
            local ok, f = pcall(love.graphics.newFont, path, size)
            if ok and f then return f end
        end
        return love.graphics.newFont(size)
    end

    fontTitle = make(bold, 28)
    fontUI = make(regular, 16)
end

-- ==========================================
-- ШЕЙДЕР ПЕСКА (пол считается на GPU попиксельно)
-- ==========================================

local FLOOR_SHADER_CODE = [[
uniform float horizon;
uniform float halfH;
uniform float screenW;
uniform vec2 camPos;
uniform vec2 camDir;
uniform vec2 camPlane;
uniform vec3 haze;

vec4 effect(vec4 color, Image tex, vec2 texUV, vec2 sc)
{
    float p = max(sc.y - horizon, 1.0);
    float rowDist = halfH / p;
    float camX = sc.x / screenW * 2.0 - 1.0;
    vec2 w = camPos + rowDist * (camDir + camPlane * camX);

    float fog = clamp(rowDist / 26.0, 0.0, 1.0);
    float detail = 1.0 - smoothstep(6.0, 18.0, rowDist);

    float dune = sin(w.x * 0.65 + w.y * 0.35) * 0.6 + cos(w.y * 1.4 - w.x * 0.5) * 0.4;

    vec3 sand = vec3(0.84, 0.67, 0.45);
    sand = mix(sand, vec3(0.93, 0.80, 0.58), smoothstep(0.25, 0.80, dune) * 0.45 * detail);
    sand = mix(sand, vec3(0.60, 0.44, 0.27), (1.0 - smoothstep(-0.90, -0.35, dune)) * 0.40 * detail);

    float g = fract(sin(dot(floor(w * 14.0), vec2(12.9898, 78.233))) * 43758.5453);
    sand *= 1.0 + (g - 0.5) * 0.07 * detail;

    sand = mix(sand, haze, pow(fog, 1.3) * 0.85);
    return vec4(sand, 1.0);
}
]]

local function buildFloorShader()
    local ok, shader = pcall(love.graphics.newShader, FLOOR_SHADER_CODE)
    if ok and shader then
        floorShader = shader
    else
        floorShader = nil
    end
end

-- ==========================================
-- ОТРИСОВКА
-- ==========================================

-- Скайбокс плывёт в сторону ветра / перекати-поля
local function drawSeamlessSkybox(horizonY)
    local topY = math.min(0, horizonY - sh * 0.85)
    local skyHeight = math.max(sh, horizonY - topY + 60)

    if not skyImage then
        -- запасное небо: простой градиент
        local bands = 24
        for i = 0, bands - 1 do
            local t = i / (bands - 1)
            love.graphics.setColor(0.36 + 0.30 * t, 0.62 + 0.16 * t, 0.92 + 0.04 * t)
            love.graphics.rectangle("fill", 0, topY + skyHeight * i / bands, sw, skyHeight / bands + 1)
        end
        return
    end

    local iw, ih = skyImage:getDimensions()
    local spanW = sw * 2.0
    local wrap = ((player.angle / (2 * math.pi)) - skyScroll) % 1
    local offset = math.floor(-(wrap * spanW) % spanW)

    love.graphics.setColor(1, 1, 1)
    local sy = skyHeight / ih
    local sx = spanW / iw

    love.graphics.draw(skyImage, offset - spanW, topY, 0, sx, sy)
    love.graphics.draw(skyImage, offset,         topY, 0, sx, sy)
    love.graphics.draw(skyImage, offset + spanW, topY, 0, sx, sy)
end

local function drawSandRelief()
    local horizonY = cam.horizonY
    local startY = math.max(0, math.floor(horizonY))
    if startY >= sh then return end

    if floorShader then
        floorShader:send("horizon", horizonY)
        floorShader:send("halfH", 0.5 * sh)
        floorShader:send("screenW", sw)
        floorShader:send("camPos", { player.x, player.y })
        floorShader:send("camDir", { cam.dirX, cam.dirY })
        floorShader:send("camPlane", { cam.planeX, cam.planeY })
        floorShader:send("haze", HAZE)

        love.graphics.setShader(floorShader)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("fill", 0, startY, sw, sh - startY)
        love.graphics.setShader()
        return
    end

    -- Запасной вариант без шейдера: полосы с дымкой
    local rowStep = 4
    for y = startY, sh - 1, rowStep do
        local p = math.max(1, (y + rowStep * 0.5) - horizonY)
        local rowDist = (0.5 * sh) / p
        local f = clamp(rowDist / 26, 0, 1) ^ 1.3 * 0.85
        love.graphics.setColor(
            0.84 + (HAZE[1] - 0.84) * f,
            0.67 + (HAZE[2] - 0.67) * f,
            0.45 + (HAZE[3] - 0.45) * f
        )
        love.graphics.rectangle("fill", 0, y, sw, rowStep + 1)
    end
end

-- Объект с честной посадкой на землю и тенью.
-- rolling = true: вращение вокруг центра (перекати-поле), hopWorld — высота прыжка
local function drawGroundedSprite(sprite, x, y, scale, flipX, sink, sway, hopWorld, rolling, rot)
    if not sprite then return end
    local rx, ry = x - player.x, y - player.y
    local tx = cam.invDet * (cam.dirY * rx - cam.dirX * ry)
    local ty = cam.invDet * (-cam.planeY * rx + cam.planeX * ry)

    if ty <= 0.35 or ty > 30 then return end

    local screenX = (sw * 0.5) * (1 + tx / ty)
    local groundY = cam.horizonY + (0.5 * sh) / ty -- точная линия касания земли
    local baseH = (sh / ty) * scale
    local swImg, shImg = sprite:getDimensions()
    local aspect = swImg / shImg
    local halfW = baseH * aspect * 0.5

    -- не рисуем то, что целиком за пределами экрана
    if screenX + halfW + baseH < 0 or screenX - halfW - baseH > sw then return end
    if groundY - baseH > sh then return end

    local shadowW = baseH * aspect * 0.42
    local shadowH = math.max(2, shadowW * 0.24)
    local f = clamp(ty / 30, 0, 1)
    local alpha = math.min(1, (30 - ty) / 5)
    local hopPx = (hopWorld or 0) * sh / ty

    -- Контактная и падающая тень на песке (слабее, когда объект в прыжке)
    local shadowFade = 1 - math.min(0.6, hopPx / math.max(1, baseH))
    love.graphics.setColor(0.22, 0.14, 0.06, 0.36 * (1 - f * 0.55) * alpha * shadowFade)
    love.graphics.ellipse("fill", screenX + shadowW * 0.18, groundY, shadowW * shadowFade, shadowH * shadowFade)

    local sx = (baseH / shImg) * (flipX or 1)
    local sy = baseH / shImg

    local drawY, originY
    if rolling then
        originY = shImg * 0.5
        drawY = groundY - baseH * 0.5 - hopPx
    else
        originY = shImg
        drawY = groundY + baseH * (sink or 0.02)
    end

    -- лёгкая тёплая дымка с расстоянием
    love.graphics.setColor(1 - 0.16 * f, 1 - 0.24 * f, 1 - 0.36 * f, alpha)
    love.graphics.draw(
        sprite,
        screenX,
        drawY,
        rot or 0,
        sx,
        sy,
        swImg * 0.5,
        originY,
        sway or 0,
        0
    )
end

local function printShadow(text, x, y, r, g, b, a)
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.print(text, x + 1, y + 1)
    love.graphics.setColor(r or 1, g or 1, b or 1, a or 0.92)
    love.graphics.print(text, x, y)
end

local function printfShadow(text, x, y, limit, r, g, b, a)
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.printf(text, x + 1, y + 1, limit, "left")
    love.graphics.setColor(r or 1, g or 1, b or 1, a or 0.92)
    love.graphics.printf(text, x, y, limit, "left")
end

-- ==========================================
-- LÖVE CALLBACKS
-- ==========================================

function love.load()
    sw, sh = love.graphics.getDimensions()
    love.mouse.setRelativeMode(true)

    -- Генератор случайных чисел инициализируем ОДИН раз
    -- (раньше N дважды за секунду давал одинаковый мир)
    math.randomseed(os.time() + math.floor(love.timer.getTime() * 100000))
    math.random(); math.random(); math.random()

    buildFallbackSprites()
    buildFloorShader()
    skyImage   = safeLoadImage("images/skybox.png") or safeLoadImage("images/sky.png")
    imgCactus1 = safeLoadImage("images/k1.png") or fallbackCactus
    imgCactus2 = safeLoadImage("images/k2.png") or fallbackCactus
    imgStone   = safeLoadImage("images/stone.png") or fallbackRock
    imgTumble  = safeLoadImage("images/pp.png") or fallbackTumble

    seedDesert()
    loadFonts()

    musicSource = loadCustomMusic()
    musicSource:play()
end

function love.resize(w, h)
    sw, sh = w, h
    loadFonts()
end

function love.focus(focused)
    -- отпускаем мышь, когда окно не в фокусе
    love.mouse.setRelativeMode(focused)
end

function love.mousemoved(x, y, dx, dy)
    player.angle = player.angle + dx * player.mouseSens
    player.pitch = math.max(
        -player.maxPitch,
        math.min(player.maxPitch, player.pitch - dy * player.mouseSens)
    )
end

function love.keypressed(key)
    if key == "escape" then
        love.event.quit()
    elseif key == "f11" then
        local isFull = love.window.getFullscreen()
        love.window.setFullscreen(not isFull, "desktop")
        sw, sh = love.graphics.getDimensions()
        loadFonts()
    elseif key == "m" then
        if musicSource:isPlaying() then musicSource:pause() else musicSource:play() end
    elseif key == "b" then
        player.bobEnabled = not player.bobEnabled
    elseif key == "c" then
        player.pitch = 0
    elseif key == "n" then
        seedDesert()
    end
end

function love.update(dt)
    if dt <= 0 then return end
    dt = math.min(dt, 0.05)
    worldTime = worldTime + dt

    -- Облака / скайбокс плывут по направлению ветра
    skyScroll = (skyScroll + wind.skySpeed * dt) % 1

    if love.keyboard.isDown("left") then player.angle = player.angle - player.turnSpeed * dt end
    if love.keyboard.isDown("right") then player.angle = player.angle + player.turnSpeed * dt end
    if love.keyboard.isDown("up", "r") then
        player.pitch = math.min(player.maxPitch, player.pitch + player.pitchSpeed * dt)
    end
    if love.keyboard.isDown("down", "f") then
        player.pitch = math.max(-player.maxPitch, player.pitch - player.pitchSpeed * dt)
    end

    local dirX, dirY = math.cos(player.angle), math.sin(player.angle)
    local rightX, rightY = -dirY, dirX

    local moveX, moveY = 0, 0
    if love.keyboard.isDown("w") then moveX, moveY = moveX + dirX, moveY + dirY end
    if love.keyboard.isDown("s") then moveX, moveY = moveX - dirX, moveY - dirY end
    if love.keyboard.isDown("a") then moveX, moveY = moveX - rightX, moveY - rightY end
    if love.keyboard.isDown("d") then moveX, moveY = moveX + rightX, moveY + rightY end

    local len = math.sqrt(moveX * moveX + moveY * moveY)
    if len > 0 then
        player.vx = player.vx + (moveX / len) * player.accel * dt
        player.vy = player.vy + (moveY / len) * player.accel * dt
    end

    local damp = math.exp(-player.friction * dt)
    player.vx, player.vy = player.vx * damp, player.vy * damp

    local speed = math.sqrt(player.vx * player.vx + player.vy * player.vy)
    if speed > player.moveSpeed then
        player.vx = (player.vx / speed) * player.moveSpeed
        player.vy = (player.vy / speed) * player.moveSpeed
    end

    local nx = player.x + player.vx * dt
    local ny = player.y + player.vy * dt

    -- Коллизии: несколько проходов (чтобы не продавливать соседние объекты)
    -- и гашение скорости, направленной в препятствие
    for _ = 1, 3 do
        nx = clamp(nx, 2, worldSize - 2)
        ny = clamp(ny, 2, worldSize - 2)
        for _, p in ipairs(props) do
            local dx, dy = nx - p.x, ny - p.y
            local minDist = p.radius + 0.35
            local d2 = dx * dx + dy * dy
            if d2 < minDist * minDist and d2 > 0.0001 then
                local d = math.sqrt(d2)
                local nX, nY = dx / d, dy / d
                nx = p.x + nX * minDist
                ny = p.y + nY * minDist
                local vn = player.vx * nX + player.vy * nY
                if vn < 0 then
                    player.vx = player.vx - vn * nX
                    player.vy = player.vy - vn * nY
                end
            end
        end
    end
    nx = clamp(nx, 2, worldSize - 2)
    ny = clamp(ny, 2, worldSize - 2)
    player.x, player.y = nx, ny

    -- Реальная скорость после столкновений (для покачивания камеры)
    speed = math.sqrt(player.vx * player.vx + player.vy * player.vy)

    -- Перекати-поле катится по ветру и слегка подпрыгивает
    local windLen = math.sqrt(wind.x * wind.x + wind.y * wind.y)
    local wx, wy = wind.x / windLen, wind.y / windLen
    for _, tw in ipairs(tumbleweeds) do
        tw.x = tw.x + wx * tw.speed * dt
        tw.y = tw.y + wy * tw.speed * dt
        tw.rot = tw.rot + tw.spin * dt
        tw.hopPhase = tw.hopPhase + dt * 6.5
        -- уходит за край — появляется с наветренной стороны в случайном месте
        if tw.x > worldSize - 1 then
            tw.x = 1
            tw.y = 1 + math.random() * (worldSize - 2)
        end
        if tw.y > worldSize - 1 then
            tw.y = 1
            tw.x = 1 + math.random() * (worldSize - 2)
        end
    end

    -- Пыль дрейфует по ветру относительно взгляда игрока
    local windScreen = wx * rightX + wy * rightY
    local drift = windScreen * 0.9 + 0.1
    for _, m in ipairs(dustMotes) do
        m.x = m.x + m.speed * drift * dt
        m.y = m.y + math.sin(worldTime * 0.9 + m.x * 0.01) * 10 * dt
        if m.x > sw + 10 then
            m.x = -10
            m.y = math.random() * sh
        elseif m.x < -10 then
            m.x = sw + 10
            m.y = math.random() * sh
        end
    end

    if player.bobEnabled and speed > 0.25 then
        player.bobTimer = player.bobTimer + dt * 6
        player.bobAmount = math.sin(player.bobTimer) * 1.4
    else
        player.bobAmount = player.bobAmount * math.exp(-dt * 15)
    end
end

function love.draw()
    love.graphics.clear(0.76, 0.59, 0.37)

    local horizonY = sh * 0.5 + player.bobAmount + math.tan(player.pitch) * (sh * 0.45)
    local dirX, dirY = math.cos(player.angle), math.sin(player.angle)
    local planeLen = math.tan(player.fov * 0.5)
    local planeX, planeY = -dirY * planeLen, dirX * planeLen

    cam.dirX, cam.dirY = dirX, dirY
    cam.planeX, cam.planeY = planeX, planeY
    cam.invDet = 1.0 / (planeX * dirY - dirX * planeY)
    cam.horizonY = horizonY

    drawSeamlessSkybox(horizonY)
    drawSandRelief()

    -- Список видимых объектов, сортировка по настоящей глубине (дальше — раньше)
    local drawList = {}
    for _, p in ipairs(props) do
        local depth = dirX * (p.x - player.x) + dirY * (p.y - player.y)
        if depth > 0.35 and depth < 30 then
            drawList[#drawList + 1] = { kind = p.kind, obj = p, depth = depth }
        end
    end
    for _, tw in ipairs(tumbleweeds) do
        local depth = dirX * (tw.x - player.x) + dirY * (tw.y - player.y)
        if depth > 0.35 and depth < 30 then
            drawList[#drawList + 1] = { kind = "tumble", obj = tw, depth = depth }
        end
    end
    table.sort(drawList, function(a, b) return a.depth > b.depth end)

    for _, item in ipairs(drawList) do
        local o = item.obj
        if item.kind == "cactus1" then
            local sway = math.sin(worldTime * 1.4 + o.swayOffset) * 0.025
            drawGroundedSprite(imgCactus1, o.x, o.y, o.scale * 0.95, o.flip, 0.02, sway, 0, false, 0)
        elseif item.kind == "cactus2" then
            local sway = math.sin(worldTime * 1.2 + o.swayOffset) * 0.025
            drawGroundedSprite(imgCactus2, o.x, o.y, o.scale * 0.95, o.flip, 0.02, sway, 0, false, 0)
        elseif item.kind == "stone" then
            -- Камни чуть «притоплены» в песок
            drawGroundedSprite(imgStone, o.x, o.y, o.scale * 0.48, o.flip, 0.08, 0, 0, false, 0)
        else
            -- Прыжок задаётся в мировых единицах, поэтому масштабируется с расстоянием
            local hop = math.abs(math.sin(o.hopPhase)) * 0.1
            drawGroundedSprite(imgTumble, o.x, o.y, o.scale * 0.35, 1, 0, 0, hop, true, o.rot)
        end
    end

    -- Живая пыль, летящая по ветру
    for _, m in ipairs(dustMotes) do
        love.graphics.setColor(0.95, 0.86, 0.68, m.alpha)
        love.graphics.circle("fill", m.x, m.y, m.size)
    end

    -- Радар
    local rScale = 2.2 * uiScale
    local ox, oy = 20, 20
    love.graphics.setColor(0, 0, 0, 0.35)
    love.graphics.rectangle("fill", ox, oy, worldSize * rScale, worldSize * rScale, 4, 4)
    for _, p in ipairs(props) do
        if p.kind == "stone" then
            love.graphics.setColor(0.65, 0.52, 0.40)
        else
            love.graphics.setColor(0.2, 0.65, 0.28)
        end
        love.graphics.circle("fill", ox + p.x * rScale, oy + p.y * rScale, 2)
    end
    love.graphics.setColor(0.85, 0.7, 0.35, 0.9)
    for _, tw in ipairs(tumbleweeds) do
        love.graphics.circle("fill", ox + tw.x * rScale, oy + tw.y * rScale, 1.5)
    end
    local px, py = ox + player.x * rScale, oy + player.y * rScale
    love.graphics.setColor(1, 0.9, 0.2)
    love.graphics.circle("fill", px, py, 3)
    love.graphics.line(px, py, px + dirX * 9 * uiScale, py + dirY * 9 * uiScale)

    -- HUD
    local margin = 20
    local helpText = "WASD — ход | Мышь / стрелки — обзор | R/F — наклон | C — горизонт | N — новый мир | B — качка ("
        .. (player.bobEnabled and "ВКЛ" or "ВЫКЛ") .. ") | M — музыка | F11 — окно | Esc — выход"

    love.graphics.setFont(fontUI)
    local limit = sw - margin * 2
    local _, lines = fontUI:getWrap(helpText, limit)
    local helpH = #lines * fontUI:getHeight()
    local helpY = sh - margin - helpH
    printfShadow(helpText, margin, helpY, limit, 1, 1, 1, 0.9)

    love.graphics.setFont(fontTitle)
    printShadow("Western game", margin, helpY - fontTitle:getHeight() - 4, 0.98, 0.90, 0.72, 1)

    love.graphics.setFont(fontUI)
    local fpsText = "FPS: " .. love.timer.getFPS()
    printShadow(fpsText, sw - fontUI:getWidth(fpsText) - margin, margin)
end
