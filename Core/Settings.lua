local Chat = BootyChat
-- One provider serves both hosts; the feature owns the declarative screen.
function Chat.GetSettings() return Chat.Modules.Settings.GetSettings() end
