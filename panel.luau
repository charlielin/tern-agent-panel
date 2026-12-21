local model, targets, folds = nil, {}, {}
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
    add("", "div", compact and "at-panel closed" or "at-panel", nil, "tree")
    if not compact then
        add("tree", "div", "at-grip", nil, "grip")
        add("grip", "div", "at-divider")
        ui.attr("grip", "title", "上下拖动调整高度")
        for _, action in ipairs({"pointerdown", "pointermove", "pointerup", "pointercancel"}) do
            ui.bind("grip", action)
        end
    end
    local head = add("tree", "div", "at-head")
    add(head, "button", "at-heading", nil, "toggle")
    local list = add("tree", "div", "at-list")
    local function render(node, pane, prefix, last, visible)
        total += 1
        local id = tostring(pane) .. "/" .. tostring(node.id or "root")
        local kids = node.children or {}
        if visible then
            local row = add(list, "div", node.active and "at-row selected" or "at-row")
            if prefix then add(row, "span", "at-line", prefix .. (last and "└─" or "├─")) end
            if #kids > 0 then
                local fold = add(row, "button", "at-fold", folds[id] and "▸" or "▾")
                targets[fold] = id
            end
            local link = add(row, "button", "at-link")
            targets[link] = pane
            local state = states[node.state] or states.unknown
            ui.attr(link, "title", node.name .. " · " .. state .. (prefix and " · 跳转到主 Agent" or ""))
            if node.kind then add(link, "span", "at-icon " .. node.kind) end
            add(link, "span", "at-name", node.name)
            local dot = node.state == "idle" and "○" or node.state == "unknown" and "◌" or "●"
            add(link, "span", "at-dot " .. node.state, dot)
        end
        local branch = prefix and (prefix .. (last and "   " or "│  ")) or ""
        for i, child in ipairs(kids) do render(child, pane, branch, i == #kids, visible and not folds[id]) end
    end
    for _, group in ipairs(model.groups) do
        if not compact then add(list, "div", "at-group", group.name) end
        for _, root in ipairs(group.roots) do render(root, root.pane, nil, false, not compact) end
    end
    ui.text("toggle", (compact and "▸  " or "▾  ") .. "Agents   " .. total)
    if not compact and (model.offline or total == 0) then
        add(list, "div", "at-group", model.offline and "子任务采集已停止" or "暂无运行的 Agent")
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
    local target = targets[ev.key]
    if ev.key == "toggle" then compact = not compact
    elseif type(target) == "string" then folds[target] = not folds[target]
    elseif target then ui.send("agents", "focusAgent", tostring(target)); return
    else return end
    draw(ui, model)
end

return {mount = draw, update = draw, event = event}
