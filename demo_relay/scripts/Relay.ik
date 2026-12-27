// Relay 09 • scene state. Simulation uses 20 ms ticks, camera and HUD follow the display.
var accumulator = 0.0;
var localId = 0;
var viewYaw = 0.0;
var viewPitch = 0.0;
var sensitivity = 0.0020944;
var captured = false;
var enteringIp = false;
var address = "";
var botCount = 4;
var port = 27950;
var networkLabel = "PRACTICE";
var practice = 0;
var hostMode = 1;
var joinMode = 2;
var networkMode = 0;
var enteredWorld = false;
var retryAfter = 0.0;

// Relay 09. All gameplay runs on the host in fixed 20 ms steps.
class RelayPlayer {
    var active = false;
    var bot = false;
    var health = 100;
    var ammo = 24;
    var frags = 0;
    var deaths = 0;
    var x = 0.0;
    var y = 0.0;
    var z = 0.0;
    var vx = 0.0;
    var vy = 0.0;
    var vz = 0.0;
    var yaw = 0.0;
    var pitch = 0.0;
    var respawn = 0.0;
    var protection = 0.0;
    var reload = 0.0;
    var cooldown = 0.0;
    var hit = 0.0;
    var hurt = 0.0;
    var ix = 0.0;
    var iy = 0.0;
    var iz = 0.0;
    var forward = 0.0;
    var right = 0.0;
    var aimYaw = 0.0;
    var aimPitch = 0.0;
    var jump = false;
    var shoot = false;
    var refill = false;
    var relayTarget = -1;
    var relayScan = -1;
    var relayWaypoint = 0;
    var relayBurst = 0;
    var relayMemory = 0;
    var relaySeenX = 0.0;
    var relaySeenZ = 0.0;
    var relayDodge = 0;
    var relayStrafe = 1.0;
    var relayVictim = -1;
}

var players = [RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer(),
               RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer()];
var remaining = 180.0;
var intermission = 0.0;
var winner = -1;
var tick = 0;
var relayRoundTicks = 0;
var relayBreakTicks = 0;

// Cover bounds match the twelve solid blocks in the scene.
var relayMinX = [-7.5, 4.5, -7.5, 4.5, -14.0, 10.0, -2.5, -2.5, -13.0, 11.0, -2.5, 1.5];
var relayMaxX = [-4.5, 7.5, -4.5, 7.5, -10.0, 14.0, 2.5, 2.5, -11.0, 13.0, -1.5, 2.5];
var relayMinZ = [-6.5, -6.5, 3.5, 3.5, -2.5, -2.5, -11.0, 9.0, -13.0, 9.0, -2.0, -2.0];
var relayMaxZ = [-3.5, -3.5, 6.5, 6.5, 2.5, 2.5, -9.0, 11.0, -9.0, 13.0, 2.0, 2.0];
var relayTop = [3.2, 3.2, 3.2, 3.2, 1.2, 1.2, 1.2, 1.2, 2.4, 2.4, 0.9, 0.9];
var relaySpawnX = [0.0, 0.0, -5.0, 14.0, 5.0, -14.0, -15.0, 15.0];
var relaySpawnZ = [-15.0, 15.0, -8.0, 14.0, -8.0, 14.0, 6.0, -6.0];
var relayPatrolX = [0.0, 9.0, 8.0, 9.0, 0.0, -9.0, -8.0, -9.0];
var relayPatrolZ = [-6.0, -7.0, 0.0, 7.0, 6.0, 7.0, 0.0, -7.0];

// atan2 in radians. Reduce to [0, 1] before approximating atan.
fun relayAtan2(y, x) {
    var ax = abs(x);
    var ay = abs(y);
    if (ax + ay < 0.000001) { return 0.0; }
    var ratio = min(ax, ay) / max(ax, ay);
    var angle = ratio * (0.78539816 + (1.0 - ratio) * (0.2447 + 0.0663 * ratio));
    if (ay > ax) { angle = 1.57079633 - angle; }
    if (x < 0.0) { angle = 3.14159265 - angle; }
    if (y < 0.0) { angle = 0.0 - angle; }
    return angle;
}

fun relayClearInput(p) {
    p.forward = 0.0;
    p.right = 0.0;
    p.aimYaw = (p.yaw);
    p.aimPitch = (p.pitch);
    p.jump = false;
    p.shoot = false;
    p.refill = false;
}

fun relaySpawn(p, point) {
    p.active = true;
    p.health = 100;
    p.ammo = 24;
    p.x = relaySpawnX[point];
    p.y = 0.0;
    p.z = relaySpawnZ[point];
    p.vx = 0.0;
    p.vy = 0.0;
    p.vz = 0.0;
    p.yaw = relayAtan2((p.x), 0.0 - (p.z));
    p.pitch = 0.0;
    p.respawn = 0.0;
    p.protection = 1.36;
    p.reload = 0.0;
    p.cooldown = 0.0;
    p.hit = 0.0;
    p.hurt = 0.0;
    p.ix = 0.0;
    p.iy = 0.0;
    p.iz = 0.0;
    p.relayTarget = -1;
    p.relayScan = -1;
    p.relayWaypoint = point;
    p.relayBurst = 0;
    p.relayMemory = 0;
    p.relayDodge = 0;
    p.relayStrafe = 1.0;
    p.relayVictim = -1;
    relayClearInput(p);
}

fun relayRespawn(id) {
    var p = players[id];
    var origin = id;
    if ((p.bot)) { origin = 8 - id; }
    var best = origin;
    var bestDistance = -1.0;
    var i = 0;
    while (i < 8) {
        var point = (origin + i) % 8;
        var nearest = 3600.0;
        var j = 0;
        while (j < 8) {
            var other = players[j];
            if (j != id && (other.active) && (other.health) > 0) {
                var dx = (other.x) - relaySpawnX[point];
                var dz = (other.z) - relaySpawnZ[point];
                nearest = min(nearest, dx * dx + dz * dz + (other.y) * (other.y));
            }
            j = j + 1;
        }
        if (nearest > bestDistance) {
            bestDistance = nearest;
            best = point;
        }
        if (nearest >= 36.0) { break; }
        i = i + 1;
    }
    relaySpawn(p, best);
}

fun joinPlayer(id) {
    if (id < 0 || id >= 8) { return false; }
    var p = players[id];
    if ((p.active)) { return false; }
    p.frags = 0;
    p.deaths = 0;
    p.bot = false;
    relayRespawn(id);
    return true;
}

fun leavePlayer(id) {
    if (id <= 0 || id >= 8) { return; }
    var p = players[id];
    p.active = false;
    p.bot = false;
    p.frags = 0;
    p.deaths = 0;
    relayClearInput(p);
    if (winner == id) { winner = -1; }
}

fun resetMatch(bots) {
    remaining = 180.0;
    intermission = 0.0;
    winner = -1;
    tick = 0;
    relayRoundTicks = 0;
    relayBreakTicks = 0;
    var count = max(0, min(6, bots));
    var id = 0;
    while (id < 8) {
        var p = players[id];
        p.active = false;
        p.bot = false;
        p.frags = 0;
        p.deaths = 0;
        relayClearInput(p);
        id = id + 1;
    }
    joinPlayer(0);
    id = 7;
    while (id >= 8 - count) {
        var bot = players[id];
        bot.bot = true;
        relayRespawn(id);
        id = id - 1;
    }
}
// Collision footprint extends 0.4 m on each side of the player.
fun relaySurface(x, y, z) {
    var floor = 0.0;
    var i = 0;
    while (i < 12) {
        var top = relayTop[i];
        if (y >= top && top > floor && x > relayMinX[i] - 0.4 && x < relayMaxX[i] + 0.4
            && z > relayMinZ[i] - 0.4 && z < relayMaxZ[i] + 0.4) {
            floor = top;
        }
        i = i + 1;
    }
    return floor;
}

fun movePlayer(p) {
    p.yaw = (p.aimYaw);
    if ((p.yaw) > 3.14159265) { p.yaw = (p.yaw) - 6.28318531; }
    if ((p.yaw) < -3.14159265) { p.yaw = (p.yaw) + 6.28318531; }
    p.pitch = min(1.5, max(-1.5, (p.aimPitch)));
    var forward = min(1.0, max(-1.0, (p.forward)));
    var right = min(1.0, max(-1.0, (p.right)));
    var speed = 0.17 / max(1.0, sqrt(forward * forward + right * right));
    var sine = sin((p.yaw));
    var cosine = cos((p.yaw));
    var x = (p.x);
    var y = (p.y);
    var z = (p.z);
    if ((p.jump) && (p.vy) == 0.0 && y == relaySurface(x, y, z)) { p.vy = 9.0; }

    // Resolve the axes separately so a player can slide along the wall.
    var nextX = min(17.6, max(-17.6, x - speed * (forward * sine + right * cosine)));
    var nextZ = min(17.6, max(-17.6, z + speed * (forward * cosine - right * sine)));
    var i = 0;
    while (i < 12) {
        if (y < relayTop[i] && z > relayMinZ[i] - 0.4 && z < relayMaxZ[i] + 0.4) {
            var lowX = relayMinX[i] - 0.4;
            var highX = relayMaxX[i] + 0.4;
            if (x <= lowX) { nextX = min(nextX, lowX); }
            if (x >= highX) { nextX = max(nextX, highX); }
        }
        i = i + 1;
    }
    i = 0;
    while (i < 12) {
        if (y < relayTop[i] && nextX > relayMinX[i] - 0.4 && nextX < relayMaxX[i] + 0.4) {
            var lowZ = relayMinZ[i] - 0.4;
            var highZ = relayMaxZ[i] + 0.4;
            if (z <= lowZ) { nextZ = min(nextZ, lowZ); }
            if (z >= highZ) { nextZ = max(nextZ, highZ); }
        }
        i = i + 1;
    }
    p.vx = (nextX - x) * 50.0;
    p.vz = (nextZ - z) * 50.0;
    p.x = nextX;
    p.z = nextZ;
    p.vy = (p.vy) - 0.44;
    p.y = y + (p.vy) * 0.02;
    var floor = relaySurface(nextX, y, nextZ);
    if ((p.y) <= floor) {
        p.y = floor;
        p.vy = 0.0;
    }
}
// The ray parameter is in metres for shots and in [0, 1] for sight checks.
fun relayRayBox(x, y, z, invX, invY, invZ, minX, minY, minZ, maxX, maxY, maxZ, limit) {
    var a = (minX - x) * invX;
    var b = (maxX - x) * invX;
    var start = max(0.0, min(a, b));
    var end = min(limit, max(a, b));
    if (start > end) { return limit; }
    a = (minZ - z) * invZ;
    b = (maxZ - z) * invZ;
    start = max(start, min(a, b));
    end = min(end, max(a, b));
    if (start > end) { return limit; }
    a = (minY - y) * invY;
    b = (maxY - y) * invY;
    start = max(start, min(a, b));
    end = min(end, max(a, b));
    if (start > end) { return limit; }
    return start;
}

fun relayInverse(value) {
    if (abs(value) < 0.000001) { return 10000000.0; }
    return 1.0 / value;
}

fun relayCover(x, y, z, dx, dy, dz, limit) {
    var invX = relayInverse(dx);
    var invY = relayInverse(dy);
    var invZ = relayInverse(dz);
    var i = 0;
    while (i < 12) {
        if (y <= relayTop[i] || dy < 0.0) {
            limit = relayRayBox(x, y, z, invX, invY, invZ, relayMinX[i], 0.0, relayMinZ[i],
                                relayMaxX[i], relayTop[i], relayMaxZ[i], limit);
        }
        i = i + 1;
    }
    return limit;
}

fun relayWall(position, direction, y, dy, limit) {
    if (abs(direction) < 0.000001) { return limit; }
    var wall = 18.0;
    if (direction < 0.0) { wall = -18.0; }
    var distance = (wall - position) / direction;
    if (y + distance * dy <= 3.13) { return min(limit, distance); }
    return limit;
}

fun relayFire(id, p) {
    p.ammo = (p.ammo) - 1;
    p.cooldown = 0.16;
    p.protection = 0.0;
    if ((p.ammo) == 0) { p.reload = 1.2; }
    var x = (p.x);
    var y = (p.y) + 1.5;
    var z = (p.z);
    var dx = 0.0 - sin((p.yaw)) * cos((p.pitch));
    var dy = sin((p.pitch));
    var dz = cos((p.yaw)) * cos((p.pitch));
    var limit = 60.0;
    if (dy < 0.0) { limit = min(limit, (0.0 - y) / dy); }
    limit = relayWall(x, dx, y, dy, limit);
    limit = relayWall(z, dz, y, dy, limit);
    limit = relayCover(x, y, z, dx, dy, dz, limit);
    var invX = relayInverse(dx);
    var invY = relayInverse(dy);
    var invZ = relayInverse(dz);
    var i = 0;
    while (i < 8) {
        var other = players[i];
        if (id != i && (other.active) && (other.health) > 0) {
            var distance = relayRayBox(x, y, z, invX, invY, invZ, (other.x) - 0.4, (other.y), (other.z) - 0.4,
                                       (other.x) + 0.4, (other.y) + 1.85, (other.z) + 0.4, limit);
            if (distance < limit) {
                limit = distance;
                p.relayVictim = i;
            }
        }
        i = i + 1;
    }
    p.ix = x + dx * limit;
    p.iy = y + dy * limit;
    p.iz = z + dz * limit;
}

fun relayApplyDamage(p) {
    var victim = players[(p.relayVictim)];
    if ((victim.health) <= 0 || (victim.protection) > 0.0) { return; }
    victim.health = max(0, (victim.health) - 17);
    victim.hurt = 0.25;
    p.hit = 0.2;
    if ((victim.health) == 0) {
        p.frags = (p.frags) + 1;
        victim.deaths = (victim.deaths) + 1;
        victim.respawn = 2.0;
        victim.vx = 0.0;
        victim.vy = 0.0;
        victim.vz = 0.0;
    }
}
// Search only for visible participants. The bot can track the last position
// for 30 ticks after losing sight, but it stops firing immediately.
fun relayVisible(id, p) {
    var nearest = 3600.0;
    var target = -1;
    var i = 0;
    while (i < 8) {
        var other = players[i];
        if (i != id && (other.active) && (other.health) > 0 && (other.protection) <= 0.0) {
            var dx = (other.x) - (p.x);
            var dy = (other.y) - (p.y);
            var dz = (other.z) - (p.z);
            var distance = dx * dx + dy * dy + dz * dz;
            if (distance < nearest && distance > 0.0001) {
                if (relayCover((p.x), (p.y) + 1.5, (p.z), dx, dy, dz, 1.0) >= 1.0) {
                    nearest = distance;
                    target = i;
                }
            }
        }
        i = i + 1;
    }
    return target;
}

fun relayBotInput(id, p) {
    // Stagger perception across ticks. Every shot still uses the current geometry.
    if ((tick + id) % 5 == 0) { p.relayScan = relayVisible(id, p); }
    var target = (p.relayScan);
    if (target >= 0) {
        var seen = players[target];
        if ((!(seen.active)) || (seen.health) <= 0 || (seen.protection) > 0.0) { target = -1; }
    }
    relayClearInput(p);
    p.aimPitch = 0.0;
    if (target < 0 && (p.relayMemory) > 0) {
        p.relayMemory = (p.relayMemory) - 1;
        p.aimYaw = relayAtan2((p.x) - (p.relaySeenX), (p.relaySeenZ) - (p.z));
        p.right = -0.55 * (p.relayStrafe);
        p.forward = 0.3;
    } else if (target < 0) {
        p.relayTarget = -1;
        var point = (p.relayWaypoint);
        var dx = relayPatrolX[point] - (p.x);
        var dz = relayPatrolZ[point] - (p.z);
        if (dx * dx + dz * dz + (p.y) * (p.y) < 4.0) {
            point = (point + 1) % 8;
            p.relayWaypoint = point;
            dx = relayPatrolX[point] - (p.x);
            dz = relayPatrolZ[point] - (p.z);
        }
        p.aimYaw = relayAtan2(0.0 - dx, dz);
        p.forward = 0.62;
    } else {
        if (target != (p.relayTarget)) {
            p.relayTarget = target;
            p.relayBurst = 0;
        }
        var enemy = players[target];
        p.relaySeenX = (enemy.x);
        p.relaySeenZ = (enemy.z);
        p.relayMemory = 30;
        var offsetX = (enemy.x) - (p.x);
        var offsetZ = (enemy.z) - (p.z);
        var distance = sqrt(offsetX * offsetX + offsetZ * offsetZ);
        p.aimYaw = relayAtan2(0.0 - offsetX, offsetZ);
        p.aimPitch = relayAtan2((enemy.y) - (p.y), distance);
        if (distance > 10.0) { p.forward = 0.45; }
        if (distance < 4.0) { p.forward = -0.35; }
        var burst = (p.relayBurst);
        if (burst == 0 || burst == 40) { p.relayStrafe = 0.0 - (p.relayStrafe); }
        p.right = 0.46 * (p.relayStrafe);
        if (burst >= 20 && burst < 48) {
            p.shoot = true;
            if ((p.cooldown) <= 0.0201 && relayCover((p.x), (p.y) + 1.5, (p.z), offsetX, (enemy.y) - (p.y), offsetZ, 1.0) < 1.0) {
                p.shoot = false;
                p.relayScan = -1;
            }
            var deviation = 0.045 * sin(float(tick + id));
            if (burst < 28) { deviation = 0.12; }
            p.aimYaw = (p.aimYaw) + deviation;
        }
        p.relayBurst = (burst + 1) % 80;
    }
    if ((p.relayDodge) > 0) {
        p.relayDodge = (p.relayDodge) - 1;
        p.forward = 0.0;
        p.right = 0.7 * (p.relayStrafe);
    } else if ((p.protection) < 1.0 && (p.vx) * (p.vx) + (p.vy) * (p.vy) + (p.vz) * (p.vz) < 0.25) {
        p.relayDodge = 24;
        p.relayStrafe = 0.0 - (p.relayStrafe);
        p.jump = true;
    }
}
fun relayTimer(seconds) {
    if (seconds <= 0.0201) { return 0.0; }
    return seconds - 0.02;
}

fun relayAdvance(id, p) {
    p.relayVictim = -1;
    if ((p.hit) > 0.0) { p.hit = relayTimer((p.hit)); }
    if ((p.hurt) > 0.0) { p.hurt = relayTimer((p.hurt)); }
    if ((p.cooldown) > 0.0) { p.cooldown = relayTimer((p.cooldown)); }
    if ((p.protection) > 0.0) { p.protection = relayTimer((p.protection)); }
    if ((p.health) <= 0) {
        p.respawn = relayTimer((p.respawn));
        if ((p.respawn) <= 0.0) { relayRespawn(id); }
        return;
    }
    if ((p.reload) > 0.0) {
        p.reload = relayTimer((p.reload));
        if ((p.reload) <= 0.0) { p.ammo = 24; }
    }
    movePlayer(p);
    if ((p.refill) && (p.ammo) < 24 && (p.reload) <= 0.0) { p.reload = 1.2; }
}

fun relayNewRound() {
    winner = -1;
    relayRoundTicks = 0;
    remaining = 180.0;
    var id = 0;
    while (id < 8) {
        var p = players[id];
        if ((p.active)) {
            p.frags = 0;
            p.deaths = 0;
            relaySpawn(p, id);
        }
        id = id + 1;
    }
}

fun stepMatch() {
    tick = tick + 1;
    if (relayBreakTicks > 0) {
        relayBreakTicks = relayBreakTicks - 1;
        intermission = float(relayBreakTicks) * 0.02;
        if (relayBreakTicks == 0) { relayNewRound(); }
        return;
    }
    // All decisions see the same world. Resolve shots before applying any
    // damage so two players firing at each other can both score.
    var id = 0;
    while (id < 8) {
        var p = players[id];
        if ((p.active) && (p.bot) && (p.health) > 0) { relayBotInput(id, p); }
        id = id + 1;
    }
    id = 0;
    while (id < 8) {
        var moving = players[id];
        if ((moving.active)) { relayAdvance(id, moving); }
        id = id + 1;
    }
    id = 0;
    while (id < 8) {
        var shooter = players[id];
        if ((shooter.active) && (shooter.health) > 0 && (shooter.cooldown) <= 0.0 && (shooter.reload) <= 0.0 && (shooter.shoot)) {
            relayFire(id, shooter);
        }
        id = id + 1;
    }
    id = 0;
    while (id < 8) {
        var fired = players[id];
        if ((fired.active) && (fired.relayVictim) >= 0) { relayApplyDamage(fired); }
        id = id + 1;
    }
    var leader = 0;
    var best = players[0];
    var score = (best.frags);
    id = 1;
    while (id < 8) {
        var candidate = players[id];
        if ((candidate.active) && (candidate.frags) > score) {
            score = (candidate.frags);
            leader = id;
        }
        id = id + 1;
    }
    relayRoundTicks = relayRoundTicks + 1;
    remaining = float(9000 - relayRoundTicks) * 0.02;
    if (relayRoundTicks >= 9000 || score >= 15) {
        winner = leader;
        relayBreakTicks = 250;
        intermission = 5.0;
    }
}

// Input packets carry a sequence, two move axes, two aim angles and three buttons.
// A snapshot is four match fields and eight rows of 24 numbers (980 bytes).
var relayAck = [0, 0, 0, 0, 0, 0, 0, 0];
var relayIdle = [0, 0, 0, 0, 0, 0, 0, 0];
var relaySent = 0;
var relaySnapshotTick = -1;
var relayPending = [RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer(),
                    RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer(),
                    RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer(),
                    RelayPlayer(), RelayPlayer(), RelayPlayer(), RelayPlayer()];

fun resetNetwork() {
    relaySent = 0;
    relaySnapshotTick = -1;
    var id = 0;
    while (id < 8) {
        relayAck[id] = 0;
        relayIdle[id] = 0;
        id = id + 1;
    }
}

fun relayReadInput(id) {
    var p = players[id];
    if (!(p.active) || (p.bot) || NetNumberCount(owner) != 8 || NetStringCount(owner) != 0) { return; }
    var seq = NetReadNumber(owner, 0);
    if (seq <= float(relayAck[id]) || seq > 16777215.0 || seq != float(int(seq))) { return; }
    var forward = NetReadNumber(owner, 1);
    var right = NetReadNumber(owner, 2);
    var yaw = NetReadNumber(owner, 3);
    var pitch = NetReadNumber(owner, 4);
    if (abs(forward) > 1.0 || abs(right) > 1.0 || abs(yaw) > 3.141593 || abs(pitch) > 1.5) { return; }
    var jump = NetReadNumber(owner, 5);
    var shoot = NetReadNumber(owner, 6);
    var refill = NetReadNumber(owner, 7);
    if ((jump != 0.0 && jump != 1.0) || (shoot != 0.0 && shoot != 1.0) || (refill != 0.0 && refill != 1.0)) { return; }
    relayAck[id] = int(seq);
    relayIdle[id] = 0;
    p.forward = forward;
    p.right = right;
    p.aimYaw = yaw;
    p.aimPitch = pitch;
    // Preserve taps if two packets arrive before the next server step.
    if (jump == 1.0) { p.jump = true; }
    if (shoot == 1.0) { p.shoot = true; }
    if (refill == 1.0) { p.refill = true; }
}

fun relayWriteButton(value) {
    if (value) { NetWriteNumber(owner, 1.0); }
    else { NetWriteNumber(owner, 0.0); }
}

fun relayWriteSnapshot() {
    NetWriteNumber(owner, float(tick));
    NetWriteNumber(owner, remaining);
    NetWriteNumber(owner, intermission);
    NetWriteNumber(owner, float(winner));
    var id = 0;
    while (id < 8) {
        var p = players[id];
        relayWriteButton((p.active));
        relayWriteButton((p.bot));
        NetWriteNumber(owner, float((p.health)));
        NetWriteNumber(owner, float((p.ammo)));
        NetWriteNumber(owner, float((p.frags)));
        NetWriteNumber(owner, float((p.deaths)));
        NetWriteNumber(owner, (p.x));
        NetWriteNumber(owner, (p.y));
        NetWriteNumber(owner, (p.z));
        NetWriteNumber(owner, (p.vx));
        NetWriteNumber(owner, (p.vy));
        NetWriteNumber(owner, (p.vz));
        NetWriteNumber(owner, (p.yaw));
        NetWriteNumber(owner, (p.pitch));
        NetWriteNumber(owner, (p.respawn));
        NetWriteNumber(owner, (p.protection));
        NetWriteNumber(owner, (p.reload));
        NetWriteNumber(owner, (p.cooldown));
        NetWriteNumber(owner, (p.hit));
        NetWriteNumber(owner, (p.hurt));
        NetWriteNumber(owner, (p.ix));
        NetWriteNumber(owner, (p.iy));
        NetWriteNumber(owner, (p.iz));
        NetWriteNumber(owner, float(relayAck[id]));
        id = id + 1;
    }
    NetSend(owner, -1);
}

fun hostStep() {
    var id = 1;
    var connected = false;
    while (id < 8) {
        var p = players[id];
        if (!(p.bot)) {
            if (NetPeerActive(owner, id)) {
                connected = true;
                if (!(p.active)) {
                    joinPlayer(id);
                    relayAck[id] = 0;
                    relayIdle[id] = 0;
                }
                // A lost datagram may hold movement briefly, but never repeats a button press.
                p.jump = false;
                p.shoot = false;
                p.refill = false;
                relayIdle[id] = relayIdle[id] + 1;
                if (relayIdle[id] > 5) { relayClearInput(p); }
            } else if ((p.active)) {
                leavePlayer(id);
                relayAck[id] = 0;
            }
        }
        id = id + 1;
    }
    var sender = NetReceive(owner);
    while (sender >= 0) {
        if (sender > 0 && sender < 8) { relayReadInput(sender); }
        sender = NetReceive(owner);
    }
    stepMatch();
    if (connected) { relayWriteSnapshot(); }
}

fun relayReadSnapshot() {
    if (NetNumberCount(owner) != 196 || NetStringCount(owner) != 0) { return false; }
    var serverTick = int(NetReadNumber(owner, 0));
    if (serverTick <= relaySnapshotTick) { return false; }
    var ack = int(NetReadNumber(owner, 27 + localId * 24));
    if (ack < relayAck[localId] || ack > relaySent) { return false; }
    relaySnapshotTick = serverTick;
    tick = serverTick;
    remaining = NetReadNumber(owner, 1);
    intermission = NetReadNumber(owner, 2);
    winner = int(NetReadNumber(owner, 3));
    var id = 0;
    while (id < 8) {
        var p = players[id];
        var index = 4 + id * 24;
        p.active = false;
        p.bot = false;
        if (NetReadNumber(owner, index) == 1.0) { p.active = true; }
        if (NetReadNumber(owner, index + 1) == 1.0) { p.bot = true; }
        p.health = int(NetReadNumber(owner, index + 2));
        p.ammo = int(NetReadNumber(owner, index + 3));
        p.frags = int(NetReadNumber(owner, index + 4));
        p.deaths = int(NetReadNumber(owner, index + 5));
        p.x = NetReadNumber(owner, index + 6);
        p.y = NetReadNumber(owner, index + 7);
        p.z = NetReadNumber(owner, index + 8);
        p.vx = NetReadNumber(owner, index + 9);
        p.vy = NetReadNumber(owner, index + 10);
        p.vz = NetReadNumber(owner, index + 11);
        p.yaw = NetReadNumber(owner, index + 12);
        p.pitch = NetReadNumber(owner, index + 13);
        p.respawn = NetReadNumber(owner, index + 14);
        p.protection = NetReadNumber(owner, index + 15);
        p.reload = NetReadNumber(owner, index + 16);
        p.cooldown = NetReadNumber(owner, index + 17);
        p.hit = NetReadNumber(owner, index + 18);
        p.hurt = NetReadNumber(owner, index + 19);
        p.ix = NetReadNumber(owner, index + 20);
        p.iy = NetReadNumber(owner, index + 21);
        p.iz = NetReadNumber(owner, index + 22);
        id = id + 1;
    }
    relayAck[localId] = ack;
    return true;
}

fun clientStep() {
    var p = players[localId];
    relaySent = relaySent + 1;
    var command = relayPending[relaySent % 16];
    command.forward = (p.forward);
    command.right = (p.right);
    command.aimYaw = (p.aimYaw);
    command.aimPitch = (p.aimPitch);
    command.jump = (p.jump);
    NetWriteNumber(owner, float(relaySent));
    NetWriteNumber(owner, (p.forward));
    NetWriteNumber(owner, (p.right));
    NetWriteNumber(owner, (p.aimYaw));
    NetWriteNumber(owner, (p.aimPitch));
    relayWriteButton((p.jump));
    relayWriteButton((p.shoot));
    relayWriteButton((p.refill));
    NetSend(owner, 0);

    var received = false;
    var sender = NetReceive(owner);
    while (sender >= 0) {
        if (sender == 0 && relayReadSnapshot()) { received = true; }
        sender = NetReceive(owner);
    }
    // Only replay movement. Weapons, scores, timers and remote poses come from the host.
    if (relaySnapshotTick >= 0 && (p.active) && (p.health) > 0 && intermission <= 0.0 && relaySent - relayAck[localId] <= 16) {
        var index = relaySent;
        if (received) { index = relayAck[localId] + 1; }
        while (index <= relaySent) {
            var input = relayPending[index % 16];
            p.forward = (input.forward);
            p.right = (input.right);
            p.aimYaw = (input.aimYaw);
            p.aimPitch = (input.aimPitch);
            p.jump = (input.jump);
            movePlayer(p);
            index = index + 1;
        }
    }
    return received;
}

// Visual state is independent of the fixed-step match and its network snapshots.
class RelayFigure {
    dynamic body = null;
    dynamic leftLeg = null;
    dynamic rightLeg = null;
    dynamic rifle = null;
    dynamic shadow = null;
    dynamic trace = null;
    dynamic flash = null;
    var visible = false;
    var tracing = false;
    var flashing = false;
    var previousActive = false;
    var previousX = 0.0;
    var previousY = 0.0;
    var previousZ = 0.0;
    var x = 0.0;
    var y = 0.0;
    var z = 0.0;
    var stride = 0.0;
}

var relayFigures = [RelayFigure(), RelayFigure(), RelayFigure(), RelayFigure(),
                    RelayFigure(), RelayFigure(), RelayFigure(), RelayFigure()];
dynamic relaySky = null;
dynamic relayWeapon = null;
var relayWeaponVisible = false;
var relayWeaponStride = 0.0;
var relayViewTick = 0;
var relayDegrees = 57.295779513;
var relayEyeX = 0.0;
var relayEyeY = 3.0;
var relayEyeZ = -15.0;
var relayMuzzleX = 0.0;
var relayMuzzleY = 0.0;
var relayMuzzleZ = 0.0;

fun relayViewObject(name) {
    var object = SceneFindByName(owner, name);
    object.SetActive(false);
    return object;
}

fun initView() {
    relaySky = SceneFindByName(owner, "Sky");
    relayWeapon = relayViewObject("Weapon");
    relayWeaponVisible = false;
    relayWeaponStride = 0.0;
    relayViewTick = tick;
    var id = 0;
    while (id < 8) {
        var figure = RelayFigure();
        var suffix = string(id);
        figure.body = relayViewObject("Body" + suffix);
        figure.leftLeg = relayViewObject("LegL" + suffix);
        figure.rightLeg = relayViewObject("LegR" + suffix);
        figure.rifle = relayViewObject("Rifle" + suffix);
        figure.shadow = relayViewObject("Shadow" + suffix);
        figure.trace = relayViewObject("Trace" + suffix);
        figure.flash = relayViewObject("Flash" + suffix);
        relayFigures[id] = figure;
        id = id + 1;
    }
}

fun savePreviousView() {
    var id = 0;
    while (id < 8) {
        var player = players[id];
        var figure = relayFigures[id];
        figure.previousActive = player.active;
        figure.previousX = player.x;
        figure.previousY = player.y;
        figure.previousZ = player.z;
        id = id + 1;
    }
}

fun relayInterpolate(player, figure, alpha) {
    var x = player.x;
    var y = player.y;
    var z = player.z;
    if (figure.previousActive && player.active) {
        var dx = x - (figure.previousX);
        var dy = y - (figure.previousY);
        var dz = z - (figure.previousZ);
        // A spawn or a large correction must snap immediately.
        if (dx * dx + dy * dy + dz * dz < 1.0) {
            x = figure.previousX + dx * alpha;
            y = figure.previousY + dy * alpha;
            z = figure.previousZ + dz * alpha;
        }
    }
    var travelX = x - (figure.x);
    var travelZ = z - (figure.z);
    var distanceSquared = travelX * travelX + travelZ * travelZ;
    if (figure.visible && distanceSquared < 1.0) {
        figure.stride = figure.stride + sqrt(distanceSquared) * 3.4;
        if (figure.stride >= 6.283185307) { figure.stride = figure.stride - 6.283185307; }
    }
    figure.x = x;
    figure.y = y;
    figure.z = z;
}

fun relayUpdateWeapon(player, elapsed) {
    var speed = sqrt((player.vx) * (player.vx) + (player.vz) * (player.vz));
    relayWeaponStride = relayWeaponStride + speed * elapsed * 1.6;
    var bob = min(speed * 0.0012, 0.012);
    var kick = max(player.cooldown - 0.08, 0.0);
    var reload = sin(min(max(player.reload / 1.2, 0.0), 1.0) * 3.141592654);
    var offsetX = bob * cos(relayWeaponStride);
    var offsetY = bob * sin(2.0 * relayWeaponStride) - reload * 0.12;
    var offsetZ = 0.0 - kick * 0.35;
    var sy = sin(viewYaw);
    var cy = cos(viewYaw);
    var sp = sin(viewPitch);
    var cp = cos(viewPitch);
    // Rotate the offset by the camera. The barrel also rotates with recoil.
    var forward = offsetZ * cp - offsetY * sp;
    var x = relayEyeX + offsetX * cy - forward * sy;
    var y = relayEyeY + offsetY * cp + offsetZ * sp;
    var z = relayEyeZ + offsetX * sy + forward * cy;
    var pitch = viewPitch + kick;
    TransformSetLocalPosition(relayWeapon, x, y, z);
    TransformSetLocalRotation(relayWeapon, (0.0 - pitch) * relayDegrees, (0.0 - viewYaw) * relayDegrees, 0.0);
    var muzzleForward = 0.74 * cos(pitch) + 0.205 * sin(pitch);
    relayMuzzleX = x - 0.185 * cy - muzzleForward * sy;
    relayMuzzleY = y - 0.205 * cos(pitch) + 0.74 * sin(pitch);
    relayMuzzleZ = z - 0.185 * sy + muzzleForward * cy;
}

fun relayUpdateCamera() {
    relayEyeX = 0.0;
    relayEyeY = 3.0;
    relayEyeZ = -15.0;
    var showWeapon = false;
    if (localId >= 0 && localId < 8) {
        var player = players[localId];
        var figure = relayFigures[localId];
        if (player.active) {
            relayEyeX = figure.x;
            relayEyeY = figure.y + 1.5;
            relayEyeZ = figure.z;
            if (player.health > 0) { showWeapon = true; }
        }
    }
    TransformSetLocalPosition(owner, relayEyeX, relayEyeY, relayEyeZ);
    TransformSetLocalRotation(owner, (0.0 - viewPitch) * relayDegrees, (0.0 - viewYaw) * relayDegrees, 0.0);
    TransformSetLocalPosition(relaySky, relayEyeX, relayEyeY, relayEyeZ);
    if ((showWeapon && (!relayWeaponVisible)) || ((!showWeapon) && relayWeaponVisible)) {
        relayWeapon.SetActive(showWeapon);
        relayWeaponVisible = showWeapon;
    }
    if (showWeapon) {
        var localPlayer = players[localId];
        relayUpdateWeapon(localPlayer, float(min(max(tick - relayViewTick, 0), 5)) * 0.02);
    }
    relayViewTick = tick;
}

// A shadow falls directly below the feet, without the player's collision radius.
fun relayShadowHeight(x, y, z) {
    if (y < 0.9) { return 0.0; }
    var id = 0;
    while (id < 12) {
        var top = relayTop[id];
        if (y >= top && x > (relayMinX[id]) && x < (relayMaxX[id]) &&
            z > (relayMinZ[id]) && z < (relayMaxZ[id])) {
            return top;
        }
        id = id + 1;
    }
    return 0.0;
}

fun relayShowFigure(figure, visible) {
    if ((visible && (!figure.visible)) || ((!visible) && figure.visible)) {
        var body = figure.body;
        var left = figure.leftLeg;
        var right = figure.rightLeg;
        var rifle = figure.rifle;
        var shadow = figure.shadow;
        body.SetActive(visible);
        left.SetActive(visible);
        right.SetActive(visible);
        rifle.SetActive(visible);
        shadow.SetActive(visible);
        figure.visible = visible;
    }
}

fun relayUpdateFigure(player, figure) {
    var yaw = player.yaw;
    var pitch = player.pitch;
    var sy = sin(yaw);
    var cy = cos(yaw);
    var yawDegrees = (0.0 - yaw) * relayDegrees;
    var speed = sqrt((player.vx) * (player.vx) + (player.vz) * (player.vz));
    var walk = min(speed / 5.0, 1.0);
    var phase = sin(figure.stride);
    var x = figure.x;
    var y = (figure.y) + 0.035 * walk * phase * phase;
    var z = figure.z;
    TransformSetLocalPosition(figure.body, x, y, z);
    TransformSetLocalRotation(figure.body, 0.0, yawDegrees, 0.0);
    var hipX = 0.16 * cy - 0.045 * sy;
    var hipZ = 0.16 * sy + 0.045 * cy;
    var swing = (0.08 + 0.35 * phase * walk) * relayDegrees;
    TransformSetLocalPosition(figure.leftLeg, x - hipX, y + 0.92, z - hipZ);
    TransformSetLocalRotation(figure.leftLeg, swing, yawDegrees, 0.0);
    TransformSetLocalPosition(figure.rightLeg, x + hipX, y + 0.92, z + hipZ);
    TransformSetLocalRotation(figure.rightLeg, 0.0 - swing, yawDegrees, 0.0);
    var ground = relayShadowHeight(x, figure.y, z);
    TransformSetLocalPosition(figure.shadow, x, ground + 0.018, z);
    var gripX = x - 0.36 * sy;
    var gripY = y + 1.25;
    var gripZ = z + 0.36 * cy;
    TransformSetLocalPosition(figure.rifle, gripX, gripY, gripZ);
    TransformSetLocalRotation(figure.rifle, (0.0 - pitch) * relayDegrees, yawDegrees, 0.0);
    if (player.cooldown > 0.08) {
        var forward = 0.45 * cos(pitch);
        relayMuzzleX = gripX - forward * sy;
        relayMuzzleY = gripY + 0.45 * sin(pitch);
        relayMuzzleZ = gripZ + forward * cy;
    }
}

fun relayUpdateShot(player, figure, local, shot) {
    var showTrace = false;
    var showFlash = false;
    if (shot) {
        var x = player.ix;
        var y = player.iy;
        var z = player.iz;
        var dx = x - relayEyeX;
        var dy = y - relayEyeY;
        var dz = z - relayEyeZ;
        var impactDistance = sqrt(dx * dx + dy * dy + dz * dz);
        dx = x - relayMuzzleX;
        dy = y - relayMuzzleY;
        dz = z - relayMuzzleZ;
        var horizontal = sqrt(dx * dx + dz * dz);
        var distance = sqrt(horizontal * horizontal + dy * dy);
        if (distance >= 0.1) { showTrace = true; }
        if (impactDistance >= 1.0) { showFlash = true; }
        if (showTrace) {
            // Stop incoming tracers short of the camera on a close impact.
            if ((!local) && impactDistance < 1.0) {
                distance = max(0.01, distance + impactDistance - 1.0);
            }
            TransformSetLocalScale(figure.trace, 1.0, 1.0, distance);
            TransformSetLocalPosition(figure.trace, relayMuzzleX, relayMuzzleY, relayMuzzleZ);
            var pitch = relayAtan2(dy, horizontal);
            var yaw = relayAtan2(dx, dz);
            TransformSetLocalRotation(figure.trace, (0.0 - pitch) * relayDegrees, yaw * relayDegrees, 0.0);
        }
        if (showFlash) {
            var scale = min(1.0, impactDistance * 0.25);
            TransformSetLocalScale(figure.flash, scale, scale, scale);
            TransformSetLocalPosition(figure.flash, x, y, z);
        }
    }
    if ((showTrace && (!figure.tracing)) || ((!showTrace) && figure.tracing)) {
        var trace = figure.trace;
        trace.SetActive(showTrace);
        figure.tracing = showTrace;
    }
    if ((showFlash && (!figure.flashing)) || ((!showFlash) && figure.flashing)) {
        var flash = figure.flash;
        flash.SetActive(showFlash);
        figure.flashing = showFlash;
    }
}

fun updateView(dt) {
    var alpha = min(max(accumulator / 0.02, 0.0), 1.0);
    var id = 0;
    while (id < 8) {
        var player = players[id];
        var figure = relayFigures[id];
        if (player.active) { relayInterpolate(player, figure, alpha); }
        id = id + 1;
    }
    relayUpdateCamera();
    // Draw the local shot while the first-person muzzle is still current.
    if (relayWeaponVisible) {
        var player = players[localId];
        var figure = relayFigures[localId];
        relayShowFigure(figure, false);
        relayUpdateShot(player, figure, true, (player.cooldown) > 0.08);
    }
    id = 0;
    while (id < 8) {
        if (id != localId || (!relayWeaponVisible)) {
            var player = players[id];
            var figure = relayFigures[id];
            if (player.active && player.health > 0 && id != localId) {
                relayShowFigure(figure, true);
                relayUpdateFigure(player, figure);
                relayUpdateShot(player, figure, false, (player.cooldown) > 0.08);
            } else if (figure.visible || figure.tracing || figure.flashing) {
                relayShowFigure(figure, false);
                relayUpdateShot(player, figure, false, false);
            }
        }
        id = id + 1;
    }
}

// Relay HUD. All coordinates are in the canvas's 1280 x 720 reference space.
var hudObjects = dictionary();
var hudText = dictionary();
var hudWidth = 0.0;
var hudHeight = 0.0;
var hudHealth = -1;
var hudAmmo = -1;

fun initHud() {
    var names = ["Canvas", "Damage", "Network", "Status", "Roster", "Scoreboard", "Frags", "Leader", "Time",
        "Health panel", "Health", "Health bar", "Health low", "Ammo panel", "Ammo", "Ammo bar", "Ammo low",
        "Reticle", "Hit", "Notice", "Message", "Menu", "Action", "Bots", "Bindings"];
    for (name : names) {
        var widget = SceneFindByName(owner, "HUD " + name);
        Debug.Assert(widget != null, "Missing HUD object " + name);
        hudObjects[name] = widget;
        hudText[name] = "";
    }
    hudWidth = 0.0;
    hudHeight = 0.0;
    hudHealth = -1;
    hudAmmo = -1;
}

fun hudVisible(name, visible) {
    var widget = hudObjects[name];
    if (visible) {
        if (!widget.IsSelfActive()) { widget.SetActive(true); }
    } else if (widget.IsSelfActive()) {
        widget.SetActive(false);
    }
}

fun hudWrite(name, text) {
    if (hudText[name] != text) {
        var widget = hudObjects[name];
        TextSet(widget, text);
        hudText[name] = text;
    }
}

fun hudPlace(name, x, y) {
    var widget = hudObjects[name];
    var pose = widget.GetTransform();
    pose.SetLocalPosition(Vector3(x, y, 0.0));
}

fun hudScale(name, x, y) {
    var widget = hudObjects[name];
    var pose = widget.GetTransform();
    pose.SetLocalScale(Vector3(x, y, 1.0));
}

fun hudLayout() {
    var size = Window.GetPixelSize();
    if ((size.x) <= 0.0 || (size.y) <= 0.0) { return; }
    if ((size.x) == hudWidth && (size.y) == hudHeight) { return; }
    hudWidth = (size.x);
    hudHeight = (size.y);
    var scale = min(hudWidth / 1280.0, hudHeight / 720.0);
    hudScale("Canvas", scale, scale);
    hudPlace("Canvas", hudWidth * 0.5, hudHeight * 0.5);
    var halfWidth = hudWidth * 0.5 / scale;
    var halfHeight = hudHeight * 0.5 / scale;
    hudPlace("Damage", 0.0 - halfWidth, 0.0 - halfHeight);
    hudScale("Damage", halfWidth / 640.0, halfHeight / 360.0);
    // Keep the top panels below the play controls in the desktop editor.
    var topMargin = max(24.0, 32.0 / scale);
    hudPlace("Network", 24.0 - halfWidth, topMargin - halfHeight);
    hudPlace("Scoreboard", -167.0, topMargin - halfHeight);
    hudPlace("Health panel", 24.0 - halfWidth, halfHeight - 100.0);
    hudPlace("Ammo panel", halfWidth - 204.0, halfHeight - 100.0);
    hudPlace("Menu", -366.0, halfHeight - 136.0);
}

fun hudTwoDigits(number) {
    if (number < 10) { return "0" + string(number); }
    return string(number);
}

fun hudSeconds(seconds) {
    var rounded = int(seconds);
    if (float(rounded) < seconds) { rounded = rounded + 1; }
    return max(0, rounded);
}

fun hudTenths(seconds) {
    var ticks = int(seconds * 10.0 + 0.5);
    return string(int(ticks / 10)) + "." + string(ticks % 10);
}

fun hudMenu(connected) {
    hudVisible("Menu", (!captured));
    if (captured) { return; }
    if (enteringIp) {
        var ip = address + "_";
        if (address == "") { ip = "127.0.0.1"; }
        hudWrite("Action", "HOST IP    " + ip);
        hudWrite("Bots", "LEAVE EMPTY FOR LOCALHOST");
        hudWrite("Bindings", "TYPE IPV4     ENTER CONNECT     ESC CANCEL");
        return;
    }
    hudWrite("Action", "1  PRACTICE       2  HOST LAN       3  JOIN LAN");
    hudWrite("Bots", "- / +    BOTS NEXT GAME    " + string(botCount));
    if (connected) {
        hudWrite("Bindings", "CLICK TO PLAY    WASD MOVE    SPACE JUMP    LMB FIRE    R RELOAD    ESC MENU");
    } else {
        hudWrite("Bindings", "SELECT MODE TO CHANGE SESSION");
    }
}

fun hudScores(player) {
    var humans = 0;
    var bots = 0;
    var lead = 0;
    for (participant : players) {
        if ((participant.active)) {
            if ((participant.bot)) { bots = bots + 1; }
            else { humans = humans + 1; }
            lead = max(lead, (participant.frags));
        }
    }
    hudWrite("Status", networkLabel);
    hudWrite("Roster", "P" + string(localId + 1) + "    PLAYERS " + string(humans) + "    BOTS " + string(bots));
    hudWrite("Frags", string((player.frags)));
    hudWrite("Leader", string(lead));
    var seconds = hudSeconds(remaining);
    hudWrite("Time", hudTwoDigits(int(seconds / 60)) + ":" + hudTwoDigits(seconds % 60));
}

fun hudVitals(player) {
    if ((player.health) != hudHealth) {
        hudHealth = (player.health);
        hudWrite("Health", string(hudHealth));
        hudVisible("Health bar", hudHealth > 0);
        hudVisible("Health low", hudHealth <= 25);
        if (hudHealth > 0) { hudScale("Health bar", float(hudHealth) / 100.0, 1.0); }
    }
    if ((player.ammo) != hudAmmo) {
        hudAmmo = (player.ammo);
        hudWrite("Ammo", hudTwoDigits(hudAmmo));
        hudVisible("Ammo bar", hudAmmo > 0);
        hudVisible("Ammo low", hudAmmo <= 5);
        if (hudAmmo > 0) { hudScale("Ammo bar", float(hudAmmo) / 24.0, 1.0); }
    }
}

fun hudNotice(player) {
    var text = "";
    if (intermission > 0.0) {
        var result = "P" + string(winner + 1) + " WINS";
        if (winner == localId) { result = "VICTORY"; }
        text = result + "  /  NEXT ROUND " + string(hudSeconds(intermission));
    } else if ((player.health) <= 0) {
        text = "RESPAWN  " + hudTenths((player.respawn));
    } else if ((player.reload) > 0.0) {
        text = "RELOADING  " + hudTenths((player.reload));
    } else if ((player.protection) > 0.0 && captured) {
        text = "SPAWN SHIELD";
    }
    hudVisible("Notice", text != "");
    if (text != "") { hudWrite("Message", text); }
}

fun updateHud() {
    hudLayout();
    var connected = false;
    if (localId >= 0 && localId < length(players)) {
        var current = players[localId];
        connected = (current.active);
    }
    hudMenu(connected);
    hudVisible("Network", connected);
    hudVisible("Scoreboard", connected);
    hudVisible("Health panel", connected);
    hudVisible("Ammo panel", connected);
    if (!connected) {
        hudVisible("Reticle", false);
        hudVisible("Damage", false);
        hudVisible("Notice", true);
        hudWrite("Message", networkLabel);
        return;
    }
    var player = players[localId];
    var playing = (player.health) > 0 && intermission <= 0.0;
    hudVisible("Reticle", playing && captured);
    hudVisible("Hit", (player.hit) > 0.0);
    hudVisible("Damage", playing && (player.hurt) > 0.0);
    hudScores(player);
    hudVitals(player);
    hudNotice(player);
}

// Sample button edges at display rate. Keep short taps until a simulation step consumes them.
var held = dictionary();
var addressPrefix = dictionary();
var wantJump = false;
var wantReload = false;
var wantShot = false;
var firing = false;
var attackHeld = false;
var restoreSession = false;
var moveForward = 0.0;
var moveRight = 0.0;

fun pressed(key) {
    var down = Inputs.GetKeyDown(key);
    var old = held[key];
    held[key] = down;
    if (down && (!old)) { return true; }
    return false;
}

fun releaseCursor() {
    if (captured) { InputSetMouseCaptured(false); }
    captured = false;
    enteringIp = false;
    moveForward = 0.0;
    moveRight = 0.0;
    wantJump = false;
    wantReload = false;
    wantShot = false;
    firing = false;
}

fun startGame(mode) {
    releaseCursor();
    NetClose(owner);
    resetNetwork();
    resetMatch(botCount);
    accumulator = 0.0;
    localId = 0;
    viewYaw = 0.0;
    viewPitch = 0.0;
    enteredWorld = false;
    if (mode == practice) { enteredWorld = true; }
    retryAfter = 0.0;
    networkMode = mode;
    networkLabel = "PRACTICE";
    if (mode == hostMode) {
        NetHost(owner, port, 8 - botCount);
        networkLabel = NetStatus(owner);
    }
    if (mode == joinMode) {
        for (p : players) { p.active = false; }
        localId = -1;
        if (address == "") { address = "127.0.0.1"; }
        NetJoin(owner, address, port);
        networkLabel = NetStatus(owner);
    }
    savePreviousView();
}

fun addAddressPart(part) {
    if (length(address) < 15) {
        addressPrefix[length(address)] = address;
        address = address + part;
    }
}

fun readMenu(enter, click) {
    var erase = pressed(Key.BACKSPACE);
    var dot = pressed(Key.PERIOD);
    var padDot = pressed(99);
    var fewer = pressed(Key.MINUS);
    var more = pressed(Key.EQUAL);
    var padFewer = pressed(Key.KP_SUBTRACT);
    var padMore = pressed(Key.KP_ADD);
    if (enteringIp) {
        if (erase && length(address) > 0) { address = addressPrefix[length(address) - 1]; }
        if (dot || padDot) { addAddressPart("."); }
        if (enter) { startGame(joinMode); return; }
    } else {
        if (fewer || padFewer) { botCount = max(0, botCount - 1); }
        if (more || padMore) { botCount = min(6, botCount + 1); }
        if ((enter || click) && localId >= 0 && enteredWorld) {
            if (InputSetMouseCaptured(true)) { captured = true; }
            return;
        }
    }
    // Raw keyboard scan codes. The number row and the keypad both run from 1 to 9, then 0.
    var i = 0;
    while (i < 10) {
        var digit = (i + 1) % 10;
        var top = pressed(30 + i);
        var pad = pressed(89 + i);
        if (top || pad) {
            if (enteringIp) { addAddressPart(string(digit)); }
            else if (digit == 1) { startGame(practice); }
            else if (digit == 2) { startGame(hostMode); }
            else if (digit == 3) { enteringIp = true; address = ""; }
        }
        i = i + 1;
    }
}

fun readControls() {
    var fire = Inputs.GetMouseButtonDown(MouseButton.BUTTON_LEFT);
    if (Inputs.GetKeyDown(Key.F)) { fire = true; }
    var click = fire && (!attackHeld);
    attackHeld = fire;
    var escape = pressed(Key.ESCAPE);
    var enter = pressed(Key.ENTER);
    var padEnter = pressed(Key.KP_ENTER);
    var jump = pressed(Key.SPACE);
    var reload = pressed(Key.R);
    if (escape || (!Inputs.HasFocus())) { releaseCursor(); return; }
    if (!captured) {
        if (Inputs.CanControlCamera()) { readMenu(enter || padEnter, click); }
        return;
    }
    if (!InputIsMouseCaptured()) { releaseCursor(); return; }
    var delta = Inputs.GetMouseDelta();
    viewYaw = viewYaw + (delta.x) * sensitivity;
    if (viewYaw > 3.14159265) { viewYaw = viewYaw - 6.28318531; }
    if (viewYaw < -3.14159265) { viewYaw = viewYaw + 6.28318531; }
    viewPitch = min(1.5, max(-1.5, viewPitch - (delta.y) * sensitivity));
    moveForward = 0.0;
    moveRight = 0.0;
    if (Inputs.GetKeyDown(Key.W)) { moveForward = moveForward + 1.0; }
    if (Inputs.GetKeyDown(Key.S)) { moveForward = moveForward - 1.0; }
    if (Inputs.GetKeyDown(Key.D)) { moveRight = moveRight + 1.0; }
    if (Inputs.GetKeyDown(Key.A)) { moveRight = moveRight - 1.0; }
    if (jump) { wantJump = true; }
    if (reload) { wantReload = true; }
    if (click) { wantShot = true; }
    firing = fire;
}

fun pollSession() {
    NetPoll(owner);
    var status = NetStatus(owner);
    networkLabel = status;
    localId = NetLocalId(owner);
    if (status == "HOST") { networkLabel = "HOST :" + string(port); }
    if (status == "CONNECTED") { networkLabel = "LAN " + address; }
    if (localId < 0) {
        if (enteredWorld) {
            releaseCursor();
            enteredWorld = false;
            for (p : players) { p.active = false; }
        }
        if (networkMode == joinMode && status == "TIMEOUT") {
            retryAfter = retryAfter + 0.02;
            if (retryAfter >= 1.0) {
                resetNetwork();
                NetJoin(owner, address, port);
                retryAfter = 0.0;
            }
        }
    }
}

fun gameStep() {
    savePreviousView();
    if (networkMode != practice) { pollSession(); }
    if (localId < 0) { return; }
    var p = players[localId];
    var beforeHealth = (p.health);
    var beforeRound = intermission;
    var beforeCooldown = (p.cooldown);
    var beforeHit = (p.hit);
    p.forward = moveForward;
    p.right = moveRight;
    p.aimYaw = viewYaw;
    p.aimPitch = viewPitch;
    p.jump = wantJump;
    p.refill = wantReload;
    p.shoot = firing;
    if (wantShot) { p.shoot = true; }
    if (networkMode == hostMode) { hostStep(); }
    else if (networkMode == joinMode) { clientStep(); }
    else { stepMatch(); }
    wantJump = false;
    wantReload = false;
    wantShot = false;
    if (!p.active) { return; }
    if ((!enteredWorld) || (beforeHealth <= 0 && (p.health) > 0) || (beforeRound > 0.0 && intermission <= 0.0)) {
        viewYaw = relayAtan2((p.x), 0.0 - (p.z));
        viewPitch = 0.0;
        enteredWorld = true;
    }
    if (captured) {
        if ((p.cooldown) > beforeCooldown) { Audio.Play("/sounds/relay/pulse.wav"); }
        if ((p.hit) > beforeHit) { Audio.Play("/sounds/relay/hit.wav"); }
    }
}

fun OnStart() {
    botCount = max(0, min(6, int(parameterNumber("Bots", 4))));
    sensitivity = min(2.0, max(0.001, parameterNumber("Sensitivity", 0.12))) * 0.01745329252;
    port = int(parameterNumber("Port", 27950));
    address = parameterString("Host", "127.0.0.1");
    var mode = parameterString("Mode", "practice");
    var keyIndex = 0;
    while (keyIndex < 128) {
        held[keyIndex] = false;
        keyIndex = keyIndex + 1;
    }
    initView();
    initHud();
    if (mode == "host") { startGame(hostMode); }
    else if (mode == "join") { startGame(joinMode); }
    else { startGame(practice); }
    updateView(0.0);
    updateHud();
}

fun OnUpdate(dt) {
    readControls();
    if (captured || networkMode != practice) { accumulator = accumulator + min(dt, 0.16); }
    while (accumulator >= 0.02) {
        accumulator = accumulator - 0.02;
        gameStep();
    }
    updateView(dt);
    updateHud();
}

fun OnDisable() {
    releaseCursor();
    NetClose(owner);
    restoreSession = true;
}

fun OnEnable() {
    if (restoreSession) {
        restoreSession = false;
        startGame(networkMode);
    }
}
