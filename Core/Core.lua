local MiniMapRedux = { modules = {}, version = "08.12.26" }

function MiniMapRedux.export(name, module)
    if MiniMapRedux.modules[name] then error("MiniMapRedux: module already exists: " .. name) end
    MiniMapRedux.modules[name] = module
    return module
end

function MiniMapRedux.import(name)
    return MiniMapRedux.modules[name]
end

_G.MiniMapRedux = MiniMapRedux
