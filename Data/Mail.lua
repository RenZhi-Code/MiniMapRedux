local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local hasMail = false
local senders = {}

local function Refresh()
    hasMail = HasNewMail() and true or false
    wipe(senders)
    local a, b, c = GetLatestThreeSenders()
    senders[#senders + 1] = a
    senders[#senders + 1] = b
    senders[#senders + 1] = c
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_PENDING_MAIL")
events:RegisterEvent("MAIL_INBOX_UPDATE")
events:RegisterEvent("MAIL_SHOW")
events:RegisterEvent("MAIL_CLOSED")
events:SetScript("OnEvent", Refresh)

local mailDataText = {
    name = "Mail",
    color = { 1, 1, 0.3 },
    icon = "Interface\\Icons\\INV_Letter_15",
    update = function(frame)
        if not hasMail then
            frame.text:SetText("Mail: None")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
            return
        end
        if #senders > 1 then
            frame.text:SetFormattedText("Mail: %s +%d", senders[1], #senders - 1)
        elseif senders[1] then
            frame.text:SetText("Mail: " .. senders[1])
        else
            frame.text:SetText("Mail: New!")
        end
        frame.text:SetTextColor(1, 1, 0.3)
    end,
    tooltip = function()
        GameTooltip:SetText("Mail Status")
        if hasMail then
            GameTooltip:AddLine("You have new mail!", 1, 1, 0.3)
            if #senders > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("From:", 0.8, 0.8, 0.8)
                for _, sender in ipairs(senders) do
                    GameTooltip:AddLine("- " .. sender, 1, 1, 1)
                end
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Return mail expires in:", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("30 days after receipt", 1, 1, 1)
        else
            GameTooltip:AddLine("No new mail", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open social panel", 0.8, 0.8, 0.8)
    end,
    -- the mailbox itself only opens at a mailbox
    onClick = function()
        ToggleFriendsFrame()
    end,
}

DataTexts:RegisterDataText("mail", mailDataText)
