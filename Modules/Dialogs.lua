-- A small dialog that asks for a line of text, such as a pin's name or note, or for a yes (Blizzard's popups sit under a
-- full-screen map)
local _, ns = ...
local L = ns.L

local prompt
function ns.Prompt(title, text, onAccept)
    if not prompt then
        prompt = CreateFrame("Frame", "ZmapPrompt", UIParent, "BackdropTemplate")
        prompt:SetSize(340, 112)
        prompt:SetPoint("CENTER", 0, 120)
        prompt:SetFrameStrata("FULLSCREEN_DIALOG")
        prompt:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        prompt:SetBackdropColor(0.07, 0.07, 0.08, 0.97)
        prompt:SetBackdropBorderColor(0.62, 0.55, 0.38, 1)
        prompt:EnableMouse(true)
        prompt.title = prompt:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        prompt.title:SetPoint("TOP", 0, -14)
        prompt.edit = CreateFrame("EditBox", nil, prompt, "InputBoxTemplate")
        prompt.edit:SetSize(290, 22)
        prompt.edit:SetPoint("TOP", 0, -38)
        prompt.edit:SetAutoFocus(true)
        prompt.edit:SetMaxLetters(120)
        local function Accept()
            local fn = prompt.onAccept
            prompt:Hide()
            if fn then fn(prompt.edit:GetText()) end
        end
        prompt.edit:SetScript("OnEnterPressed", Accept)
        prompt.edit:SetScript("OnEscapePressed", function() prompt:Hide() end)
        local ok = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
        ok:SetSize(110, 22)
        ok:SetPoint("BOTTOMRIGHT", prompt, "BOTTOM", -6, 12)
        ok:SetText(OKAY)
        ok:SetScript("OnClick", Accept)
        local cancel = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
        cancel:SetSize(110, 22)
        cancel:SetPoint("BOTTOMLEFT", prompt, "BOTTOM", 6, 12)
        cancel:SetText(CANCEL)
        cancel:SetScript("OnClick", function() prompt:Hide() end)
    end
    prompt.title:SetText(title)
    prompt.onAccept = onAccept
    prompt:Show()
    prompt.edit:SetText(text or "")
    prompt.edit:SetFocus()
    prompt.edit:HighlightText()
end

-- a yes/no question, same reason
function ns.Confirm(text, onYes)
    ns.Prompt(text .. "  " .. L.TYPE_YES, "", function(answer)
        local a = ns.Fold(answer or "")
        if a == ns.Fold(L.YES) or a == "si" or a == "yes" or a == "y" or a == "s" then onYes() end
    end)
end
