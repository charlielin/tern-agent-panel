local previous
local floating = false
local working, finished, queue = {}, {}, {}
local hostTitles = {}
local piChildren, samplingProcesses = {}, false
local names = {vibe = "Mistral Vibe", omp = "OMP", pi = "Pi", agy = "agy", codex = "Codex", claude = "Claude Code",
    opencode = "OpenCode", gemini = "Gemini CLI", copilot = "GitHub Copilot"}
local states = {waiting_input = true, failed = true, working = true, done = true, idle = true, unknown = true}

local aliases = {
    ["pi-tern"] = "pi", antigravity = "agy", ["claude-code"] = "claude", ["codex-cli"] = "codex",
    ["opencode-ai"] = "opencode", ["gemini-cli"] = "gemini",
    ["github-copilot"] = "copilot", ["copilot-cli"] = "copilot",
}

local function programKind(program)
    if not program then return nil end
    local name = program:lower():gsub("\\", "/"):match("[^/]+$")
    if not name then return nil end
    name = name:gsub("%.exe$", ""):gsub("%.[cm]?js$", "")
    return aliases[name] or (names[name] and name)
end

local function commandKind(line)
    if type(line) ~= "string" then return nil end
    local command, arg = line:match("^%s*(%S+)%s*(%S*)")
    if not command then return nil end
    local kind = programKind(command)
    if kind then return kind end
    local runner = command:match("[^/]+$")
    if runner == "node" or runner == "bun" or runner == "npx" or runner == "bunx" then
        local packageName = arg:match("/node_modules/@[^/]+/([^/]+)/") or arg:match("/node_modules/([^/]+)/")
        return programKind(packageName) or programKind(arg)
    end
    return nil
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

local function hasAgyTitle(title)
    return type(title) == "string" and title ~= "" and title ~= "agy" and title ~= "antigravity"
end

local sessionDirectory = (tern.getenv("HOME") or tern.getenv("USERPROFILE") or "") .. "/.cache/tern-agent-panel"

local function samePiChildren(before, after)
    for owner, list in pairs(after) do
        local old = before[owner]
        if not old or #old ~= #list then return false end
        for i, child in ipairs(list) do
            local prior = old[i]
            if prior.pid ~= child.pid or prior.id ~= child.id or prior.title ~= child.title then return false end
        end
    end
    for owner in pairs(before) do
        if not after[owner] then return false end
    end
    return true
end

local function samplePiChildren(cx, onUpdate)
    if samplingProcesses then return end
    local panePids = {}
    for _, agent in ipairs(cx.agents:list()) do
        if agent.pid and agent.state ~= "exited" then panePids[agent.pid] = true end
    end
    if not next(panePids) then
        piChildren = {}
        return
    end
    samplingProcesses = true
    cx.procs:list({limit = 5000}):next(function(snapshot, _, context)
        samplingProcesses = false
        local children = {}
        if snapshot then
            local parents, bridges = {}, {}
            for _, proc in ipairs(snapshot.processes) do
                parents[proc.pid] = proc.parent
                local argv = proc.command or {}
                local executable = (argv[1] or proc.executable or proc.name or ""):match("[^/\\]+$")
                local script = (argv[2] or ""):gsub("\\", "/")
                if executable == "pi-acp" or (executable == "node" and (
                    script:match("/pi%-acp$") or script:match("/node_modules/pi%-acp/"))) then
                    bridges[proc.pid] = true
                end
            end
            local owners = {}
            for pid in pairs(bridges) do
                local parent = parents[pid]
                while parent and not panePids[parent] and not bridges[parent] do
                    parent = parents[parent]
                end
                if not panePids[pid] and panePids[parent] then owners[pid] = parent end
            end
            for pid, bridge in pairs(parents) do
                local owner = owners[bridge]
                if not owner then continue end
                local ok, metadata = pcall(function()
                    return tern.json.decode(tern.fs.read(sessionDirectory .. "/" .. pid .. ".json", 4096))
                end)
                if not ok or type(metadata) ~= "table" or metadata.parent ~= bridge
                    or type(metadata.id) ~= "string" or type(metadata.title) ~= "string" then continue end
                local list = children[owner]
                if not list then
                    list = {}
                    children[owner] = list
                end
                table.insert(list, {id = metadata.id, title = metadata.title, pid = pid})
            end
            for _, list in pairs(children) do
                table.sort(list, function(a, b) return a.pid < b.pid end)
            end
        end
        if samePiChildren(piChildren, children) then return end
        piChildren = children
        if context then onUpdate(context) end
    end)
end

local function refresh(cx)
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
    local nextWorking, nextFinished = {}, {}
    local nextHostTitles, requestedTitles = {}, {}
    for _, p in ipairs(cx.session:panes()) do
        local id, owner = p.pane, owners[p.tab]
        if not owner or p.exited ~= nil or (p.kind ~= "terminal" and p.kind ~= "agent") then continue end
        local a = native[id]
        local kind = (a and a.omp_session_file and "omp") or programKind(p.program)
            or commandKind(a and a.command) or commandKind(p.running and p.running.line)
        if not kind then
            if not a and p.kind ~= "agent" then continue end
            kind = (p.title:match("^π %- ") and "pi") or (p.title:match("^󰚩 ") and "omp") or "agent"
        end
        local state = a and a.state or (p.busy and "working" or "unknown")
        if state == "unknown" then state = terminalState(cx, id, kind) end
        if state == "working" then
            nextWorking[id] = kind
        elseif id ~= focused and state ~= "waiting_input" and state ~= "failed" then
            -- Some clients return to the prompt without sending agent_finished.
            local reminder = finished[id]
            if not reminder and state == "idle" and working[id] == kind then
                reminder = "done"
            end
            nextFinished[id] = reminder
            state = reminder or state
        end
        local title = p.title:gsub("^π %- ", ""):gsub("^󰚩 ", "")
        if kind == "pi" then
            local suffix = " - " .. (p.cwd:match("[^/]+$") or "")
            if title:sub(-#suffix) == suffix then title = title:sub(1, -#suffix - 1) end
        elseif kind == "agy" and not hasAgyTitle(title) then
            local key = tostring(id)
            local cached = hostTitles[key]
            if cached == nil then
                requestedTitles[key] = true
                cached = requestedTitles
            end
            nextHostTitles[key] = cached
            title = hasAgyTitle(cached) and cached or names[kind]
        end
        local root = {pane = id, kind = kind, name = title ~= "" and title or names[kind] or "Agent",
            active = id == focused, state = state}
        if kind ~= "pi" and a and a.pid then root.piChildren = piChildren[a.pid] end
        root.position = positions[p.tab]
        table.insert(owner.roots, root)
    end
    working, finished = nextWorking, nextFinished
    hostTitles = nextHostTitles
    if next(requestedTitles) then
        cx.hosts:send("local", requestedTitles, {timeout_ms = 3000}):next(function(titles, _, context)
            local changed = false
            for key in pairs(requestedTitles) do
                if hostTitles[key] == requestedTitles then
                    local title = titles and titles[key]
                    hostTitles[key] = hasAgyTitle(title) and title or false
                    changed = changed or hostTitles[key] ~= false
                end
            end
            if changed then refresh(context) end
        end)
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
            if root.state == "done" or root.state == "failed" or root.state == "waiting_input" then
                table.insert(queue, root.pane)
            end
        end
        table.insert(groups, group)
    end
    local model = {groups = groups, floating = floating}
    local encoded = tern.json.encode(model)
    if previous ~= encoded then
        tern.ui.update("agents", model)
        previous = encoded
    end
end

local function mount(cx, floatingMode)
    if previous then tern.ui.unmount("agents") end
    floating = floatingMode
    local height = tern.kv.get("height") or 350
    local function applyHeight(px)
        tern.css("height", ".at-panel:not(.closed):not(.floating) { height: " .. px .. "px; }")
    end
    applyHeight(height)
    tern.ui.mount("agents", {
        slot = floating and "overlay.panel" or "sidebar.panel",
        model = {groups = tern.json.array(), floating = floating},
        event = function(ev, context)
            if ev.ev == "dock" then
                mount(context, false)
            elseif ev.ev == "focusAgent" then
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
    previous = nil
    refresh(cx)
end

tern.command({id = "float", title = "Agent Panel：切换浮窗与侧栏", run = function(cx)
    mount(cx, not floating)
end})

local function start(cx)
    if not previous then mount(cx, false) end
    samplePiChildren(cx, refresh)
    local function tick(context)
        tern.timer(3000, tick)
        refresh(context)
        samplePiChildren(context, refresh)
    end
    tern.timer(3000, tick)
end

-- window_start fires only once per window, including across plugin reloads.
tern.timer(1, start)
tern.on("agent_finished", function(ev, cx)
    if ev.result == "done" or ev.result == "failed" then finished[ev.pane] = ev.result else finished[ev.pane] = nil end
    if previous then refresh(cx) end
end)
for _, event in ipairs({"focus", "agent_state"}) do
    tern.on(event, function(_, cx) if previous then refresh(cx) end end)
end
tern.on("title", function(ev, cx)
    local key = tostring(ev.pane)
    if hostTitles[key] ~= nil then
        hostTitles[key] = nil
        refresh(cx)
    end
end)
tern.command({id = "next", title = "定位下一个待处理 Agent", keys = {"ctrl+alt+j"}, run = function(cx)
    if #queue == 0 then return end
    local i = table.find(queue, cx.session:focused()) or 0
    cx.layout:focus(queue[i % #queue + 1])
end})
