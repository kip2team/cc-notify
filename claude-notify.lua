-- claude-notify.lua
-- Claude 任务提醒模块（Hammerspoon）
-- 提供三个 URL 事件供 Claude hooks 调用：
--   hammerspoon://claude-done   任务完成：通知 + 提示音 + 清除边框
--   hammerspoon://claude-wait   等待交互：全屏黄色脉冲边框 + 警示音 + 通知
--   hammerspoon://claude-clear  仅清除边框（兜底）

local M = {}

-- ===== 可自定义参数 =====
local CFG = {
  borderColor   = { red = 1, green = 0.82, blue = 0, alpha = 1 }, -- 边框颜色（黄）
  borderWidth   = 10,        -- 边框粗细(px)
  pulsePeriod   = 0.8,       -- 脉冲呼吸周期(s)
  doneSound     = "Glass",   -- 完成提示音（macOS 系统音）
  waitSound     = "Sosumi",  -- 等待警示音
  waitSoundBeeps = 2,        -- 等待时连响次数
  autoClearSec  = 0,         -- >0 时，边框 N 秒后自动消失；0 表示一直显示直到下一次交互
}

-- ===== 内部状态 =====
local borders   = {}      -- 每块屏幕一个 canvas
local pulseTimer = nil
local autoTimer  = nil

local function clearBorder()
  if pulseTimer then pulseTimer:stop(); pulseTimer = nil end
  if autoTimer  then autoTimer:stop();  autoTimer  = nil end
  for _, c in ipairs(borders) do c:delete() end
  borders = {}
end

local function buildBorder()
  clearBorder()
  local w = CFG.borderWidth
  for _, screen in ipairs(hs.screen.allScreens()) do
    local f = screen:fullFrame()
    local c = hs.canvas.new(f)
    -- 描边居中，向内缩进半个线宽，保证整条线都在屏幕内可见
    c:appendElements({
      type        = "rectangle",
      action      = "stroke",
      strokeColor = CFG.borderColor,
      strokeWidth = w,
      roundedRectRadii = { xRadius = 12, yRadius = 12 },
      frame = { x = w / 2, y = w / 2, w = f.w - w, h = f.h - w },
    })
    c:level(hs.canvas.windowLevels.screenSaver)          -- 盖在所有窗口之上
    c:behavior({ "canJoinAllSpaces", "stationary" })      -- 跟随所有桌面/全屏空间
    c:clickActivating(false)                              -- 点击不激活 Hammerspoon
    c:canvasMouseEvents(false, false, false, false)       -- 不拦截鼠标 → 点击穿透到下层 App
    c:show()
    table.insert(borders, c)
  end
end

local function pulseBorder()
  local t = 0
  pulseTimer = hs.timer.doEvery(0.04, function()
    t = t + 0.04
    -- 0.35~1.0 之间正弦呼吸
    local a = 0.35 + 0.65 * (0.5 + 0.5 * math.sin((t / CFG.pulsePeriod) * 2 * math.pi))
    for _, c in ipairs(borders) do
      c[1].strokeColor = {
        red = CFG.borderColor.red, green = CFG.borderColor.green,
        blue = CFG.borderColor.blue, alpha = a,
      }
    end
  end)
end

local function playSound(name, times)
  times = times or 1
  local snd = hs.sound.getByName(name)
  if not snd then return end
  snd:play()
  for i = 1, times - 1 do
    hs.timer.doAfter(i * 0.6, function()
      local s = hs.sound.getByName(name)
      if s then s:play() end
    end)
  end
end

-- ===== 对外动作 =====
function M.showWait()
  buildBorder()
  pulseBorder()
  playSound(CFG.waitSound, CFG.waitSoundBeeps)
  hs.notify.new({
    title = "Claude 等待你的操作",
    informativeText = "需要确认 / 输入才能继续",
    withdrawAfter = 0,
  }):send()
  if CFG.autoClearSec > 0 then
    autoTimer = hs.timer.doAfter(CFG.autoClearSec, clearBorder)
  end
end

function M.showDone()
  clearBorder()
  playSound(CFG.doneSound, 1)
  hs.notify.new({
    title = "Claude 任务完成 ✅",
    informativeText = "本轮响应已结束",
    withdrawAfter = 5,
  }):send()
end

M.clear = clearBorder

-- ===== 注册 URL 事件 =====
hs.urlevent.bind("claude-done",  function() M.showDone() end)
hs.urlevent.bind("claude-wait",  function() M.showWait() end)
hs.urlevent.bind("claude-clear", function() M.clear()   end)

-- 加载成功提示（首次 reload 时可见）
hs.notify.new({ title = "claude-notify", informativeText = "提醒模块已加载" }):send()

return M
