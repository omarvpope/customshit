local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Environment = _G

if type(getgenv) == "function" then
    local ok, environment = pcall(getgenv)
    if ok and type(environment) == "table" then
        Environment = environment
    end
end

local RegistryKey = "__CustomUiLibrary_v1"

local Config = {
    NameMinLength = 5,
    NameMaxLength = 14,
    Letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ",
    Digits = "0123456789",
    Symbols = "!#$%&()*+,-;<=>?@[]^_{|}~",
    WindowSize = UDim2.fromOffset(620, 440),
    ToggleKey = Enum.KeyCode.Insert,
    PlayerGuiTimeout = 5,
    Background = Color3.fromRGB(20, 20, 24),
    Surface = Color3.fromRGB(27, 27, 32),
    Control = Color3.fromRGB(34, 34, 40),
    Border = Color3.fromRGB(49, 49, 58),
    Text = Color3.fromRGB(229, 229, 235),
    Muted = Color3.fromRGB(151, 151, 164),
    Accent = Color3.fromRGB(156, 180, 112),
}

local Generator = Random.new()
local UsedNames = {}
local Alphabet = Config.Letters .. Config.Digits .. Config.Symbols

local Library = { Version = "0.1.0" }
local Window = {}
local Tab = {}
local Section = {}
local Control = {}

Window.__index = Window
Tab.__index = Tab
Section.__index = Section
Control.__index = Control

local function randomCharacter(characters)
    local index = Generator:NextInteger(1, #characters)
    return string.sub(characters, index, index)
end

local function randomName()
    local name
    repeat
        local length = Generator:NextInteger(Config.NameMinLength, Config.NameMaxLength)
        local characters = {
            randomCharacter(Config.Letters),
            randomCharacter(Config.Digits),
            randomCharacter(Config.Symbols),
        }
        for index = 4, length do
            characters[index] = randomCharacter(Alphabet)
        end
        for index = length, 2, -1 do
            local other = Generator:NextInteger(1, index)
            characters[index], characters[other] = characters[other], characters[index]
        end
        name = table.concat(characters)
    until not UsedNames[name]
    UsedNames[name] = true
    return name
end

local function create(className, properties, parent)
    local instance = Instance.new(className)
    local ok, message = pcall(function()
        for property, value in pairs(properties or {}) do
            if property ~= "Name" and property ~= "Parent" then
                instance[property] = value
            end
        end
        instance.Name = randomName()
        instance.Parent = parent
    end)
    if not ok then
        instance:Destroy()
        error(message, 2)
    end
    return instance
end

local function own(parent, object)
    object._destroyed = false
    object._children = {}
    object._connections = {}
    object._owner = parent
    if parent then
        parent._children[object] = true
    end
    return object
end

local function requireAlive(object)
    assert(not object._destroyed, "custom: object has been destroyed")
end

local function connect(owner, signal, callback)
    local connection = signal:Connect(function(...)
        if not owner._destroyed then
            callback(...)
        end
    end)
    table.insert(owner._connections, connection)
    return connection
end

local function dispose(object)
    if object._destroyed then
        return
    end
    object._destroyed = true
    for _, connection in ipairs(object._connections) do
        connection:Disconnect()
    end
    object._connections = {}
    while next(object._children) do
        local child = next(object._children)
        child:Destroy()
    end
    if object._owner then
        object._owner._children[object] = nil
        object._owner = nil
    end
    if object.Instance then
        object.Instance:Destroy()
    end
    object._callback = nil
end

local function invoke(callback, ...)
    if callback then
        local ok, message = pcall(callback, ...)
        if not ok then
            warn("custom: " .. tostring(message))
        end
    end
end

local function mount(gui)
    local function tryParent(parent)
        if typeof(parent) ~= "Instance" then
            return false
        end
        return pcall(function()
            gui.Parent = parent
        end)
    end

    if type(gethui) == "function" then
        local ok, parent = pcall(gethui)
        if ok and tryParent(parent) then
            return "gethui"
        end
    end

    local ok, parent = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and tryParent(parent) then
        return "CoreGui"
    end

    local player = Players.LocalPlayer
    if player then
        local playerGui = player:FindFirstChildOfClass("PlayerGui")
            or player:WaitForChild("PlayerGui", Config.PlayerGuiTimeout)
        if tryParent(playerGui) then
            return "PlayerGui"
        end
    end

    error("custom: no available GUI parent on this client", 2)
end

local function corner(parent, radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, parent)
end

local function stroke(parent)
    return create("UIStroke", { Color = Config.Border, Thickness = 1 }, parent)
end

local function padding(parent, size)
    return create("UIPadding", {
        PaddingTop = UDim.new(0, size),
        PaddingBottom = UDim.new(0, size),
        PaddingLeft = UDim.new(0, size),
        PaddingRight = UDim.new(0, size),
    }, parent)
end

local function list(parent, gap)
    return create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, gap),
    }, parent)
end

local function text(parent, value, properties)
    local settings = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = Enum.Font.Code,
        Text = tostring(value),
        TextColor3 = Config.Text,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, 0, 0, 20),
    }
    for property, setting in pairs(properties or {}) do
        settings[property] = setting
    end
    return create("TextLabel", settings, parent)
end

local function button(parent, value, properties)
    local settings = {
        AutoButtonColor = false,
        BackgroundColor3 = Config.Control,
        BorderSizePixel = 0,
        Font = Enum.Font.Code,
        Text = value,
        TextColor3 = Config.Text,
        TextSize = 14,
        Size = UDim2.new(1, 0, 0, 30),
    }
    for property, setting in pairs(properties or {}) do
        settings[property] = setting
    end
    return create("TextButton", settings, parent)
end

local function optionsFor(options)
    if type(options) == "string" then
        return { Text = options }
    end
    assert(options == nil or type(options) == "table", "custom: expected an options table")
    return options or {}
end

local function newControl(section, kind, instance, label, options)
    local control = setmetatable(own(section, {
        Instance = instance,
        _label = label,
        _kind = kind,
        _callback = options.Callback,
        _disabled = false,
    }), Control)
    section._order = section._order + 1
    instance.LayoutOrder = section._order
    return control
end

function Control:SetText(value)
    requireAlive(self)
    self._label.Text = tostring(value)
    return self
end

function Control:SetVisible(visible)
    requireAlive(self)
    self.Instance.Visible = not not visible
    return self
end

function Control:SetDisabled(disabled)
    requireAlive(self)
    self._disabled = not not disabled
    self._label.TextTransparency = self._disabled and 0.55 or 0
    if self._kind ~= "label" then
        self.Instance.Active = not self._disabled
    end
    if self._indicator then
        self._indicator.BackgroundTransparency = self._disabled and 0.55 or 0
    end
    return self
end

function Control:SetCallback(callback)
    requireAlive(self)
    assert(callback == nil or type(callback) == "function", "custom: callback must be a function")
    self._callback = callback
    return self
end

function Control:GetValue()
    requireAlive(self)
    assert(self._kind == "toggle", "custom: this control has no value")
    return self._value
end

function Control:SetValue(value, silent)
    requireAlive(self)
    assert(self._kind == "toggle", "custom: this control has no value")
    assert(type(value) == "boolean", "custom: toggle value must be a boolean")
    if self._value == value then
        return self
    end
    self._value = value
    self._indicator.Visible = value
    if not silent then
        invoke(self._callback, value)
    end
    return self
end

function Control:Destroy()
    dispose(self)
end

function Section:AddLabel(value)
    requireAlive(self)
    local instance = text(self.Instance, value or "", {
        Size = UDim2.new(1, 0, 0, 20),
        AutomaticSize = Enum.AutomaticSize.Y,
        TextWrapped = true,
    })
    return newControl(self, "label", instance, instance, {})
end

function Section:AddButton(options)
    requireAlive(self)
    options = optionsFor(options)
    assert(options.Callback == nil or type(options.Callback) == "function", "custom: invalid callback")
    local instance = button(self.Instance, tostring(options.Text or "button"))
    corner(instance)
    local control = newControl(self, "button", instance, instance, options)
    control:SetDisabled(options.Disabled)
    connect(control, instance.Activated, function()
        if not control._disabled then
            invoke(control._callback)
        end
    end)
    return control
end

function Section:AddToggle(options)
    requireAlive(self)
    options = optionsFor(options)
    assert(options.Default == nil or type(options.Default) == "boolean", "custom: invalid toggle default")
    assert(options.Callback == nil or type(options.Callback) == "function", "custom: invalid callback")
    local instance = button(self.Instance, "")
    corner(instance)
    local label = text(instance, options.Text or "toggle", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -44, 1, 0),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local box = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -9, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = Config.Background,
        BorderSizePixel = 0,
    }, instance)
    corner(box, 2)
    stroke(box)
    local indicator = create("Frame", {
        Position = UDim2.fromOffset(3, 3),
        Size = UDim2.new(1, -6, 1, -6),
        BackgroundColor3 = self._window._accent,
        BorderSizePixel = 0,
        Visible = options.Default == true,
    }, box)
    corner(indicator, 1)
    local control = newControl(self, "toggle", instance, label, options)
    control._value = options.Default == true
    control._indicator = indicator
    control:SetDisabled(options.Disabled)
    connect(control, instance.Activated, function()
        if not control._disabled then
            control:SetValue(not control._value)
        end
    end)
    return control
end

function Section:Destroy()
    dispose(self)
end

function Tab:CreateSection(title)
    requireAlive(self)
    local instance = create("Frame", {
        BackgroundColor3 = Config.Surface,
        BorderSizePixel = 0,
        Size = UDim2.new(1, -2, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = self._sectionOrder,
    }, self.Instance)
    self._sectionOrder = self._sectionOrder + 1
    corner(instance)
    stroke(instance)
    padding(instance, 10)
    list(instance, 8)
    text(instance, title or "section", { TextColor3 = self._window._accent, LayoutOrder = 0 })
    return setmetatable(own(self, {
        Instance = instance,
        _window = self._window,
        _order = 0,
    }), Section)
end

function Tab:Select()
    requireAlive(self)
    self._window:SelectTab(self)
    return self
end

function Tab:Destroy()
    if self._destroyed then
        return
    end
    local window = self._window
    local wasSelected = window._selectedTab == self
    dispose(self)
    self.Button:Destroy()
    for index, tab in ipairs(window.Tabs) do
        if tab == self then
            table.remove(window.Tabs, index)
            break
        end
    end
    if wasSelected then
        window._selectedTab = nil
        if not window._destroyed and window.Tabs[1] then
            window:SelectTab(window.Tabs[1])
        end
    end
end

function Window:CreateTab(title)
    requireAlive(self)
    local tabButton = button(self._sidebar, tostring(title or "tab"), {
        BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = Config.Muted,
        LayoutOrder = self._tabOrder,
    })
    self._tabOrder = self._tabOrder + 1
    padding(tabButton, 10)
    corner(tabButton)
    local page = create("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        CanvasSize = UDim2.fromOffset(0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Config.Border,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = false,
    }, self._pages)
    padding(page, 1)
    list(page, 10)
    local tab = setmetatable(own(self, {
        Instance = page,
        Button = tabButton,
        _window = self,
        _sectionOrder = 0,
    }), Tab)
    table.insert(self.Tabs, tab)
    connect(tab, tabButton.Activated, function()
        self:SelectTab(tab)
    end)
    if not self._selectedTab then
        self:SelectTab(tab)
    end
    return tab
end

function Window:SelectTab(tab)
    requireAlive(self)
    assert(tab and tab._window == self and not tab._destroyed, "custom: invalid tab")
    self._selectedTab = tab
    for _, item in ipairs(self.Tabs) do
        local selected = item == tab
        item.Instance.Visible = selected
        item.Button.BackgroundTransparency = selected and 0 or 1
        item.Button.TextColor3 = selected and self._accent or Config.Muted
    end
    return self
end

function Window:SetVisible(visible)
    requireAlive(self)
    self.Gui.Enabled = not not visible
    return self
end

function Window:Toggle()
    requireAlive(self)
    return self:SetVisible(not self.Gui.Enabled)
end

function Window:Destroy()
    if self._destroyed then
        return
    end
    dispose(self)
    self.Tabs = {}
    for index, window in ipairs(Library.Windows) do
        if window == self then
            table.remove(Library.Windows, index)
            break
        end
    end
end

function Library:CreateWindow(options)
    requireAlive(self)
    options = options or {}
    assert(type(options) == "table", "custom: expected an options table")
    assert(options.Size == nil or typeof(options.Size) == "UDim2", "custom: Size must be UDim2")
    assert(options.Accent == nil or typeof(options.Accent) == "Color3", "custom: Accent must be Color3")
    assert(options.ToggleKey == nil or (typeof(options.ToggleKey) == "EnumItem"
        and options.ToggleKey.EnumType == Enum.KeyCode), "custom: ToggleKey must be a KeyCode")

    local gui = create("ScreenGui", {
        ResetOnSpawn = false,
        IgnoreGuiInset = false,
        DisplayOrder = 100,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Enabled = true,
    })
    local ok, source = pcall(mount, gui)
    if not ok then
        gui:Destroy()
        error(source, 2)
    end

    local window = setmetatable(own(self, {
        Gui = gui,
        Instance = gui,
        ParentSource = source,
        ToggleKey = options.ToggleKey or Config.ToggleKey,
        Tabs = {},
        _accent = options.Accent or Config.Accent,
        _tabOrder = 0,
    }), Window)
    table.insert(self.Windows, window)
    connect(window, gui.Destroying, function()
        window.Instance = nil
        window:Destroy()
    end)

    local initialized, message = pcall(function()
        local frame = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = options.Size or Config.WindowSize,
            BackgroundColor3 = Config.Background,
            BorderSizePixel = 0,
            Active = true,
            ClipsDescendants = true,
        }, gui)
        window.Frame = frame
        corner(frame)
        stroke(frame)

        create("UISizeConstraint", { MinSize = Vector2.new(360, 240) }, frame)
        create("Frame", {
            Size = UDim2.new(1, 0, 0, 2),
            BackgroundColor3 = window._accent,
            BorderSizePixel = 0,
        }, frame)

        local header = create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -38, 0, 38),
            Position = UDim2.fromOffset(0, 2),
            Active = true,
        }, frame)
        text(header, options.Title or "custom", {
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -20, 1, 0),
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local closeButton = button(frame, "x", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -6, 0, 7),
            Size = UDim2.fromOffset(26, 26),
            BackgroundTransparency = 1,
            TextColor3 = Config.Muted,
        })
        connect(window, closeButton.Activated, function()
            window:Destroy()
        end)

        window._sidebar = create("ScrollingFrame", {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(12, 48),
            Size = UDim2.new(0, 130, 1, -60),
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = Config.Border,
            ScrollingDirection = Enum.ScrollingDirection.Y,
        }, frame)
        list(window._sidebar, 4)
        window._pages = create("Frame", {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(154, 48),
            Size = UDim2.new(1, -166, 1, -60),
        }, frame)

        local dragging, pointer, startX, startY, startPosition
        connect(window, header.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                pointer = input
                startX = input.Position.X
                startY = input.Position.Y
                startPosition = frame.Position
            end
        end)
        connect(window, UserInputService.InputChanged, function(input)
            if dragging and gui.Enabled and (input == pointer
                or (pointer.UserInputType == Enum.UserInputType.MouseButton1
                    and input.UserInputType == Enum.UserInputType.MouseMovement)) then
                frame.Position = UDim2.new(
                    startPosition.X.Scale,
                    startPosition.X.Offset + input.Position.X - startX,
                    startPosition.Y.Scale,
                    startPosition.Y.Offset + input.Position.Y - startY
                )
            end
        end)
        connect(window, UserInputService.InputEnded, function(input)
            if input == pointer or input.UserInputType == Enum.UserInputType.MouseButton1 then
                dragging = false
                pointer = nil
            end
        end)
        connect(window, UserInputService.InputBegan, function(input, processed)
            if not processed and not UserInputService:GetFocusedTextBox()
                and input.KeyCode == window.ToggleKey then
                dragging = false
                pointer = nil
                window:Toggle()
            end
        end)
        connect(window, UserInputService.WindowFocusReleased, function()
            dragging = false
            pointer = nil
        end)
    end)

    if not initialized then
        window:Destroy()
        error(message, 2)
    end
    return window
end

function Library:Destroy()
    dispose(self)
    self.Windows = {}
    if rawget(Environment, RegistryKey) == self then
        rawset(Environment, RegistryKey, nil)
    end
end

own(nil, Library)
Library.Windows = {}

local previous = rawget(Environment, RegistryKey)
if type(previous) == "table" and previous._registryKey == RegistryKey
    and type(previous.Destroy) == "function" then
    previous:Destroy()
end
Library._registryKey = RegistryKey
rawset(Environment, RegistryKey, Library)

return Library
