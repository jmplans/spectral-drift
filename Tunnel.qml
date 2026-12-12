import QtQuick
import QtQuick.Effects

Rectangle {
  id: tunnel
  color: "#050512"
  clip: true
  property bool fullScreen: false
  property string effectName: "tunnel"
  readonly property real renderScale: fullScreen
    ? Math.min(0.45, 800 / Math.max(1, width), 450 / Math.max(1, height))
    : 1
  property bool running: false
  property var spectrum: []
  property var rings: []
  property real started: 0
  property real lastRing: 0
  property real bassFloor: 0
  property real pulse: 0
  property real lastKick: -1
  property var snowflakes: []
  property real snowTime: -1
  property real snowRateCarry: 0
  property real snowKick: -1
  property real snowEnergy: 0

  property var rainDrops: []
  property real rainTime: -1
  property real rainSpawnDelay: 0

  onRunningChanged: {
    rings = []
    started = Date.now()
    lastRing = 0
    bassFloor = 0
    pulse = 0
    lastKick = -1
    rainTime = -1
    rainSpawnDelay = 0
    snowTime = -1
    snowKick = -1
    if (running) canvas.requestPaint()
  }

  onEffectNameChanged: {
    rainDrops = []
    rainTime = -1
    rainSpawnDelay = 0
    snowflakes = []
    snowTime = -1
    snowRateCarry = 0
    snowKick = -1
    snowEnergy = 0
  }

  function average(bands, first, end) {
    let sum = 0
    for (let band = first; band < end; band++) sum += bands[band]
    return sum / (end - first)
  }

  Timer {
    interval: 16
    running: tunnel.running
    repeat: true
    onTriggered: canvas.requestPaint()
  }

  function paintClouds(ctx, width, height, time, lifetime) {
    const horizon = height * (0.5 + 0.018 * Math.sin(time * 0.55))
    const sky = ctx.createLinearGradient(0, 0, 0, height)
    sky.addColorStop(0, "#100c2c")
    sky.addColorStop(0.36, "#291339")
    sky.addColorStop(0.51, "#492037")
    sky.addColorStop(0.70, "#291326")
    sky.addColorStop(1, "#090819")
    ctx.fillStyle = sky
    ctx.fillRect(0, 0, width, height)

    const sun = ctx.createRadialGradient(width * 0.53, horizon, 0,
      width * 0.53, horizon, Math.hypot(width * 0.38, height * 0.26))
    sun.addColorStop(0, Qt.rgba(1, 0.44, 0.16, 0.15 + pulse * 0.38))
    sun.addColorStop(0.26, Qt.rgba(0.96, 0.22, 0.39, 0.12 + pulse * 0.20))
    sun.addColorStop(1, "transparent")
    ctx.fillStyle = sun
    ctx.fillRect(0, 0, width, height)

    ctx.lineJoin = "round"
    ctx.lineCap = "round"
    for (const frame of rings) {
      const age = (time - frame.born) / lifetime
      const opacity = Math.pow(1 - age, 1.3)
      const distance = height * (0.009 + 0.59 * Math.pow(age, 1.48))
      const amplitude = height * (0.055 + age * 0.19)
      const phase = frame.born * 0.72 + frame.mid * 0.85
      const spread = width * (0.54 + age * 0.2)

      for (const direction of [-1, 1]) {
        const center = width * (0.5 + direction * 0.045 * Math.sin(phase * 0.6) * age)
        const hue = (1 + 0.005 + direction * 0.045 + 0.105 * Math.sin(phase + age * 1.1)) % 1
        ctx.beginPath()
        let lastX = 0
        let lastY = 0
        for (let point = 0; point < 48; point++) {
          const across = point / 47
          const x = center + (across * 2 - 1) * spread
          const band = direction === -1 ? point : 47 - point
          const level = frame.bands[band]
          const rolling = height * age * 0.072 * Math.sin(across * 12 + phase + direction)
          const y = horizon + direction * (distance + amplitude * level + rolling)
          if (point === 0) ctx.moveTo(x, y)
          else ctx.quadraticCurveTo(lastX, lastY, (lastX + x) / 2, (lastY + y) / 2)
          lastX = x
          lastY = y
        }
        ctx.lineTo(lastX, lastY)
        ctx.lineWidth = height * (0.008 + 0.11 * Math.pow(age, 1.4))
        ctx.strokeStyle = Qt.hsla(hue, 0.89, 0.48 + frame.bass * 0.15, opacity * (0.2 + age * 0.22))
        ctx.stroke()
        ctx.lineWidth = Math.max(1.2, height * 0.004)
        ctx.strokeStyle = Qt.hsla(hue, 0.94, 0.76 + frame.treble * 0.12, opacity * opacity * 0.84)
        ctx.stroke()
      }
    }
    ctx.lineCap = "butt"
  }

  function paintAurora(ctx, width, height, time, lifetime) {
    const sky = ctx.createLinearGradient(0, 0, 0, height)
    sky.addColorStop(0, "#05081d")
    sky.addColorStop(0.65, "#11152e")
    sky.addColorStop(1, "#060a18")
    ctx.fillStyle = sky
    ctx.fillRect(0, 0, width, height)

    const newest = rings[rings.length - 1]
    const sparkle = newest ? newest.treble : 0
    for (let star = 0; star < 72; star++) {
      const x = width * ((star * 0.6180339 + 0.13) % 1)
      const y = height * ((star * 0.4142136 + 0.07) % 1)
      const twinkle = 0.5 + 0.5 * Math.sin(time * 1.3 + star * 2.37)
      ctx.fillStyle = Qt.rgba(0.69, 0.82, 1, 0.08 + twinkle * (0.25 + sparkle * 0.2))
      const size = star % 7 === 0 ? 1.7 : 1
      ctx.fillRect(x, y, size, size)
    }

    ctx.lineJoin = "round"
    // Sample every fourth frame, always including the newest curtain.
    const first = (rings.length + 3) % 4
    for (let index = first; index < rings.length; index += 4) {
      const frame = rings[index]
      const age = (time - frame.born) / lifetime
      const glow = Math.pow(1 - age, 1.65)
      const phase = frame.born * 0.72
      for (let curtain = 0; curtain < 2; curtain++) {
        const base = height * (0.61 + curtain * 0.16 - age * 0.1)
        const hue = (curtain === 0 ? 0.42 : 0.65) + 0.075 * Math.sin(phase + curtain)
        const hem = []
        const crown = []
        for (let band = 0; band < 48; band++) {
          const across = band / 47
          const fold = Math.sin(across * 14 + phase + curtain * 2.1)
          const sweep = Math.sin(across * 5.4 - phase * 0.62 + curtain * 2.7)
          const level = frame.bands[curtain === 0 ? band : 47 - band]
          const x = width * (-0.1 + across * 1.2 + 0.026 * fold)
          const y = base + height * (0.13 * sweep + 0.037 * fold - level * 0.09)
          const rise = height * (0.12 + 0.17 * frame.bass + 0.16 * level + age * 0.11)
          hem.push([x, y])
          crown.push([x + width * (0.035 + 0.035 * fold), y - rise])
        }

        const veil = ctx.createLinearGradient(0, base - height * 0.39, 0, base + height * 0.16)
        veil.addColorStop(0, Qt.hsla(hue, 0.83, 0.6, 0))
        veil.addColorStop(0.54, Qt.hsla(hue, 0.89, 0.57, glow * 0.16))
        veil.addColorStop(1, Qt.hsla(hue, 0.95, 0.65, glow * 0.32))
        ctx.beginPath()
        ctx.moveTo(hem[0][0], hem[0][1])
        for (const [x, y] of hem) ctx.lineTo(x, y)
        for (let band = crown.length - 1; band >= 0; band--) ctx.lineTo(crown[band][0], crown[band][1])
        ctx.closePath()
        ctx.fillStyle = veil
        ctx.fill()

        ctx.beginPath()
        ctx.moveTo(hem[0][0], hem[0][1])
        for (const [x, y] of hem) ctx.lineTo(x, y)
        ctx.lineWidth = Math.max(1.2, height * (0.003 + age * 0.018))
        ctx.strokeStyle = Qt.hsla(hue, 0.92, 0.72, glow * (0.45 - age * 0.25))
        ctx.stroke()

        if (frame === newest && sparkle > 0.05) {
          for (let band = 1; band < 48; band += 2) {
            const [x, y] = hem[band]
            const [topX, topY] = crown[band]
            const ray = ctx.createLinearGradient(x, y, topX, topY)
            ray.addColorStop(0, Qt.hsla(hue, 0.96, 0.84, sparkle * (0.52 + frame.bands[band])))
            ray.addColorStop(1, Qt.hsla(hue, 0.93, 0.7, 0))
            ctx.beginPath()
            ctx.moveTo(x, y)
            ctx.lineTo(topX, topY)
            ctx.strokeStyle = ray
            ctx.lineWidth = Math.max(1.4, width / 330)
            ctx.stroke()
          }
        }
      }
    }
  }

  function paintBioluminescence(ctx, width, height, time) {
    const depth = ctx.createLinearGradient(0, 0, 0, height)
    depth.addColorStop(0, "#031323")
    depth.addColorStop(0.45, "#051325")
    depth.addColorStop(1, "#020611")
    ctx.fillStyle = depth
    ctx.fillRect(0, 0, width, height)

    const newest = rings[rings.length - 1]
    const reach = Math.hypot(width, height)
    const unit = Math.max(1, Math.min(width, height) / 550)
    const waves = []
    for (const frame of rings) {
      const age = (time - frame.born) / 1.65
      if (!frame.kick || age >= 1) continue
      const x = width * (0.5 + 0.25 * Math.sin(frame.born * 0.63))
      const y = height * (0.47 + 0.2 * Math.cos(frame.born * 0.91))
      const radius = reach * (0.018 + age * 0.72)
      const strength = (1 - age) * frame.bass
      waves.push({ x, y, radius, strength })
      ctx.beginPath()
      ctx.arc(x, y, radius, 0, Math.PI * 2)
      ctx.lineWidth = unit * (2 + age * 16)
      ctx.strokeStyle = Qt.rgba(0.19, 0.69, 1, strength * 0.23)
      ctx.stroke()
    }

    const mids = newest ? newest.mid : 0
    const highs = newest ? newest.treble : 0
    for (let particle = 0; particle < 180; particle++) {
      const phase = particle * 2.39996
      const drift = 0.12 + (particle % 9) * 0.037
      const x = width * ((particle * 0.61803399 + 0.5) % 1 + 0.04 * Math.sin(time * drift + phase))
      const y = height * ((particle * 0.41421356 + 0.2) % 1 + 0.055 * Math.cos(time * drift * 1.3 + phase))
      let pushX = 0
      let pushY = 0
      let pressure = 0
      for (const wave of waves) {
        const dx = x - wave.x
        const dy = y - wave.y
        const distance = Math.hypot(dx, dy)
        const force = Math.max(0, 1 - Math.abs(distance - wave.radius) / (reach * 0.058)) * wave.strength
        const displacement = force * unit * 24 / Math.max(distance, 1)
        pushX += dx * displacement
        pushY += dy * displacement
        pressure += force
      }

      const cluster = Math.pow(0.5 + 0.5 * Math.sin(phase * 0.27 + time * 1.6), 3)
      const flicker = 0.5 + 0.5 * Math.sin(time * 2.3 + phase)
      const light = Math.min(1, 0.25 + flicker * 0.24 + mids * cluster * 0.8 + pressure * 1.35)
      const hue = 0.47 + (particle % 11) * 0.014 + pressure * 0.035
      const size = unit * (1.05 + (particle % 6) * 0.25 + pressure * 2.7)
      const px = x + pushX
      const py = y + pushY

      if (highs > 0.06 && particle % 3 === 0) {
        const tail = unit * (4 + highs * 39)
        ctx.beginPath()
        ctx.moveTo(px, py)
        ctx.lineTo(px - Math.cos(time * drift + phase) * tail - pushX,
          py + Math.sin(time * drift * 1.3 + phase) * tail - pushY)
        ctx.lineWidth = size * 0.85
        ctx.strokeStyle = Qt.hsla(hue, 0.96, 0.65, highs * light)
        ctx.stroke()
      }

      ctx.beginPath()
      ctx.arc(px, py, size * 3.2, 0, Math.PI * 2)
      ctx.fillStyle = Qt.hsla(hue, 0.94, 0.58, light * 0.12)
      ctx.fill()
      ctx.beginPath()
      ctx.arc(px, py, size, 0, Math.PI * 2)
      ctx.fillStyle = Qt.hsla(hue, 0.96, 0.66 + light * 0.19, light)
      ctx.fill()
    }
  }

  function paintPine(ctx, x, ground, size, lit, glow) {
    const spread = size * 0.29
    ctx.fillStyle = "#17222c"
    ctx.fillRect(x - size * 0.035, ground - size * 0.2, size * 0.07, size * 0.2)

    for (let tier = 2; tier >= 0; tier--) {
      const top = ground - size * (1 - tier * 0.23)
      const base = top + size * (0.43 + tier * 0.014)
      const branch = spread * (0.57 + tier * 0.21)
      ctx.fillStyle = lit ? "#103a37" : "#193746"
      ctx.beginPath()
      ctx.moveTo(x, top)
      ctx.lineTo(x + branch * 0.68, base - size * 0.07)
      ctx.lineTo(x + branch, base)
      ctx.quadraticCurveTo(x, base + size * 0.075, x - branch, base)
      ctx.lineTo(x - branch * 0.64, base - size * 0.09)
      ctx.fill()

      ctx.fillStyle = lit ? "#b1d1da" : "#547684"
      ctx.beginPath()
      ctx.moveTo(x, top)
      ctx.lineTo(x + branch * 0.7, base - size * 0.07)
      ctx.quadraticCurveTo(x + branch * 0.23, base - size * 0.04, x, base - size * 0.15)
      ctx.quadraticCurveTo(x - branch * 0.38, base - size * 0.05, x - branch * 0.64, base - size * 0.09)
      ctx.fill()

      if (!lit) continue
      for (let bulb = -1; bulb <= 1; bulb++) {
        const lightX = x + bulb * branch * 0.53
        const lightY = base + size * (0.014 - Math.abs(bulb) * 0.018)
        const shine = ctx.createRadialGradient(lightX, lightY, 0, lightX, lightY, size * 0.072)
        shine.addColorStop(0, Qt.rgba(1, 0.69, 0.32, glow))
        shine.addColorStop(1, "transparent")
        ctx.fillStyle = shine
        ctx.fillRect(lightX - size * 0.072, lightY - size * 0.072, size * 0.144, size * 0.144)
        ctx.fillStyle = "#fff3c7"
        ctx.fillRect(lightX - size * 0.006, lightY - size * 0.006, size * 0.012, size * 0.012)
      }
    }
  }

  function paintChristmasSnow(ctx, width, height, time) {
    const ground = height * 0.74
    const sky = ctx.createLinearGradient(0, 0, 0, ground)
    sky.addColorStop(0, "#08132b")
    sky.addColorStop(0.58, "#234563")
    sky.addColorStop(1, "#7099ad")
    ctx.fillStyle = sky
    ctx.fillRect(0, 0, width, height)

    const moonX = width * 0.72
    const moonY = height * 0.2
    const moonRadius = height * 0.055
    const moonlight = ctx.createRadialGradient(moonX, moonY, 0, moonX, moonY, moonRadius * 4)
    moonlight.addColorStop(0, "#d6f1ec")
    moonlight.addColorStop(0.24, "#91b8c7")
    moonlight.addColorStop(1, "transparent")
    ctx.fillStyle = moonlight
    ctx.fillRect(0, 0, width, ground)
    ctx.fillStyle = "#ecf8ef"
    ctx.beginPath()
    ctx.arc(moonX, moonY, moonRadius, 0, Math.PI * 2)
    ctx.fill()

    const unit = Math.min(height, width * 0.8)
    for (let i = 0; i <= 12; i++) {
      const size = unit * (0.16 + (i * 7 % 11) * 0.014)
      paintPine(ctx, width * i / 12, ground + size * 0.08, size, false, 0)
    }

    const snow = ctx.createLinearGradient(0, ground, 0, height)
    snow.addColorStop(0, "#abcbd6")
    snow.addColorStop(0.5, "#6f9bb6")
    snow.addColorStop(1, "#375879")
    ctx.fillStyle = snow
    ctx.beginPath()
    ctx.moveTo(0, ground)
    ctx.bezierCurveTo(width * 0.25, ground - height * 0.095,
      width * 0.64, ground + height * 0.1, width, ground - height * 0.035)
    ctx.lineTo(width, height)
    ctx.lineTo(0, height)
    ctx.fill()

    const latest = rings[rings.length - 1]
    const energy = latest ? Math.min(1, Math.max(latest.bass, latest.mid) * 1.65)
      * Math.exp(-4 * (time - latest.born)) : 0
    const elapsed = snowTime < 0 ? 0 : Math.min(0.05, time - snowTime)
    snowTime = time
    snowEnergy += (energy - snowEnergy) * Math.min(1, elapsed * 6)
    const gust = lastKick < 0 ? 0 : Math.exp(-3 * (time - lastKick))
    const glow = 0.4 + 0.35 * snowEnergy + 0.2 * gust

    const trees = [[0.12, 0.87, 0.48], [0.28, 0.8, 0.3], [0.52, 0.88, 0.57], [0.88, 0.83, 0.43]]
    for (const tree of trees) {
      const x = width * tree[0]
      const y = height * tree[1]
      const size = unit * tree[2]
      ctx.save()
      ctx.translate(x, y + size * 0.045)
      ctx.scale(1, 0.24)
      const reflection = ctx.createRadialGradient(0, 0, 0, 0, 0, size * 0.45)
      reflection.addColorStop(0, Qt.rgba(1, 0.77, 0.45, glow * 0.65))
      reflection.addColorStop(1, "transparent")
      ctx.fillStyle = reflection
      ctx.fillRect(-size * 0.45, -size * 0.45, size * 0.9, size * 0.9)
      ctx.restore()
      paintPine(ctx, x, y, size, true, glow)
    }

    const firstFrame = snowflakes.length === 0
    snowRateCarry += elapsed * (24 + snowEnergy * 44)
    let spawn = Math.floor(snowRateCarry)
    snowRateCarry -= spawn
    if (snowKick !== lastKick) {
      snowKick = lastKick
      if (lastKick >= 0) spawn += 22
    }
    if (firstFrame) spawn += 80
    for (let i = 0; i < spawn && snowflakes.length < 420; i++) {
      snowflakes.push({
        x: Math.random() * 1.35 - 0.3,
        y: firstFrame ? Math.random() : -Math.random() * 0.14,
        depth: 0.2 + Math.random() * 0.8
      })
    }

    const speed = 0.13 + snowEnergy * 0.44 + gust * 0.14
    const angle = Math.min(40, snowEnergy * 37 + gust * 14) * Math.PI / 180
    const fall = speed * Math.cos(angle)
    const drift = speed * Math.sin(angle)
    for (let i = snowflakes.length - 1; i >= 0; i--) {
      const flake = snowflakes[i]
      flake.x += drift * flake.depth * elapsed * height / width
      flake.y += fall * flake.depth * elapsed
      if (flake.y > 1.02 || flake.x > 1.02) {
        snowflakes.splice(i, 1)
        continue
      }
      const x = flake.x * width
      const y = flake.y * height
      const radius = Math.max(0.6, unit * 0.006 * flake.depth)
      ctx.strokeStyle = Qt.rgba(0.87, 0.96, 1, 0.28 + flake.depth * 0.66)
      ctx.lineWidth = radius * 2
      ctx.lineCap = "round"
      ctx.beginPath()
      ctx.moveTo(x - drift * height * 0.024 * flake.depth, y - fall * height * 0.024 * flake.depth)
      ctx.lineTo(x, y + 0.1)
      ctx.stroke()
    }
  }

  function fogLight(ctx, x, y, radius, color) {
    const glow = ctx.createRadialGradient(x, y, 0, x, y, radius)
    glow.addColorStop(0, color)
    glow.addColorStop(1, "transparent")
    ctx.fillStyle = glow
    ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2)
  }

  function paintRainColors(ctx, width, height, light) {
    const wash = ctx.createLinearGradient(0, 0, 0, height)
    wash.addColorStop(0, "#101d2b")
    wash.addColorStop(0.57, "#40575d")
    wash.addColorStop(1, "#172833")
    ctx.fillStyle = wash
    ctx.fillRect(0, 0, width, height)

    const unit = Math.min(width, height)
    fogLight(ctx, width * 0.18, height * 0.42, height * 0.58, "#597b81")
    fogLight(ctx, width * 0.66, height * 0.34, unit * 0.62, Qt.rgba(0.83, 0.48, 0.22, light * 0.63))
    fogLight(ctx, width * 0.64, height * 0.38, unit * 0.24, Qt.rgba(1, 0.69, 0.35, light * 0.81))
    fogLight(ctx, width * 0.28, height * 0.62, unit * 0.18, "#a58865")
    fogLight(ctx, width * 0.79, height * 0.63, unit * 0.15, "#7e9f99")
    fogLight(ctx, width * 0.61, height * 0.87, unit * 0.31, Qt.rgba(0.78, 0.48, 0.32, light * 0.48))
  }

  function addRaindrop(y) {
    rainDrops.push({
      x: 0.035 + Math.random() * 0.93,
      y: y,
      size: 0.22 + Math.pow(Math.random(), 2.25) * 1.83,
      wait: 0.15 + Math.random() * 2.5,
      phase: Math.random() * Math.PI * 2,
      trail: []
    })
  }

  function paintRainGlass(ctx, width, height, time) {
    const first = rainTime < 0
    const elapsed = first ? 0 : Math.max(0, Math.min(0.05, time - rainTime))
    rainTime = time
    const light = 0.74 + Math.min(0.25, pulse * 0.55)
    const unit = Math.min(width, height)
    paintRainColors(ctx, width, height, light)

    if (first && rainDrops.length === 0) {
      for (let i = 0; i < 58; i++) addRaindrop(Math.random())
    }

    const latest = rings[rings.length - 1]
    const previous = rings[rings.length - 2]
    let activity = 0
    if (latest) {
      const change = previous ? (
        Math.abs(latest.bass - previous.bass) +
        Math.abs(latest.mid - previous.mid) +
        Math.abs(latest.treble - previous.treble)
      ) : latest.bass + latest.mid + latest.treble
      activity = Math.exp(-7 * (time - latest.born))
        * Math.min(1, latest.bass * 0.32 + latest.mid * 0.65 + latest.treble * 1.15 + change * 2.4)
    }
    rainSpawnDelay -= elapsed * (1 + activity * 9)
    if (rainSpawnDelay <= 0 && rainDrops.length < 132) {
      addRaindrop(0.015 + Math.random() * 0.09)
      rainSpawnDelay = 0.12 + Math.random() * 0.56
    }

    for (let i = rainDrops.length - 1; i >= 0; i--) {
      const drop = rainDrops[i]
      const trail = drop.trail
      const radius = unit * (0.003 + drop.size * 0.013)
      drop.wait -= elapsed
      if (drop.wait <= 0) {
        const speed = (0.022 + drop.size * 0.095) * (1 + Math.min(0.35, pulse))
        drop.y += elapsed * speed
        drop.x += elapsed * speed * 0.1 * Math.sin(drop.phase + drop.y * 40)
        const end = trail[trail.length - 1]
        if (!end || drop.y - end.y > 0.012) trail.push({x: drop.x, y: drop.y})
      }
      if (drop.y > 1.19) {
        rainDrops.splice(i, 1)
        continue
      }
      while (trail.length > 1 && drop.y - trail[0].y > 0.16) trail.shift()

      ctx.lineCap = "round"
      for (let point = 1; point < trail.length; point++) {
        const from = trail[point - 1]
        const to = trail[point]
        const distance = (drop.y - to.y) * height
        if (distance < radius * 2.8) break
        const freshness = Math.max(0, 1 - (drop.y - from.y) / 0.16)
        ctx.lineWidth = Math.max(1, radius * 0.7)
        ctx.strokeStyle = Qt.rgba(0.67, 0.83, 0.89, freshness * 0.12)
        ctx.beginPath()
        ctx.moveTo(from.x * width, from.y * height)
        ctx.lineTo(to.x * width, to.y * height)
        ctx.stroke()
      }

      const x = drop.x * width
      const y = drop.y * height
      if (y - radius > height) continue
      ctx.beginPath()
      ctx.ellipse(x, y, radius, radius * 1.06, 0, 0, Math.PI * 2)
      ctx.closePath()

      if (drop.size >= 0.72) {
        ctx.save()
        ctx.clip()
        ctx.translate(x - radius * 1.1, y + radius * 1.85)
        ctx.scale(1.65, 1.9)
        ctx.translate(-x, -y)
        paintRainColors(ctx, width, height, light)
        ctx.restore()
      } else {
        ctx.fillStyle = "rgba(160, 205, 220, 0.12)"
        ctx.fill()
      }

      ctx.lineWidth = Math.max(0.5, radius * 0.11)
      ctx.strokeStyle = "rgba(9, 23, 34, 0.34)"
      ctx.beginPath()
      ctx.ellipse(x, y, radius * 0.94, radius, 0, 0, Math.PI * 2)
      ctx.stroke()
      fogLight(ctx, x - radius * 0.38, y - radius * 0.44, Math.max(0.65, radius * 0.42),
        "rgba(215, 244, 255, 0.82)")
    }
  }

  function paintGravityWell(ctx, width, height, time) {
    const extent = Math.min(width, height)
    const centerX = width * 0.5
    const centerY = height * 0.5
    const unit = Math.max(1, extent / 570)
    const newest = rings[rings.length - 1]
    const highs = newest ? newest.treble : 0
    const mids = newest ? newest.mid : 0
    const kickAge = lastKick < 0 ? Infinity : time - lastKick
    const kick = Math.exp(-kickAge * 1.8)
    const tilt = -0.31 + 0.12 * Math.sin(time * 0.32)

    ctx.fillStyle = "#03030e"
    ctx.fillRect(0, 0, width, height)
    const glow = ctx.createRadialGradient(centerX, centerY, 0, centerX, centerY, extent * 0.63)
    glow.addColorStop(0, "#03030e")
    glow.addColorStop(0.18, Qt.hsla(0.72 + mids * 0.09, 0.88, 0.25 + kick * 0.13, 0.7))
    glow.addColorStop(0.54, Qt.hsla(0.66, 0.8, 0.16, 0.56))
    glow.addColorStop(1, "transparent")
    ctx.fillStyle = glow
    ctx.fillRect(0, 0, width, height)

    ctx.translate(centerX, centerY)
    ctx.rotate(tilt)
    ctx.lineCap = "round"
    for (let particle = 0; particle < 96; particle++) {
      const phase = particle * 2.399963
      const lane = (particle * 0.618034) % 1
      const speed = 0.63 + (1 - lane) * 2.1
      const base = extent * (0.078 + lane * 0.39)
      const hue = (0.52 + lane * 0.25 + mids * 0.13 + 0.035 * Math.sin(phase)) % 1
      const trail = 0.11 + lane * 0.28 + pulse * 0.1
      let startX = 0
      let startY = 0
      let x = 0
      let y = 0
      ctx.beginPath()
      for (let segment = 0; segment <= 6; segment++) {
        const progress = segment / 6
        const sampleTime = time - trail * (1 - progress)
        const age = kickAge - (time - sampleTime)
        const expansion = age >= 0 ? (1 - Math.exp(-age * 19)) * Math.exp(-age * 1.55) : 0
        const angle = phase + sampleTime * speed + expansion * (0.5 + lane)
        const eccentricity = 1 + (0.12 + expansion * 0.35) * Math.cos(angle - phase * 0.33)
        const radius = base * (1 + expansion * (0.34 + lane * 0.38)) * eccentricity
        const nextX = Math.cos(angle) * radius
        const nextY = Math.sin(angle) * radius * (0.42 + lane * 0.19)
        if (segment === 0) {
          startX = nextX
          startY = nextY
          ctx.moveTo(nextX, nextY)
        } else {
          ctx.lineTo(nextX, nextY)
        }
        x = nextX
        y = nextY
      }
      const fade = ctx.createLinearGradient(startX, startY, x, y)
      fade.addColorStop(0, Qt.hsla(hue, 0.94, 0.55, 0))
      fade.addColorStop(1, Qt.hsla(hue, 0.94, 0.78, 0.29 + pulse * 0.39 + lane * 0.14))
      ctx.lineWidth = unit * (2.1 + lane)
      ctx.strokeStyle = fade
      ctx.stroke()
      ctx.beginPath()
      ctx.arc(x, y, unit * (1 + lane + pulse), 0, Math.PI * 2)
      ctx.fillStyle = Qt.hsla(hue, 0.95, 0.78, 0.63 + kick * 0.23)
      ctx.fill()
    }

    const sparkCount = Math.floor(highs * 21)
    for (let spark = 0; spark < sparkCount; spark++) {
      const age = (time * (0.61 + spark * 0.023) + spark * 0.381966) % 1
      const angle = spark * 2.399963 + Math.floor(time * (0.61 + spark * 0.023) + spark * 0.381966)
      const radius = extent * (0.17 + age * 0.53)
      const x = Math.cos(angle) * radius
      const y = Math.sin(angle) * radius * 0.68
      ctx.beginPath()
      ctx.moveTo(x, y)
      ctx.lineTo(x * 0.91, y * 0.91)
      ctx.lineWidth = unit * 1.5
      ctx.strokeStyle = Qt.hsla(0.51 + age * 0.17, 0.98, 0.81, (1 - age) * highs)
      ctx.stroke()
    }

    // The dark core occludes the passing trails.
    ctx.beginPath()
    ctx.arc(0, 0, extent * 0.057, 0, Math.PI * 2)
    ctx.fillStyle = "#02020a"
    ctx.fill()
    ctx.lineWidth = unit * 1.6
    ctx.strokeStyle = Qt.hsla(0.71 + mids * 0.1, 0.95, 0.67, 0.24 + pulse * 0.55)
    ctx.stroke()
  }

  Canvas {
    id: canvas
    width: Math.ceil(tunnel.width * tunnel.renderScale)
    height: Math.ceil(tunnel.height * tunnel.renderScale)
    transformOrigin: Item.TopLeft
    scale: 1 / tunnel.renderScale
    layer.enabled: true

    onPaint: {
      const ctx = getContext("2d")
      ctx.clearRect(0, 0, canvas.width, canvas.height)
      if (!tunnel.running || canvas.width <= 0 || canvas.height <= 0) return
      ctx.save()
      ctx.scale(tunnel.renderScale, tunnel.renderScale)
      const width = tunnel.width
      const height = tunnel.height

      const time = (Date.now() - started) / 1000
      const lifetime = 2.5
      if (time - lastRing >= 0.045) {
        const bands = spectrum
        const bass = bands.length === 48 ? average(bands, 0, 12) : 0
        const mid = bands.length === 48 ? average(bands, 12, 34) : 0
        const treble = bands.length === 48 ? average(bands, 34, 48) : 0
        const kick = bass > Math.max(0.26, bassFloor + 0.13) && time - lastKick > 0.32
        bassFloor += (bass - bassFloor) * 0.13
        pulse += (bass - pulse) * 0.32
        if (kick) lastKick = time
        if (bands.length === 48 && Math.max(bass, mid, treble) > 0.005) {
          rings.push({ born: time, bands: bands, bass: bass, mid: mid, treble: treble, kick: kick })
        }
        lastRing = time
      }
      while (rings.length && time - rings[0].born >= lifetime) rings.shift()

      if (tunnel.effectName === "clouds") {
        paintClouds(ctx, width, height, time, lifetime)
        ctx.restore()
        return
      }
      if (tunnel.effectName === "aurora") {
        paintAurora(ctx, width, height, time, lifetime)
        ctx.restore()
        return
      }
      if (tunnel.effectName === "bioluminescence") {
        paintBioluminescence(ctx, width, height, time)
        ctx.restore()
        return
      }
      if (tunnel.effectName === "christmasSnow") {
        paintChristmasSnow(ctx, width, height, time)
        ctx.restore()
        return
      }
      if (tunnel.effectName === "rainGlass") {
        paintRainGlass(ctx, width, height, time)
        ctx.restore()
        return
      }
      if (tunnel.effectName === "gravityWell") {
        paintGravityWell(ctx, width, height, time)
        ctx.restore()
        return
      }

      const centerX = width / 2 + width * 0.028 * Math.sin(time * 0.8)
      const centerY = height / 2 + height * 0.035 * Math.cos(time * 0.67)
      const reach = Math.hypot(width, height) / 2
      ctx.globalCompositeOperation = "source-over"
      const halo = ctx.createRadialGradient(centerX, centerY, 0, centerX, centerY, reach * (0.42 + pulse * 0.48))
      halo.addColorStop(0, Qt.hsla(0.74 - pulse * 0.14, 0.76, 0.15 + pulse * 0.24, 1))
      halo.addColorStop(0.42, Qt.hsla(0.68, 0.58, 0.10 + pulse * 0.13, 1))
      halo.addColorStop(1, "transparent")
      ctx.fillStyle = halo
      ctx.fillRect(0, 0, width, height)

      for (const ring of rings) {
        const age = (time - ring.born) / lifetime
        const radius = 7 + reach * Math.pow(age, 1.85) * (1 + ring.bass * 0.32)
        const twist = ring.born * 0.49 + age * 0.72
        const light = Math.pow(1 - age, 1.55)
        const softness = Math.pow(age, 1.3)
        const spread = Math.max(1, Math.min(width, height) / 480)
        const hue = ((ring.born * 39 + age * 120 + 175 - ring.mid * 75) % 360) / 360
        if (ring.kick) {
          const shockRadius = radius * 1.18 + 11
          ctx.beginPath()
          ctx.arc(centerX, centerY, shockRadius, 0, Math.PI * 2)
          ctx.lineWidth = 2 + age * 10
          ctx.strokeStyle = Qt.hsla(hue, 0.95, 0.72, light * Math.min(0.55, age * 4))
          ctx.stroke()
        }
        ctx.beginPath()
        for (let point = 0; point <= 94; point++) {
          const angle = point * Math.PI / 47 + twist
          const band = point <= 47 ? point : 94 - point
          const distance = radius * (1 + ring.bands[band] * 0.48)
          const x = centerX + Math.cos(angle) * distance
          const y = centerY + Math.sin(angle) * distance * 0.87
          if (point === 0) ctx.moveTo(x, y)
          else ctx.lineTo(x, y)
        }
        ctx.closePath()
        ctx.lineJoin = "round"
        ctx.lineWidth = spread * (4 + softness * 32)
        ctx.strokeStyle = Qt.hsla(hue, 0.94, 0.57, light * (0.15 + softness * 0.25))
        ctx.stroke()
        ctx.lineWidth = spread * (0.9 + softness * 2)
        ctx.strokeStyle = Qt.hsla(hue, 0.92, 0.74, light * Math.pow(1 - age, 2) * 0.85)
        ctx.stroke()

        if (ring.treble > 0.08) {
          const count = Math.ceil(ring.treble * 12)
          const sparkRadius = radius * (1.12 + age * 0.5)
          ctx.beginPath()
          for (let spark = 0; spark < count; spark++) {
            const angle = twist + spark * 2.4 + ring.born * 9
            const x = centerX + Math.cos(angle) * sparkRadius
            const y = centerY + Math.sin(angle) * sparkRadius * 0.87
            const size = 0.8 + age * 2.4 + ring.treble
            ctx.moveTo(x + size, y)
            ctx.arc(x, y, size, 0, Math.PI * 2)
          }
          ctx.fillStyle = Qt.hsla(hue + (hue < 0.87 ? 0.13 : -0.87), 0.95, 0.78, light * ring.treble)
          ctx.fill()
        }
      }
      ctx.restore()
    }
  }

  MultiEffect {
    anchors.fill: canvas
    transformOrigin: Item.TopLeft
    scale: canvas.scale
    source: canvas
    visible: tunnel.running
    blurEnabled: true
    blur: 0.82
    blurMax: 24
    autoPaddingEnabled: false
    opacity: 0.68
  }
}
