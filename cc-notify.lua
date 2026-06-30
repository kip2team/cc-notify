-- cc-notify.lua
-- Claude/Codex 任务提醒模块（Hammerspoon）
-- 提供 URL 事件供 hooks 调用：
--   hammerspoon://cc-notify-claude-done              Claude 任务完成：通知 + 完成音
--   hammerspoon://cc-notify-claude-wait              Claude 等待交互：黄色脉冲边框 + 警示音 + 通知
--   hammerspoon://cc-notify-claude-clear             清除提醒
--   hammerspoon://cc-notify-codex-done     Codex 任务完成：绿色提醒
--   hammerspoon://cc-notify-codex-wait     Codex 等待交互：黄色提醒
--   hammerspoon://cc-notify-codex-error    Codex 发生错误：红色提醒
--   hammerspoon://cc-notify-clear          清除提醒

local M = {}

-- ===== 可自定义参数 =====
local CFG = {
  colors = {
    wait  = { red = 1.00, green = 0.82, blue = 0.00, alpha = 1 },
    done  = { red = 0.14, green = 0.72, blue = 0.32, alpha = 1 },
    error = { red = 1.00, green = 0.18, blue = 0.18, alpha = 1 },
  },
  borderWidth   = 10,        -- 边框粗细 px
  pulsePeriod   = 0.8,       -- 脉冲呼吸周期 s
  doneSound     = "Glass",   -- 完成提示音
  waitSound     = "Sosumi",  -- 等待警示音
  errorSound    = "Funk",    -- 错误提示音
  waitSoundBeeps = 2,        -- 等待时连响次数
  errorSoundBeeps = 2,       -- 错误时连响次数
  doneAutoClearSec = 8,      -- 完成绿色边框自动消失秒数
  waitAutoClearSec = 0,      -- 等待边框自动消失秒数；0=直到点击通知/下一次交互
  errorAutoClearSec = 0,     -- 错误边框自动消失秒数；0=直到点击通知/下一次交互
}

-- ===== 内部状态 =====
local borders   = {}      -- 每块屏幕一个 canvas
local pulseTimer = nil
local autoTimer  = nil
local activeNotifications = {}
local currentColor = CFG.colors.wait

local function withdrawNotifications()
  for _, n in ipairs(activeNotifications) do
    pcall(function() n:withdraw() end)
  end
  activeNotifications = {}
end

local function clearVisuals(withdraw)
  if pulseTimer then pulseTimer:stop(); pulseTimer = nil end
  if autoTimer  then autoTimer:stop();  autoTimer  = nil end
  for _, c in ipairs(borders) do c:delete() end
  borders = {}
  if withdraw then withdrawNotifications() end
end

local function clearBorder()
  clearVisuals(true)
end

local function buildBorder(color)
  clearVisuals(true)
  currentColor = color
  local w = CFG.borderWidth
  for _, screen in ipairs(hs.screen.allScreens()) do
    local f = screen:fullFrame()
    local c = hs.canvas.new(f)
    -- 描边居中，向内缩进半个线宽，保证整条线都在屏幕内可见
    c:appendElements({
      type        = "rectangle",
      action      = "stroke",
      strokeColor = currentColor,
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
        red = currentColor.red, green = currentColor.green,
        blue = currentColor.blue, alpha = a,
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

local function sendNotification(title, text, withdrawAfter)
  local notification = hs.notify.new(function()
    clearBorder()
  end, {
    title = title,
    informativeText = text,
    withdrawAfter = withdrawAfter,
  })
  table.insert(activeNotifications, notification)
  notification:send()
end

local function showState(color, title, text, sound, soundTimes, autoClearSec, withdrawAfter)
  buildBorder(color)
  pulseBorder()
  playSound(sound, soundTimes)
  sendNotification(title, text, withdrawAfter)
  if autoClearSec and autoClearSec > 0 then
    autoTimer = hs.timer.doAfter(autoClearSec, function()
      clearVisuals(false)
    end)
  end
end

-- ===== 对外动作 =====
function M.showClaudeWait()
  showState(
    CFG.colors.wait,
    "Claude 等待你的操作",
    "需要确认 / 输入才能继续",
    CFG.waitSound,
    CFG.waitSoundBeeps,
    CFG.waitAutoClearSec,
    0
  )
end

function M.showClaudeDone()
  showState(
    CFG.colors.done,
    "Claude 任务完成 ✅",
    "本轮响应已结束",
    CFG.doneSound,
    1,
    CFG.doneAutoClearSec,
    5
  )
end

function M.showCodexWait()
  showState(
    CFG.colors.wait,
    "Codex 等待你的操作",
    "需要审批 / 输入才能继续",
    CFG.waitSound,
    CFG.waitSoundBeeps,
    CFG.waitAutoClearSec,
    0
  )
end

function M.showCodexDone()
  showState(
    CFG.colors.done,
    "Codex 任务完成",
    "本轮响应已结束",
    CFG.doneSound,
    1,
    CFG.doneAutoClearSec,
    5
  )
end

function M.showCodexError()
  showState(
    CFG.colors.error,
    "Codex 任务发生错误",
    "有工具调用失败，需要查看",
    CFG.errorSound,
    CFG.errorSoundBeeps,
    CFG.errorAutoClearSec,
    0
  )
end

M.clear = clearBorder

-- ===== 注册 URL 事件 =====
hs.urlevent.bind("cc-notify-claude-done",  function() M.showClaudeDone() end)
hs.urlevent.bind("cc-notify-claude-wait",  function() M.showClaudeWait() end)
hs.urlevent.bind("cc-notify-claude-clear", function() M.clear()   end)
hs.urlevent.bind("cc-notify-codex-done",  function() M.showCodexDone()  end)
hs.urlevent.bind("cc-notify-codex-wait",  function() M.showCodexWait()  end)
hs.urlevent.bind("cc-notify-codex-error", function() M.showCodexError() end)
hs.urlevent.bind("cc-notify-clear",       function() M.clear()          end)

-- 加载成功提示（首次 reload 时可见）
hs.notify.new({ title = "cc-notify", informativeText = "提醒模块已加载" }):send()

return M
