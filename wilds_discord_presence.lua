local OUT = "wilds_discord_presence.json"
local CONF = "wilds_discord_presence_config.json"
local STATE = "wilds_discord_presence_state.json"
local POLL_SECONDS = 1
local WRITE_GAP = 3
local HEARTBEAT = 30
local TURN_SECONDS = 20
local LABEL_MAX = 32
local SESSION_LOBBY, SESSION_QUEST, SESSION_LINK = 1, 2, 3
local STORE_PAGE = "https://store.steampowered.com/app/2246340/"

local WEAPONS = {
    [0] = "Great Sword", [1] = "Sword and Shield", [2] = "Dual Blades", [3] = "Long Sword",
    [4] = "Hammer", [5] = "Hunting Horn", [6] = "Lance", [7] = "Gunlance", [8] = "Switch Axe",
    [9] = "Charge Blade", [10] = "Insect Glaive", [11] = "Bow", [12] = "Heavy Bowgun", [13] = "Light Bowgun",
}
local SHORT_WEAPONS = {
    [0] = "GS", [1] = "SnS", [2] = "DB", [3] = "LS", [4] = "Hammer", [5] = "HH", [6] = "Lance",
    [7] = "GL", [8] = "SA", [9] = "CB", [10] = "IG", [11] = "Bow", [12] = "HBG", [13] = "LBG",
}
local FACILITY_LABELS = {
    TENT = "In the tent", TEMPORARY_TENT = "In the tent", SIMPLE_TENT = "In the tent",
    ITEM_BOX = "At the item box", ITEM_SHOP = "At the item shop",
    QUEST_COUNTER = "At the quest counter", QUEST_COUNTER_COMBAT = "At the quest counter",
    QUEST_COUNTER_FISHING = "At the quest counter", TRAINING_COUNTER = "At the training area",
    OUTDOOR_COOKING = "Grilling a meal", DINING_MENU = "Having a meal",
    BARREL_BOWLING = "Barrel bowling", POOGIE_MENU = "With the Poogie",
}

local DEFAULTS = {
    enabled = true, show_weapon = true, show_rank = true, show_quest = true, show_targets = true,
    show_group = true, show_clears = false, show_lobby = false, show_hunter_id = false, show_name = false,
    show_activity = true, show_place = true, ids_on_buttons = true, info_link = STORE_PAGE,
    app_id = "", image = "", button1_label = "", button1_url = "", button2_label = "", button2_url = "",
}

local loaded = json.load_file(CONF)
local cfg = type(loaded) == "table" and loaded or {}
for key, value in pairs(DEFAULTS) do
    if cfg[key] == nil then cfg[key] = value end
end

local function try(fn, ...)
    local ok, value = pcall(fn, ...)
    if ok then return value end
    return nil
end

local function method(type_name, signature)
    local td = sdk.find_type_definition(type_name)
    return td and td:get_method(signature) or nil
end

local msg_get = method("via.gui.message", "get(System.Guid)")
local weapon_name_m = method("app.WeaponUtil", "getWeaponTypeName(app.WeaponDef.TYPE)")
local hunter_rank_m = method("app.BasicParamUtil", "getHunterRank()")
local enemy_name_m = method("app.EnemyDef", "EnemyName(app.EnemyDef.ID)")
local enemy_of_key_m = method("app.TargetAccessKeyUtil", "getEnemyCharacter(app.TARGET_ACCESS_KEY, System.Boolean)")
local message_m = method("app.MessageUtil", "createMessage(ace.cGUIMessageInfo)")
local npc_name_m = method("app.NpcUtil", "getNpcName(app.NpcDef.ID)")
local stage_name_m = method("app.GUIUtilApp.MapUtil", "getStageFullName(app.FieldDef.STAGE, System.Guid)")
local guid_type = sdk.find_type_definition("System.Guid")

local function clean(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("<[^>]*>", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if text == "" then return nil end
    return text
end

local function guid_text(guid)
    if guid == nil or not msg_get then return nil end
    return clean(try(function() return msg_get:call(nil, guid) end))
end

local function field(obj, name)
    if obj == nil then return nil end
    return try(function() return obj:get_field(name) end)
end

local function call(obj, name, ...)
    if obj == nil then return nil end
    local args = { ... }
    return try(function() return obj:call(name, table.unpack(args)) end)
end

local function each(list, fn)
    if list == nil then return end
    local n = try(function() return list:get_size() end)
    if type(n) ~= "number" then n = call(list, "get_Count") end
    if type(n) ~= "number" then return end
    for i = 0, n - 1 do
        local item = try(function() return list:get_element(i) end)
        if item == nil then item = call(list, "get_Item", i) end
        if item ~= nil then fn(item) end
    end
end

local function enum_names(type_name)
    local out = {}
    local td = sdk.find_type_definition(type_name)
    if not td then return out end
    for _, f in ipairs(try(function() return td:get_fields() end) or {}) do
        if try(function() return f:is_static() end) then
            local value = try(function() return f:get_data(nil) end)
            if type(value) == "number" then out[value] = f:get_name() end
        end
    end
    return out
end

local function enum_value(type_name, wanted)
    for value, name in pairs(enum_names(type_name)) do
        if name == wanted then return value end
    end
    return nil
end

local MISSION_TYPES = enum_names("app.MissionTypeList.TYPE")
local FACILITY_TYPES = enum_names("app.FacilityMenu.TYPE")
local AREA_TYPES = enum_names("app.mcHunterLifeArea.AREA_TYPE")
local TALK_PHASES = enum_names("app.mcEvTalk.PHASE")
local CAMP_MENU_ID = enum_value("app.GUIID.ID", "UI090001")
local START_MENU_ID = enum_value("app.GUIID.ID", "UI030000")
local MAP_ID = enum_value("app.GUIID.ID", "UI060000")

local weapon_names, enemy_names, npc_names, stage_names = {}, {}, {}, {}

local function weapon_name(kind)
    if type(kind) ~= "number" then return nil end
    if weapon_names[kind] == nil then
        local name = weapon_name_m and guid_text(try(function() return weapon_name_m:call(nil, kind) end))
        weapon_names[kind] = name or WEAPONS[kind] or false
    end
    return weapon_names[kind] or nil
end

local function enemy_name(id)
    if type(id) ~= "number" then return nil end
    if enemy_names[id] == nil then
        enemy_names[id] = enemy_name_m and guid_text(try(function() return enemy_name_m:call(nil, id) end)) or false
    end
    return enemy_names[id] or nil
end

local function npc_name(id)
    if type(id) ~= "number" or not npc_name_m then return nil end
    if npc_names[id] == nil then
        npc_names[id] = clean(try(function() return npc_name_m:call(nil, id) end)) or false
    end
    return npc_names[id] or nil
end

local function stage_name(stage)
    if type(stage) ~= "number" or stage < 0 or not stage_name_m or not guid_type or ValueType == nil then return nil end
    if stage_names[stage] == nil then
        local guid = try(function() return ValueType.new(guid_type) end)
        local ok = guid ~= nil and try(function() return stage_name_m:call(nil, stage, guid:address()) end)
        stage_names[stage] = ok and guid_text(guid) or false
    end
    return stage_names[stage] or nil
end

local clears = 0
local qm = sdk.find_type_definition("app.MissionMusicManager.QuestMusicManager")
local clear_method = qm and qm:get_method("onQuestClear")
if clear_method then
    sdk.hook(clear_method, function(args) end, function(retval)
        clears = clears + 1
        return retval
    end)
end

local function character()
    local pm = sdk.get_managed_singleton("app.PlayerManager")
    local mp = call(pm, "getMasterPlayer")
    return call(mp, "get_Character")
end

local function hunter_name(char)
    local holder = field(call(char, "get_HunterExtend"), "_ContextHolder")
    return clean(call(call(holder, "get_Pl"), "get_PlayerName"))
end

local function user_info()
    return call(sdk.get_managed_singleton("app.NetworkManager"), "get_UserInfoManager")
end

local function members(session)
    local n = call(user_info(), "getMemberNum", session)
    return type(n) == "number" and n or 0
end

local function online(session)
    local service = call(sdk.get_managed_singleton("app.NetworkManager"), "get_SessionService")
    return call(service, "isOnline", session) == true
end

local function lobby_code()
    if not online(SESSION_LOBBY) then return nil end
    local service = call(sdk.get_managed_singleton("app.NetworkManager"), "get_SessionService")
    local code = call(call(call(service, "get_LobbySession"), "get_Settings"), "get_ShortId")
    return clean(code)
end

local function hunter_id()
    local info = call(user_info(), "getSelfUserInfo", SESSION_LOBBY, false) or call(user_info(), "getSelfUserInfo", SESSION_QUEST, false)
    return clean(call(info, "get_ShortHunterId"))
end

local function quest_kind(type_name, arena)
    if arena then return "Arena quest" end
    local name = tostring(type_name or ""):upper()
    if name:find("EVENT") then return "Event quest" end
    if name:find("CHALLENGE") then return "Challenge quest" end
    if name:find("MAIN") then return "Assignment" end
    if name:find("SIDE") then return "Side quest" end
    if name:find("KEEP") then return "Investigation" end
    if name:find("FREE") then return "Optional quest" end
    return "Quest"
end

local function quest()
    local mm = sdk.get_managed_singleton("app.MissionManager")
    if call(mm, "get_IsActiveQuest") ~= true then return nil end
    local director = call(mm, "get_QuestDirector")
    local data = call(director, "get_QuestData")
    local out = { targets = {} }
    out.kind = quest_kind(MISSION_TYPES[call(data, "get_MissionType")], call(data, "isArenaQuest") == true)
    local title = call(data, "get_TitleText")
    out.title = title ~= nil and message_m and clean(try(function() return message_m:call(nil, title) end)) or nil
    local seen = {}
    each(field(field(director, "<Param>k__BackingField"), "TargetEmAccessKeys"), function(key)
        local enemy = enemy_of_key_m and try(function() return enemy_of_key_m:call(nil, key, true) end)
        local id = call(field(field(enemy, "_Context"), "_Em"), "get_EmID")
        local name = enemy_name(id)
        if name and not seen[name] then
            seen[name] = true
            out.targets[#out.targets + 1] = name
        end
    end)
    out.members = members(SESSION_QUEST)
    return out
end

local function gui_shown(id, open_counts)
    if id == nil then return nil end
    local gui = call(sdk.get_managed_singleton("app.GUIManager"), "getGUI(app.GUIID.ID)", id)
    if gui == nil then return nil end
    if call(gui, "get_IsVisible") == true or (open_counts and call(gui, "get_IsOpen") == true) then return gui end
    return nil
end

local function talking_to()
    local talk = call(sdk.get_managed_singleton("app.GameMiniEventManager"), "get_Talk")
    if talk == nil or call(talk, "get_IsTalking") ~= true then return nil end
    local phase = TALK_PHASES[call(talk, "get_Phase")]
    if phase == "NONE" or phase == "END" then return nil end
    local holder = call(talk, "get_NpcContextHolder") or call(talk, "get__NpcContextHolder")
    local npc = call(holder, "get_Npc") or call(call(talk, "get_NpcAccessor"), "get_NpcContext")
    local name = npc_name(field(npc, "NpcID"))
    return name and ("Talking to " .. name) or nil
end

local function camp_menu()
    local menu = gui_shown(CAMP_MENU_ID, true)
    return menu and FACILITY_LABELS[FACILITY_TYPES[field(menu, "_CurrentMenu")]] or nil
end

local function fishing(char)
    local mc = call(call(char, "get_HunterExtend"), "get_Fishing")
    return mc ~= nil and call(mc, "get_IsUpdate") == true and field(mc, "_IsRodSetup") == true
end

local function menus()
    if gui_shown(MAP_ID) then return "Looking at the map" end
    if gui_shown(START_MENU_ID) then
        if call(sdk.get_managed_singleton("app.GUIManager"), "isVisibleItemPouch") == true then return "Checking the item pouch" end
        return "In the menu"
    end
    return nil
end

local function place(char)
    local stage = stage_name(call(sdk.get_managed_singleton("app.MasterFieldManager"), "get_CurrentStage"))
    local area = AREA_TYPES[call(call(char, "get_LifeArea"), "get_NowArea")]
    if area == "VILLAGE" then
        return stage and ("In a village, " .. stage) or "In a village"
    elseif area == "BASE_CAMP" or call(char, "get_IsInBaseCamp") == true then
        return stage and ("At base camp, " .. stage) or "At base camp"
    end
    return stage and ("Exploring " .. stage) or "Exploring"
end

local function activity(char)
    if cfg.show_activity then
        local doing = talking_to() or camp_menu()
        if doing then return doing end
        if call(char, "get_IsInTent") == true or call(char, "get_IsInTempTent") == true then return "In the tent" end
        doing = menus()
        if doing then return doing end
        if fishing(char) then return "Fishing" end
        if call(char, "get_IsCombatBoss") == true then return "Fighting a large monster" end
    end
    if call(char, "get_IsPorterRiding") == true then return "On a Seikret" end
    if cfg.show_place then return place(char) end
    return "Exploring"
end

local function names(list)
    if #list <= 1 then return list[1] end
    if #list == 2 then return list[1] .. " and " .. list[2] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

local function joined(parts)
    if #parts == 0 then return nil end
    return table.concat(parts, ", ")
end

local function fit_label(variants)
    for _, text in ipairs(variants) do
        if #text <= LABEL_MAX then return text end
    end
    return variants[#variants]:sub(1, LABEL_MAX - 3) .. "..."
end

local function with_weapon(base, kind)
    local full, short = weapon_name(kind), SHORT_WEAPONS[kind]
    if full and #base + 2 + #full <= LABEL_MAX then return base .. ", " .. full end
    if short and #base + 2 + #short <= LABEL_MAX then return base .. ", " .. short end
    return nil
end

local function link()
    local url = cfg.info_link
    if type(url) == "string" and (url:find("^https://") or url:find("^http://")) and not url:find("%s") then return url end
    return STORE_PAGE
end

local function group_label(q)
    local code = cfg.show_lobby and lobby_code() or nil
    if not cfg.show_group then return code and ("Lobby " .. code) or nil end
    if q then
        if q.members > 1 then return "Party " .. math.min(q.members, 4) .. "/4" end
        return "Solo hunt"
    end
    local link_n, lobby_n = members(SESSION_LINK), members(SESSION_LOBBY)
    if link_n > 1 then return "Link Party " .. math.min(link_n, 4) .. "/4" end
    local count = lobby_n > 0 and (math.min(lobby_n, 100) .. "/100") or nil
    if code and count then return "Lobby " .. code .. ", " .. count end
    if code then return "Lobby " .. code end
    if count then return "Lobby " .. count end
    return nil
end

local function party_size(q)
    if not cfg.show_group then return nil end
    if q then
        if q.members > 1 then return { math.min(q.members, 4), 4 } end
        return nil
    end
    local link_n, lobby_n = members(SESSION_LINK), members(SESSION_LOBBY)
    if link_n > 1 then return { math.min(link_n, 4), 4 } end
    if lobby_n > 1 then return { math.min(lobby_n, 100), 100 } end
    return nil
end

local function hunter_label(char)
    local id = cfg.show_hunter_id and hunter_id() or nil
    local name = cfg.show_name and hunter_name(char) or nil
    if id and name then return fit_label({ "Hunter ID " .. id .. ", " .. name, "ID " .. id .. ", " .. name }) end
    if id then return "Hunter ID " .. id end
    if name then return fit_label({ "Hunter " .. name, name }) end
    return nil
end

local function add_custom_buttons(out)
    for i = 1, 2 do
        local label, url = cfg["button" .. i .. "_label"], cfg["button" .. i .. "_url"]
        if #out < 2 and type(label) == "string" and label ~= "" and type(url) == "string" and url ~= "" then
            out[#out + 1] = { label = label, url = url }
        end
    end
end

local function own_app(status)
    if type(cfg.app_id) == "string" and cfg.app_id:match("^%d+$") then status.app_id = cfg.app_id end
    return status
end

local function hunter_rank()
    if not cfg.show_rank then return nil end
    local hr = hunter_rank_m and try(function() return hunter_rank_m:call(nil) end)
    if type(hr) == "number" and hr > 0 then return "HR " .. math.floor(hr) end
    return nil
end

local function compose(now)
    if not cfg.enabled then return own_app({ off = true }) end
    local char = character()
    if not char then return own_app({ details = "In the menus" }) end
    local rank = hunter_rank()
    local kind = cfg.show_weapon and call(char, "get_WeaponType") or nil
    local weapon = weapon_name(kind)
    local q = quest()
    local out = { large_text = joined({ rank, weapon }) }
    if cfg.image ~= "" then out.large_image = cfg.image end
    own_app(out)

    local lines = {}
    if q then
        if cfg.show_quest and q.title and q.title:lower():find(q.kind:lower(), 1, true) == 1 then
            out.details = q.title
        elseif cfg.show_quest and q.title then
            out.details = q.kind .. ": " .. q.title
        else
            out.details = q.kind
        end
        if cfg.show_targets and #q.targets > 0 then lines[#lines + 1] = "Hunting " .. names(q.targets) end
    else
        out.details = activity(char)
    end
    lines[#lines + 1] = rank

    local buttons = {}
    if cfg.ids_on_buttons then
        local group = group_label(q)
        if group then
            local label = weapon and with_weapon(group, kind) or nil
            if label then weapon = nil end
            buttons[#buttons + 1] = { label = label or group, url = link() }
        end
        local hunter = hunter_label(char)
        if hunter then
            local label = weapon and with_weapon(hunter, kind) or nil
            if label then weapon = nil end
            buttons[#buttons + 1] = { label = label or hunter, url = link() }
        end
        lines[#lines + 1] = weapon
    else
        out.party = party_size(q)
        lines[#lines + 1] = weapon
        local code = cfg.show_lobby and lobby_code() or nil
        if code then lines[#lines + 1] = "Lobby " .. code end
        lines[#lines + 1] = hunter_label(char)
    end
    if cfg.show_clears and clears > 0 then
        lines[#lines + 1] = clears == 1 and "1 quest cleared" or (clears .. " quests cleared")
    end
    add_custom_buttons(buttons)
    if #buttons > 0 then out.buttons = buttons end
    out.lines = lines
    if #lines > 0 then out.state = lines[math.floor(now / TURN_SECONDS) % #lines + 1] end
    return out
end

local function key_of(status)
    local ok, text = pcall(json.dump_string, status)
    return ok and text or tostring(status.details) .. "|" .. tostring(status.state)
end

local last_poll, last_write, last_key = 0, 0, nil
local shown = {}

local function save_config()
    pcall(json.dump_file, CONF, cfg)
    last_key = nil
end

re.on_frame(function()
    local now = os.time()
    if now - last_poll < POLL_SECONDS then return end
    last_poll = now
    local status = try(compose, now) or { details = "In the menus" }
    local lines = status.lines
    status.lines = nil
    local key = key_of(status)
    if (key ~= last_key and now - last_write >= WRITE_GAP) or now - last_write >= HEARTBEAT then
        status.t = now
        if pcall(json.dump_file, OUT, status) then
            last_write = now
            last_key = key
            shown = status
            shown.lines = lines
        end
    end
end)

local state_cache, state_read = nil, 0

local function plugin_state()
    local now = os.time()
    if now - state_read >= 2 then
        state_read = now
        local s = json.load_file(STATE)
        state_cache = type(s) == "table" and s or nil
    end
    return state_cache
end

local function checkbox(label, key)
    local changed, value = imgui.checkbox(label, cfg[key])
    if changed then
        cfg[key] = value
        save_config()
    end
end

local function text_box(label, key)
    local changed, value = imgui.input_text(label, cfg[key])
    if changed then
        cfg[key] = value
        save_config()
    end
end

re.on_draw_ui(function()
    if not imgui.tree_node("Discord Rich Presence") then return end
    local s = plugin_state()
    if not s then
        imgui.text("Discord: the plugin has not started. Is wilds_discord_presence.dll in reframework/plugins?")
    elseif s.discord == "connected" then
        imgui.text("Discord: connected")
        imgui.text("Showing: " .. tostring(s.showing ~= "" and s.showing or "waiting for the first update"))
    else
        imgui.text("Discord: " .. tostring(s.discord))
        if s.detail and s.detail ~= "" then imgui.text(tostring(s.detail)) end
        imgui.text("Is Discord open? On Linux, start the game with PROTON_DISCORD_BRIDGE=1.")
    end
    imgui.text("First line: " .. tostring(shown.details or "-"))
    if shown.lines and #shown.lines > 1 then
        imgui.text("Second line, one at a time: " .. table.concat(shown.lines, " / "))
    else
        imgui.text("Second line: " .. tostring(shown.state or "-"))
    end
    if shown.buttons then
        local labels = {}
        for _, b in ipairs(shown.buttons) do labels[#labels + 1] = "[" .. b.label .. "]" end
        imgui.text("Buttons: " .. table.concat(labels, " "))
    end
    checkbox("Show on Discord", "enabled")
    checkbox("Quest name", "show_quest")
    checkbox("Monsters you are hunting", "show_targets")
    checkbox("What you are doing (talking to someone, tent, item box, map, fishing)", "show_activity")
    checkbox("Where you are (region, base camp, village)", "show_place")
    checkbox("Hunter Rank", "show_rank")
    checkbox("Weapon", "show_weapon")
    checkbox("Group size", "show_group")
    checkbox("Quests cleared this session", "show_clears")
    checkbox("Lobby ID (anyone who sees your profile can use it to find your lobby)", "show_lobby")
    checkbox("Hunter ID", "show_hunter_id")
    checkbox("Hunter name", "show_name")
    checkbox("Group size, lobby ID, Hunter ID, name and weapon on buttons", "ids_on_buttons")
    if cfg.ids_on_buttons then text_box("Link these buttons open", "info_link") end
    if imgui.tree_node("Picture and buttons") then
        text_box("Picture (https link to an image)", "image")
        text_box("Your own Discord app ID (optional)", "app_id")
        imgui.text("With your own app ID, Discord shows your app's name and you can use picture keys from its Art Assets.")
        text_box("Button 1 text", "button1_label")
        text_box("Button 1 link", "button1_url")
        text_box("Button 2 text", "button2_label")
        text_box("Button 2 link", "button2_url")
        imgui.text("Discord shows two buttons at most; the group and Hunter ID buttons come first.")
        imgui.text("Others see the buttons on your profile; Discord does not show them to you.")
        imgui.tree_pop()
    end
    imgui.tree_pop()
end)
