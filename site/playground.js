/* PawHerd Interactive Mini macOS Desktop Playground */
(() => {
  const LOGIC_W = 1080;
  const LOGIC_H = 410;
  const FLOOR_Y = 382;
  const GRAVITY = 1220;
  const SCALE = 1.48;

  const INITIAL_CAST = ["notes", "wechat", "weather", "claude"];
  const PREVIEW_POOL = ["notes", "wechat", "weather", "claude", "chrome", "figma"];

  // Retro macOS windows pets can stand on & climb along
  const WINDOWS = [
    { id: "notes", title: "Notes", x: 96, y: 168, w: 238, h: 118, header: "#F8C146", body: "#FFFDF8" },
    { id: "safari", title: "Safari", x: 452, y: 122, w: 280, h: 132, header: "#8CC4E8", body: "#FFFDF8" },
  ];

  const HUT = { x: 926, y: FLOOR_Y - 42 * 2.15 + 4, w: 44 * 2.15, h: 42 * 2.15 };

  const state = {
    canvas: null,
    ctx: null,
    bubbleLayer: null,
    manifest: null,
    sprites: {},
    huts: {},
    pets: [],
    particles: [],
    puddles: [],
    snowBanks: new Float32Array(27),
    weather: "clear", // clear | rain | wind | snow
    weatherDrops: [],
    theme: "day",
    laserActive: false,
    laserPos: { x: LOGIC_W / 2, y: FLOOR_Y - 40, inside: false },
    laserTrail: [],
    dragging: null,
    dragOffset: { x: 0, y: 0 },
    pointer: { x: 0, y: 0, down: false, startX: 0, startY: 0, startTime: 0 },
    lastTime: 0,
    rafId: 0,
    paused: false,
    reducedMotion: window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches,
    ready: false,
    onDiscoveredChange: null,
    onQuip: null,
    onSfx: null,
    getQuip: null,
    getName: null,
    getTeaser: null,
    teaserEl: null,
    teaserTimer: 0,
  };

  function rand(min, max) {
    return min + Math.random() * (max - min);
  }

  function loadImage(src) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = reject;
      img.src = src;
    });
  }

  function sfx(type) {
    if (typeof state.onSfx === "function") state.onSfx(type);
  }

  function notifyCount() {
    if (typeof state.onDiscoveredChange === "function") {
      state.onDiscoveredChange(state.pets.length, PREVIEW_POOL.length);
    }
  }

  function showCabinTeaser(text) {
    if (!state.bubbleLayer || !text) return;
    if (state.teaserEl) state.teaserEl.remove();
    const el = document.createElement("div");
    el.className = "cabin-teaser-bubble";
    el.textContent = text;
    state.bubbleLayer.appendChild(el);
    state.teaserEl = el;
    state.teaserTimer = 3.2;
  }

  function spawnParticles(x, y, kind, count = 8) {
    for (let i = 0; i < count; i++) {
      state.particles.push({
        x: x + rand(-10, 10),
        y: y + rand(-8, 8),
        vx: rand(-90, 90),
        vy: kind === "heart" ? rand(-75, -35) : rand(-160, -45),
        life: 0,
        maxLife: kind === "heart" ? rand(0.65, 1.0) : rand(0.45, 0.85),
        kind,
        color: kind === "heart"
          ? (i % 2 === 0 ? "#EC5F67" : "#F697A2")
          : ["#F8C146", "#D96846", "#5B9A5A", "#FFFDF8", "#65B2F5"][i % 5],
        size: kind === "heart" ? 5 : 4,
      });
    }
  }

  function showBubble(pet, text) {
    if (!state.bubbleLayer || !text) return;
    // Replace existing bubble for this pet
    const old = state.bubbleLayer.querySelector(`[data-pet="${pet.id}"]`);
    if (old) old.remove();

    const el = document.createElement("div");
    el.className = "pet-bubble";
    el.dataset.pet = pet.id;
    el.textContent = text;
    state.bubbleLayer.appendChild(el);
    pet.bubbleEl = el;
    pet.bubbleTimer = 2.6;
    positionBubble(pet);
  }

  function positionBubble(pet) {
    if (!pet.bubbleEl) return;
    const pctX = Math.max(10, Math.min(90, (pet.x / LOGIC_W) * 100));
    const topY = pet.y - pet.drawH - 8;
    const pctY = Math.max(14, (topY / LOGIC_H) * 100);
    pet.bubbleEl.style.left = `${pctX}%`;
    pet.bubbleEl.style.top = `${pctY}%`;
  }

  function getPetMeta(id) {
    return state.manifest?.pets?.[id] || { cellW: 42, cellH: 48, logicalW: 42, logicalH: 48, frames: 13 };
  }

  function createPet(id, x, y, spawnBounce = false) {
    const meta = getPetMeta(id);
    const drawW = meta.logicalW * SCALE;
    const drawH = meta.logicalH * SCALE;
    return {
      id,
      x,
      y,
      vx: (Math.random() < 0.5 ? -1 : 1) * rand(38, 62),
      vy: spawnBounce ? -290 : 0,
      facing: Math.random() < 0.5 ? 1 : -1,
      mode: spawnBounce ? "fall" : "walk", // walk | idle | sit | climb | fall | held | chase
      modeTimer: rand(2.2, 5.5),
      animTime: rand(0, 10),
      blinkTimer: rand(2, 5),
      blinking: false,
      climbWin: null,
      climbSide: "right",
      supportWin: null,
      drawW,
      drawH,
      meta,
      bubbleEl: null,
      bubbleTimer: 0,
      hopCooldown: 0,
      happyTimer: 0,
    };
  }

  function addPet(id, fromCabin = false) {
    const existing = state.pets.find((p) => p.id === id);
    if (existing) {
      existing.vy = -210;
      existing.mode = "fall";
      existing.happyTimer = 0.6;
      spawnParticles(existing.x, existing.y - existing.drawH * 0.7, "heart", 4);
      const q = typeof state.getQuip === "function" ? state.getQuip(id) : "!";
      showBubble(existing, q);
      sfx("chirp");
      return existing;
    }
    const startX = fromCabin ? HUT.x + 28 : rand(140, 820);
    const startY = fromCabin ? FLOOR_Y - 12 : FLOOR_Y - 120;
    const pet = createPet(id, startX, startY, true);
    pet.vx = fromCabin ? -rand(65, 115) : rand(-60, 60);
    pet.facing = pet.vx >= 0 ? 1 : -1;
    state.pets.push(pet);
    spawnParticles(startX, startY - 32, "sparkle", 12);
    const q = typeof state.getQuip === "function" ? state.getQuip(id) : "Hello!";
    showBubble(pet, q);
    sfx("pop");
    notifyCount();
    return pet;
  }

  function summonNext() {
    const next = PREVIEW_POOL.find((id) => !state.pets.some((p) => p.id === id));
    if (next) {
      return addPet(next, true);
    }
    // All preview visitors are out — keep the cabin playful with a mystery teaser!
    state.pets.forEach((p) => {
      if (p.mode !== "held" && p.mode !== "climb") {
        p.vy = -rand(160, 240);
        p.mode = "fall";
        p.happyTimer = 0.6;
      }
    });
    spawnParticles(HUT.x + HUT.w * 0.45, HUT.y + 18, "sparkle", 14);
    const teaser = typeof state.getTeaser === "function"
      ? state.getTeaser()
      : "More secret companions await inside ✨";
    showCabinTeaser(teaser);
    sfx("pop");
    return null;
  }

  function initWeatherDrops() {
    state.weatherDrops = [];
    if (state.weather === "clear") {
      const count = 16;
      for (let i = 0; i < count; i++) {
        state.weatherDrops.push({
          x: rand(0, LOGIC_W),
          y: rand(20, FLOOR_Y - 20),
          vx: rand(-12, 12),
          vy: rand(-8, 8),
          size: rand(2, 4),
          phase: rand(0, Math.PI * 2),
        });
      }
    } else if (state.weather === "rain") {
      for (let i = 0; i < 65; i++) {
        state.weatherDrops.push({
          x: rand(0, LOGIC_W),
          y: rand(0, FLOOR_Y),
          vx: -65,
          vy: rand(420, 560),
          len: rand(12, 20),
        });
      }
    } else if (state.weather === "wind") {
      const colors = ["#E67E45", "#F0A83C", "#C9523B", "#94B35B"];
      for (let i = 0; i < 24; i++) {
        state.weatherDrops.push({
          x: rand(0, LOGIC_W),
          y: rand(0, FLOOR_Y - 10),
          vx: rand(95, 165),
          vy: rand(28, 65),
          phase: rand(0, Math.PI * 2),
          color: colors[i % colors.length],
          size: rand(5, 8),
        });
      }
    } else if (state.weather === "snow") {
      for (let i = 0; i < 55; i++) {
        state.weatherDrops.push({
          x: rand(0, LOGIC_W),
          y: rand(0, FLOOR_Y),
          vx: rand(-18, 18),
          vy: rand(35, 78),
          size: rand(3, 6),
          phase: rand(0, Math.PI * 2),
        });
      }
    }
  }

  function setWeather(kind) {
    state.weather = kind;
    state.puddles = [];
    if (kind !== "snow") state.snowBanks.fill(0);
    initWeatherDrops();
    sfx("toggle");
  }

  function setTheme(theme) {
    state.theme = theme === "night" ? "night" : "day";
  }

  function toggleLaser(force) {
    state.laserActive = typeof force === "boolean" ? force : !state.laserActive;
    state.laserTrail = [];
    const wrap = document.getElementById("desktop-canvas-wrap");
    if (wrap) wrap.classList.toggle("laser-active", state.laserActive);
    sfx("toggle");
    return state.laserActive;
  }

  function getSupportY(x, prevY, currY) {
    let bestY = FLOOR_Y;
    let bestWin = null;
    for (const w of WINDOWS) {
      if (x >= w.x + 10 && x <= w.x + w.w - 10) {
        if (prevY <= w.y + 8 && currY >= w.y && w.y < bestY) {
          bestY = w.y;
          bestWin = w;
        }
      }
    }
    return { y: bestY, win: bestWin };
  }

  function updatePet(pet, dt) {
    pet.animTime += dt;
    if (pet.happyTimer > 0) pet.happyTimer = Math.max(0, pet.happyTimer - dt);
    if (pet.hopCooldown > 0) pet.hopCooldown = Math.max(0, pet.hopCooldown - dt);

    if (pet.bubbleTimer > 0) {
      pet.bubbleTimer -= dt;
      if (pet.bubbleTimer <= 0 && pet.bubbleEl) {
        pet.bubbleEl.remove();
        pet.bubbleEl = null;
      } else {
        positionBubble(pet);
      }
    }

    // Blink
    pet.blinkTimer -= dt;
    if (pet.blinkTimer <= 0) {
      pet.blinking = !pet.blinking;
      pet.blinkTimer = pet.blinking ? 0.14 : rand(2.2, 5.2);
    }

    if (pet.mode === "held") return;

    // Laser pointer chase overrides idle/walk
    if (state.laserActive && state.laserPos.inside && pet.mode !== "fall") {
      if (pet.mode === "climb") {
        pet.mode = "fall";
        pet.vy = -60;
      }
      const dx = state.laserPos.x - pet.x;
      const dist = Math.abs(dx);
      if (dist > 14) {
        pet.mode = "chase";
        pet.facing = dx >= 0 ? 1 : -1;
        pet.vx = pet.facing * rand(145, 190);
        pet.x += pet.vx * dt;
      } else if (pet.hopCooldown <= 0) {
        pet.vy = -210;
        pet.mode = "fall";
        pet.hopCooldown = rand(0.55, 1.0);
        pet.vx = rand(-25, 25);
        spawnParticles(pet.x, pet.y - pet.drawH, "sparkle", 3);
      }
      // Check falling off window top
      if (pet.supportWin) {
        if (pet.x < pet.supportWin.x + 8 || pet.x > pet.supportWin.x + pet.supportWin.w - 8) {
          pet.supportWin = null;
          pet.mode = "fall";
          pet.vy = 0;
        }
      }
      pet.x = Math.max(36, Math.min(LOGIC_W - 36, pet.x));
      return;
    }

    if (pet.mode === "fall") {
      const prevY = pet.y;
      pet.vy += GRAVITY * dt;
      pet.x += pet.vx * dt;
      pet.y += pet.vy * dt;
      if (pet.x < 36) { pet.x = 36; pet.vx = Math.abs(pet.vx) * 0.6; }
      if (pet.x > LOGIC_W - 36) { pet.x = LOGIC_W - 36; pet.vx = -Math.abs(pet.vx) * 0.6; }

      if (pet.vy >= 0) {
        const hit = getSupportY(pet.x, prevY, pet.y);
        if (pet.y >= hit.y) {
          pet.y = hit.y;
          pet.vy = 0;
          pet.supportWin = hit.win;
          pet.mode = "walk";
          pet.vx = pet.facing * rand(36, 58);
          pet.modeTimer = rand(2.5, 5.5);
          if (state.weather === "rain" && !hit.win) {
            spawnParticles(pet.x, FLOOR_Y, "sparkle", 3);
          }
        }
      }
      return;
    }

    if (pet.mode === "climb" && pet.climbWin) {
      pet.y -= 52 * dt;
      if (pet.y <= pet.climbWin.y) {
        pet.y = pet.climbWin.y;
        pet.x = pet.climbSide === "left" ? pet.climbWin.x + 28 : pet.climbWin.x + pet.climbWin.w - 28;
        pet.supportWin = pet.climbWin;
        pet.climbWin = null;
        pet.mode = "walk";
        pet.facing = pet.climbSide === "left" ? 1 : -1;
        pet.vx = pet.facing * rand(36, 54);
        pet.modeTimer = rand(2.5, 5.0);
      }
      return;
    }

    // Standard walk / idle / sit
    pet.modeTimer -= dt;
    if (pet.modeTimer <= 0) {
      const r = Math.random();
      if (r < 0.25) {
        pet.mode = "sit";
        pet.vx = 0;
        pet.modeTimer = rand(1.8, 3.8);
      } else if (r < 0.42) {
        pet.mode = "idle";
        pet.vx = 0;
        pet.modeTimer = rand(1.2, 2.5);
      } else {
        pet.mode = "walk";
        pet.facing = Math.random() < 0.5 ? 1 : -1;
        pet.vx = pet.facing * rand(34, 62);
        pet.modeTimer = rand(2.6, 5.5);
      }
    }

    if (pet.mode === "walk" || pet.mode === "chase") {
      pet.x += pet.vx * dt;
      if (pet.supportWin) {
        const minX = pet.supportWin.x + 20;
        const maxX = pet.supportWin.x + pet.supportWin.w - 20;
        if (pet.x < minX || pet.x > maxX) {
          if (Math.random() < 0.4) {
            // Hop off window!
            pet.supportWin = null;
            pet.mode = "fall";
            pet.vy = -120;
          } else {
            pet.x = Math.max(minX, Math.min(maxX, pet.x));
            pet.facing *= -1;
            pet.vx = pet.facing * Math.abs(pet.vx);
          }
        }
      } else {
        if (pet.x < 40) {
          pet.x = 40; pet.facing = 1; pet.vx = Math.abs(pet.vx);
        } else if (pet.x > HUT.x - 16) {
          pet.x = HUT.x - 16; pet.facing = -1; pet.vx = -Math.abs(pet.vx);
        }

        // Occasionally climb a window side edge!
        if (!state.laserActive && Math.random() < dt * 0.45) {
          for (const w of WINDOWS) {
            const nearLeft = Math.abs(pet.x - (w.x - 6)) < 14 && pet.facing === 1;
            const nearRight = Math.abs(pet.x - (w.x + w.w + 6)) < 14 && pet.facing === -1;
            if (nearLeft || nearRight) {
              pet.mode = "climb";
              pet.climbWin = w;
              pet.climbSide = nearLeft ? "left" : "right";
              pet.x = nearLeft ? w.x - 4 : w.x + w.w + 4;
              pet.y = Math.min(FLOOR_Y, w.y + w.h);
              break;
            }
          }
        }
      }
    }
  }

  function updateWeather(dt) {
    for (const d of state.weatherDrops) {
      if (state.weather === "clear") {
        d.phase += dt * 1.6;
        d.x += (d.vx + Math.sin(d.phase) * 10) * dt;
        d.y += Math.cos(d.phase * 0.9) * 8 * dt;
        if (d.x < 0) d.x = LOGIC_W;
        if (d.x > LOGIC_W) d.x = 0;
        if (d.y < 10) d.y = FLOOR_Y - 25;
        if (d.y > FLOOR_Y - 12) d.y = 18;
      } else if (state.weather === "rain") {
        d.x += d.vx * dt;
        d.y += d.vy * dt;
        if (d.y >= FLOOR_Y) {
          if (state.puddles.length < 10 && Math.random() < 0.25) {
            state.puddles.push({ x: d.x, r: 2, life: 0, maxLife: 0.45 });
          }
          d.y = rand(-40, -4);
          d.x = rand(0, LOGIC_W + 120);
        }
      } else if (state.weather === "wind") {
        d.phase += dt * 3.2;
        d.x += d.vx * dt;
        d.y += (d.vy + Math.sin(d.phase) * 28) * dt;
        if (d.x > LOGIC_W + 20 || d.y > FLOOR_Y) {
          d.x = rand(-40, LOGIC_W * 0.4);
          d.y = rand(-20, FLOOR_Y * 0.6);
        }
      } else if (state.weather === "snow") {
        d.phase += dt * 1.8;
        d.x += (d.vx + Math.sin(d.phase) * 20) * dt;
        d.y += d.vy * dt;
        if (d.y >= FLOOR_Y) {
          const bucket = Math.max(0, Math.min(state.snowBanks.length - 1, Math.floor((d.x / LOGIC_W) * state.snowBanks.length)));
          state.snowBanks[bucket] = Math.min(10, state.snowBanks[bucket] + 0.35);
          d.y = rand(-20, -2);
          d.x = rand(0, LOGIC_W);
        }
      }
    }

    state.puddles = state.puddles.filter((p) => {
      p.life += dt;
      p.r += dt * 26;
      return p.life < p.maxLife;
    });

    state.particles = state.particles.filter((p) => {
      p.life += dt;
      if (p.kind !== "heart") p.vy += 420 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      return p.life < p.maxLife;
    });

    if (state.laserTrail.length > 0) {
      state.laserTrail = state.laserTrail.filter((t) => {
        t.life -= dt * 4;
        return t.life > 0;
      });
    }
  }

  function drawBackground(ctx) {
    const isNight = state.theme === "night";
    const grad = ctx.createLinearGradient(0, 0, 0, FLOOR_Y);
    if (isNight) {
      grad.addColorStop(0, "#1D1B32");
      grad.addColorStop(0.7, "#2E2544");
      grad.addColorStop(1, "#43304A");
    } else if (state.weather === "rain") {
      grad.addColorStop(0, "#B8CBD6");
      grad.addColorStop(1, "#DAE5E9");
    } else if (state.weather === "snow") {
      grad.addColorStop(0, "#CFDDE8");
      grad.addColorStop(1, "#F0F5FA");
    } else {
      grad.addColorStop(0, "#DDEFF6");
      grad.addColorStop(0.68, "#F8F0DF");
      grad.addColorStop(1, "#FCE4BF");
    }
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, LOGIC_W, FLOOR_Y);

    // Subtle pixel clouds (day) or stars/moon (night)
    if (isNight) {
      ctx.fillStyle = "#FFF4C8";
      ctx.beginPath();
      ctx.arc(888, 66, 22, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = "#1D1B32";
      ctx.beginPath();
      ctx.arc(898, 60, 19, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = "rgba(255, 245, 210, 0.85)";
      const stars = [[64, 46], [190, 82], [312, 34], [430, 68], [584, 40], [748, 72], [818, 32], [978, 96], [1028, 44]];
      for (const [sx, sy] of stars) {
        const s = (Math.sin(performance.now() * 0.003 + sx) > 0.2) ? 4 : 2;
        ctx.fillRect(sx, sy, s, s);
      }
    } else {
      ctx.fillStyle = state.weather === "rain" ? "rgba(220,232,238,0.65)" : "rgba(255,253,245,0.82)";
      const drift = (performance.now() * 0.006) % (LOGIC_W + 180);
      drawCloud(ctx, (140 + drift) % (LOGIC_W + 180) - 90, 56, 1.0);
      drawCloud(ctx, (620 + drift * 0.7) % (LOGIC_W + 180) - 90, 74, 0.85);
      drawCloud(ctx, (920 + drift * 0.5) % (LOGIC_W + 180) - 90, 44, 0.72);
    }

    // Subtle meadow hills in distance
    ctx.fillStyle = isNight ? "#263638" : "#A9C88E";
    ctx.fillRect(0, FLOOR_Y - 16, LOGIC_W, 18);
    ctx.fillStyle = isNight ? "#2F4540" : "#8DB56E";
    for (let x = 0; x < LOGIC_W; x += 48) {
      if ((x / 48) % 2 === 0) ctx.fillRect(x, FLOOR_Y - 22, 32, 8);
    }

    // Grass floor strip (Dock shelf)
    ctx.fillStyle = isNight ? "#334A42" : "#6FA55C";
    ctx.fillRect(0, FLOOR_Y, LOGIC_W, LOGIC_H - FLOOR_Y);
    ctx.fillStyle = isNight ? "#4B6958" : "#90C46F";
    ctx.fillRect(0, FLOOR_Y, LOGIC_W, 5);
    ctx.fillStyle = isNight ? "#1E2B28" : "#558246";
    ctx.fillRect(0, FLOOR_Y + 20, LOGIC_W, 10);

    // Snow accumulation on floor
    if (state.weather === "snow") {
      ctx.fillStyle = "#F7FAFE";
      const bw = LOGIC_W / state.snowBanks.length;
      for (let i = 0; i < state.snowBanks.length; i++) {
        const h = state.snowBanks[i];
        if (h > 0.2) {
          ctx.fillRect(i * bw, FLOOR_Y - h, bw + 1, h + 2);
        }
      }
    }
  }

  function drawCloud(ctx, x, y, sc) {
    ctx.fillRect(x, y, 64 * sc, 16 * sc);
    ctx.fillRect(x + 12 * sc, y - 10 * sc, 36 * sc, 12 * sc);
    ctx.fillRect(x + 42 * sc, y - 6 * sc, 18 * sc, 10 * sc);
  }

  function drawWindow(ctx, w) {
    const isNight = state.theme === "night";
    const borderCol = isNight ? "#F2C97D" : "#3B2418";

    // Offset pixel shadow
    ctx.fillStyle = isNight ? "rgba(10, 8, 16, 0.55)" : "rgba(59, 36, 24, 0.25)";
    ctx.fillRect(w.x + 6, w.y + 6, w.w, w.h);

    // Body
    ctx.fillStyle = w.dark ? w.body : (isNight ? "#2B273D" : w.body);
    ctx.fillRect(w.x, w.y, w.w, w.h);

    // Header
    ctx.fillStyle = w.header;
    ctx.fillRect(w.x, w.y, w.w, 26);

    // Border
    ctx.strokeStyle = borderCol;
    ctx.lineWidth = 3;
    ctx.strokeRect(w.x, w.y, w.w, w.h);
    ctx.beginPath();
    ctx.moveTo(w.x, w.y + 26);
    ctx.lineTo(w.x + w.w, w.y + 26);
    ctx.stroke();

    // Traffic lights
    const dots = ["#E9694C", "#FBE48B", "#6AB869"];
    dots.forEach((c, i) => {
      ctx.fillStyle = c;
      ctx.fillRect(w.x + 10 + i * 14, w.y + 8, 9, 9);
    });

    // Title
    ctx.fillStyle = w.dark ? "#F7EFE1" : "#3B2418";
    ctx.font = "bold 12px ui-monospace, SFMono-Regular, Menlo, monospace";
    ctx.fillText(w.title, w.x + 58, w.y + 17);

    // Decorative content lines
    if (w.id === "notes") {
      ctx.fillStyle = isNight ? "rgba(247,239,225,0.22)" : "#E9DDC8";
      ctx.fillRect(w.x + 18, w.y + 42, w.w - 38, 6);
      ctx.fillRect(w.x + 18, w.y + 60, w.w - 64, 6);
      ctx.fillRect(w.x + 18, w.y + 78, w.w - 48, 6);
      ctx.fillRect(w.x + 18, w.y + 96, 84, 6);
    } else {
      // Cozy Safari browser window
      ctx.fillStyle = isNight ? "rgba(255,255,255,0.12)" : "#F2E6D2";
      ctx.fillRect(w.x + 16, w.y + 38, w.w - 32, 18);
      ctx.fillStyle = isNight ? "rgba(247,239,225,0.55)" : "#8A6B57";
      ctx.font = "bold 10px ui-monospace, SFMono-Regular, Menlo, monospace";
      ctx.fillText("pawherd.xyz", w.x + 26, w.y + 51);
      // Warm mini page cards
      ctx.fillStyle = isNight ? "rgba(248,193,70,0.22)" : "#FCE8B6";
      ctx.fillRect(w.x + 16, w.y + 68, 114, 48);
      ctx.fillStyle = isNight ? "rgba(91,154,90,0.26)" : "#DDF0DF";
      ctx.fillRect(w.x + 144, w.y + 68, 120, 21);
      ctx.fillStyle = isNight ? "rgba(217,104,70,0.24)" : "#F9DFD4";
      ctx.fillRect(w.x + 144, w.y + 95, 120, 21);
    }
  }

  function drawHut(ctx) {
    const key = state.weather === "rain" ? "hut-rain" : (state.weather === "snow" ? "hut-snow" : "hut");
    const img = state.huts[key] || state.huts.hut;
    if (!img) return;

    // Ground shadow
    ctx.fillStyle = "rgba(35, 22, 14, 0.25)";
    ctx.beginPath();
    ctx.ellipse(HUT.x + HUT.w * 0.48, FLOOR_Y + 2, 42, 7, 0, 0, Math.PI * 2);
    ctx.fill();

    // Soft lantern glow at night
    if (state.theme === "night") {
      const glow = ctx.createRadialGradient(HUT.x + 36, HUT.y + HUT.h - 24, 6, HUT.x + 36, HUT.y + HUT.h - 24, 72);
      glow.addColorStop(0, "rgba(255, 214, 112, 0.45)");
      glow.addColorStop(1, "rgba(255, 214, 112, 0)");
      ctx.fillStyle = glow;
      ctx.fillRect(HUT.x - 40, HUT.y - 20, 160, 130);
    }

    ctx.drawImage(img, Math.round(HUT.x), Math.round(HUT.y), Math.round(HUT.w), Math.round(HUT.h));

    // Keep the cabin [!] badge playfully bouncing to invite discovery
    const bob = Math.round(Math.sin(performance.now() * 0.006) * 4);
    const bx = HUT.x + HUT.w * 0.46;
    const by = HUT.y - 16 + bob;
    ctx.fillStyle = "#3B2418";
    ctx.fillRect(bx - 12, by - 14, 24, 24);
    ctx.fillStyle = "#F8C146";
    ctx.fillRect(bx - 10, by - 12, 20, 20);
    ctx.fillStyle = "#3B2418";
    ctx.fillRect(bx - 2, by - 9, 4, 9);
    ctx.fillRect(bx - 2, by + 2, 4, 4);
  }

  function drawPet(ctx, pet) {
    const sheet = state.sprites[pet.id];
    if (!sheet) return;

    let frame = 0;
    if (pet.mode === "held") {
      frame = 11 + (Math.floor(pet.animTime * 6) % 2);
    } else if (pet.mode === "climb") {
      frame = 7 + (Math.floor(pet.animTime * 6) % 4);
    } else if (pet.mode === "walk" || pet.mode === "chase") {
      const speed = pet.mode === "chase" ? 11 : 6.5;
      frame = 3 + (Math.floor(pet.animTime * speed) % 4);
    } else if (pet.mode === "sit") {
      frame = 2;
    } else if (pet.blinking) {
      frame = 1;
    } else {
      frame = 0;
    }

    const { cellW, cellH } = pet.meta;
    const sx = frame * cellW;
    const dx = Math.round(pet.x);
    const dy = Math.round(pet.y);

    // Soft ground shadow
    if (pet.mode !== "held" && pet.mode !== "climb") {
      ctx.fillStyle = "rgba(35, 22, 14, 0.2)";
      ctx.beginPath();
      ctx.ellipse(dx, dy + 2, pet.drawW * 0.34, 4, 0, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.save();
    ctx.translate(dx, dy);
    if (pet.mode === "climb") {
      if (pet.climbSide === "left") ctx.scale(-1, 1);
    } else if (pet.facing < 0) {
      ctx.scale(-1, 1);
    }
    if (pet.happyTimer > 0) {
      const s = 1 + Math.sin(pet.happyTimer * 18) * 0.08;
      ctx.scale(s, 1 / s);
    }
    ctx.drawImage(
      sheet,
      sx, 0, cellW, cellH,
      -Math.round(pet.drawW / 2), -Math.round(pet.drawH),
      Math.round(pet.drawW), Math.round(pet.drawH)
    );
    ctx.restore();
  }

  function drawWeatherAndParticles(ctx) {
    if (state.weather === "clear") {
      for (const d of state.weatherDrops) {
        ctx.fillStyle = state.theme === "night"
          ? `rgba(255, 232, 128, ${0.35 + 0.5 * Math.abs(Math.sin(d.phase))})`
          : "rgba(255, 252, 226, 0.65)";
        ctx.fillRect(Math.round(d.x), Math.round(d.y), Math.round(d.size), Math.round(d.size));
      }
    } else if (state.weather === "rain") {
      ctx.strokeStyle = state.theme === "night" ? "rgba(162, 204, 245, 0.55)" : "rgba(86, 138, 178, 0.55)";
      ctx.lineWidth = 2;
      ctx.beginPath();
      for (const d of state.weatherDrops) {
        ctx.moveTo(d.x, d.y);
        ctx.lineTo(d.x - 4, d.y + d.len);
      }
      ctx.stroke();
      for (const p of state.puddles) {
        ctx.strokeStyle = `rgba(195, 225, 248, ${1 - p.life / p.maxLife})`;
        ctx.beginPath();
        ctx.ellipse(p.x, FLOOR_Y + 2, p.r, 2.5, 0, 0, Math.PI * 2);
        ctx.stroke();
      }
    } else if (state.weather === "wind") {
      for (const d of state.weatherDrops) {
        ctx.fillStyle = d.color;
        ctx.fillRect(Math.round(d.x), Math.round(d.y), Math.round(d.size), Math.round(d.size * 0.65));
      }
    } else if (state.weather === "snow") {
      ctx.fillStyle = "#FFFFFF";
      for (const d of state.weatherDrops) {
        ctx.fillRect(Math.round(d.x), Math.round(d.y), Math.round(d.size), Math.round(d.size));
      }
    }

    // Sparkles & pixel hearts
    for (const p of state.particles) {
      const alpha = Math.max(0, 1 - p.life / p.maxLife);
      ctx.globalAlpha = alpha;
      ctx.fillStyle = p.color;
      if (p.kind === "heart") {
        const s = 3;
        const x = Math.round(p.x);
        const y = Math.round(p.y);
        ctx.fillRect(x - s * 2, y - s, s * 2, s * 2);
        ctx.fillRect(x + 1, y - s, s * 2, s * 2);
        ctx.fillRect(x - s, y, s * 2 + 1, s * 2);
        ctx.fillRect(x - 1, y + s * 2 - 1, 3, 2);
      } else {
        ctx.fillRect(Math.round(p.x), Math.round(p.y), p.size, p.size);
      }
    }
    ctx.globalAlpha = 1;

    // Laser pointer dot + fading trail
    if (state.laserActive && state.laserPos.inside) {
      for (const t of state.laserTrail) {
        ctx.fillStyle = `rgba(255, 59, 48, ${t.life * 0.45})`;
        ctx.fillRect(Math.round(t.x - 2), Math.round(t.y - 2), 4, 4);
      }
      ctx.fillStyle = "rgba(255, 59, 48, 0.35)";
      ctx.beginPath();
      ctx.arc(state.laserPos.x, state.laserPos.y, 11, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = "#FF3B30";
      ctx.beginPath();
      ctx.arc(state.laserPos.x, state.laserPos.y, 5, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = "#FFD1CD";
      ctx.fillRect(Math.round(state.laserPos.x - 2), Math.round(state.laserPos.y - 2), 2, 2);
    }
  }

  function render() {
    if (!state.ctx) return;
    const ctx = state.ctx;
    ctx.imageSmoothingEnabled = false;
    drawBackground(ctx);
    for (const w of WINDOWS) drawWindow(ctx, w);
    drawHut(ctx);
    for (const p of state.pets) drawPet(ctx, p);
    drawWeatherAndParticles(ctx);
  }

  function tick(now) {
    if (state.paused) return;
    const dt = Math.min(0.05, Math.max(0.001, (now - state.lastTime) / 1000));
    state.lastTime = now;

    if (!state.reducedMotion) {
      for (const p of state.pets) updatePet(p, dt);
      updateWeather(dt);
    } else {
      // Keep drag/drop bubbles and particles responsive even with reduced motion
      for (const p of state.pets) {
        if (p.mode === "fall" || p.bubbleTimer > 0 || p.happyTimer > 0) updatePet(p, dt);
      }
      state.particles = state.particles.filter((p) => {
        p.life += dt;
        return p.life < p.maxLife;
      });
    }

    if (state.teaserTimer > 0) {
      state.teaserTimer -= dt;
      if (state.teaserTimer <= 0 && state.teaserEl) {
        state.teaserEl.remove();
        state.teaserEl = null;
      }
    }

    render();
    state.rafId = requestAnimationFrame(tick);
  }

  function toLogicCoords(e) {
    const rect = state.canvas.getBoundingClientRect();
    return {
      x: ((e.clientX - rect.left) / rect.width) * LOGIC_W,
      y: ((e.clientY - rect.top) / rect.height) * LOGIC_H,
    };
  }

  function hitTestPet(x, y) {
    for (let i = state.pets.length - 1; i >= 0; i--) {
      const p = state.pets[i];
      if (x >= p.x - p.drawW * 0.5 && x <= p.x + p.drawW * 0.5 && y >= p.y - p.drawH && y <= p.y + 6) {
        return p;
      }
    }
    return null;
  }

  function bindPointer() {
    const canvas = state.canvas;
    canvas.addEventListener("pointerdown", (e) => {
      if (state.laserActive) return;
      const pt = toLogicCoords(e);
      state.pointer = { x: pt.x, y: pt.y, down: true, startX: pt.x, startY: pt.y, startTime: performance.now() };
      const pet = hitTestPet(pt.x, pt.y);
      if (pet) {
        canvas.setPointerCapture(e.pointerId);
        state.dragging = pet;
        state.dragOffset = { x: pet.x - pt.x, y: pet.y - pt.y };
        pet.mode = "held";
        pet.supportWin = null;
        pet.climbWin = null;
        sfx("jump");
      } else if (pt.x >= HUT.x && pt.x <= HUT.x + HUT.w && pt.y >= HUT.y - 24 && pt.y <= FLOOR_Y) {
        summonNext();
      }
    });

    canvas.addEventListener("pointermove", (e) => {
      const pt = toLogicCoords(e);
      state.laserPos = { x: pt.x, y: pt.y, inside: true };
      if (state.laserActive) {
        state.laserTrail.push({ x: pt.x, y: pt.y, life: 1 });
        if (state.laserTrail.length > 16) state.laserTrail.shift();
      }
      if (state.dragging) {
        state.dragging.x = Math.max(36, Math.min(LOGIC_W - 36, pt.x + state.dragOffset.x));
        state.dragging.y = Math.max(52, Math.min(FLOOR_Y, pt.y + state.dragOffset.y));
        positionBubble(state.dragging);
      }
    });

    canvas.addEventListener("pointerleave", () => {
      state.laserPos.inside = false;
    });

    const release = (e) => {
      if (!state.dragging) return;
      const pet = state.dragging;
      const pt = toLogicCoords(e);
      const dist = Math.hypot(pt.x - state.pointer.startX, pt.y - state.pointer.startY);
      const elapsed = performance.now() - state.pointer.startTime;
      state.dragging = null;
      state.pointer.down = false;

      if (dist < 10 && elapsed < 260) {
        // Quick tap / click -> pet & chat!
        pet.mode = "fall";
        pet.vy = -170;
        pet.vx = 0;
        pet.happyTimer = 0.5;
        spawnParticles(pet.x, pet.y - pet.drawH * 0.72, "heart", 5);
        const q = typeof state.getQuip === "function" ? state.getQuip(pet.id) : "♥";
        showBubble(pet, q);
        sfx("chirp");
      } else {
        // Drop with gravity
        pet.mode = "fall";
        pet.vy = 0;
        pet.vx = 0;
      }
    };

    canvas.addEventListener("pointerup", release);
    canvas.addEventListener("pointercancel", release);
  }

  async function init(options = {}) {
    state.canvas = document.getElementById("playground-canvas");
    state.bubbleLayer = document.getElementById("bubble-layer");
    if (!state.canvas) return;

    Object.assign(state, options);

    const dpr = Math.min(2, window.devicePixelRatio || 1);
    state.canvas.width = LOGIC_W * dpr;
    state.canvas.height = LOGIC_H * dpr;
    state.ctx = state.canvas.getContext("2d");
    state.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    state.ctx.imageSmoothingEnabled = false;

    try {
      const res = await fetch("assets/sprites/manifest.json");
      state.manifest = await res.json();

      const petLoads = PREVIEW_POOL.map(async (id) => {
        state.sprites[id] = await loadImage(`assets/sprites/${id}.png`);
      });
      const hutLoads = ["hut", "hut-rain", "hut-snow"].map(async (name) => {
        state.huts[name] = await loadImage(`assets/sprites/${name}.png`);
      });
      await Promise.all([...petLoads, ...hutLoads]);
    } catch (err) {
      console.warn("Playground asset load skipped:", err);
      return;
    }

    // Spawn initial 4 starter pets
    INITIAL_CAST.forEach((id, i) => {
      const positions = [190, 760, 355, 580];
      const yPos = [WINDOWS[0].y, FLOOR_Y, FLOOR_Y, WINDOWS[1].y];
      const pet = createPet(id, positions[i], yPos[i], false);
      if (i === 0) pet.supportWin = WINDOWS[0];
      if (i === 3) pet.supportWin = WINDOWS[1];
      state.pets.push(pet);
    });

    initWeatherDrops();
    bindPointer();
    notifyCount();
    state.ready = true;
    state.lastTime = performance.now();
    state.rafId = requestAnimationFrame(tick);

    document.addEventListener("visibilitychange", () => {
      if (document.hidden) {
        state.paused = true;
        cancelAnimationFrame(state.rafId);
      } else {
        state.paused = false;
        state.lastTime = performance.now();
        state.rafId = requestAnimationFrame(tick);
      }
    });
  }

  window.PawPlayground = {
    init,
    summonPet: (id) => addPet(id, true),
    summonNext,
    setTheme,
    setWeather,
    toggleLaser,
    getDiscoveredCount: () => state.pets.length,
    getTotalCount: () => PREVIEW_POOL.length,
    allIds: () => [...PREVIEW_POOL],
  };
})();
