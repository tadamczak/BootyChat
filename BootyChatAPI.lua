local Chat = BootyChat
local Runtime = Chat.Core.Runtime
function Chat.GetProfilingTargets()
    local D, state = BootyLib.Diagnostics, Runtime.GetState()
    local descriptor = D.CreateProfilingDescriptor(Chat.version,
        "Chat message evaluation/commit, history append/query/snapshot and native appearance refresh. Existing history/processor instances only; native renderer and other chat addons are excluded.")
    D.AddProfilingFunction(descriptor, Chat.Modules.NativeChat, "Apply", "Native appearance refresh")
    D.AddProfilingFunction(descriptor, state.processing, "Evaluate", "Evaluate message", true)
    D.AddProfilingFunction(descriptor, state.processing, "Commit", "Commit message", true)
    D.AddProfilingFunction(descriptor, state.history, "Append", "Append history", true)
    D.AddProfilingFunction(descriptor, state.history, "Query", "Query history", true)
    D.AddProfilingFunction(descriptor, state.history, "Snapshot", "Snapshot history", true)
    return descriptor
end
function Chat.GetDatabaseStatistics()
    return {collections = {{id = "historyMessages", label = "Stored history messages", path = {"historyData", "records"}, unit = "Messages", valueType = "table", emptyWhenMissing = true}}}
end

-- Composition is the only place that connects feature UI to Core/data APIs.
local Configuration,History=Chat.Services.Configuration,Chat.Services.History
local historyOptions={windowCount=Configuration.WindowCount,windowLabel=Configuration.WindowLabel,
    formatTime=History.FormatTime,plainText=History.PlainText,buildCopy=History.BuildCopy,
    getHistory=Runtime.GetHistory,getStatus=Runtime.GetHistoryStatus,getStore=Chat.Database.Ensure,
    setEnabled=Runtime.SetEnabled,resetWindow=Runtime.ResetWindow,clearHistory=Runtime.ClearHistory}
Runtime.SetViewFactory(function(parent,host) return Chat.Modules.Overview.Create(parent,host,historyOptions) end)
Chat.Core.Settings.Configure(Chat.Modules.Settings)
Chat.Modules.Settings.GetSettings=Chat.GetSettings -- retained descriptor API

Chat.Product = {
    id = "chat", name = "BootyChat", title = "BootyChat", settingsLabel = "Chat",
    version = Chat.version, apiVersion = Chat.API_VERSION, namespace = Chat,
    description = "Native chat appearance, bounded history, optional message filters and mentions, with your own tabs.",
    requiredAddons = {"BootyLib"},
    Initialize = Runtime.Initialize, OnHostReady = Runtime.OnHostReady,
    OnActivationFailed = Runtime.OnActivationFailed,
    GetDatabase = Chat.Database.Ensure, GetSettings = Chat.GetSettings, GetProfilingTargets = Chat.GetProfilingTargets, GetDatabaseStatistics = Chat.GetDatabaseStatistics,
    Stop = Runtime.Stop, Start = Runtime.Start, IsBusy = Runtime.IsBusy,
    BeginSettingsBatch = Runtime.BeginSettingsBatch, EndSettingsBatch = Runtime.EndSettingsBatch,
    OnSettingsProfileApplied = Runtime.OnSettingsProfileApplied,
    views = {{id = "chat", label = "Chat", icon = "archive", create = Runtime.CreateView,
        IsAvailable = Runtime.IsAvailable, width = 900, height = 640, minWidth = 350, minHeight = 300}},
    GetQuickMenu = function(host)
        return {{text = "Chat", icon = "archive", enabled = Runtime.IsAvailable(), action = function() return host.OpenView("chat") end}}
    end,
}
local product, failure = BootyLib.RegisterProduct(Chat.Product)
if not product then BootyLib.Print(failure) end
SlashCmdList = SlashCmdList or {}
SLASH_BOOTYCHAT1, SLASH_BOOTYCHAT2 = "/bc", "/bootychat"
SlashCmdList.BOOTYCHAT = function(command)
    command = string.lower(string.gsub(string.gsub(command or "", "^%s+", ""), "%s+$", ""))
    local ok, reason = Runtime.Open(command)
    if ok == false and reason then BootyLib.Print("BootyChat: " .. tostring(reason)) end
    return ok, reason
end
