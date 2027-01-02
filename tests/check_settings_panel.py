"""Run SettingsPanel's layout and focus code with lightweight GUI stand-ins."""
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil
import subprocess

ui = Path(__file__).resolve().parents[1] / "src/client/UI"
panel = (ui / "SettingsPanel.luau").read_text()
code = """
local Settings = require("./Settings")
local function signal()
    return {Connect=function(self, f) self.fire=f end}
end
local function noop() end
local Theme=setmetatable({color=function(c) return c end},{__index=function() return noop end})
local function point(x,y) return {X=x,Y=y} end
local Vector2={new=point,zero=point(0,0)}
local UDim2={new=function(a,b,c,d) return {X={Scale=a,Offset=b},Y={Scale=c,Offset=d}} end}
UDim2.fromOffset=function(x,y) return UDim2.new(0,x,0,y) end
UDim2.fromScale=function(x,y) return UDim2.new(x,0,y,0) end
local Enum={TextXAlignment={},Font={},SelectionBehavior={},TextTruncate={}}
local task={defer=function(fn) fn() end}
local focus,resize=signal(),signal()
local GuiService={GetPropertyChangedSignal=function() return focus end}
local UserInputService={InputBegan=signal(),KeyboardEnabled=true,GetLastInputType=function() return {Name="Touch"} end}
local objects={}
local Instance={new=function(class)
    local obj={Activated=signal(),CanvasPosition=Vector2.zero,Visible=true,
        IsDescendantOf=function(self,body) return self.Parent.Parent==body end}
    table.insert(objects,obj)
    return obj
end}
""" + panel[panel.index("export type Panel"):panel.index("return table.freeze({ new")] + """
local gui={AbsoluteSize=point(320,568),GetPropertyChangedSignal=function() return resize end}
local settings=new(gui,noop)
local named,buttons={},{}
for _,obj in objects do
    named[obj.Name]=obj
    if obj.Name=="Change" then table.insert(buttons,obj) end
end
local function rect(obj,w,h)
    local function dim(d,n) return d.Scale*n+d.Offset end
    local a=obj.AnchorPoint or Vector2.zero
    local x,y=dim(obj.Size.X,w),dim(obj.Size.Y,h)
    return {x=dim(obj.Position.X,w)-a.X*x,y=dim(obj.Position.Y,h)-a.Y*y,w=x,h=y}
end
local function apart(a,b)
    return a.x+a.w<=b.x or b.x+b.w<=a.x or a.y+a.h<=b.y or b.y+b.h<=a.y
end
local function check(w,h)
    named.Settings.Visible=true
    gui.AbsoluteSize=point(w,h)
    GuiService.SelectedObject=nil
    resize.fire()
    local panel=rect(named.Settings,w,h)
    assert(panel.x>=0 and panel.y>=0 and panel.x+panel.w<=w and panel.y+panel.h<=h)
    local boxes={}
    for _,name in {"Title","Note","Close","Body"} do
        local r=rect(named[name],panel.w,panel.h)
        assert(r.x>=0 and r.y>=0 and r.x+r.w<=panel.w and r.y+r.h<=panel.h)
        for other,box in boxes do assert(apart(r,box),name.."/"..other) end
        boxes[name]=r
    end
    if panel.w<460 then assert(boxes.Note.h>=36) end
    assert(boxes.Close.w>=44 and boxes.Close.h>=44)
    local list=named.Body
    list.AbsoluteWindowSize=point(boxes.Body.w,boxes.Body.h)
    local rows={}
    for _,button in buttons do
        if button.Parent.Visible==false then continue end
        local row=rect(button.Parent,boxes.Body.w,boxes.Body.h)
        for _,prior in rows do assert(apart(prior,row)) end
        table.insert(rows,row)
        local target=rect(button,row.w,row.h)
        assert(target.w>=44 and target.h>=44 and target.x>=0 and target.x+target.w<=row.w)
        assert(row.x>=0 and row.x+row.w<=boxes.Body.w-list.ScrollBarThickness)
        assert(row.y>=0 and row.y+row.h<=list.CanvasSize.Y.Offset)
        GuiService.SelectedObject=button
        focus.fire()
        local y=list.CanvasPosition.Y
        assert(y<=row.y and y+boxes.Body.h>=row.y+row.h)
        assert(y<=math.max(0,list.CanvasSize.Y.Offset-boxes.Body.h))
    end
    -- Without a keyboard there are no keys to change.
    local hasKeys=UserInputService.KeyboardEnabled
    assert(#rows==(if hasKeys then #Settings.ORDER+9 else 8),#rows)
    assert(string.find(named.Note.Text,"key",1,true)==nil or hasKeys,named.Note.Text)
    return panel
end
for _,size in {"Small","Normal","Large"} do
    Settings.setHud("size",size)
    for _,s in {{320,568},{375,667},{390,844},{430,932},{768,1024},{820,1180},{1280,720},{1366,768},{1437,810}} do
        check(s[1],s[2])
        if s[1]<s[2] then check(s[2],s[1]) check(s[2],s[1]-44) end
    end
end
UserInputService.KeyboardEnabled=false
for _,s in {{320,568},{390,844},{844,390},{667,375},{820,1180}} do
    assert(check(s[1],s[2]).w<=460)
end
-- One can be plugged in later.
UserInputService.KeyboardEnabled=true
settings.open()
assert(named.Basic.Visible and string.find(named.Note.Text,"key",1,true))
print("Settings layout and scroll checks passed, 69 cases")
"""
with TemporaryDirectory() as tmp:
    shutil.copy(ui / "Settings.luau", tmp)
    (Path(tmp) / "test.luau").write_text(code)
    subprocess.run(["luau", "test.luau"], cwd=tmp, check=True)
