// actors.cpp: the methods of the entity classes that need the World (and so come after it).

Ship::Ship() : flame(RegShip0, 3, 4), cooldown(0), invulnerable(0) {
    sprite = Sprite(sheet, RegShip0);
    halfW = 18.0;
    halfH = 9.0;
}

void Ship::spawn(float x, float y) {
    Entity::spawn(x, y);
    cooldown = 0;
}

void Ship::update() {
    const Gamepad &pad = *world->pad;
    const Camera &cam = world->camera;
    pos.x += cam.speed + pad.dx() * 3.0;       // the ship rides the camera, and moves on top of it
    pos.y += pad.dy() * 3.0;
    if (pos.x < cam.x + 24.0) pos.x = cam.x + 24.0;
    if (pos.x > cam.x + screen_width - 24.0) pos.x = cam.x + screen_width - 24.0;
    if (pos.y < 20.0) pos.y = 20.0;
    if (pos.y > 340.0) pos.y = 340.0;

    flame.update();
    sprite.region = flame.region();

    if (cooldown > 0) cooldown--;
    if (pad.held(BtnA) && cooldown == 0) {
        world->fire(pos.x + 24.0, pos.y);
        cooldown = 7;
    }
    if (invulnerable > 0) {
        invulnerable--;
        sprite.visible = (invulnerable / 4) % 2 == 0;          // blink while protected
    } else {
        sprite.visible = true;
    }
}

Shot::Shot() {
    sprite = Sprite(sheet, RegShot);
    halfW = 6.0;
    halfH = 2.0;
}

void Shot::spawn(float x, float y) {
    Entity::spawn(x, y);
    vel.x = 7.0;
}

void Shot::update() {
    pos.x += vel.x + world->camera.speed;     // faster than the camera, so it leaves the screen
    if (pos.x > world->camera.x + screen_width + 20.0 || world->terrain.solidAt(pos.x, pos.y)) {
        kill();
    }
}
