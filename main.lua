utils = require("src.utils")
player = require("src.player")
asteroid = require("src.asteroid")
bullet = require("src.bullet")
particle = require("src.particle")

--globals
screen_width, screen_height = 128, 128
debug_draw = false
score = 0
lives = 3
screenshake = 0
shoot_sound = nil
damage_sound = nil

-- Sistema de dificultad
difficulty_level = 1
next_difficulty_threshold = 100
base_asteroid_count = 5
asteroid_increase_per_level = 2
max_asteroids_per_level = 15

--love.run override to lock game to 60 fps
function love.run()
    if love.load then love.load(love.arg.parseGameArguments(arg), arg) end
    
    -- Fixed timestep variables
    local fps = 60
    local frame_time = 1 / fps
    local lag = 0
    local last_time = love.timer.getTime()
    
    -- We don't want the first frame's dt to include time taken by love.load
    if love.timer then love.timer.step() end
    
    -- Main loop - return a function that gets called each frame
    return function()
        -- Calculate delta time
        local now = love.timer.getTime()
        local dt = now - last_time
        last_time = now
        
        -- Cap dt to prevent "spiral of death"
        if dt > 0.25 then
            dt = 0.25
        end
        
        lag = lag + dt
        
        -- Process events
        if love.event then
            love.event.pump()
            for name, a, b, c, d, e, f in love.event.poll() do
                if name == "quit" then
                    if not love.quit or not love.quit() then
                        return a or 0
                    end
                end
                love.handlers[name](a, b, c, d, e, f)
            end
        end
        
        -- Update at fixed timestep
        while lag >= frame_time do
            if love.update then
                love.update(frame_time)
            end
            lag = lag - frame_time
        end
        
        -- Draw
        if love.graphics and love.graphics.isActive() then
            love.graphics.origin()
            love.graphics.clear(love.graphics.getBackgroundColor())
            
            if love.draw then
                love.draw()
            end
            
            love.graphics.present()
        end
        
        -- Lock framerate
        local elapsed = love.timer.getTime() - now
        if elapsed < frame_time then
            love.timer.sleep(frame_time - elapsed)
        end
    end
end

function love.load()
    --setup window
    love.window.setMode(screen_width, screen_height, {
        fullscreen = false,
        resizable = true,
        vsync = true,
        minwidth = 512,
        minheight = 512
    })

    --scaling
    love.graphics.setDefaultFilter("nearest", "nearest")

    love.graphics.setBackgroundColor(0.0, 0.0, 0.0)

    shoot_sound = love.audio.newSource("shoot.mp3", "static")
    shoot_sound:setVolume(0.5)

    damage_sound = love.audio.newSource("dmg.mp3", "static")
    damage_sound:setVolume(0.6)

    player_sprite = utils.load_sprite("ship")
    Player = player.new_player(screen_width / 2, screen_height / 2)
    Player:init()

    -- callback
    function shoot_bullet(x, y, rotation)
        screenshake = screenshake + 2
        local b = bullet.new_bullet(x, y, rotation)
        b:init()
        table.insert(bullets, b)
         if shoot_sound then
            love.audio.stop(shoot_sound)
            love.audio.play(shoot_sound)
        end
    end
    
    --  el jugador toma dano
    function get_hit(x, y)
        lives = lives - 1
        if damage_sound then
            love.audio.stop(damage_sound)
            love.audio.play(damage_sound)
        end
        create_explosion(x, y)
    end

    function move(x,y)
        create_particle(x,y,false)
    end

    Player.on_shoot = shoot_bullet
    Player.on_hit = get_hit
    Player.on_move = move

    asteroid_small_sprite = utils.load_sprite("asteroid_small")
    asteroid_medium_sprite = utils.load_sprite("asteroid_medium")
    asteroid_large_sprite = utils.load_sprite("asteroid_large")

    bullet_sprite = utils.load_sprite("bullet_2")
    heart_sprite = utils.load_sprite("heart")

    --definir lista de asteroides
    asteroids = {}
    -- definir lista de balas
    bullets = {}
    --definir tabla de particulas
    particles = {}
end

function love.update(dt)
    Player:update()
    check_difficulty_increase()
    utils.check_all_collisions()

    -- actualizar asteroides
    for i = #asteroids, 1, -1 do
        local current_asteroid = asteroids[i]
        if (current_asteroid.flag_for_deletion) then
            hc.remove(current_asteroid.bbox)
            table.remove(asteroids, i)
        else
            current_asteroid:update()
        end
    end

    -- actualizar balas
    for i = #bullets, 1, -1 do
        local current_bullet = bullets[i]
        if (current_bullet:is_offscreen()) then
            if current_bullet.bbox then
                hc.remove(current_bullet.bbox)
            end 
            table.remove(bullets, i)
        else
            current_bullet:update()
        end
    end

    -- actualizar particulas
    for i = #particles, 1, -1 do
        local current_particle = particles[i]
        if current_particle.flag_for_deletion then
            table.remove(particles, i)
        else
            current_particle:update()
        end
    end

    if #asteroids == 0 then
        spawn_asteroids()
    end

    if screenshake > 10 then
        screenshake = screenshake * 0.8
    end

    if screenshake > 0 then
        screenshake = screenshake - 1
    else
        screenshake = 0
    end
    

end

function love.draw()
    local win_w, win_h = love.graphics.getDimensions()
    local scale_x = win_w / screen_width
    local scale_y = win_h / screen_height

    -- uniform scaling (preserves aspect ratio, no stretching)
    local scale = math.min(scale_x, scale_y)

    --start drawing
    love.graphics.push()
    love.graphics.scale(scale, scale)


    
    -- center the game world in the window
    local offset_x = (win_w/scale - screen_width) / 2
    local offset_y = (win_h/scale - screen_height) / 2

    local shakeX = (love.math.random()*screenshake) - screenshake / 2
    local shakeY = (love.math.random()*screenshake) - screenshake / 2

    love.graphics.translate(offset_x + shakeX, offset_y + shakeY)
    for i = #particles, 1, -1 do
        local current_particle = particles[i]
        current_particle:draw()
    end

    --aca se dibuja el mundo
    Player:draw()

    -- dibujar asteroides
    for i = #asteroids, 1, -1 do
        local current_asteroid = asteroids[i]
        current_asteroid:draw()
    end

    -- dibujar balas
    for i = #bullets, 1, -1 do
        local current_bullet = bullets[i]
        current_bullet:draw()
    end

    utils.set_draw_color(utils.colors.RED)
    love.graphics.print(score, 10, 20)
    utils.reset_draw_color()

    for i = 1, lives , 1 do
        local initial_x = 10
        local offset_x = (i - 1) * 9
        utils.draw_sprite(heart_sprite, initial_x + offset_x, 10, 0, 1, 1, false)
    end

    --stop drawing
    love.graphics.pop()
end

function create_explosion(x, y)
    screenshake = screenshake + 4
    for i = 1, 20, 1 do
        create_particle(x, y, true)
    end
end

function create_particle(x, y, use_force)
    local part = particle.new_particle(x, y, use_force)


    part:init()
    table.insert(particles, part)
end

function check_difficulty_increase()
    if score >= next_difficulty_threshold then
        increase_difficulty()
    end
end
function increase_difficulty()
    difficulty_level = difficulty_level + 1
    next_difficulty_threshold = next_difficulty_threshold + 500
    
    -- Efecto visual/sonoro opcional para indicar aumento de dificultad
    screenshake = screenshake + 10
    
    -- Log para debugging (puedes removerlo después)
    print("¡Dificultad aumentada! Nivel: " .. difficulty_level .. 
          ", Próximo aumento en: " .. next_difficulty_threshold .. " puntos")
end

function calculate_asteroid_count()
    local count = base_asteroid_count + (difficulty_level - 1) * asteroid_increase_per_level
    return math.min(count, max_asteroids_per_level)
end

function spawn_asteroids()
    local asteroid_count = calculate_asteroid_count()

    for i = 1, asteroid_count, 1 do

        local quadrant = math.random(1, 4)
        local x = 0
        local y = 0

        if quadrant == 1 then
            x = math.random(0, 40)
            y = math.random(0, screen_height)
        end

        if quadrant == 2 then
            x = math.random(screen_width-40, screen_width)
            y = math.random(0, screen_height)
        end

        if quadrant == 3 then
            x = math.random(0, screen_width)
            y = math.random(0, 40)
        end

        if quadrant == 4 then
            x = math.random(0, screen_width)
            y = math.random(screen_height-40, screen_height)
        end

        local a = asteroid.new_asteroid(math.random(0, screen_width), math.random(0, screen_width), asteroid.sizes.LARGE)
        a:init()
        a.explosion = create_explosion
        table.insert(asteroids, a)
    end
end