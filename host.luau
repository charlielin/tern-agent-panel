tern.on("message", function(ev)
    local titles = {}
    for _, pane in ipairs(tern.pane.list()) do
        local key = tostring(pane.pane)
        if ev.data[key] then titles[key] = pane.title end
    end
    return titles
end)
