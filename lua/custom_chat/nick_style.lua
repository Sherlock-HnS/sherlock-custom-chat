--- Custom nickname styles.
---
--- Each player can pick a color, a "variation" (how letters are colored),
--- an "animation" and a font for their nickname. The style is stored as a
--- small table, validated on the server and replicated to everyone using a
--- networked string on the player entity.

local NickStyle = CustomChat.NickStyle or {}

CustomChat.NickStyle = NickStyle

NickStyle.NW_KEY = "customchat.nickstyle"
NickStyle.MAX_JSON_LENGTH = 400

-- How the letters of the nickname are colored
NickStyle.Variations = {
    { id = "solid", name = "Solid color" },
    { id = "alt_light", name = "Alternate: normal / lighter" },
    { id = "alt_dark", name = "Alternate: normal / darker" },
    { id = "alt_two", name = "Alternate: color 1 / color 2" },
    { id = "gradient", name = "Gradient: color 1 to color 2" },
    { id = "fade_light", name = "Dark to light sequence" },
    { id = "rainbow", name = "Rainbow" }
}

-- Variations that make use of the secondary color
NickStyle.UsesSecondColor = {
    alt_two = true,
    gradient = true
}

-- Animations applied to the nickname
NickStyle.Animations = {
    { id = "none", name = "None" },
    { id = "blink", name = "Blink" },
    { id = "pulse", name = "Pulse (fade in/out)" },
    { id = "chase", name = "Sequential flash (letter by letter)" },
    { id = "hue", name = "Sequential color change" },
    { id = "wave", name = "Wave" },
    { id = "flicker", name = "Flicker (letter by letter)" }
}

-- Fonts. The "css" value is only ever used server-side-validated by its id.
NickStyle.Fonts = {
    { id = "default", name = "Chat default", css = "" },
    { id = "arial", name = "Arial", css = "Arial, Helvetica, sans-serif" },
    { id = "verdana", name = "Verdana", css = "Verdana, Geneva, sans-serif" },
    { id = "tahoma", name = "Tahoma", css = "Tahoma, Geneva, sans-serif" },
    { id = "trebuchet", name = "Trebuchet MS", css = "'Trebuchet MS', Helvetica, sans-serif" },
    { id = "impact", name = "Impact", css = "Impact, Charcoal, sans-serif" },
    { id = "georgia", name = "Georgia", css = "Georgia, serif" },
    { id = "times", name = "Times New Roman", css = "'Times New Roman', Times, serif" },
    { id = "palatino", name = "Palatino", css = "'Palatino Linotype', Palatino, serif" },
    { id = "courier", name = "Courier New", css = "'Courier New', Courier, monospace" },
    { id = "lucida", name = "Lucida Console", css = "'Lucida Console', Monaco, monospace" },
    { id = "consolas", name = "Consolas", css = "Consolas, monospace" },
    { id = "comic", name = "Comic Sans MS", css = "'Comic Sans MS', 'Comic Sans', cursive" },
    { id = "brush", name = "Brush Script", css = "'Brush Script MT', 'Brush Script Std', cursive" },
    { id = "segoe_script", name = "Segoe Script", css = "'Segoe Script', 'Sugoe Script', cursive" },
    { id = "roboto", name = "Roboto", css = "Roboto, sans-serif" },
    { id = "monospace", name = "Monospace", css = "monospace" },
    { id = "serif", name = "Serif", css = "serif" },
    { id = "cursive", name = "Cursive", css = "cursive" },
    { id = "fantasy", name = "Fantasy", css = "fantasy" }
}

local function IndexById( list )
    local byId = {}

    for _, item in ipairs( list ) do
        byId[item.id] = item
    end

    return byId
end

NickStyle.VariationsById = IndexById( NickStyle.Variations )
NickStyle.AnimationsById = IndexById( NickStyle.Animations )
NickStyle.FontsById = IndexById( NickStyle.Fonts )

function NickStyle.GetDefault()
    return {
        c = { 255, 255, 255 },
        c2 = { 255, 120, 120 },
        v = "solid",
        a = "none",
        f = "default",
        s = 2
    }
end

local function CleanColor( c, default )
    if type( c ) ~= "table" then return default end

    return {
        math.floor( math.Clamp( tonumber( c[1] ) or 255, 0, 255 ) ),
        math.floor( math.Clamp( tonumber( c[2] ) or 255, 0, 255 ) ),
        math.floor( math.Clamp( tonumber( c[3] ) or 255, 0, 255 ) )
    }
end

--- Validates and normalizes a style table. Always returns a safe table.
function NickStyle.Sanitize( data )
    local default = NickStyle.GetDefault()

    if type( data ) ~= "table" then
        return default
    end

    local style = {
        c = CleanColor( data.c, default.c ),
        c2 = CleanColor( data.c2, default.c2 ),
        v = NickStyle.VariationsById[data.v] and data.v or default.v,
        a = NickStyle.AnimationsById[data.a] and data.a or default.a,
        f = NickStyle.FontsById[data.f] and data.f or default.f,
        s = math.Round( math.Clamp( tonumber( data.s ) or default.s, 0.5, 6 ), 1 )
    }

    return style
end

--- Returns true if the style would look the same as the regular nickname.
function NickStyle.IsDefault( style )
    return style.v == "solid" and style.a == "none" and style.f == "default"
        and style.c[1] == 255 and style.c[2] == 255 and style.c[3] == 255
end

function NickStyle.Decode( str )
    if type( str ) ~= "string" or str == "" or #str > NickStyle.MAX_JSON_LENGTH then
        return nil
    end

    local data = util.JSONToTable( str )
    if not data then return nil end

    return NickStyle.Sanitize( data )
end

function NickStyle.Encode( style )
    return util.TableToJSON( NickStyle.Sanitize( style ) )
end

-- Developers can override this if they want to restrict who can use styles.
-- Make sure to do it both on SERVER and CLIENT.
function CustomChat.CanSetNickStyle( ply )
    return true
end

if SERVER then
    util.AddNetworkString( "customchat.set_nickstyle" )

    local lastChange = {}

    net.Receive( "customchat.set_nickstyle", function( _, ply )
        local str = net.ReadString()

        local now = SysTime()
        if ( lastChange[ply] or 0 ) + 1 > now then return end

        lastChange[ply] = now

        if not CustomChat.CanSetNickStyle( ply ) then return end

        if str == "" then
            ply:SetNWString( NickStyle.NW_KEY, "" )
            return
        end

        local style = NickStyle.Decode( str )
        if not style then return end

        ply:SetNWString( NickStyle.NW_KEY, NickStyle.IsDefault( style ) and "" or NickStyle.Encode( style ) )
    end )

    hook.Add( "PlayerDisconnected", "CustomChat.NickStyle.Cleanup", function( ply )
        lastChange[ply] = nil
    end )

    return
end

------ Client side ------

--- CSS used by animated nicknames. Shared between the chat and the editor preview.
NickStyle.CSS = [[
@-webkit-keyframes wk_nk_blink { 0% { opacity: 1; } 49% { opacity: 1; } 50% { opacity: 0.05; } 100% { opacity: 0.05; } }
@-webkit-keyframes wk_nk_pulse { 0% { opacity: 1; } 50% { opacity: 0.25; } 100% { opacity: 1; } }
@-webkit-keyframes wk_nk_chase { 12% { color: #ffffff; text-shadow: 0px 0px 6px #ffffff; } 35% { text-shadow: none; } 100% { text-shadow: none; } }
@-webkit-keyframes wk_nk_hue { 0% { -webkit-filter: hue-rotate(0deg); } 100% { -webkit-filter: hue-rotate(360deg); } }
@-webkit-keyframes wk_nk_wave { 0% { -webkit-transform: translateY(0px); } 25% { -webkit-transform: translateY(-3px); } 50% { -webkit-transform: translateY(0px); } 100% { -webkit-transform: translateY(0px); } }
@-webkit-keyframes wk_nk_flicker { 0% { opacity: 1; } 10% { opacity: 0.1; } 20% { opacity: 1; } 100% { opacity: 1; } }

@keyframes ch_nk_blink { 0% { opacity: 1; } 49% { opacity: 1; } 50% { opacity: 0.05; } 100% { opacity: 0.05; } }
@keyframes ch_nk_pulse { 0% { opacity: 1; } 50% { opacity: 0.25; } 100% { opacity: 1; } }
@keyframes ch_nk_chase { 12% { color: #ffffff; text-shadow: 0px 0px 6px #ffffff; } 35% { text-shadow: none; } 100% { text-shadow: none; } }
@keyframes ch_nk_hue { 0% { filter: hue-rotate(0deg); } 100% { filter: hue-rotate(360deg); } }
@keyframes ch_nk_wave { 0% { transform: translateY(0px); } 25% { transform: translateY(-3px); } 50% { transform: translateY(0px); } 100% { transform: translateY(0px); } }
@keyframes ch_nk_flicker { 0% { opacity: 1; } 10% { opacity: 0.1; } 20% { opacity: 1; } 100% { opacity: 1; } }

.nk-letter { display: inline-block; }
]]

local function Lighten( r, g, b, amount )
    local h, s, l = ColorToHSL( Color( r, g, b ) )
    local c = HSLToColor( h, s, math.Clamp( l + amount, 0, 1 ) )

    return { c.r, c.g, c.b }
end

local function Mix( a, b, t )
    return {
        math.Round( a[1] + ( b[1] - a[1] ) * t ),
        math.Round( a[2] + ( b[2] - a[2] ) * t ),
        math.Round( a[3] + ( b[3] - a[3] ) * t )
    }
end

--- Returns the color of the letter at index `i` (1-based) out of `n` letters.
local function GetLetterColor( style, i, n )
    local c, v = style.c, style.v
    local t = n > 1 and ( i - 1 ) / ( n - 1 ) or 0

    if v == "alt_light" then
        return i % 2 == 1 and c or Lighten( c[1], c[2], c[3], 0.28 )

    elseif v == "alt_dark" then
        return i % 2 == 1 and c or Lighten( c[1], c[2], c[3], -0.25 )

    elseif v == "alt_two" then
        return i % 2 == 1 and c or style.c2

    elseif v == "gradient" then
        return Mix( c, style.c2, t )

    elseif v == "fade_light" then
        return Mix(
            Lighten( c[1], c[2], c[3], -0.25 ),
            Lighten( c[1], c[2], c[3], 0.3 ),
            t
        )

    elseif v == "rainbow" then
        local col = HSLToColor( ( ( i - 1 ) / math.max( n, 6 ) ) * 360, 1, 0.6 )
        return { col.r, col.g, col.b }
    end

    return c
end

local function RGB( c )
    return ( "rgb(%d,%d,%d)" ):format( c[1], c[2], c[3] )
end

--- Returns JS code that creates the styled nickname as a
--- child of `parentVar`, stored on the `elVar` variable.
function NickStyle.BuildJS( style, name, elVar, parentVar )
    local SafeString = string.JavascriptSafe
    local anim = style.a
    local duration = style.s

    local lines = {
        ( "var %s = document.createElement('span');" ):format( elVar ),
        ( "%s.appendChild(%s);" ):format( parentVar, elVar )
    }

    local fontData = NickStyle.FontsById[style.f]

    if fontData and fontData.css ~= "" then
        lines[#lines + 1] = ( "%s.style.fontFamily = \"%s\";" ):format( elVar, fontData.css )
    end

    -- Animations that affect the entire name at once
    if anim == "blink" or anim == "pulse" then
        local steps = anim == "blink" and "steps(1, end)" or "ease-in-out"

        lines[#lines + 1] = ( "%s.style.webkitAnimation = 'wk_nk_%s %.2fs %s infinite';" ):format( elVar, anim, duration, steps )
        lines[#lines + 1] = ( "%s.style.animation = 'ch_nk_%s %.2fs %s infinite';" ):format( elVar, anim, duration, steps )
    end

    local letters = {}

    for ch in string.gmatch( name, utf8.charpattern ) do
        letters[#letters + 1] = ch
    end

    local n = #letters
    local perLetterAnim = anim == "chase" or anim == "hue" or anim == "wave" or anim == "flicker"

    for i, ch in ipairs( letters ) do
        local color = GetLetterColor( style, i, n )
        local isSpace = ch:match( "^%s$" ) ~= nil

        lines[#lines + 1] = "var elLetter = document.createElement('span');"
        lines[#lines + 1] = ( "%s.appendChild(elLetter);" ):format( elVar )
        lines[#lines + 1] = ( "elLetter.textContent = '%s';" ):format( SafeString( ch ) )
        lines[#lines + 1] = ( "elLetter.style.color = '%s';" ):format( RGB( color ) )

        if perLetterAnim and not isSpace then
            local delay = ( i - 1 ) * duration / math.max( n, 6 )
            local timing = anim == "hue" and "linear" or "ease-in-out"

            lines[#lines + 1] = "elLetter.className = 'nk-letter';"
            lines[#lines + 1] = ( "elLetter.style.webkitAnimation = 'wk_nk_%s %.2fs %s %.2fs infinite';" ):format( anim, duration, timing, delay )
            lines[#lines + 1] = ( "elLetter.style.animation = 'ch_nk_%s %.2fs %s %.2fs infinite';" ):format( anim, duration, timing, delay )
        end
    end

    return table.concat( lines, "\n" )
end

------ Per-player style lookup ------

local cache = {}

--- Returns the style of a player, or nil if they use the default nickname.
function NickStyle.GetPlayerStyle( ply )
    if not IsValid( ply ) then return end

    local str = ply:GetNWString( NickStyle.NW_KEY, "" )
    if str == "" then return end

    local entry = cache[str]

    if entry == nil then
        entry = NickStyle.Decode( str ) or false
        cache[str] = entry
    end

    return entry or nil
end

------ Local settings ------

local FILE_NAME = "nick_style.json"

function NickStyle.LoadLocal()
    local data = CustomChat.FromJSON( CustomChat.LoadDataFile( FILE_NAME ) )

    return NickStyle.Sanitize( data )
end

function NickStyle.SaveLocal( style )
    CustomChat.EnsureDataDir()
    CustomChat.SaveDataFile( FILE_NAME, NickStyle.Encode( style ) )
end

--- Sends our style to the server so everyone else can see it.
function NickStyle.SendToServer( style )
    local str = ""

    if style and not NickStyle.IsDefault( style ) then
        str = NickStyle.Encode( style )
    end

    net.Start( "customchat.set_nickstyle" )
    net.WriteString( str )
    net.SendToServer()
end

hook.Add( "InitPostEntity", "CustomChat.NickStyle.Sync", function()
    timer.Simple( 3, function()
        if file.Exists( CustomChat.DATA_DIR .. FILE_NAME, "DATA" ) then
            NickStyle.SendToServer( NickStyle.LoadLocal() )
        end
    end )
end )

------ Editor ------

--- Builds the nickname editor inside `parent` (a panel docked by the caller).
--- `onDone` is called after saving or removing the style (optional).
function NickStyle.BuildEditor( parent, onDone )
    local L = CustomChat.GetLanguageText
    local style = NickStyle.LoadLocal()
    local frame = parent

    local function Done()
        if onDone then onDone() end
    end

    -- Live preview
    local preview = vgui.Create( "DHTML", frame )
    preview:Dock( TOP )
    preview:SetTall( 56 )
    preview:DockMargin( 0, 0, 0, 6 )

    local previewName = LocalPlayer():Nick()

    local function UpdatePreview()
        local js = NickStyle.BuildJS( style, previewName, "elName", "container" )

        preview:SetHTML( ( [[<!DOCTYPE html><html><head><meta charset="utf-8"><style>
            html, body { margin: 0; background: #1e1f22; overflow: hidden; }
            #c { font-family: Arial, sans-serif; font-size: 28px; font-weight: bold; padding: 8px 12px; }
            %s
        </style></head><body><div id="c"></div><script>
            var container = document.getElementById('c');
            %s
        </script></body></html>]] ):format( NickStyle.CSS, js ) )
    end

    local scroll = vgui.Create( "DScrollPanel", frame )
    scroll:Dock( FILL )

    local function AddLabel( text )
        local label = vgui.Create( "DLabel", scroll )
        label:SetText( text )
        label:Dock( TOP )
        label:DockMargin( 4, 6, 4, 2 )
        return label
    end

    local function AddCombo( labelText, list, current, onSelect )
        AddLabel( labelText )

        local combo = vgui.Create( "DComboBox", scroll )
        combo:Dock( TOP )
        combo:DockMargin( 4, 0, 4, 0 )

        for _, item in ipairs( list ) do
            combo:AddChoice( item.name, item.id, item.id == current )
        end

        combo.OnSelect = function( _, _, _, id )
            onSelect( id )
        end

        return combo
    end

    local function AddColor( labelText, key )
        local label = AddLabel( labelText )

        local mixer = vgui.Create( "DColorMixer", scroll )
        mixer:Dock( TOP )
        mixer:DockMargin( 4, 0, 4, 0 )
        mixer:SetTall( 110 )
        mixer:SetPalette( true )
        mixer:SetAlphaBar( false )
        mixer:SetWangs( true )
        mixer:SetColor( Color( style[key][1], style[key][2], style[key][3] ) )

        mixer.ValueChanged = function( _, c )
            style[key] = { c.r, c.g, c.b }
            UpdatePreview()
        end

        return mixer, label
    end

    AddColor( L "nickstyle.color", "c" )

    local mixer2, label2 = AddColor( L "nickstyle.color2", "c2" )

    local function UpdateSecondColorVisibility()
        local visible = NickStyle.UsesSecondColor[style.v] == true

        mixer2:SetVisible( visible )
        mixer2:SetTall( visible and 110 or 0 )

        if IsValid( label2 ) then
            label2:SetVisible( visible )
            label2:SetTall( visible and 20 or 0 )
        end

        scroll:InvalidateLayout( true )
    end

    AddCombo( L "nickstyle.variation", NickStyle.Variations, style.v, function( id )
        style.v = id
        UpdateSecondColorVisibility()
        UpdatePreview()
    end )

    AddCombo( L "nickstyle.animation", NickStyle.Animations, style.a, function( id )
        style.a = id
        UpdatePreview()
    end )

    AddCombo( L "nickstyle.font", NickStyle.Fonts, style.f, function( id )
        style.f = id
        UpdatePreview()
    end )

    AddLabel( L "nickstyle.duration" )

    local slider = vgui.Create( "DNumSlider", scroll )
    slider:Dock( TOP )
    slider:DockMargin( 4, 0, 4, 0 )
    slider:SetMin( 0.5 )
    slider:SetMax( 6 )
    slider:SetDecimals( 1 )
    slider:SetValue( style.s )
    slider:SetText( "" )

    slider.OnValueChanged = function( _, value )
        style.s = math.Round( math.Clamp( value, 0.5, 6 ), 1 )
        UpdatePreview()
    end

    -- Buttons
    local buttons = vgui.Create( "DPanel", frame )
    buttons:Dock( BOTTOM )
    buttons:SetTall( 30 )
    buttons:DockMargin( 0, 6, 0, 0 )
    buttons:SetPaintBackground( false )

    local btnReset = vgui.Create( "DButton", buttons )
    btnReset:Dock( LEFT )
    btnReset:SetWide( 150 )
    btnReset:SetText( L "nickstyle.reset" )

    btnReset.DoClick = function()
        NickStyle.SaveLocal( NickStyle.GetDefault() )
        NickStyle.SendToServer( nil )
        Done()
    end

    local btnSave = vgui.Create( "DButton", buttons )
    btnSave:Dock( RIGHT )
    btnSave:SetWide( 150 )
    btnSave:SetText( L "nickstyle.save" )

    btnSave.DoClick = function()
        local clean = NickStyle.Sanitize( style )

        NickStyle.SaveLocal( clean )
        NickStyle.SendToServer( clean )
        Done()
    end

    UpdateSecondColorVisibility()
    UpdatePreview()
end

function NickStyle.OpenEditor()
    if IsValid( NickStyle.editor ) then
        NickStyle.editor:MakePopup()
        return
    end

    local frame = vgui.Create( "DFrame" )
    frame:SetSize( 620, 500 )
    frame:SetTitle( CustomChat.GetLanguageText( "nickstyle.title" ) )
    frame:SetDeleteOnClose( true )
    frame:Center()
    frame:MakePopup()

    NickStyle.editor = frame

    NickStyle.BuildEditor( frame, function()
        if IsValid( frame ) then frame:Close() end
    end )
end

concommand.Add( "custom_chat_nickname", function()
    if CustomChat.CanSetNickStyle( LocalPlayer() ) then
        NickStyle.OpenEditor()
    end
end )
