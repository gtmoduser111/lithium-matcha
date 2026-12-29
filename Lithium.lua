-- Lithium / visual preview for Matcha. No server calls, asset downloads or game edits.
-- Click the key name to rebind. Escape cancels. Settings > unload removes the overlay.
assert(Drawing and Drawing.new and Vector2 and Color3,"Lithium needs Drawing, Vector2 and Color3")
assert(iskeypressed and ismouse1pressed and wait,"Lithium needs keyboard, mouse and wait support")
local mouse = game:GetService("Players").LocalPlayer:GetMouse()
local vec, rgb = Vector2.new, Color3.fromRGB
local groups = {
        rifles = "Assault Rifle|Burst Rifle|Energy Rifle|Paintball Gun|Uzi|Wildcat",
        marksman = "Bow|Crossbow|Sniper",
        shotguns = "Shotgun|Shorty",
        pistols = "Energy Pistols|Exogun|Flare Gun|Handgun|Revolver|Slingshot|Spray",
        heavy = "Distortion|Flamethrower|Freeze Ray|Grenade Launcher|Minigun|Permafrost|RPG",
        melee = "Battle Axe|Chainsaw|Daggers|Fists|Gunblade|Katana|Knife|Maul|Riot Shield|Scythe|Spear|Trowel",
        utility = "Flashbang|Grappler|Grenade|Holodome|Jump Pad|Medkit|Molotov|Satchel|Smoke Grenade|Subspace Tripmine|War Horn|Warper|Warpstone",
}
local names,kind={},{}
for k,line in pairs(groups) do
    for name in line:gmatch("[^|]+") do
        names[#names+1]=name
        kind[name]=k
    end
end
table.sort(names)
local tabs={"skins","wraps","charms","kill effects","settings"}
local categories={"all","rifles","marksman","shotguns","pistols","heavy","melee","utility"}
local catalog={
    {"Amethyst","Solstice","Lagoon","Graphite","Porcelain","Rose quartz"},
    {"Aurora","Ember","Orchid","Glacier","Lime"},
    {"Crystal","Sun","Drop","Moon","Clover"},
    {"Violet sparks","Firework","Ripple","Frost","Bloom"}
}
local colors={rgb(177,144,250),rgb(255,139,85),rgb(83,210,197),rgb(118,128,154),rgb(226,224,210),rgb(250,154,190)}
local bg,dark,edge,sel=rgb(23,23,25),rgb(16,16,18),rgb(59,59,61),rgb(57,52,78)
local fg,muted,gold=rgb(229,226,235),rgb(155,151,165),rgb(255,214,117)
local accents={rgb(174,160,242),colors[3],colors[2],colors[6],colors[5]}
local function defaults()
    return {key=161,accent=1,enabled=true,preview=true,anim=true,auto=false,
        speed=1,scale=1,opacity=1,stars={},items={},layers={true,true,true,true}}
end
local function copy(v)
    if type(v)~="table" then return v end
    local t={}
    for k,x in pairs(v) do t[k]=copy(x) end
    return t
end
local cfg,saved=defaults(),nil
local tab,cat,page,weapon=1,"all",1,names[1]
local visible,running,dirty,favs=true,true,true,false
local focus,query,status=nil,"","ready  /  visual preview"
local main={x=28,y=76,w=662,h=440}
local side={x=704,y=76,w=202,h=228}
local panel={x=28,y=30,w=243,h=32}
local angle,zoom,clock,burst=0,1,0,-5
local active,drag,px,py,buttons,pressed=nil,nil,0,0,{},{}
local keyNames={[161]="RightShift",[160]="LeftShift",[162]="LeftCtrl",[163]="RightCtrl",
    [45]="Insert",[36]="Home",[35]="End",[46]="Delete",[9]="Tab",[32]="Space"}
for i=65,90 do keyNames[i]=string.char(i) end
for i=48,57 do keyNames[i]=string.char(i) end
for i=112,123 do keyNames[i]="F"..(i-111) end
local function changed(msg)
    if cfg.auto then saved=copy(cfg) end
    status=msg or "updated"
    dirty=true
end
local function toggle()
    visible=not visible
    focus=nil
    drag=nil
    dirty=true
end
local function bind()
    if focus=="key" then focus=nil else focus="key" end
    dirty=true
end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end

-- Reuse primitives and update only properties that changed.
local pools={Square={},Text={},Line={}}
local counts={}
local function put(o,k,v)
    if o[k]~=v then o.obj[k]=v o[k]=v end
end
local function point(o,k,x,y)
    x,y=math.floor(x+.5),math.floor(y+.5)
    if o[k.."X"]~=x or o[k.."Y"]~=y then
        o.obj[k]=vec(x,y)
        o[k.."X"],o[k.."Y"]=x,y
    end
end
local base,scale,accent
local function primitive(t,color,z)
    counts[t]=counts[t]+1
    local idx=counts[t]
    local o=pools[t][idx]
    if not o then
        o={obj=Drawing.new(t)}
        pools[t][idx]=o
        if t=="Square" then o.obj.Filled=true end
        if t=="Text" then
            pcall(function() o.obj.Font=Drawing.Fonts.Monospace end)
        end
    end
    put(o,"Color",color)
    put(o,"Transparency",t=="Square" and cfg.opacity or 1)
    put(o,"ZIndex",base+z)
    put(o,"Visible",true)
    return o
end
local function start(win,z)
    active,base,scale=win,z,win==panel and 1 or cfg.scale
end
local function rect(x,y,w,h,c,z)
    local o=primitive("Square",c,z or 2)
    point(o,"Position",active.x+x*scale,active.y+y*scale)
    point(o,"Size",math.max(1,w*scale),math.max(1,h*scale))
end
local function text(x,y,s,c)
    local o=primitive("Text",c or fg,12)
    put(o,"Text",tostring(s))
    if o.size~=scale then
        local n=math.floor(14*scale+.5)
        if not pcall(function() o.obj.FontSize=n end) then o.obj.Size=n end
        o.size=scale
    end
    point(o,"Position",active.x+x*scale,active.y+y*scale)
end
local function line(x,y,a,b,c,width,z)
    local o=primitive("Line",c,z or 6)
    point(o,"From",active.x+x*scale,active.y+y*scale)
    point(o,"To",active.x+a*scale,active.y+b*scale)
    put(o,"Thickness",math.max(1,width*scale))
end
local function hit(x,y,w,h,fn)
    buttons[#buttons+1]={active.x+x*scale,active.y+y*scale,w*scale,h*scale,fn}
end
local function button(x,y,w,h,s,fn,on)
    rect(x,y,w,h,on and accent or edge,4)
    rect(x+1,y+1,w-2,h-2,dark,5)
    text(x+math.max(4,(w-#s*7.6)*.5),y+(h-16)*.5,s,on and accent or fg)
    hit(x,y,w,h,fn)
end
local function window(win,z,title)
    start(win,z)
    rect(-2,-2,win.w+4,win.h+4,rgb(49,44,67),0)
    rect(-1,-1,win.w+2,win.h+2,edge,1)
    rect(0,0,win.w,win.h,bg,2)
    hit(0,0,win.w,win.h,function() end)
    hit(0,0,win.w,30,function() drag={win,px-win.x,py-win.y} end)
    if title then
        text(12,7,title)
        rect(0,30,win.w,1,edge,3)
    end
end
local function selection(name)
    return cfg.items[name] or {}
end
local function set(name,t,value)
    local row=selection(name)
    row[t]=value
    cfg.items[name]=next(row) and row or nil
end
local function option(t)
    if cfg.enabled and cfg.layers[t] then return selection(weapon)[t] end
end
local function showPreview()
    window(side,30,"preview")
    button(144,5,22,20,"-",function() zoom=clamp(zoom-.1,.6,1.15) end)
    button(172,5,22,20,"+",function() zoom=clamp(zoom+.1,.6,1.15) end)
    rect(6,36,190,185,dark,3)
    hit(6,36,190,185,function() drag={"turn",px,angle} end)
    local skin,wrap,charm,fx=option(1),option(2),option(3),option(4)
    local color=colors[skin] or rgb(144,151,172)
    local tint=colors[wrap] or color
    local a=angle-.28
    local cs,sn=math.cos(a)*zoom,math.sin(a)*zoom
    local function xy(x,y) return 101+x*cs-y*sn,121+x*sn+y*cs end
    local function bar(x,y,u,v,w,c,z)
        local ax,ay=xy(x,y)
        local bx,by=xy(u,v)
        line(ax,ay,bx,by,c,w*zoom,z)
    end
    local steel=rgb(67,71,89)
    local k=kind[weapon]
    if k=="melee" then
        bar(-65,0,54,0,9,steel)
        bar(-60,0,-25,0,10,tint,7)
        if weapon=="Battle Axe" or weapon=="Maul" then
            bar(35,-27,35,27,25,color,7)
            for _,d in ipairs({-1,1}) do
                bar(23,19*d,51,32*d,13,tint,8)
                bar(20,24*d,51,37*d,3,fg,9)
            end
        else
            bar(-18,-16,-18,16,6,tint,7)
            bar(-13,0,57,0,14,color,7)
            bar(-11,-5,60,-5,2,fg,8)
            bar(54,5,69,-6,3,tint,8)
        end
    elseif k=="utility" then
        bar(-21,0,21,0,43,steel)
        bar(-15,-25,15,-25,11,tint,7)
        bar(-19,0,19,0,29,color,7)
        bar(-12,0,12,0,6,tint,8)
        bar(0,-12,0,12,6,tint,8)
    else
        local short=k=="pistols"
        local endX=short and 36 or 68
        bar(-20,3,-28,34,13,steel)
        if not short then
            bar(-62,6,-27,0,17,steel)
            bar(-62,-4,-62,18,5,color,7)
            bar(6,0,14,30,16,tint,7)
        end
        bar(14,-4,endX,-4,k=="heavy" and 16 or 7,steel,7)
        bar(-32,0,short and 27 or 39,0,21,color,8)
        bar(-30,-8,25,-8,4,tint,9)
        for i=0,4 do bar(4+i*5,-4,2+i*5,5,2,steel,9) end
        if k=="marksman" then bar(-23,-18,15,-18,9,tint,9) end
    end
    if wrap then
        for i=0,3 do
            local x=-16+i*6
            bar(x,-5,x+4,5,3,tint,10)
        end
    end
    if charm then
        local x,y=xy(-12,6)
        local dx=cfg.anim and math.sin(clock*4)*5 or 0
        line(x,y,x+dx,y+21,fg,1,10)
        line(x+dx-5,y+23,x+dx+5,y+23,colors[charm],10,11)
    end
    if fx and clock-burst<1 then
        for i=1,18 do
            local t=i*math.pi/9
            local r=(clock-burst)*67
            line(101+math.sin(t)*r,121+math.cos(t)*r,101+math.sin(t)*(r+8),121+math.cos(t)*(r+8),colors[fx],2,11)
        end
    end
    text(12,200,weapon,muted)
end

local function settings()
    text(16,102,"toggle key",muted)
    button(149,97,153,26,focus=="key" and "press key..." or keyNames[cfg.key],bind,true)
    for i,entry in ipairs({{"scale","ui scale",.1,.7,1.3},{"opacity","opacity",.1,.5,1},{"speed","rotation",.25,0,3}}) do
        local k,y=entry[1],104+i*41
        local function adjust(sign)
            cfg[k]=clamp(cfg[k]+entry[3]*sign,entry[4],entry[5])
            changed()
        end
        text(16,y,entry[2],muted)
        button(149,y-5,30,25,"-",function() adjust(-1) end)
        text(200,y,math.floor(cfg[k]*100+.5).."%",accent)
        button(272,y-5,30,25,"+",function() adjust(1) end)
    end
    text(16,270,"accent",muted)
    for i,c in ipairs(accents) do
        local x=149+(i-1)*32
        rect(x,268,24,18,c,5)
        hit(x,268,24,18,function() cfg.accent=i changed() end)
    end
    for i,entry in ipairs({{"preview","show preview"},{"anim","animate preview"},{"auto","auto-save in memory"}}) do
        local k=entry[1]
        button(347,97+(i-1)*41,286,26,(cfg[k] and "[x] " or "[ ] ")..entry[2],function()
            cfg[k]=not cfg[k] changed()
        end,cfg[k])
    end
    text(347,226,"saves last until unload",muted)
    text(347,250,"preview changes only",muted)
    button(16,317,145,27,"save",function() saved=copy(cfg) status="saved in memory" end)
    button(177,317,145,27,"load",function()
        if saved then cfg=copy(saved) status="loaded" else status="no save yet" end
    end)
    button(338,317,145,27,"reset",function()
        cfg=defaults() angle=0 zoom=1 query="" favs=false changed("reset")
    end)
    button(499,317,145,27,"unload",function() running=false end)
end
local function matches(s)
    return query=="" or string.find(string.lower(s),query,1,true)~=nil
end
local function browser()
    for i,k in ipairs(categories) do
        local x=13+(i-1)*80
        text(x+4,82,k,cat==k and accent or muted)
        if cat==k then rect(x,103,74,1,accent,4) end
        hit(x,78,78,28,function() cat=k page=1 end)
    end
    local list={}
    local any=false
    for _,s in ipairs(catalog[tab]) do if matches(s) then any=true end end
    for _,name in ipairs(names) do
        if (cat=="all" or cat==kind[name]) and (matches(name) or any) then list[#list+1]=name end
    end
    local pages=math.max(1,math.ceil(#list/12))
    page=clamp(page,1,pages)
    local first=(page-1)*12+1
    local found=false
    for i=first,first+11 do if list[i]==weapon then found=true end end
    if not found and list[first] then weapon=list[first] end
    rect(13,114,282,244,edge,3)
    rect(14,115,280,242,dark,4)
    rect(306,114,343,213,edge,3)
    rect(307,115,341,211,dark,4)
    for i=first,math.min(first+11,#list) do
        local name,y=list[i],116+(i-first)*18
        if weapon==name then rect(15,y,278,18,sel,5) end
        text(23,y+1,name)
        if cfg.enabled and next(selection(name)) then text(266,y+1,"on",accent) end
        hit(15,y,278,18,function() weapon=name angle=0 status="preview  /  "..name end)
    end
    button(91,334,25,21,"<",function() page=(page-2)%pages+1 end)
    text(140,336,page.."/"..pages,muted)
    button(187,334,25,21,">",function() page=page%pages+1 end)
    if #list==0 then text(25,125,"no matches",muted) return end
    local row=selection(weapon)
    local choices={}
    local y=117
    for i=0,#catalog[tab] do
        local s=catalog[tab][i] or "(default)"
        local id=tab.."/"..i
        if i==0 or ((matches(weapon) or matches(s)) and (not favs or cfg.stars[id])) then
            local on=(row[tab] or 0)==i
            if on then rect(308,y,339,25,sel,5) end
            text(319,y+4,s,on and accent or fg)
            hit(308,y,302,25,function()
                if i==0 then set(weapon,tab,nil) else set(weapon,tab,i) end
                if tab==4 then burst=clock end
                changed("preview  /  "..s)
            end)
            if i>0 then
                choices[#choices+1]=i
                rect(582,y+7,12,12,colors[i],6)
                text(619,y+4,"*",cfg.stars[id] and gold or muted)
                hit(610,y,37,25,function()
                    cfg.stars[id]=not cfg.stars[id] or nil
                    changed("favorites updated")
                end)
            end
            y=y+26
        end
    end
    button(307,333,44,24,cfg.layers[tab] and "[x]" or "[ ]",function()
        cfg.layers[tab]=not cfg.layers[tab] changed()
    end,cfg.layers[tab])
    button(358,333,90,24,"apply all",function()
        local v=row[tab]
        for _,name in ipairs(names) do set(name,tab,v) end
        changed("updated all previews")
    end)
    button(455,333,86,24,"random",function()
        if #choices==0 then status="no matching items" return end
        set(weapon,tab,choices[math.random(#choices)])
        if tab==4 then burst=clock end
        changed("random selection")
    end)
    if tab==4 then
        button(548,333,100,24,"preview",function()
            if option(4) then cfg.preview=true burst=clock else status="select and enable an effect" end
        end)
    end
end
local function paint()
    buttons={}
    for k in pairs(pools) do counts[k]=0 end
    accent=accents[cfg.accent]
    if visible then
        window(main,1,"lithium skin changer")
        text(525,7,"visual preview",muted)
        for i,k in ipairs(tabs) do
            button(13+(i-1)*129,41,119,26,k,function()
                tab=i query="" page=1
            end,tab==i)
        end
        if tab==5 then settings() else browser() end
        button(13,369,109,26,cfg.enabled and "[x] enabled" or "[ ] enabled",function()
            cfg.enabled=not cfg.enabled changed(cfg.enabled and "enabled" or "disabled")
        end,cfg.enabled)
        local s=query
        if focus=="search" then s=s.."_" elseif s=="" then s="search ( / )" end
        button(130,369,182,26,s,function()
            if tab==5 then tab=1 end
            focus="search"
        end,focus=="search")
        button(320,369,65,26,"favs",function() favs=not favs if tab==5 then tab=1 end end,favs)
        button(443,369,96,26,"restore",function() cfg.items[weapon]=nil changed("restored") end)
        button(547,369,101,26,"clear all",function() cfg.items={} changed("cleared") end)
        rect(13,405,635,1,edge,4)
        rect(15,420,6,6,accent,4)
        text(30,414,status,muted)
        if cfg.preview then showPreview() end
    end
    window(panel,60)
    text(6,7,"::",muted)
    button(26,5,92,22,visible and "hide menu" or "show menu",toggle)
    button(124,5,113,22,focus=="key" and "press key..." or keyNames[cfg.key],bind,true)
    for k,pool in pairs(pools) do
        for i=counts[k]+1,#pool do put(pool[i],"Visible",false) end
    end
    dirty=false
end

local function edgeDown(k)
    local down=iskeypressed(k)
    local result=down and not pressed[k]
    pressed[k]=down
    return result
end
local function keyboard()
    if focus=="key" then
        if edgeDown(27) then focus=nil dirty=true return end
        for k in pairs(keyNames) do
            if edgeDown(k) then cfg.key=k focus=nil changed("menu key  /  "..keyNames[k]) return end
        end
    elseif focus=="search" then
        if edgeDown(27) then query="" focus=nil
        elseif edgeDown(13) then focus=nil
        elseif edgeDown(8) then query=query:sub(1,-2)
        else
            for i=32,90 do
                if (i==32 or (i>=48 and i<=57) or i>=65) and edgeDown(i) and #query<20 then
                    query=query..string.char(i):lower()
                end
            end
        end
        page=1 dirty=true
    else
        if edgeDown(cfg.key) then toggle() end
        if visible and edgeDown(191) then
            focus="search" if tab==5 then tab=1 end dirty=true
        end
    end
end
local wasDown=false
local function pointer()
    px,py=mouse.X,mouse.Y
    local down=ismouse1pressed()
    if down and not wasDown then
        focus=nil
        for i=#buttons,1,-1 do
            local b=buttons[i]
            if px>=b[1] and py>=b[2] and px<b[1]+b[3] and py<b[2]+b[4] then
                b[5]() break
            end
        end
        dirty=true
    elseif down and drag then
        if drag[1]=="turn" then angle=drag[3]+(px-drag[2])*.018
        else
            drag[1].x=math.max(0,px-drag[2])
            drag[1].y=math.max(0,py-drag[3])
        end
        dirty=true
    elseif not down then drag=nil end
    wasDown=down
end
local function update()
    keyboard()
    pointer()
    clock=clock+1/30
    if visible and cfg.preview then
        if cfg.anim and not drag and cfg.speed>0 then angle=angle+.009*cfg.speed dirty=true end
        if clock-burst<1.1 then dirty=true end
    end
    if dirty then paint() end
end
local function clean()
    for _,pool in pairs(pools) do
        for _,o in ipairs(pool) do pcall(function() o.obj:Remove() end) end
    end
end
while running do
    local ok,err=pcall(update)
    if not ok then clean() error("Lithium visual menu: "..tostring(err)) end
    wait(1/30)
end
clean()
