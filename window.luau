local worker, pending, previous
local snapshot, finished, queue = {}, {}, {}
local names = {omp = "OMP", pi = "Pi", agy = "agy", codex = "Codex", claude = "Claude Code",
    opencode = "OpenCode", gemini = "Gemini CLI", copilot = "GitHub Copilot"}
local states = {waiting_input = true, failed = true, working = true, done = true, idle = true, unknown = true}

local function needsAttention(node)
    if node.state == "waiting_input" or node.state == "failed" then return true end
    for _, child in ipairs(node.children or {}) do
        if needsAttention(child) then return true end
    end
    return false
end

local function terminalState(cx, pane, kind)
    if kind ~= "agy" and kind ~= "pi" then return "unknown" end
    local screen = cx.session:read(pane, {as = "text", lines = 8, scrollback = false})
    if not screen then return "unknown" end
    local text = screen:lower()
    if kind == "agy" then
        local status = text:match("智能体:%s*([%w_]+)") or text:match("agent:%s*([%w_]+)")
        if status == "running" or status == "thinking" then return "working" end
        if status and states[status] then return status end
    elseif text:find("esc to interrupt", 1, true) then return "working"
    elseif text:match("\n%s*>%s*\n") then return "idle" end
    return "unknown"
end

local function refresh(cx, sample)
    local sessions, owners, native, positions = {}, {}, {}, {}
    for _, s in ipairs(cx.session:sessions()) do
        local group = {name = s.name, roots = tern.json.array()}
        table.insert(sessions, group)
        for position, tab in ipairs(s.tabs) do
            owners[tab] = group
            positions[tab] = position
        end
    end
    for _, a in ipairs(cx.agents:list()) do
        if a.state ~= "exited" then native[a.pane] = a end
    end
    local focused = cx.session:focused()
    local requests = tern.json.array()
    for _, p in ipairs(cx.session:panes()) do
        local id, owner = p.pane, owners[p.tab]
        if not owner or p.exited ~= nil or (p.kind ~= "terminal" and p.kind ~= "agent") then continue end
        local a, extra = native[id], snapshot[id]
        local hint = (p.running and p.running.line or p.title):lower():match("^%S+") or ""
        if a or p.kind == "agent" or p.at_prompt ~= true or hint == "agy" or hint == "π" then
            table.insert(requests, {pane = id, hint = hint, cwd = p.cwd})
        else
            extra = nil
        end
        if not a and not extra and p.kind ~= "agent" then continue end
        local state = a and a.state or (extra and extra.state) or "unknown"
        if not a and p.busy then state = "working" end
        if state == "unknown" and extra then state = terminalState(cx, id, extra.kind) end
        if id == focused or state == "working" or state == "waiting_input" then finished[id] = nil end
        local command = a and type(a.command) == "string" and a.command:lower():match("^%S+")
        local program = command and command:match("[^/]+$")
        local kind = extra and extra.kind or (names[program] and program)
            or (p.title:match("^π %- ") and "pi") or (p.title:match("^󰚩 ") and "omp") or "agent"
        local title = p.title:gsub("^π %- ", ""):gsub("^󰚩 ", "")
        if kind == "pi" then
            local suffix = " - " .. (p.cwd:match("[^/]+$") or "")
            if title:sub(-#suffix) == suffix then title = title:sub(1, -#suffix - 1) end
        end
        local root = {pane = id, kind = kind, name = title ~= "" and title or names[kind] or "Agent",
            active = id == focused, state = finished[id] or state, children = extra and extra.children or tern.json.array()}
        root.position = positions[p.tab]
        table.insert(owner.roots, root)
    end
    local function before(a, b)
        if a.position ~= b.position then return a.position < b.position end
        return a.pane < b.pane
    end
    local groups = tern.json.array()
    queue = {}
    for _, group in ipairs(sessions) do
        if #group.roots == 0 then continue end
        table.sort(group.roots, before)
        for _, root in ipairs(group.roots) do
            if root.state == "done" or needsAttention(root) then table.insert(queue, root.pane) end
        end
        table.insert(groups, group)
    end
    local model = {groups = groups, offline = not worker}
    local encoded = tern.json.encode(model)
    if previous ~= encoded then
        tern.ui.update("agents", model)
        previous = encoded
    end
    if sample and worker and not pending then
        worker:write(tern.json.encode({window = cx:window_key(), panes = requests}) .. "\n")
        pending = true
    end
end

local function start(cx)
    local height = tern.kv.get("height") or 350
    local function applyHeight(px)
        tern.css("height", ".at-panel:not(.closed) { height: " .. px .. "px; }")
    end
    applyHeight(height)
    tern.ui.mount("agents", {
        slot = "sidebar.panel", model = {groups = tern.json.array()},
        event = function(ev, context)
            if ev.ev == "focusAgent" then
                local id = tonumber(ev.value)
                if id and context.session:pane(id) then context.layout:focus(id) end
            elseif ev.ev == "pointercancel" then
                applyHeight(height)
            elseif ev.ev == "pointermove" or ev.ev == "pointerup" then
                -- Tern scales stylesheet pixels relative to its 13px UI font.
                local scale = context.settings:get("ui_font_size") / 13
                local nextHeight = math.max(90, height + math.round(tonumber(ev.value) / scale))
                applyHeight(nextHeight)
                if ev.ev == "pointerup" then
                    height = nextHeight
                    tern.kv.set("height", height)
                end
            end
        end,
        closed = function(reason, err) tern.log.warn(reason, err) end,
    })
    local home = tern.getenv("HOME")
    local path = home .. "/.local/bin:" .. (tern.getenv("PATH") or "") .. ":/opt/homebrew/bin:" .. home .. "/.local/share/mise/shims"
    worker = tern.process.spawn({"/usr/bin/env", "node", tern.plugin.dir .. "/monitor.mjs"}, {
        env = {PATH = path},
        stdout = function(line, context)
            pending = false
            snapshot = {}
            for _, item in ipairs(tern.json.decode(line)) do snapshot[item.pane] = item end
            refresh(context, false)
        end,
        stderr = function(line) tern.log.warn(line) end,
        exit = function(_, context)
            worker = nil
            snapshot = {}
            refresh(context, false)
        end,
    })
    local function tick(context)
        tern.timer(3000, tick)
        refresh(context, true)
    end
    tick(cx)
end

-- window_start fires only once per window, including across plugin reloads.
tern.timer(1, start)
tern.on("unload", function() if worker then worker:kill() end end)
tern.on("agent_finished", function(ev, cx)
    if ev.result == "done" or ev.result == "failed" then finished[ev.pane] = ev.result else finished[ev.pane] = nil end
    if previous then refresh(cx, false) end
end)
for _, event in ipairs({"focus", "agent_state"}) do
    tern.on(event, function(_, cx) if previous then refresh(cx, false) end end)
end
tern.command({id = "next", title = "定位下一个待处理 Agent", keys = {"ctrl+alt+j"}, run = function(cx)
    if #queue == 0 then return end
    local i = table.find(queue, cx.session:focused()) or 0
    cx.layout:focus(queue[i % #queue + 1])
end})
