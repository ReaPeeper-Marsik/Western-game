function love.conf(t)
    t.identity = "western_game"
    t.version = "11.5"
    t.console = false

    t.window.title = "Western game"
    -- Размеры окна нужны, чтобы выход из полноэкранного режима (F11)
    -- давал нормальное окно, а не 800x600 по умолчанию
    t.window.width = 1280
    t.window.height = 720
    t.window.minwidth = 640
    t.window.minheight = 360
    t.window.resizable = true
    t.window.fullscreen = true
    t.window.fullscreentype = "desktop"
    t.window.vsync = 1
    t.window.msaa = 0

    -- Отключаем неиспользуемые модули (быстрее старт, меньше памяти)
    t.modules.joystick = false
    t.modules.physics = false
    t.modules.touch = false
    t.modules.video = false
    t.modules.thread = false
end
