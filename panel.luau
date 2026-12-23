local model, targets = nil, {}
local compact = false
local drag

local states = {working = "运行中", waiting_input = "待输入", done = "完成", idle = "空闲", failed = "失败", unknown = "未知"}

local function draw(ui, nextModel)
    if drag then model = nextModel; return end
    if model then ui.remove("tree") end
    model, targets = nextModel, {}
    local n, total = 0, 0
    local function add(parent, tag, class, text, key)
        n += 1
        local k = key or "r" .. n
        ui.el(k, parent, tag)
        ui.classes(k, class)
        if text then ui.text(k, text) end
        if tag == "button" then ui.bind(k, "click") end
        return k
    end
    local class = compact and "at-panel closed" or "at-panel"
    add("", "div", model.floating and class .. " floating" or class, nil, "tree")
    if not compact and not model.floating then
        add("tree", "div", "at-grip", nil, "grip")
        add("grip", "div", "at-divider")
        ui.attr("grip", "title", "上下拖动调整高度")
        for _, action in ipairs({"pointerdown", "pointermove", "pointerup", "pointercancel"}) do
            ui.bind("grip", action)
        end
    end
    local head = add("tree", "div", "at-head")
    add(head, "button", "at-heading", nil, "toggle")
    if model.floating then
        add(head, "button", "at-dock", "回到侧栏", "dock")
    end
    local list = add("tree", "div", "at-list")
    for _, group in ipairs(model.groups) do
        total += #group.roots
        if compact then continue end
        add(list, "div", "at-group", group.name)
        for _, node in ipairs(group.roots) do
            local row = add(list, "div", node.active and "at-row selected" or "at-row")
            local link = add(row, "button", "at-link")
            targets[link] = node.pane
            local state = states[node.state] or states.unknown
            ui.attr(link, "title", node.name .. " · " .. state)
            add(link, "span", "at-icon " .. node.kind)
            add(link, "span", "at-name", node.name)
            local dot = node.state == "idle" and "○" or node.state == "unknown" and "◌" or "●"
            add(link, "span", "at-dot " .. node.state, dot)
            for _, session in ipairs(node.piChildren or {}) do
                local child = add(list, "div", "at-child")
                add(child, "span", "at-branch")
                add(child, "span", "at-icon pi")
                add(child, "span", "at-name", session.title)
                ui.attr(child, "title", session.title .. " · Pi ACP · PID " .. session.pid)
            end
        end
    end
    ui.text("toggle", (compact and "▸  " or "▾  ") .. "Agents   " .. total)
    if not compact and total == 0 then
        add(list, "div", "at-group", "暂无运行的 Agent")
    end
end

local function event(ui, ev)
    if ev.key == "grip" then
        if ev.ev == "pointerdown" and ev.button == "primary" then
            drag = {y = ev.clientY, id = ev.pointerId}
            ui.classes("grip", "at-grip active")
        elseif drag and ev.pointerId == drag.id then
            ui.send("agents", ev.ev, tostring(math.round(drag.y - ev.clientY)))
            if ev.ev == "pointercancel" or ev.ev == "pointerup" then
                drag = nil
                draw(ui, model)
            end
        end
        return
    end
    if ev.key == "dock" then ui.send("agents", "dock", ""); return end
    local target = targets[ev.key]
    if ev.key == "toggle" then compact = not compact
    elseif target then ui.send("agents", "focusAgent", tostring(target)); return
    else return end
    draw(ui, model)
end

return {mount = draw, update = draw, event = event}
