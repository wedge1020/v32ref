//@file 3
// actors.cpp: the methods of the entity classes that need the World (and so come after it).

Ship::Ship() : flame(RegShip0, 3, 4), cooldown(0), invulnerable(0) {
    sprite = Sprite(sheet, RegShip0);
    halfW = 18.0;
    halfH = 9.0;
}

void Ship::spawn(float x, float y) {
    Entity::spawn(x, y);
    cooldown = 0;
//@ 4
    invulnerable = 120;
//@ end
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
//@ 5
        shootFx.play();
//@ end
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
//@ 4

const int HitTint = 0xFF6060FF;                // 0xAABBGGRR: a reddish tint

void Enemy::onHit(int damage) {
    hp -= damage;
    flash = 4;
    sprite.tint = HitTint;
    if (hp <= 0) {
        kill();
        world->explode(pos.x, pos.y);
        world->addScore(points);
    }
}

void Enemy::tick() {
    if (flash > 0) {
        flash--;
        if (flash == 0) sprite.tint = color_white;
    }
}

Drone::Drone() : anim(RegDrone0, 2, 12), baseY(0.0), phase(0.0) {
    sprite = Sprite(sheet, RegDrone0);
    halfW = 13.0;
    halfH = 12.0;
    points = 100;
}

void Drone::spawn(float x, float y) {
    Entity::spawn(x, y);
    hp = 2;
    flash = 0;
    sprite.tint = color_white;
    baseY = y;
    phase = x * 0.02;                          // neighbours in a line are out of step
    vel.x = -1.2;
}

void Drone::update() {
    tick();
    phase += 0.07;
    pos.x += vel.x;
    pos.y = baseY + 32.0 * sin(phase);
    anim.update();
    sprite.region = anim.region();
    if (pos.x < world->camera.x - 40.0) kill();
}

Tank::Tank() : anim(RegTank0, 2, 10), reload(0) {
    sprite = Sprite(sheet, RegTank0);
    halfW = 19.0;
    halfH = 15.0;
    points = 250;
}

void Tank::spawn(float x, float y) {
    Entity::spawn(x, y);
    hp = 5;
    flash = 0;
    sprite.tint = color_white;
    vel.x = -0.4;
    reload = 60;
}

void Tank::update() {
    tick();
    pos.x += vel.x;
    pos.y = world->terrain.groundTop((int)pos.x / TileSize) - halfH;      // follow the ground
    anim.update();
    sprite.region = anim.region();
    if (reload > 0) reload--;
    const Ship &ship = world->ship;
    if (reload == 0 && ship.alive && pos.x - ship.pos.x > 100.0 &&
        world->camera.sees(pos.x, 0.0)) {
        world->enemyFire(pos.x, pos.y - 14.0, (ship.pos - pos).normalized());
        reload = 100;
    }
    if (pos.x < world->camera.x - 60.0) kill();
}

EnemyShot::EnemyShot() {
    sprite = Sprite(sheet, RegEnemyShot);
    halfW = 4.0;
    halfH = 4.0;
}

void EnemyShot::spawn(float x, float y) {
    Entity::spawn(x, y);
}

void EnemyShot::update() {
    pos += vel;                                // already in world pixels per frame
    if (!world->camera.sees(pos.x, 8.0) || pos.y < 0.0 || pos.y > 360.0 ||
        world->terrain.solidAt(pos.x, pos.y)) {
        kill();
    }
}

Explosion::Explosion() : anim(RegBoom0, 5, 4), life(0) {
    sprite = Sprite(sheet, RegBoom0);
}

void Explosion::spawn(float x, float y) {
    Entity::spawn(x, y);
    anim.restart();
    life = 20;
}

void Explosion::update() {
    anim.update();
    sprite.region = anim.region();
    life--;
    if (life <= 0) kill();
}
//@ end
