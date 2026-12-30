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
        ns.Dark(prompt, 0.97, 1, 0.07)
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
        local function Cancel() prompt:Hide() end
        prompt.edit:SetScript("OnEnterPressed", Accept)
        prompt.edit:SetScript("OnEscapePressed", Cancel)
        local function Button(label, point, x, onClick)
            local b = CreateFrame("Button", nil, prompt, "UIPanelButtonTemplate")
            b:SetSize(110, 22)
            b:SetPoint(point, prompt, "BOTTOM", x, 12)
            b:SetText(label)
            b:SetScript("OnClick", onClick)
        end
        Button(OKAY, "BOTTOMRIGHT", -6, Accept)
        Button(CANCEL, "BOTTOMLEFT", 6, Cancel)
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
