do
  local Players = game:GetService("Players")
  local url = "https://raw.githubusercontent.com/Tediokk/Noir-Menu/main/status.txt?t=" .. os.time()
  local ok, body = pcall(function() return game:HttpGet(url, true) end)
  if ok and type(body) == "string" and body:lower():match("^%s*off") then
    Players.LocalPlayer:Kick("Script em manutenção. Volte mais tarde!")
    return
  end
end
-- =========================================================
-- Namespace anônimo (substitui _G.NOIR)
-- =========================================================
local _NS_KEY = "n" .. tostring(math.random(1e8, 9e8)) .. tostring(tick and math.floor(tick()) or 0)
local _STORAGE = (typeof(getgenv) == "function" and getgenv() or _G)
local P = _STORAGE[_NS_KEY]
if not P then
  P = {}
  _STORAGE[_NS_KEY] = P
end
-- Compatibilidade: ainda expõe _G.NOIR como referência opaca (não como tabela cheia)
if _G.NOIR == nil then
  _G.NOIR = P
end
do
  local P = P
  function P.ncMT()
    if P._nc then return P._nc end
    local fake = {}
    P._nc = fake
    local realNC
    fake.__namecall = function(self, ...)
      local r = realNC
      if r then return r(self, ...) end
    end
    -- FILL: valor (ou função) que o jogo espera de volta num probe; nil = retorno vazio
    fake.probeReply = nil
    local gnm = getnamecallmethod
    if type(gnm) ~= "function" then return fake end
    local cc = type(checkcaller) == "function" and checkcaller or nil
    local function master(self, ...)
      local r = realNC
      if not r then return end
      -- só InvokeServer entra na cadeia de hooks; o resto segue direto
      if gnm() ~= "InvokeServer" then return r(self, ...) end
      -- chamadas do executor não são probes do jogo: pulam a checagem,
      -- mas continuam passando pela cadeia de hooks do menu
      local fromExecutor = cc and cc()
      -- proteção contra probe: primeiro argumento é tabela com _isProbe
      local arg1 = (...)
      if not fromExecutor and type(arg1) == "table" and arg1._isProbe then
        -- resposta falsa: não chega ao servidor nem passa pela cadeia de hooks
        local rep = fake.probeReply
        if type(rep) == "function" then
          return rep(self, ...)
        end
        return rep
      end
      -- cadeia de hooks do menu (Max Charge, aim, etc.), que termina no realNC
      return fake.__namecall(self, ...)
    end
    local hookFn = master
    if type(newcclosure) == "function" then
      local okc, c = pcall(newcclosure, master)
      if okc and type(c) == "function" then hookFn = c end
    end
    local installed = false
    if type(hookmetamethod) == "function" then
      local ok, old = pcall(hookmetamethod, game, "__namecall", hookFn)
      if ok and type(old) == "function" then realNC = old; installed = true end
    end
    if not installed and getrawmetatable and setreadonly then
      pcall(function()
        local mt = getrawmetatable(game)
        if not mt then return end
        local old = mt.__namecall
        if type(old) ~= "function" then return end
        -- evita sobrescrever se já apontamos para o nosso hook
        if old ~= hookFn then
          realNC = old
          setreadonly(mt, false)
          mt.__namecall = hookFn
          setreadonly(mt, true)
        end
        installed = true
      end)
      if not installed then realNC = nil end
    end
    return fake
  end
end
do
	local P = P
	local list, seen, prior, ours, conns, parents = {}, {}, {}, {}, {}, {}
	local hidden = false

	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

	local function alive(g)
		if typeof(g) ~= "Instance" then return false end
		local ok, par = pcall(function() return g.Parent end)
		if not ok then return false end
		if par ~= nil and typeof(par) == "Instance" then return true end
		return hidden and parents[g] ~= nil and parents[g].Parent ~= nil
	end

	local function hook(g)
		if conns[g] then return end
		conns[g] = g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not hidden then return end
			if g.Enabled then
				prior[g] = true
				ours[g] = true
				g.Enabled = false
			elseif ours[g] then
				ours[g] = nil
			else
				prior[g] = false
			end
		end)
	end

	local function hideOne(g)
		if not g:IsA("ScreenGui") and not g:IsA("LayerCollector") then
			if g.Enabled then
				prior[g] = true
				ours[g] = true
				g.Enabled = false
			end
			hook(g)
			return
		end
		if not parents[g] then parents[g] = g.Parent end
		if g.Enabled then prior[g] = true end
		pcall(function()
			if g.Parent == playerGui then
				g.Parent = nil
			end
			g.Enabled = false
		end)
		hook(g)
	end

	function P.TrackGui(g)
		if typeof(g) ~= "Instance" or seen[g] then return g end
		seen[g] = true
		list[#list + 1] = g
		parents[g] = g.Parent
		if hidden then pcall(hideOne, g) end
		return g
	end

	function P.IsHidden() return hidden end

	function P.SetHidden(state)
		state = state and true or false
		if state == hidden then return end
		hidden = state
		for i = #list, 1, -1 do
			local g = list[i]
			if not alive(g) then
				table.remove(list, i)
				seen[g] = nil
				prior[g], ours[g], parents[g] = nil, nil, nil
				if conns[g] then pcall(function() conns[g]:Disconnect() end) conns[g] = nil end
			elseif state then
				pcall(hideOne, g)
			else
				if conns[g] then pcall(function() conns[g]:Disconnect() end) conns[g] = nil end
				local want = prior[g]
				prior[g], ours[g] = nil, nil
				pcall(function()
					if g.Parent == nil and parents[g] then
						g.Parent = parents[g]
					end
				end)
				if want ~= nil then pcall(function() g.Enabled = want end) end
			end
		end
	end

	function P.ToggleHidden() P.SetHidden(not hidden) end

	function P.SetGuiEnabled(g, v)
		v = v and true or false
		if hidden and seen[g] then
			prior[g] = v
			return
		end
		g.Enabled = v
	end

	function P.DestroyAllGuis()
		hidden = false
		for _, c in pairs(conns) do pcall(function() c:Disconnect() end) end
		for _, g in ipairs(list) do pcall(function() g:Destroy() end) end
		list, seen, prior, ours, conns, parents = {}, {}, {}, {}, {}, {}
	end
end
do
  local P = P
  local Players = game:GetService("Players")
  local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
  function P.RandName(n)
    n = n or math.random(8, 14)
    local t = table.create(n)
    for i = 1, n do
      local k = math.random(1, #chars)
      t[i] = chars:sub(k, k)
    end
    return table.concat(t)
  end
  P.BallTag = P.BallTag or P.RandName()
  function P.SafeParent(g)
    if type(gethui) == "function" then
      local ok, h = pcall(gethui)
      if ok and typeof(h) == "Instance" then
        pcall(function() g.Parent = h end)
        if g.Parent == h then return g end
      end
    end
    pcall(function() g.Parent = game:GetService("CoreGui") end)
    if g.Parent ~= nil then return g end
    g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return g
  end
end
do
  local P = P
  function P.mkTheme()
    local g = Color3.fromRGB
    return {
      Accent = g(240, 240, 240),
      AccentSoft = g(190, 190, 190),
      Shell = g(9, 9, 9),
      ShellTop = g(24, 24, 24),
      Panel = g(15, 15, 15),
      Raised = g(30, 30, 30),
      Sunken = g(5, 5, 5),
      Line = g(120, 120, 120),
      LineSoft = g(58, 58, 58),
      Text = g(255, 255, 255),
      SubText = g(205, 205, 205),
      Faint = g(140, 140, 140),
    }
  end
end
do
  local P = P
  local IMAGES = {
    Noir = [[
/9j/4AAQSkZJRgABAQAAAQABAAD/2wCEAAkGBxITEBITEBMVFhUXFxUYFxgVGBUWFRgQGBUXFxcYFxcYHSggGBolGxgVITEhJSkrOi4uFx8zODMsNygtLisBCgoKDQ0NDg0NDisZFRkrKysrLSsrKysrKysrLTcrKysrKysrKysrKysrKysrKysrKysrKysrKysrKysrKysrK//AABEIAQABAAMBIgACEQEDEQH/xAAcAAEAAQUBAQAAAAAAAAAAAAAAAgEDBAYHCAX/xABAEAABAwIEAwYEAwYFAwUAAAABAAIRAyEEEjFBBVFhBgcTcYGRIjKh8LHB0RQjQlLh8SRDU2KCY3LTM5Kys9L/xAAWAQEBAQAAAAAAAAAAAAAAAAAAAQL/xAAWEQEBAQAAAAAAAAAAAAAAAAAAARH/2gAMAwEAAhEDEQA/AORIiIKIiKIIiKgiIoCIioIiKAiIqCIigIiKgiIoCIiAiIgIiICIioIiICIigIiKgiIoCIioIiICIiAiIoCIioIiICIiAiIgIiICIiAiIgIiICIigIiICIioIiICIiAiIgIivUsHUcHFjC4NEkjSPNBZU6FFz3BrGlzjYAAkk+QXQexHdm/FHPiHZKYAMNnMSdvNdS4b2KwuEYP2eiHPOUhzrEEGQTFwPVB5vxOFfTcW1GOa4ahwIP1Vlen8X2PoVHmsQTVJBkxEC5aARb+i+fW7u8JklpGYu+YsY74iTtCDzgi9EcT7BBwY2izDCWlri6nBJO8dLrX6ndVhWm5r1Hb5BDZ6SfJBxeEX2O0/DmUa7xSZUZTn/NN82+2i+QgoiIoCIioIiICL6fZ0U/HHiRp8IMRmzNn5rZg3OWzbNlWT2nbTBYWiHmcw+HOG5WR4mT4c2bxOuUNlB8NERQEREBERUEREBERAREQERdL7qexLMR/iq+V7GmBSI+YfzEnbogyuF93TsSzC/Bkptpl1SpaXvcZtGpF11DgvZTC4emGMptPwic2sfxFfao0Wsa1rAA0AAAaeik2mBp6+aLiNCm1jQ1nygQI0j891M6T/AHVS3zQN6lAb9/2VG7+f05KsEKioFY+IYMri74hrGhjpG6yYSEVpfans3h8XSJcZa0SPiILSLiQPMrlfGuzzMLT8Zho1aYsXUmtJa7k7xi4z/wAV3nF4Fkl9m3k5RB6g8wQuF94vZ2pTfUqUWkUXuLy1hLmA8wfJRlrtLtCxsfuSfWgPworPwPF8DWhmJw4YDY1AGWJ0l9JrHNHWH+S1FZGBoB7vinIILyNckiQP9xsB1Kg+h2p4L+y4g0wSWEBzCYnLJaQ6LZg5rmmLGJGq+Qvs9qeIGtXE/wALcsagOLnPcB0DnFs75V8UKiqKqIIoqooCIiAiIgIiKgiIoCIiAiIg+z2Q4C7G4tlAHKDLnuOgptjMfqB6r0vwPg2Hw1FtPDthg9z5ncLzn2Brubi5aTPhvMAn4iIIBG4mDHRd27AYKs3CipXL/EqvdUIIMDMP5ToFRtM80jyVCbqsDbXdGhv3zndGlNrXQgz+iAXX+9USPvqg8oVFHDrtCEWgaKrhZIQWq1hNp68t1qXbLCuZRqGnTNSlUaWvYP4JvmF9ufmtuqtlaN2u7afsDxRezxqlQHw6TCC8zIAcy5EzZEefRSlzg3QXJNgB1OyzHVhTYAycxuOYP87uTtcrdpnUqPEczKr2vZkeHElmzHHz1cOe2ywXGVlRERVBEREEREBERAREQEREBERQEREBEUqVMuMD7HM8gqN87psHT/aBWq08/wATWUgSQPFkH8J9uq9Ahp2J13uuGdz+HqPxjGtd+5pZqsHR1QgNaR/KOU630Xc6e/Q/kCiyLoN7I+eaiHXRg0Cqqj5hOv6IOv2UJt678uaEoCSqBRr1WsaXvc1rQJLnENaB1JsEEwrGNxtOjTdUrPaxjRLnOIaAPMrSuId4fi1DR4PQfjKosXgFuHYebqh1GuhE81aw/YGriaja/Gq5xDhduHZLcNT6QDL/AKeqgs43tji+Ik0eC0iKcw/G1QW02n/pA/M73PTdY9fu/p4ajUqCsa2Kd8Tq9ZuZ/jN+JuX4rSRGpXR6VNlJrWsa1jQAA1oDWgDkBoFxTtl2mc7FY6i2oQ05KtN0xD6bdBykSg0/tnVNWrTxJ+asyXjlWa4teOonda+s7FcTdUpZHRPiOcDGgddwEaAm8dVgqIIiIgiIqCIigIiICIiAiIgIiICIioL69fDihSIePiNiDo6oIJaR/pskZub7aNKxuBZf2rD+IQGeLTzTplziZ6L6PbXBVKeIGdpDcjA0/wAJcB+9E/zeL4kjWT1CmrK3buw4u3C4TF4msTmOYiSL5QNuUlq6r2XeThMOXH4nsDja56x6j3XnZ3GqY4XSwzfn8d9SoRtTIblbO98xI6BdY7AdrRiW4qX2YGCkI+VgAVWOiOcACSQABJJsAOZU6T5aCN9IuCOa0Kr2qpu4eH16jKTnNrtLHuDCXQ4NLQ8ybgL5vZTtx4eCoUKdGti6wGX923JSDiSQ3xXwDqLiUV1ELC4rxWhhqZqYmsyk3YvcBJ5DmfJaqKPGsTZ9XD4Bhm1IePiP/ebNPUc1l8M7vcFSf4tZr8XW3qYp5qmeYafhHsiMF3buviSWcHwb6828esDSwzTz+K7/AKKNHsFVxLxU4zinYgi4w9LNSwrTygQXfRb0xgAAAgDQDQeSmFRjYDAUqNNtOjTZTYNGsGVo9Bv1V9084uqkqL5IgKFr5PaWs+GU2ODQ+ZJNyI0A8p91wDvF4McNihrlqtztJ1NyHfUL0SaDX5czQ4sJgnUGIWr94XZeni20TVBJpOlxYAHmibOuOSI85qq3vtd3Z18Kw1cOTXp5oIa394xpPwkgfMDOoWi1WFri1wLSNQRBQRREUQREVBERQERFQREUBERUERFAREVBbBge1tZjclQCo2AJJc15AEAOIs+NszTC19FFbC7tBTMnwL8/8P8A+BfT4Li/Go4gkPAZk+EVXwRLi4ltMNBgA7LTAvr8JxopUMUc0OexrGjckm58g3NpzCGtiweLpeAKtKlTa6K4e9zWh5e2kYLCZM3mx5L63aPjjqfB+FObJeKniS4/KWGbed1omJrAYPDsbqX1nHnBDWCR5ZlXj3GfHGHY0RToUmsYDrJ+J5PMlx16BB6c4TjmV6ba1Mgh4abdRMHykrODlybsJ20ZQ4fRdiPka9mHAbqH6yRqbGV1amRcgze55nn+Cqrqjn0AVCqsaNRHpy6qirj5qJYkiSBaNegUgbEC3PzH2EEWsEydAo12AwNto2KvBWTcjlIugjTpQIncnQane+6xsdwyjWa3xqNOoJ/zGNcT6lZxUSEGsYvu/wCFvmcJSaJJOWWRpJEFfJxXdfwpzo8Oq2+rar9uUyt9bdUq0w6Jm3JRHJeKdzdIsnCYlzXXEVgCyNm5mwQZ3g+S5tx7sljcGf8AE0HNb/qN+OmT/wB7ZA21heoRTaOg3OvvzUKTIEbcig8jSqr1Rj+zuFrNPjYXDvEzdjQY3MgTOl5XPe2XdLTLXVOHHK65FBxlrjrFNx+UxoDbqEHGUU61FzHFj2lrmkhzXCHNcNQRsVBEERFAREVBERQERFQREQERFAWfwfg+IxVQUsLSdUfybEAc3E2aOpK+12B7Hv4hWMnLQpwarhE3nKxs/wARPsu/cF4RRwtIUsLTDGCCRfM4jdztXHzRY53wDutpihGMc91Quu2mTkaRtO9tHaSIXUOG0wxvhtnKxrQ2TJiOaq9jiIt0kTHOOis+GG2DiDy3MfgJVV9F1wo0piDHoISncgW0mxU2i03uZv8AeiqKhogkqQKN0Ki1wIsiqudb1CkFbKk14i5AUFCySVKAjlBg+wgl+ioIQqJQDoB0Vuk0bR6K4AIEm4+qqeW3190EXC59OcT+at+HIFpIGu9iPVXYsOtvXkonUi+sbXHtZBzTvd7GCvTOLoA+PTAzgSTUotgEgAXc0SZ6rhzivW4bB2gkAWv1k7rzr3n9nXYTHPNvDrE1GRzJl49CZ9URqKIiiCIioIiICIiAiIoCIp0KRc5rRq5zWjzcQB+KD0H3Y8M8LheGmQ6rmqOM3+M6A8oDVurYAgCyxMNh/Dp0qYECmxrQOQaANFew2lyjeMlotGys1qQMkWsR18wdip32KoT09gqlKbTAAt7Hc+ynB8ypZhaehvdQYQJsJnXmNp+qqKZhBBIB66qYkEg/1QlCbxefzRQu90e34SjNig+u3QLNFYj73Vs2BIEK48X/ACR7Pw+vNUUDlGo+BoT5KjGEamR1VxURyqPv66wp6FQLyZB0QUa6wHmlwZNx0GilkJFgLaDf3S0nkNTsgoSdGibEjYWMX5LmHffw0VMJSr3mk8D0qQCCfMTMLpr1qPehh8/CcUP5Q1/kWuBBQec0RFlkREVBERAREUBERAWXwgTiKA/6tL/7GrEU8PVLHteNWuDhqLgg7eSD1liXjOYI539R+SrQdy1WJhcW3EU6dWndtRrXg/8Ac0H+nosynAsjaoBBEfKr1Nt7uBG4VllQG4iOZPU81IOFibXi2s+aqLhIBgkx05KTOkiw9tgjZOun4qXtKojlG/2FbcbuixtKkCZuI++WyZfvdQRc4kGTyU2tiTb32VC7UyT+vnuqMcb2B/T8lBV5vPSEadBGlptMjVMw2+yjDcgabc1RUIf6eqi51pSo8CPWAOQHL2VCqATdSYBFhy8rSoEGRE635x+augILb2WPPbXXkotYZBMaXy7/AKK8/RWSDDtCPPeDH4oKEgkERpN+RJAj2WFxDDtqsqU3DM17XNcIn4TYkDe34rNF2AXG9tPZW3e9wb3uFLR5U4pw+ph61SjVEPpuLXDqP6QfVYi65309mLDG0h8sNrwDJBnw6h5/yk+S5GogiqiqKIiKAiIgIiKgiIg713RcaFXhrKTjL6Bcxwn/AC3XYT0uR/xW90zbWVwnuW4gWcQNLatTc3/m0h7fSA73Xc6TyXXi4BsIUbRpyCRInzMwAYP0WZTozzItuRN/NY9akZaT57Ekcr+nsFkEjzEbCBB0k/eqouhyO0VoVRtrb69Fce694/r1QVVFRrrwqgIKVNOp33jmovgj4eRIO0xuPVW3OgOCkTcuI8vJBUdN/qd/LZABtI/BSJB0PNUQSe83JQNvMoNNkOyais+/2VUj3UQIIPLTnF7fVRNSSTm+iCRjKZEztCttb8RNoMWIvEWPRXoP6LHa4gEmffrHoqLlv4dOfMeahUJmRm1jQG0QT981cKi86RveNp3jks0fN41w9tahVpVGkse1zXEahpBE/VeYeM8NfhsRVoVNabi2RuNj5EQfVeqngyYnTYxquId9nBhTxNHEsaIrsh0aZ6dgT1LS32Qc4REVZERFAREQERFQREQbd3UUXO4tQLROQVHnqAwiPOSF6Fok6naQByHmuQdxODHi4mu4CW5KbZAMZsznQdj8LV18fMB0/Mn81GmRVEg2keytyWjYT6HUQPqshuqVWyNSPKJVVj0XSSenorzNDytfb0VkloOsACT5cvvkpsIAgAk+aJq4HQYnYmearmA8+XNUDhIvePx/sgZBCCDDrz9ZjcQpAGQZgb8/ZScLHn6/QBUaSBfZRUZ+E/d1JwtPKeaN1HuotjbrPUdERORv9mTb6KtvX891GmABHL8NlJyKbDmjRAA/ujGCIsSDI/NUL7gEj+iqKyVaqj3GnKVV9TkYG5KwaOKGYB0yTI0nKNcrZvAuYVGY0Cbx6mBPNSqxE6Ac9dR+ijS0OljqNCpEOUEHiDtI0JvBWh98uA8Xhr32JpPpvtplIIcelit8LfNfK7TYIV8FiqREufQqRofigwYPIge6g8toiKoIiIgiIgIiICIiDuHchTy4BzyLOr1IN5gMY1s2vcnRdGYxrjMkmAJK1HuroFvCMLEnN4j9BYOqOjTyW4UTYmw06SbqNMgKxVqw4C0E6zH05q62Yl2q+biQ12cmDBuRYGYHzbeypayq+/T3ndWqXSYAtN9CQ4+ZspvY0iCTJMiNzyRrNec9NDroZA6hEXcxIIAI0tfUx7yrxeN1GBvHtcmCpB0gEdD9EVFxFpkefJXCFEAcvJBr5/ioqoaN1AtuVdKpCIoGnfVS/SekqIJ2P9uSkXCd1YIaK3WeYkdfrKuGfvX1Vuu4Zb2H1VGDVqRHNcn7f9o/2fjeFe0/Dhw0vF9Kl6gIi5yGJ8l1bMKbM1SwvmLgP/TAmR+i8ydouJnE4qvXP+Y9zgOTSbD2gIj1TRiAR8pALeWUiRHVTLbytD7oe0IxGANJ5/eYaGnm6iZyEeWnoOa31u+usXQUeRBkwFSLgbbnpy81Mq0fX18gPdZV5Y7S4E0MZiaMRkq1AB/tzHL9IXzVvvfNwvwuICqBArMB0j42AMd9MpWhKoIUREERFAREVBEVWMJIA1JAHmbBQenexFDwuG4KlkLf3NMkGTDnDMTc7kyvu0WDVYmEwuSmymJ+BrGC+waAFlsCrRiagAgzfkJXPu9vizqPDXmmXNdVqMa1zSQWiS839IW841kiFx/vuxnwYOiNB4rutsoE+5RHWMM81MPSqSSX06biTGpYOQWbRPl6L4PYanPDMCXX/cAf8bCPothDEE91M6SrQbYTb/8AU6fRXMqKi5+g5qrHKTb+f5bqDmaz5AxYD9VCp8vT6oTr0Ub2kyLD05plOxgqiQCZgNeaiJBmZB2VwnylUWn1BMj7ChiTACvVAsXF4ls5LHnYoNS7zeJihwvEFphzw2kLXzPNwJ/2h3svOi6h328UzVKGGB+TNUfEQXOMM0mbA77rl6iNn7vu1B4fjG1TJpO+Cq0b0z/EOrTB916NwWJa9jalNzXMeJBnWbyPSF5MXZO4fir3MxGFc6QzLUYOQcSHwPPKfVB1hlxOg6o5vl+KjB5/QSrk8iPsKK5530cObV4d4gnNh3tcCB/A45XT5WuuCL0922wYqYDGNJgfs7tdJDc0n2C8wqoIvuYThuDdhfEfjMlb4oo5CdPlE7zz2Xz8ZhqTWtNOt4jjEtyOaWiLkk9bIjDREQEREBbN3bcJ/aeJ4ZhALWu8V8zGSn8X4wFrK7Z3F8ByUauMeDmqk0WTI/c2LnA7y7/4KDqXzEkAx7D0CiRCuuKx62ktMxqCC6QREQOsKtSsbF1pkQIBgg6j9DMFcJ74HPfxIMiYp0w2AJOYuPO5JMei7bimkaiCPzXMeM8BdX7SYdhByFtGq+P4aVIEwT1LQP8AkiOqdmcH4OCw1H/TpMZB1BDRM+sr6JCmD0HoqIsg10bBu/QjzVNT7H0RzARB+yqnUc+f9UVQXv8AirgJ5/3Ufu52U45KIoI3EqI6WQ/dvuFIrQtQduYmb/381cB/P6KgGov+F0LriTz9o5boKlfL4g9occxa0AiNjB39br6a1/jtIudSbeQ8ExeBz81LR597d4x1TiOJLolryy1xDPhmeuvqvgL6nax4OPxcGR49W/TOf0XywolVXQO5KqRxMgEguoVRtBgsdB9lz9bV3YYvwuK4Z0gBxfTv/vY5o+sKkejsM+XGSCDoRMddQr8LGwDfgaL6uF9iDCy4RXz+LYTxaT6RzQ+nUZDd5bAH1XlCtSLXOa4EOa5zXA6hzTBC9dPJB1tt0XmzvSwjKfFcS2m0NB8N5A0zvptc4+pJPqiP/9k=]],
  }
  local function decode(data)
    for _, fn in ipairs({
      function() return crypt.base64decode(data) end,
      function() return crypt.base64.decode(data) end,
      function() return base64_decode(data) end,
      function() return base64.decode(data) end,
    }) do
      local ok, res = pcall(fn)
      if ok and type(res) == "string" and #res > 100 then return res end
    end
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local lookup = {}
    for i = 1, 64 do lookup[alphabet:sub(i, i)] = i - 1 end
    local clean = (data:gsub("[^%w%+/=]", ""))
    local out = {}
    for i = 1, #clean, 4 do
      local c1 = lookup[clean:sub(i, i)]
      local c2 = lookup[clean:sub(i + 1, i + 1)]
      local c3 = lookup[clean:sub(i + 2, i + 2)]
      local c4 = lookup[clean:sub(i + 3, i + 3)]
      if not (c1 and c2) then break end
      local n = c1 * 262144 + c2 * 4096 + (c3 or 0) * 64 + (c4 or 0)
      out[#out + 1] = string.char(math.floor(n / 65536))
      if c3 then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
      if c4 then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
  end
  local FALLBACK = ""
  P.image = FALLBACK
  P.ThemeImages = {}
  P.ImageTheme = "Noir"
  local bound = {}
  local function loadImage(name)
    if P.ThemeImages[name] then return P.ThemeImages[name] end
    local b64 = IMAGES[name]
    if not b64 then return nil end
    local ok, res = pcall(function()
      local asset = getcustomasset or getsynasset
      if not (writefile and asset) then error("executor sem writefile/getcustomasset", 0) end
      if makefolder and isfolder and not isfolder("NoirMenu") then
        makefolder("NoirMenu")
      end
      local path = "NoirMenu/noir_" .. string.lower(name) .. ".jpg"
      writefile(path, decode(b64))
      if isfile and not isfile(path) then error("arquivo da imagem nao foi gravado", 0) end
      return asset(path)
    end)
    if ok and type(res) == "string" and res ~= "" then
      P.ThemeImages[name] = res
      return res
    end
    if not P.ImageWarned then
      P.ImageWarned = true
      warn("[NoirMenu] imagem nao carregou: " .. tostring(res))
    end
    return nil
  end
  function P.imageFor(name)
    return loadImage(name) or P.ThemeImages.Noir or FALLBACK
  end
  function P.bindImage(inst, prop)
    if not inst then return inst end
    prop = prop or "Image"
    table.insert(bound, { inst, prop })
    pcall(function() inst[prop] = P.image end)
    return inst
  end
  function P.setImageTheme(name)
    local img = P.imageFor(name)
    P.ImageTheme = name
    P.image = img
    local keep = {}
    for _, b in ipairs(bound) do
      if b[1] and b[1].Parent ~= nil then
        pcall(function() b[1][b[2]] = img end)
        keep[#keep + 1] = b
      end
    end
    bound = keep
  end
  P.setImageTheme("Noir")
  if P.image == FALLBACK then
    task.spawn(function()
      for _ = 1, 10 do
        task.wait(1)
        if loadImage("Noir") then
          P.setImageTheme("Noir")
          return
        end
      end
    end)
  end
end
P.UnloadHooks = {}
do
  local P = P
  local Players = game:GetService("Players")
  local UIS = game:GetService("UserInputService")
  local RunService = game:GetService("RunService")
  P.FloatMovable, P.FloatPos, P.FloatBtns = true, {}, {}
  local function isPress(i)
    local t = i.UserInputType
    return t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1
  end
  local function finished(i)
    return i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel
  end
  local FLOAT_FILE = "NoirMenu/floatpos.json"
  local function fsfn(name)
    if name == "writefile" then return rawget(_G, "writefile") or writefile end
    if name == "readfile" then return rawget(_G, "readfile") or readfile end
    if name == "isfile" then return rawget(_G, "isfile") or isfile end
    if name == "isfolder" then return rawget(_G, "isfolder") or isfolder end
    if name == "makefolder" then return rawget(_G, "makefolder") or makefolder end
  end
  function P.SaveFloatPos()
    pcall(function()
      local wfile, isd, mkd = fsfn("writefile"), fsfn("isfolder"), fsfn("makefolder")
      if type(wfile) ~= "function" then return end
      if mkd and isd and not isd("NoirMenu") then pcall(mkd, "NoirMenu") end
      wfile(FLOAT_FILE, game:GetService("HttpService"):JSONEncode(P.FloatPos))
    end)
  end
  function P.LoadFloatPos()
    pcall(function()
      local rfile, isf = fsfn("readfile"), fsfn("isfile")
      if type(rfile) ~= "function" or (isf and not isf(FLOAT_FILE)) then return end
      local data = game:GetService("HttpService"):JSONDecode(rfile(FLOAT_FILE))
      if type(data) ~= "table" then return end
      for n, v in pairs(data) do
        if type(v) == "table" and tonumber(v[1]) and tonumber(v[2]) then
          local x, y = math.clamp(tonumber(v[1]), 0, 1), math.clamp(tonumber(v[2]), 0, 1)
          P.FloatPos[n] = { x, y }
          if P.FloatBtns[n] then P.FloatBtns[n].setPos(x, y) end
        end
      end
    end)
  end
  P.LoadFloatPos()
  function P.FloatButton(opts)
    local self, conns = {}, {}
    local gui = Instance.new("ScreenGui")
    gui.Name = P.RandName()
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = opts.order or 9998
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    P.SafeParent(gui)
    pcall(function() P.TrackGui(gui) end)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(84, 48)
    local sp = P.FloatPos[opts.name]
    btn.Position = sp and UDim2.fromScale(sp[1], sp[2]) or opts.pos
    btn.BackgroundColor3 = Color3.fromRGB(14, 14, 20)
    btn.BackgroundTransparency = 0.1
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Active = true
    btn.Selectable = false
    btn.Modal = false
    btn.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = btn
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 2.5
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = Color3.new(1, 1, 1)
    stroke.Parent = btn
    local keys = {}
    for i = 0, 6 do
      keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.new(1, 1, 1))
    end
    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new(keys)
    grad.Parent = stroke
    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Active = false
    title.Position = UDim2.fromScale(0, 0.04)
    title.Size = UDim2.fromScale(1, 0.62)
    title.Font = Enum.Font.GothamBlack
    title.TextSize = #opts.text > 3 and 17 or 22
    title.Text = opts.text
    title.TextColor3 = Color3.new(1, 1, 1)
    title.Parent = btn
    local status = Instance.new("TextLabel")
    status.BackgroundTransparency = 1
    status.Active = false
    status.Position = UDim2.fromScale(0, 0.62)
    status.Size = UDim2.fromScale(1, 0.32)
    status.Font = Enum.Font.GothamBold
    status.TextSize = 11
    status.Text = "OFF"
    status.TextColor3 = Color3.new(1, 1, 1)
    status.Parent = btn
    local acc = 0
    conns[#conns + 1] = RunService.Heartbeat:Connect(function(dt)
      acc = acc + dt
      if acc < 1 / 30 or not gui.Enabled then return end
      acc = 0
      if opts.isOn() then
        status.Text = "ON"
        btn.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
        btn.BackgroundTransparency = 0.05
      else
        status.Text = "OFF"
        btn.BackgroundColor3 = Color3.fromRGB(14, 14, 20)
        btn.BackgroundTransparency = 0.25
      end
    end)
    local active, startIn, startAbs, moved, lastFire = nil, nil, nil, false, 0
    local function fire()
      local now = os.clock()
      if now - lastFire < 0.2 then return end
      lastFire = now
      pcall(opts.onClick)
    end
    local function same(input)
      if not active then return false end
      if input == active then return true end
      return active.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    end
    conns[#conns + 1] = btn.InputBegan:Connect(function(input)
      if not isPress(input) then return end
      if active and not finished(active) then return end
      active, startIn, startAbs, moved = input, input.Position, btn.AbsolutePosition, false
    end)
    conns[#conns + 1] = UIS.InputChanged:Connect(function(input)
      if not active then return end
      local ok = input == active
        or (active.UserInputType == Enum.UserInputType.MouseButton1
          and input.UserInputType == Enum.UserInputType.MouseMovement)
      if not ok then return end
      local d = input.Position - startIn
      if d.Magnitude > 8 then moved = true end
      if moved then
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        local x = math.clamp(startAbs.X + d.X, 0, math.max(vp.X - 84, 0))
        local y = math.clamp(startAbs.Y + d.Y, 0, math.max(vp.Y - 48, 0))
        btn.Position = UDim2.fromOffset(x, y)
      end
    end)
    conns[#conns + 1] = UIS.InputEnded:Connect(function(input)
      if not same(input) then return end
      local wasMoved = moved
      active = nil
      if wasMoved then
        local c = workspace.CurrentCamera
        local vp, a = c and c.ViewportSize or Vector2.new(1920, 1080), btn.AbsolutePosition
        P.FloatPos[opts.name] = { a.X / vp.X, a.Y / vp.Y }
        P.SaveFloatPos()
      end
      if not wasMoved then fire() end
    end)
    conns[#conns + 1] = UIS.WindowFocusReleased:Connect(function() active = nil end)
    function self.setVisible(v) gui.Enabled = v and true or false end
    function self.setPos(x, y) btn.Position = UDim2.fromScale(x, y) end
    P.FloatBtns[opts.name] = self
    function self.destroy()
      P.FloatBtns[opts.name] = nil
      for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
      conns = {}
      gui:Destroy()
    end
    return self
  end
end
do
  local P = P
  local RS = game:GetService("ReplicatedStorage")
  local mc = { enabled = false, hooked = false }
  P.MaxCharge = mc
  local function findInteract()
    local packages = RS:FindFirstChild("Packages")
    local index = packages and packages:FindFirstChild("_Index")
    if not index then return nil end
    local knit = index:FindFirstChild("sleitnick_knit@1.7.0")
    if knit then
      local services = knit:FindFirstChild("knit")
      local ballService = services and services:FindFirstChild("Services")
        and services.Services:FindFirstChild("BallService")
      local rf = ballService and ballService:FindFirstChild("RF")
      local interact = rf and rf:FindFirstChild("Interact")
      if interact then return interact end
    end
    for _, item in ipairs(index:GetChildren()) do
      local services = item:FindFirstChild("knit")
        and item.knit:FindFirstChild("Services")
      local ballService = services and services:FindFirstChild("BallService")
      local rf = ballService and ballService:FindFirstChild("RF")
      local interact = rf and rf:FindFirstChild("Interact")
      if interact then return interact end
    end
    return nil
  end
  function mc.install()
    if mc.hooked then return true end
    if not (getrawmetatable and setreadonly and getnamecallmethod) then return false end
    local interact = findInteract()
    if not interact then return false end
    local mt = P.ncMT()
    local oldNamecall = mt.__namecall
    setreadonly(mt, false)
    local hookFunction = function(self, ...)
      local method = getnamecallmethod()
      if self == interact and method == "InvokeServer" then
        local data = ...
        if mc.enabled and type(data) == "table" and data.Move == "Spike" then
          data.Charge = 1
          data.SpecialCharge = 1
          data.HoldDuration = 1
          if type(data.CustomClient) == "table" then
            data.CustomClient.HoldDuration = 1
          else
            data.CustomClient = { HoldDuration = 1 }
          end
        end
      end
      return oldNamecall(self, ...)
    end
    mt.__namecall = hookFunction
    setreadonly(mt, true)
    mc.hooked = true
    return true
  end
  function mc.setEnabled(v)
    v = v and true or false
    if v and not mc.install() then
      if mc.notify then
        mc.notify("Max Charge: executor not supported or remote not found")
      end
      return false
    end
    mc.enabled = v
    return true
  end
  function mc.destroyButton()
    mc.enabled = false
    if mc.btn then mc.btn.destroy() mc.btn = nil end
  end
  function mc.setButton(visible, notify)
    mc.notify = notify
    if visible then
      if not mc.btn then
        mc.btn = P.FloatButton({
          name = "NoirMaxButton",
          text = "MAX",
          pos = UDim2.new(0.5, -42, 0.78, 0),
          isOn = function() return mc.enabled end,
          onClick = function() mc.setEnabled(not mc.enabled) end,
        })
      end
      mc.btn.setVisible(true)
    else
      mc.enabled = false
      if mc.btn then mc.btn.setVisible(false) end
    end
  end
  table.insert(P.UnloadHooks, mc.destroyButton)
end
do
  local P = P
  local Players = game:GetService("Players")
  local RunService = game:GetService("RunService")
  local Workspace = game:GetService("Workspace")
  local LocalPlayer = Players.LocalPlayer
  local COLORS = {
    Green = Color3.fromRGB(0, 255, 0),
    Red = Color3.fromRGB(255, 0, 0),
    Blue = Color3.fromRGB(0, 120, 255),
    Yellow = Color3.fromRGB(255, 255, 0),
    Purple = Color3.fromRGB(170, 0, 255),
    Orange = Color3.fromRGB(255, 165, 0),
    Pink = Color3.fromRGB(255, 105, 180),
    Cyan = Color3.fromRGB(0, 255, 255),
    White = Color3.fromRGB(255, 255, 255),
  }
  local el = {
    enabled = false,
    thickness = 0.18,
    color = COLORS.Green,
    distance = 50,
    colorNames = {
      "Green", "Red", "Blue", "Yellow", "Purple", "Orange", "Pink", "Cyan", "White",
    },
  }
  P.EspLine = el
  local beams = {}
  local charConns = {}
  local globalConns = {}
  local function currentColor()
    return ColorSequence.new(el.color)
  end
  local function removeBeam(player)
    local data = beams[player]
    if data then
      if data.beam then data.beam:Destroy() end
      if data.target then data.target:Destroy() end
      if data.attachment then data.attachment:Destroy() end
      beams[player] = nil
    end
  end
  local function createBeamForPlayer(player)
    if not el.enabled then return end
    if player.Team == LocalPlayer.Team then return end
    if beams[player] then return end
    local character = player.Character
    if not character then return end
    local head = character:FindFirstChild("Head")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not head or not root then return end
    local startAttachment = Instance.new("Attachment")
    startAttachment:SetAttribute("NoirESP", true)
    startAttachment.Parent = head
    local endPart = Instance.new("Part")
    endPart.Anchored = true
    endPart.CanCollide = false
    endPart.CanTouch = false
    endPart.CanQuery = false
    endPart.Transparency = 1
    endPart.Size = Vector3.new(0.1, 0.1, 0.1)
    endPart:SetAttribute("NoirESP", true)
    endPart.Parent = Workspace
    local endAttachment = Instance.new("Attachment")
    endAttachment.Parent = endPart
    local beam = Instance.new("Beam")
    beam.Attachment0 = startAttachment
    beam.Attachment1 = endAttachment
    beam.Width0 = el.thickness
    beam.Width1 = el.thickness
    beam.FaceCamera = true
    beam.LightEmission = 1
    beam.Transparency = NumberSequence.new(0.25)
    beam.Color = currentColor()
    beam:SetAttribute("NoirESP", true)
    beam.Parent = head
    beams[player] = { beam = beam, target = endPart, attachment = startAttachment }
  end
  local function updateBeam(player)
    if player.Team == LocalPlayer.Team then
      removeBeam(player)
      return
    end
    local data = beams[player]
    if not data then return end
    local character = player.Character
    if not character then
      removeBeam(player)
      return
    end
    local head = character:FindFirstChild("Head")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not head or not root then return end
    data.target.Position = head.Position + (root.CFrame.LookVector * el.distance)
    if not data.beam.Enabled then data.beam.Enabled = true end
  end
  local function setupPlayer(player)
    if player == LocalPlayer then return end
    local function onCharacter(character)
      task.wait(1)
      if not el.enabled then return end
      removeBeam(player)
      if player.Team ~= LocalPlayer.Team then
        createBeamForPlayer(player)
      end
    end
    if charConns[player] then charConns[player]:Disconnect() end
    charConns[player] = player.CharacterAdded:Connect(onCharacter)
    if player.Character then
      task.spawn(onCharacter, player.Character)
    end
  end
  function el.start()
    if el.running then return end
    el.running = true
    for _, player in ipairs(Players:GetPlayers()) do
      setupPlayer(player)
    end
    globalConns[#globalConns + 1] = Players.PlayerAdded:Connect(setupPlayer)
    globalConns[#globalConns + 1] = Players.PlayerRemoving:Connect(function(player)
      removeBeam(player)
      if charConns[player] then
        charConns[player]:Disconnect()
        charConns[player] = nil
      end
    end)
    globalConns[#globalConns + 1] = RunService.RenderStepped:Connect(function()
      for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
          if player.Team ~= LocalPlayer.Team then
            if not beams[player] then createBeamForPlayer(player) end
            updateBeam(player)
          else
            removeBeam(player)
          end
        end
      end
    end)
  end
  function el.stop()
    el.running = false
    for _, conn in ipairs(globalConns) do conn:Disconnect() end
    globalConns = {}
    for player, conn in pairs(charConns) do
      conn:Disconnect()
      charConns[player] = nil
    end
    for player in pairs(beams) do removeBeam(player) end
  end
  function el.setThickness(value)
    el.thickness = value
    for _, data in pairs(beams) do
      data.beam.Width0 = value
      data.beam.Width1 = value
    end
  end
  function el.setColor(name)
    if COLORS[name] then
      el.color = COLORS[name]
      for _, data in pairs(beams) do
        data.beam.Color = ColorSequence.new(el.color)
      end
    end
  end
  table.insert(P.UnloadHooks, el.stop)
end
do
  local P = P
  P.UnloadHooks = P.UnloadHooks or {}
  local Players = game:GetService("Players")
  local RunService = game:GetService("RunService")
  local LocalPlayer = Players.LocalPlayer
  local ae = {
    enabled = false,
    notify = nil,
    duration = 4,
    barWidth = 9,
    barHeight = 56,
    nameSize = 11,
  }
  P.AbilityEsp = ae
  local NAME_KEYS = { "Gameplay_Ability", "Ability", "AbilityName", "EquippedAbility", "CurrentAbility", "SelectedAbility",
    "Special", "SpecialName", "Style", "StyleName", "EquippedStyle", "CurrentStyle", "SelectedStyle" }
  local CHARGE_KEYS = { "Ability_Charge", "AbilityCharge" }
  local states = {}
  local notes = {}
  local noteGui, noteHolder
  local conns = {}
  local acc = 0
  local warned = false
  local everFound = false
  local function say(msg)
    if ae.notify then pcall(ae.notify, msg) end
  end
  -- maximo de carga por habilidade (confirmado pela barra do TAB)
  local maxCharge = {
    CurveSpike = 150, SteelBlock = 125, TeamSpirit = 175,
    ZeroGravitySet = 200, RedirectionJump = 200,
  }
  -- so o teto e conhecido (barra cheia com essa carga); o TAB refina depois
  local fullAt = { RollingThunder = 53 }
  local MAX_FILE = "noir_ability_max.json"
  local HttpService = game:GetService("HttpService")
  pcall(function()
    local saved = HttpService:JSONDecode(readfile(MAX_FILE))
    for k, v in pairs(saved) do
      if type(v) == "number" and v > 0 then maxCharge[k] = v end
    end
  end)
  local samples = {}
  local function onScreen(obj)
    while obj do
      if obj:IsA("GuiObject") and not obj.Visible then return false end
      if obj:IsA("ScreenGui") then return obj.Enabled end
      obj = obj.Parent
    end
    return false
  end
  local function learnFromTab()
    local board = LocalPlayer:FindFirstChild("PlayerGui")
    for _, n in ipairs({ "Interface", "Game", "Leaderboard" }) do
      board = board and board:FindFirstChild(n)
    end
    if not board or not onScreen(board) then
      samples = {}
      return
    end
    local frame = board:FindFirstChild("BGFrame")
    if not frame then return end
    for _, teamName in ipairs({ "HomeTeam", "AwayTeam" }) do
      local list = frame:FindFirstChild(teamName)
      list = list and list:FindFirstChild("BGFrame")
      list = list and list:FindFirstChild("List")
      for _, row in ipairs(list and list:GetChildren() or {}) do
        local user = row:FindFirstChild("Username")
        local bg = user and user:FindFirstChild("BGBar")
        local bar = bg and bg:FindFirstChild("Bar")
        local player = bar and Players:FindFirstChild(user.Text)
        if player then
          local ability = player:GetAttribute("Gameplay_Ability")
          local charge = player:GetAttribute("Ability_Charge")
          local scale = bar.Size.X.Scale
          if type(ability) == "string" and type(charge) == "number" and charge > 0 and scale > 0 then
            -- exige valores parados (ignora tween e linha ainda nao atualizada)
            local key = ability .. "|" .. charge .. "|" .. scale
            local s = samples[player]
            if not s or s.key ~= key then
              s = { key = key, hits = 0 }
              samples[player] = s
            end
            s.hits = s.hits + 1
            if s.hits == 4 then
              if scale >= 0.999 then
                fullAt[ability] = math.min(fullAt[ability] or charge, charge)
              elseif scale >= 0.02 or not maxCharge[ability] then
                local max = math.floor(charge / scale + 0.5)
                if maxCharge[ability] ~= max then
                  maxCharge[ability] = max
                  pcall(function() writefile(MAX_FILE, HttpService:JSONEncode(maxCharge)) end)
                end
              end
            end
          end
        end
      end
    end
  end
  local function collect(player)
    local map = {}
    local function add(k, v)
      local t = type(v)
      if (t == "string" or t == "number" or t == "boolean") and map[k] == nil then
        map[k] = v
      end
    end
    local function fromInstance(inst)
      if not inst then return end
      for k, v in pairs(inst:GetAttributes()) do add(k, v) end
      for _, c in ipairs(inst:GetChildren()) do
        if c:IsA("ValueBase") then
          pcall(function() add(c.Name, c.Value) end)
        elseif c:IsA("Folder") or c:IsA("Configuration") then
          for k, v in pairs(c:GetAttributes()) do add(k, v) end
          for _, cc in ipairs(c:GetChildren()) do
            if cc:IsA("ValueBase") then
              pcall(function() add(cc.Name, cc.Value) end)
            end
          end
        end
      end
    end
    local char = player.Character
    fromInstance(char)
    fromInstance(char and char:FindFirstChildOfClass("Humanoid"))
    fromInstance(player)
    return map
  end
  local function readInfo(player)
    local map = collect(player)
    local name
    for _, k in ipairs(NAME_KEYS) do
      if type(map[k]) == "string" and map[k] ~= "" then name = map[k] break end
    end
    if not name then
      for k, v in pairs(map) do
        local l = k:lower()
        if type(v) == "string" and v ~= "" and (l:find("ability") or l:find("special")) then
          name = v
          break
        end
      end
    end
    local raw
    local char = player.Character
    local sources = { player, char, char and char:FindFirstChildOfClass("Humanoid") }
    for i = 1, 3 do
      local inst = sources[i]
      if inst then
        for _, k in ipairs(CHARGE_KEYS) do
          local v = inst:GetAttribute(k)
          if v == nil then
            local obj = inst:FindFirstChild(k)
            if obj and obj:IsA("ValueBase") then v = obj.Value end
          end
          if type(v) == "number" then raw = v break end
        end
      end
      if raw then break end
    end
    local progress, unknown
    if raw then
      local max = name and maxCharge[name]
      if max then
        progress = math.clamp(raw / max, 0, 1)
      elseif raw <= 0 then
        progress = 0
      elseif name and fullAt[name] and raw >= fullAt[name] then
        progress = 1
      else
        unknown = true
      end
    end
    local ready = progress ~= nil and progress >= 0.999
    if name or raw then everFound = true end
    return name, progress, ready, unknown
  end
  local function ensureNoteGui()
    if noteGui and noteGui.Parent then return end
    noteGui = Instance.new("ScreenGui")
    noteGui.Name = P.RandName()
    noteGui.ResetOnSpawn = false
    noteGui.IgnoreGuiInset = true
    noteGui.DisplayOrder = 9998
    P.SafeParent(noteGui)
    pcall(function() P.TrackGui(noteGui) end)
    noteHolder = Instance.new("Frame")
    noteHolder.BackgroundTransparency = 1
    noteHolder.AnchorPoint = Vector2.new(1, 0)
    noteHolder.Position = UDim2.new(1, -10, 0, 10)
    noteHolder.Size = UDim2.fromOffset(210, 300)
    noteHolder.Parent = noteGui
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 3)
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = noteHolder
  end
  local function pushNote(text)
    ensureNoteGui()
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 20)
    frame.BackgroundColor3 = Color3.fromRGB(8, 8, 14)
    frame.BackgroundTransparency = 0.25
    frame.BorderSizePixel = 0
    frame.Parent = noteHolder
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 5)
    corner.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1
    stroke.Parent = frame
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, -10, 1, 0)
    label.Position = UDim2.fromOffset(5, 0)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Text = text
    label.Parent = frame
    local note = { frame = frame, stroke = stroke, label = label, born = os.clock() }
    notes[#notes + 1] = note
    task.delay(math.max(ae.duration - 0.3, 0.1), function()
      if not frame.Parent then return end
      local TweenService = game:GetService("TweenService")
      local info = TweenInfo.new(0.3)
      TweenService:Create(frame, info, { BackgroundTransparency = 1 }):Play()
      TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
      TweenService:Create(stroke, info, { Transparency = 1 }):Play()
    end)
    task.delay(ae.duration, function()
      for i = #notes, 1, -1 do
        if notes[i] == note then table.remove(notes, i) end
      end
      if frame then frame:Destroy() end
    end)
  end
  local function noteStep()
    for _, n in ipairs(notes) do
      if n.label and n.label.Parent then
        n.label.TextColor3 = Color3.new(1, 1, 1)
        n.stroke.Color = Color3.fromRGB(200, 200, 200)
      end
    end
  end
  local function destroyState(player)
    local st = states[player]
    if st then
      if st.gui then st.gui:Destroy() end
      states[player] = nil
    end
  end
  local function applyLayout(st)
    local nameH = ae.nameSize + 4
    local barY = nameH + 4
    local pctSize = math.max(9, ae.nameSize - 1)
    local pctY = barY + ae.barHeight + 2
    st.gui.Size = UDim2.fromOffset(math.max(90, ae.nameSize * 9), pctY + pctSize + 4)
    st.nameLabel.Size = UDim2.new(1, 0, 0, nameH)
    st.nameLabel.TextSize = ae.nameSize
    st.bar.Position = UDim2.new(0.5, 0, 0, barY)
    st.bar.Size = UDim2.fromOffset(ae.barWidth, ae.barHeight)
    st.pctLabel.Position = UDim2.new(0, 0, 0, pctY)
    st.pctLabel.Size = UDim2.new(1, 0, 0, pctSize + 2)
    st.pctLabel.TextSize = pctSize
  end
  function ae.refresh()
    for _, st in pairs(states) do
      if st.gui and st.gui.Parent then applyLayout(st) end
    end
  end
  local function createState(player, char)
    local adornee = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
    if not adornee then return nil end
    local gui = Instance.new("BillboardGui")
    gui.Name = P.RandName()
    gui.Adornee = adornee
    gui.AlwaysOnTop = true
    gui.Size = UDim2.fromOffset(70, 90)
    gui.StudsOffset = Vector3.new(-3.2, 0.3, 0)
    gui.MaxDistance = 400
    gui.Parent = adornee
    local nameLabel = Instance.new("TextLabel")
    nameLabel.BackgroundTransparency = 1
    nameLabel.Size = UDim2.new(1, 0, 0, 14)
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 11
    nameLabel.TextColor3 = Color3.new(1, 1, 1)
    nameLabel.TextStrokeTransparency = 0.3
    nameLabel.Text = "?"
    nameLabel.Parent = gui
    local bar = Instance.new("Frame")
    bar.AnchorPoint = Vector2.new(0.5, 0)
    bar.Position = UDim2.new(0.5, 0, 0, 18)
    bar.Size = UDim2.fromOffset(9, 56)
    bar.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
    bar.BorderSizePixel = 0
    bar.Parent = gui
    local barStroke = Instance.new("UIStroke")
    barStroke.Thickness = 1.5
    barStroke.Color = Color3.new(0, 0, 0)
    barStroke.Parent = bar
    local fill = Instance.new("Frame")
    fill.AnchorPoint = Vector2.new(0, 1)
    fill.Position = UDim2.new(0, 0, 1, 0)
    fill.Size = UDim2.new(1, 0, 0, 0)
    fill.BorderSizePixel = 0
    fill.BackgroundColor3 = Color3.fromRGB(60, 160, 255)
    fill.Parent = bar
    local pctLabel = Instance.new("TextLabel")
    pctLabel.BackgroundTransparency = 1
    pctLabel.Position = UDim2.new(0, 0, 0, 76)
    pctLabel.Size = UDim2.new(1, 0, 0, 12)
    pctLabel.Font = Enum.Font.GothamBold
    pctLabel.TextSize = 11
    pctLabel.TextColor3 = Color3.new(1, 1, 1)
    pctLabel.TextStrokeTransparency = 0.3
    pctLabel.Text = "--"
    pctLabel.Parent = gui
    local st = {
      gui = gui, fill = fill, nameLabel = nameLabel, pctLabel = pctLabel, bar = bar,
      ready = false, char = char, name = nil,
    }
    applyLayout(st)
    states[player] = st
    return st
  end
  local function updatePlayer(player)
    local char = player.Character
    local enemy = player ~= LocalPlayer and player.Team ~= LocalPlayer.Team
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not enemy or not char or not hum or hum.Health <= 0 then
      destroyState(player)
      return
    end
    local st = states[player]
    if st and (st.char ~= char or not st.gui.Parent) then
      destroyState(player)
      st = nil
    end
    st = st or createState(player, char)
    if not st then return end
    local name, progress, ready, unknown = readInfo(player)
    if name then
      st.name = name
      st.nameLabel.Text = name
    end
    if progress ~= nil then
      st.fill.Size = UDim2.new(1, 0, progress, 0)
      st.pctLabel.Text = math.floor(progress * 100) .. "%"
    else
      st.fill.Size = UDim2.new(1, 0, 0, 0)
      st.pctLabel.Text = unknown and "ABRA TAB" or "--"
    end
    if ready then
      st.fill.BackgroundColor3 = Color3.new(1, 1, 1)
      st.pctLabel.Text = "PRONTA"
    else
      local p = progress or 0
      st.fill.BackgroundColor3 = Color3.fromRGB(90, 90, 90):Lerp(Color3.fromRGB(235, 235, 235), p)
    end
    if ready and not st.ready then
      pushNote(player.Name .. " - " .. (st.name or "Habilidade") .. " pronta para uso!")
    end
    st.ready = ready
  end
  function ae.start()
    if ae.running then return end
    ae.running = true
    warned = false
    everFound = false
    acc = 0
    conns[#conns + 1] = RunService.RenderStepped:Connect(function(dt)
      noteStep()
      acc = acc + dt
      if acc < 0.1 then return end
      acc = 0
      pcall(learnFromTab)
      for _, player in ipairs(Players:GetPlayers()) do
        pcall(updatePlayer, player)
      end
      if not warned and not everFound and next(states) ~= nil then
        warned = true
        task.delay(3, function()
          if ae.running and not everFound then
            say("Ability ESP: no ability data found on enemies")
          end
        end)
      end
    end)
    conns[#conns + 1] = Players.PlayerRemoving:Connect(destroyState)
  end
  function ae.stop()
    ae.running = false
    for _, c in ipairs(conns) do c:Disconnect() end
    conns = {}
    for player in pairs(states) do destroyState(player) end
    for _, n in ipairs(notes) do
      if n.frame then n.frame:Destroy() end
    end
    notes = {}
    if noteGui then
      noteGui:Destroy()
      noteGui, noteHolder = nil, nil
    end
  end
  table.insert(P.UnloadHooks, ae.stop)
end
local players, replicatedStorage, userInputService, tweenService, httpService, workspaceService,
  runService, lighting, teleportService, collectionService, replicatedFirst, soundService, v174,
  options, toggles, localPlayer2, currentCamera2, v175, v176, v177, v178, v179, v182, v183,
  v184, v185, v186, v187, v188, v189, v190, v191, v192, v193, v194, v195, v196, v197, v198,
  v199, v200, v201, v202, scoreEffect, v203, v204, v205, v206, v207, v208, v209, v210, jersey,
  v211, ball, v212, v213, v214, v215, v216, v217, v218, v219, v220, v221, v222, v223, v224,
  v225, v226, v227, v228, v231, ballService, serve, effects, doMove, stopAllEmotes,
  effect, v235, v238, f50, v243, v255, v308, v323, v329, v336, textButton2, textButton3,
  textButton4, v395, textButton5, bodyVelocity, f96, textButton6, v418, v440, v451, v495,
  noirHUBWindow, v545, v546
do
  players = game:GetService("Players")
  replicatedStorage = game:GetService("ReplicatedStorage")
  userInputService = game:GetService("UserInputService")
  tweenService = game:GetService("TweenService")
  local GuiService = game:GetService("GuiService")
  httpService = game:GetService("HttpService")
  workspaceService = game:GetService("Workspace")
  runService = game:GetService("RunService")
  lighting = game:GetService("Lighting")
  teleportService = game:GetService("TeleportService")
  collectionService = game:GetService("CollectionService")
  replicatedFirst = game:GetService("ReplicatedFirst")
  soundService = game:GetService("SoundService")
  local function f1()
    local TypeName = type(getgenv) == "function" and getgenv() or _G
    local GetFenv = getfenv(1)
    local v2 = {}
    local function f2(p1)
      for index, value in ipairs({ GetFenv, TypeName, _G }) do
        local Value = value
        local v4, v5 = pcall(function() return Value[p1] end)
        if v4 and type(v5) == "function" then
          return v5
        end
      end
      return nil
    end
    local function f3(p2)
      local v6, v7 = pcall(function() return GetFenv[p2] or TypeName[p2] end)
      if v6 and type(v7) == "table" then
        return v7
      end
      return nil
    end
    local function f4(p3, p4)
      if not p4 then
        table.insert(v2, p3)
        return
      end
      pcall(function() TypeName[p3] = p4 end)
      pcall(function() GetFenv[p3] = p4 end)
    end
    local f2_2 = f2("getconnections") or f2("get_signal_cons")
    f4("getconnections", f2_2)
    local f2_3 = f2("firesignal") or f2("fire_signal")
    local v10
    if f2_3 and f2_2 then
      local BindableEvent = Instance.new("BindableEvent")
      v10 = false
      BindableEvent.Event:Connect(function() v10 = true end)
      pcall(f2_3, BindableEvent.Event, true)
      task.wait(0.1)
      BindableEvent:Destroy()
      if not v10 then
        f2_3 = nil
      end
    end
    local f2_4 = f2("request") or f2("http_request")
    if not f2_4 then
      local f3_2 = f3("syn") or f3("http") or f3("fluxus")
      f2_4 = f3_2 and f3_2.f2_4
    end
    f4("httpGet", function(p6)
      local v11, v12 = pcall(function() return game:HttpGet(p6) end)
      if v11 and type(v12) == "string" and #v12 > 0 then
        return v12
      elseif f2_4 then
        local v13, v14 = pcall(f2_4, { Url = p6, Method = "GET" })
        if v13 and type(v14) == "table" and type(v14.Body) == "string" then
          return v14.Body
        end
        error("NoirMenu: no working HTTP method for " .. tostring(p6), 0)
        return
      else
        error("NoirMenu: no working HTTP method for " .. tostring(p6), 0)
        return
      end
    end)
    local f2_5 = f2("gethui") or f2("get_hidden_gui")
    local f2_6 = f2("protect_gui")
    if not f2_6 then
      local f3_3 = f3("syn")
      f2_6 = f3_3 and f3_3.protect_gui
    end
    f4("hidegui", function(p7)
      pcall(function() P.TrackGui(p7) end)
      if f2_6 then
        pcall(f2_6, p7)
      end
      if f2_5 then
        local v16, v17 = pcall(f2_5)
        if v16 and typeof(v17) == "Instance" then
          p7.Parent = v17
          return
        end
      end
      local v18, v19 = pcall(game.GetService, game, "CoreGui")
      if v18 and v19 then
        if pcall(function() p7.Parent = v19 end) then
          return
        end
        p7.Parent = players.LocalPlayer:WaitForChild("PlayerGui")
        return
      end
      p7.Parent = players.LocalPlayer:WaitForChild("PlayerGui")
    end)
    if #v2 > 0 then
      warn("NoirMenu: this executor has no " .. table.concat(v2, ", ")
        .. " - features that need them stay off")
    end
  end
  f1()
  local TypeName_2 = type(getgenv) == "function" and getgenv() or _G
  local RawValue = rawget(TypeName_2, "NOIR_SESSION") or TypeName_2.NOIR_SESSION
  local TypeName_3 = type(RawValue) == "table" and RawValue.TypeName_3 or nil
  if type(RawValue) == "table" and type(RawValue.unload) == "function" then
    pcall(RawValue.unload)
  end
  local v20 = P.ncMT()
  local v21 = v20 and rawget(v20, "__namecall")
  local v22 = {}
  v22.TypeName_3 = TypeName_3
  function v22.unload()
    if v22.unloading then return end
    v22.unloading = true
    if v22.TypeName_3 and v22.TypeName_3.inventory then
      pcall(function()
        local Module = require(replicatedStorage.Packages.Knit).GetController("InventoryController")
        if Module and Module.Inventory then
          Module.Inventory:set(v22.TypeName_3.inventory)
        end
      end)
    end
    if v22.ui and v22.ui.Unload then
      pcall(function() v22.ui:Unload() end)
    end
    for index3, value3 in ipairs(v22.links or {}) do
      local Value3 = value3
      pcall(function() Value3:Disconnect() end)
    end
    pcall(function()
      local v24 = {}
      for index4, value4 in ipairs(v22.tags or {}) do
        v24[value4] = true
      end
      if not next(v24) then
        return
      else
        local v25 = {}
        if type(gethui) == "function" then
          local v26, v27 = pcall(gethui)
          if v26 and v27 then
            table.insert(v25, v27)
          end
        end
        local Game = game
        table.insert(v25, Game:GetService("CoreGui"))
        if workspace.CurrentCamera then
          table.insert(v25, workspace.CurrentCamera)
        end
        if players.LocalPlayer then
          local PlayerGui = players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
          if PlayerGui then
            table.insert(v25, PlayerGui)
          end
        end
        for index6, value6 in ipairs(workspace:GetChildren()) do
          if value6:IsA("Model") and value6.Name:match("^CLIENT_BALL_%d+$") then
            for index7, value7 in ipairs(value6:GetChildren()) do
              if v24[value7.Name] then
                value7:Destroy()
              end
            end
          end
        end
        for index8, value8 in ipairs(players:GetPlayers()) do
          if value8.Character then
            for index9, value9 in ipairs(value8.Character:GetChildren()) do
              if v24[value9.Name] then
                value9:Destroy()
              end
            end
          end
        end
        return
      end
    end)
    if v20 and v21 then
      pcall(setreadonly, v20, false)
      v20.__namecall = v21
      pcall(setreadonly, v20, true)
    end
  end
  v22.links = {}
  v22.tags = {}
  TypeName_2.NOIR_SESSION = v22
  local function f5()
    local LocalPlayer = players.LocalPlayer
    local v29 = P.mkTheme(0.915)
    local UDim_2 = UDim.new(1, 0)
    local TweenInfo_2 = TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local v30 = {
      Options = {},
      Toggles = {},
      Theme = v29,
      CornerRadius = 12,
      ForceCheckbox = false,
      ShowToggleFrameInKeybinds = true,
      NotifySide = "Right",
      Unloaded = false,
      ToggleKeybind = nil,
      DefaultToggleKey = "RightShift",
    }
    local v31 = {}
    local v32 = {}
    local v33 = {}
    local v34 = {}
    local v35 = "NoirMenu"
    local function f6(p8, p9, p10)
      local Instance_2 = Instance.new(p8)
      for key, value10 in pairs(p9) do
        Instance_2[key] = value10
      end
      if p10 then
        Instance_2.Parent = p10
      end
      return Instance_2
    end
    local function f7(p11, cornerRadius, p12)
      local f6_2 = f6("UICorner", { CornerRadius = cornerRadius }, p11)
      if p12 then
        table.insert(v32, f6_2)
      end
      return f6_2
    end
    local function f8(p13, p14, p15, p16)
      return f6("UIStroke", {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        LineJoinMode = Enum.LineJoinMode.Round,
        Color = p14 or v29.Line,
        Thickness = p15 or 1,
        Transparency = p16 or 0,
      }, p13)
    end
    local function f9(p17, p18, p19, p20, p21)
      return f6("UIPadding", {
        PaddingLeft = UDim.new(0, p18 or 0),
        PaddingRight = UDim.new(0, p19 or 0),
        PaddingTop = UDim.new(0, p20 or 0),
        PaddingBottom = UDim.new(0, p21 or 0),
      }, p17)
    end
    local function f10(p22, p23, p24)
      return f6("UIListLayout", {
        FillDirection = p24 or Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, p23 or 0),
      }, p22)
    end
    local function f11(p25, p26, p27)
      local New = tweenService:Create(p25, p27 and TweenInfo.new(
        p27, Enum.EasingStyle.Quart, Enum.EasingDirection.Out
      ) or TweenInfo_2, p26)
      New:Play()
      return New
    end
    local function f12(p28, p29)
      local Connection = p28:Connect(p29)
      table.insert(v31, Connection)
      return Connection
    end
    local function f13()
      return string.char(
        math.random(97, 122), math.random(97, 122), math.random(97, 122), math.random(97, 122)
      ) .. tostring(math.random(100000, 999999))
    end
    local f6_3 = f6("ScreenGui", {
      Name = f13(),
      ResetOnSpawn = false,
      IgnoreGuiInset = true,
      AutoLocalize = false,
      ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
      DisplayOrder = 9999,
    })
    local v38 = false
    if type(hidegui) == "function" then
      v38 = pcall(hidegui, f6_3)
    end
    if not v38 or not f6_3.Parent then
      f6_3.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    pcall(function() userInputService.MouseIconEnabled = true end)
    local f6_4 = f6("Frame", {
      BackgroundColor3 = v29.Raised,
      BorderSizePixel = 0,
      AutomaticSize = Enum.AutomaticSize.XY,
      Size = UDim2.fromOffset(0, 0),
      Visible = false,
      ZIndex = 190,
    }, f6_3)
    f7(f6_4, UDim.new(0, 8))
    f8(f6_4, v29.Line, 1)
    f9(f6_4, 10, 10, 7, 7)
    local f6_5 = f6("TextLabel", {
      BackgroundTransparency = 1,
      AutomaticSize = Enum.AutomaticSize.XY,
      Font = Enum.Font.GothamMedium,
      TextSize = 12,
      TextColor3 = v29.Text,
      TextXAlignment = Enum.TextXAlignment.Left,
      Text = "",
      ZIndex = 191,
    }, f6_4)
    local f6_6 = f6("Frame", {
      AnchorPoint = Vector2.new(1, 0),
      Position = UDim2.new(1, -18, 0, 18),
      Size = UDim2.fromOffset(280, 0),
      AutomaticSize = Enum.AutomaticSize.Y,
      BackgroundTransparency = 1,
      ZIndex = 180,
    }, f6_3)
    f10(f6_6, 8)
    local f6_7 = f6("Frame", {
      Position = UDim2.fromOffset(24, 120),
      Size = UDim2.fromOffset(190, 0),
      AutomaticSize = Enum.AutomaticSize.Y,
      BackgroundColor3 = v29.Panel,
      BorderSizePixel = 0,
      Visible = false,
      ZIndex = 60,
    }, f6_3)
    f7(f6_7, UDim.new(0, v30.CornerRadius), true)
    f8(f6_7, v29.LineSoft, 1)
    f9(f6_7, 12, 12, 10, 12)
    f10(f6_7, 6)
    f6("TextLabel", {
      Size = UDim2.new(1, 0, 0, 16),
      BackgroundTransparency = 1,
      Font = Enum.Font.GothamBold,
      TextSize = 12,
      TextColor3 = v29.Text,
      TextXAlignment = Enum.TextXAlignment.Left,
      Text = "Keybinds",
      LayoutOrder = 0,
      ZIndex = 61,
    }, f6_7)
    local f6_8 = f6("Frame", {
      Size = UDim2.new(1, 0, 0, 0),
      AutomaticSize = Enum.AutomaticSize.Y,
      BackgroundTransparency = 1,
      LayoutOrder = 1,
      ZIndex = 61,
    }, f6_7)
    f10(f6_8, 4)
    v30.KeybindFrame = f6_7
    v30.Root = f6_3
    local function f14()
      return userInputService:GetMouseLocation() + Vector2.new(0, GuiService:GetGuiInset().Y)
    end
    local function f15(p30, p31)
      if not p31 or p31 == "" then
        return
      end
      f12(p30.MouseEnter, function()
        f6_5.Text = p31
        local f14_2 = f14()
        f6_4.Position = UDim2.fromOffset(f14_2.X + 16, f14_2.Y + 18)
        f6_4.Visible = true
      end)
      f12(p30.MouseMoved, function()
        if f6_4.Visible then
          local f14_3 = f14()
          f6_4.Position = UDim2.fromOffset(f14_3.X + 16, f14_3.Y + 18)
        end
      end)
      f12(p30.MouseLeave, function() f6_4.Visible = false end)
    end
    function v30:Notify(p32, p33)
      local P33 = p33
      local P32 = p32
      if type(p32) == "table" then
        P32 = p32.Description or p32.Title or p32.Text or ""
        P33 = P33 or p32.Time
      end
      local f6_9 = f6("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = v29.Raised,
        BorderSizePixel = 0,
        BackgroundTransparency = 1,
        ZIndex = 181,
      }, f6_6)
      f7(f6_9, UDim.new(0, 10))
      local f8_2 = f8(f6_9, v29.Line, 1, 1)
      f9(f6_9, 12, 12, 10, 10)
      local f6_10 = f6("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextColor3 = v29.Text,
        TextTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = tostring(P32),
        ZIndex = 182,
      }, f6_9)
      f11(f6_9, { BackgroundTransparency = 0 })
      f11(f8_2, { Transparency = 0 })
      f11(f6_10, { TextTransparency = 0 })
      task.delay(P33 or 4, function()
        if not f6_9.Parent then
          return
        end
        f11(f6_9, { BackgroundTransparency = 1 })
        f11(f8_2, { Transparency = 1 })
        f11(f6_10, { TextTransparency = 1 })
        task.wait(0.24)
        f6_9:Destroy()
      end)
    end
    function v30:SetNotifySide(p34)
      v30.NotifySide = p34
      if p34 == "Left" then
        f6_6.AnchorPoint = Vector2.new(0, 0)
        f6_6.Position = UDim2.new(0, 18, 0, 18)
      else
        f6_6.AnchorPoint = Vector2.new(1, 0)
        f6_6.Position = UDim2.new(1, -18, 0, 18)
      end
    end
    local function f16()
      for index10, value11 in ipairs(f6_8:GetChildren()) do
        if value11:IsA("Frame") then
          value11:Destroy()
        end
      end
      local count = 0
      for index11, value12 in ipairs(v33) do
        if not value12.NoUI and value12.Value and value12.Value ~= "" then
          count = count + 1
          local f6_11 = f6("Frame", {
            Size = UDim2.new(1, 0, 0, 20),
            BackgroundTransparency = 1,
            LayoutOrder = count,
            ZIndex = 62,
          }, f6_8)
          f6("TextLabel", {
            Size = UDim2.new(1, -54, 1, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextColor3 = v29.SubText,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = value12.Label,
            ZIndex = 62,
          }, f6_11)
          local f6_12 = f6("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(52, 18),
            BackgroundColor3 = v29.Sunken,
            BorderSizePixel = 0,
            ZIndex = 62,
          }, f6_11)
          f7(f6_12, UDim_2)
          f8(f6_12, v29.Line, 1)
          f6("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = v29.Accent,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = value12.Value,
            ZIndex = 63,
          }, f6_12)
        end
      end
    end
    local function f17(p35, p36)
      local v52 = false
      local position, position2
      local function stopDrag()
        if not v52 then return end
        v52 = false
        if p36 == v30.WindowFrame then
          v30.WindowDragging = false
          if v30.ClampWindow then task.defer(v30.ClampWindow) end
        end
      end
      f12(p35.InputBegan, function(p37)
        if p37.UserInputType == Enum.UserInputType.MouseButton1
          or p37.UserInputType == Enum.UserInputType.Touch then
          v52 = true
          position = p37.Position
          position2 = p36.Position
          if p36 == v30.WindowFrame then v30.WindowDragging = true end
        end
      end)
      f12(p35.InputEnded, function(p38)
        if p38.UserInputType == Enum.UserInputType.MouseButton1
          or p38.UserInputType == Enum.UserInputType.Touch then
          stopDrag()
        end
      end)
      f12(userInputService.InputEnded, function(p38b)
        if p38b.UserInputType == Enum.UserInputType.MouseButton1
          or p38b.UserInputType == Enum.UserInputType.Touch then
          stopDrag()
        end
      end)
      f12(userInputService.InputChanged, function(p39)
        if not v52 then
          return
        end
        if p39.UserInputType == Enum.UserInputType.MouseMovement
          or p39.UserInputType == Enum.UserInputType.Touch then
          local v53 = p39.Position - position
          p36.Position = UDim2.new(
            position2.X.Scale, position2.X.Offset + v53.X, position2.Y.Scale,
            position2.Y.Offset + v53.Y
          )
        end
      end)
    end
    f17(f6_7, f6_7)
    local function f18(p40)
      local v54 = { Holder = p40, Order = 0 }
      local function f19(p41, p42)
        v54.Order = v54.Order + 1
        local f6_13 = f6("Frame", {
          Size = UDim2.new(1, 0, 0, p41 or 0),
          BackgroundTransparency = 1,
          LayoutOrder = v54.Order,
        }, p40)
        if p42 then
          f6_13.AutomaticSize = Enum.AutomaticSize.Y
        end
        return f6_13
      end
      local function f20(p43, text)
        return f6("TextLabel", {
          Size = UDim2.new(1, 0, 0, 15),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.SubText,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = text,
          LayoutOrder = 0,
        }, p43)
      end
      function v54:AddToggle(p44, p45)
        local P45 = p45
        P45 = P45 or {}
        local f19_2 = f19(30)
        local f6_14 = f6("TextLabel", {
          Size = UDim2.new(1, -54, 1, 0),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.SubText,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = (P45.Tag or P45.Risk)
            and ((tostring(P45.Text or p44):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
              .. ' <font size="8" color="#B4B4B4">' .. tostring(P45.Tag or "risk") .. '</font>')
            or (P45.Text or p44),
          RichText = (P45.Tag or P45.Risk) and true or false,
        }, f19_2)
        local ForceCheckbox = v30.ForceCheckbox
        local f6_15 = f6("Frame", {
          AnchorPoint = Vector2.new(1, 0.5),
          Position = UDim2.new(1, 0, 0.5, 0),
          Size = ForceCheckbox and UDim2.fromOffset(21, 21) or UDim2.fromOffset(42, 22),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
        }, f19_2)
        f7(f6_15, ForceCheckbox and UDim.new(0, 6) or UDim_2)
        local f8_3 = f8(f6_15, v29.Line, 1)
        local f6_16 = f6("Frame", {
          Position = ForceCheckbox and UDim2.fromOffset(5, 5) or UDim2.fromOffset(3, 3),
          Size = ForceCheckbox and UDim2.fromOffset(11, 11) or UDim2.fromOffset(16, 16),
          BackgroundColor3 = v29.Faint,
          BorderSizePixel = 0,
        }, f6_15)
        f7(f6_16, ForceCheckbox and UDim.new(0, 3) or UDim_2)
        if not ForceCheckbox then
          f8(f6_16, v29.Line, 1)
        end
        local f6_17 = f6("TextButton", {
          Size = UDim2.fromScale(1, 1),
          BackgroundTransparency = 1,
          Text = "",
          AutoButtonColor = false,
        }, f19_2)
        f15(f6_17, P45.Tooltip)
        local v63 = {
          Value = false,
          Type = "Toggle",
          Index = p44,
          Callbacks = {},
        }
        local function f21()
          if v63.Value then
            f11(f6_15, { BackgroundColor3 = v29.AccentSoft })
            f11(f8_3, { Color = v29.Accent })
            f11(f6_16, { BackgroundColor3 = v29.Text })
            f11(f6_14, { TextColor3 = v29.Text })
            if not ForceCheckbox then
              f11(f6_16, { Position = UDim2.fromOffset(23, 3) })
            end
          else
            f11(f6_15, { BackgroundColor3 = v29.Sunken })
            f11(f8_3, { Color = v29.Line })
            f11(f6_16, { BackgroundColor3 = v29.Faint })
            f11(f6_14, { TextColor3 = v29.SubText })
            if not ForceCheckbox then
              f11(f6_16, { Position = UDim2.fromOffset(3, 3) })
            end
          end
        end
        function v63:SetValue(p46, p47)
          v63.Value = p46 and true or false
          f21()
          if p47 then
            return
          end
          if P45.Callback then
            task.spawn(P45.Callback, v63.Value)
          end
          for index12, value13 in ipairs(v63.Callbacks) do
            task.spawn(value13, v63.Value)
          end
        end
        function v63.OnChanged(p48, p49)
          table.insert(v63.Callbacks, p49)
          task.spawn(p49, v63.Value)
          return v63
        end
        f12(f6_17.MouseButton1Click, function() v63:SetValue(not v63.Value) end)
        v63:SetValue(P45.Default and true or false, true)
        if P45.Default then
          if P45.Callback then
            task.spawn(P45.Callback, true)
          end
        end
        v63.Label = P45.Text or p44
        v30.Toggles[p44] = v63
        return v63
      end
      function v54:AddSlider(p50, p51)
        local P51 = p51
        P51 = P51 or {}
        local f19_3 = f19(44)
        f15(f19_3, P51.Tooltip)
        f6("TextLabel", {
          Size = UDim2.new(1, -70, 0, 16),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.SubText,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = P51.Text or p50,
        }, f19_3)
        local f6_18 = f6("TextLabel", {
          AnchorPoint = Vector2.new(1, 0),
          Position = UDim2.new(1, 0, 0, 0),
          Size = UDim2.fromOffset(70, 16),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamBold,
          TextSize = 12,
          TextColor3 = v29.Accent,
          TextXAlignment = Enum.TextXAlignment.Right,
          Text = "0",
        }, f19_3)
        local f6_19 = f6("Frame", {
          Position = UDim2.new(0, 0, 0, 26),
          Size = UDim2.new(1, 0, 0, 10),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
        }, f19_3)
        f7(f6_19, UDim_2)
        f8(f6_19, v29.Line, 1)
        local f6_20 = f6("Frame", {
          Size = UDim2.new(0, 0, 1, 0),
          BackgroundColor3 = v29.Accent,
          BorderSizePixel = 0,
        }, f6_19)
        f7(f6_20, UDim_2)
        local f6_21 = f6("Frame", {
          AnchorPoint = Vector2.new(0.5, 0.5),
          Position = UDim2.new(0, 0, 0.5, 0),
          Size = UDim2.fromOffset(14, 14),
          BackgroundColor3 = v29.Text,
          BorderSizePixel = 0,
          ZIndex = 3,
        }, f6_19)
        f7(f6_21, UDim_2)
        f8(f6_21, v29.Accent, 1)
        local min = P51.Min or 0
        local max = P51.Max or 100
        local v70 = 10 ^ (P51.Rounding or 0)
        local v71 = {
          Value = P51.Default or min,
          Type = "Slider",
          Index = p50,
          Min = min,
          Max = max,
          Callbacks = {},
        }
        local function f22()
          local v72 = max - min
          local Clamp = v72 > 0 and math.clamp((v71.Value - min) / v72, 0, 1) or 0
          f6_20.Size = UDim2.new(Clamp, 0, 1, 0)
          f6_21.Position = UDim2.new(Clamp, 0, 0.5, 0)
          f6_18.Text = tostring(v71.Value) .. (P51.Suffix or "")
        end
        function v71:SetValue(p52, p53)
          local ToNumber = tonumber(p52) or min
          local MathClamp = math.clamp(ToNumber, min, max)
          local MathFloor = math.floor(MathClamp * v70 + 0.5) / v70
          v71.Value = MathFloor
          f22()
          if p53 then
            return
          end
          if P51.Callback then
            task.spawn(P51.Callback, MathFloor)
          end
          for index13, value14 in ipairs(v71.Callbacks) do
            task.spawn(value14, MathFloor)
          end
        end
        function v71.OnChanged(p54, p55)
          table.insert(v71.Callbacks, p55)
          task.spawn(p55, v71.Value)
          return v71
        end
        local function f23(p56)
          local X = f6_19.AbsoluteSize.X
          if X <= 0 then
            return
          end
          v71:SetValue(min + (max - min) * math.clamp((p56 - f6_19.AbsolutePosition.X) / X, 0, 1))
        end
        local v77 = false
        f12(f6_19.InputBegan, function(p57)
          if p57.UserInputType == Enum.UserInputType.MouseButton1
            or p57.UserInputType == Enum.UserInputType.Touch then
            v77 = true
            f11(f6_21, { Size = UDim2.fromOffset(18, 18) })
            f23(p57.Position.X)
          end
        end)
        f12(userInputService.InputEnded, function(p58)
          if p58.UserInputType == Enum.UserInputType.MouseButton1
            or p58.UserInputType == Enum.UserInputType.Touch then
            if v77 then
              v77 = false
              f11(f6_21, { Size = UDim2.fromOffset(14, 14) })
            end
          end
        end)
        f12(userInputService.InputChanged, function(p59)
          if v77
            and (p59.UserInputType == Enum.UserInputType.MouseMovement
              or p59.UserInputType == Enum.UserInputType.Touch) then
            f23(p59.Position.X)
          end
        end)
        v71:SetValue(P51.Default or min, true)
        if P51.Default ~= nil and P51.Callback then
          task.spawn(P51.Callback, v71.Value)
        end
        v30.Options[p50] = v71
        return v71
      end
      function v54:AddDropdown(p60, p61)
        local P61 = p61
        P61 = P61 or {}
        local f19_4 = f19(0, true)
        f10(f19_4, 6)
        f15(f19_4, P61.Tooltip)
        f20(f19_4, P61.Text or p60)
        local f6_22 = f6("TextButton", {
          Size = UDim2.new(1, 0, 0, 30),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.Text,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = "",
          AutoButtonColor = false,
          LayoutOrder = 1,
        }, f19_4)
        f7(f6_22, UDim_2)
        local f8_4 = f8(f6_22, v29.Line, 1)
        f9(f6_22, 14, 30, 0, 0)
        local f6_23 = f6("TextLabel", {
          AnchorPoint = Vector2.new(1, 0.5),
          Position = UDim2.new(1, -12, 0.5, 0),
          Size = UDim2.fromOffset(12, 12),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamBold,
          TextSize = 12,
          TextColor3 = v29.Faint,
          Text = ">",
          Rotation = 90,
        }, f6_22)
        local f6_24 = f6("Frame", {
          Size = UDim2.new(1, 0, 0, 0),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          Visible = false,
          LayoutOrder = 2,
          ClipsDescendants = true,
        }, f19_4)
        f7(f6_24, UDim.new(0, 10))
        f8(f6_24, v29.Line, 1)
        local f6_25 = f6("ScrollingFrame", {
          Size = UDim2.fromScale(1, 1),
          BackgroundTransparency = 1,
          BorderSizePixel = 0,
          CanvasSize = UDim2.new(),
          AutomaticCanvasSize = Enum.AutomaticSize.Y,
          ScrollBarThickness = 2,
          ScrollBarImageColor3 = v29.Line,
          ScrollingDirection = Enum.ScrollingDirection.Y,
        }, f6_24)
        f10(f6_25, 3)
        f9(f6_25, 5, 7, 5, 5)
        local v85 = {
          Value = nil,
          Type = "Dropdown",
          Index = p60,
          Values = P61.Values or {},
          Callbacks = {},
          Open = false,
        }
        local v86 = {}
        local function f24()
          f6_22.Text = tostring(v85.Value or "--")
          for key2, value15 in pairs(v86) do
            if key2 == v85.Value then
              f11(value15.Frame, { BackgroundColor3 = v29.AccentSoft })
              f11(value15.Edge, { Transparency = 0, Color = v29.Accent })
              f11(value15.Label, { TextColor3 = v29.Text })
            else
              f11(value15.Frame, { BackgroundColor3 = v29.Raised })
              f11(value15.Edge, { Transparency = 1, Color = v29.Line })
              f11(value15.Label, { TextColor3 = v29.SubText })
            end
          end
        end
        function v85:SetValue(p62, p63)
          v85.Value = p62
          f24()
          if p63 then
            return
          end
          if P61.Callback then
            task.spawn(P61.Callback, p62)
          end
          for index14, value16 in ipairs(v85.Callbacks) do
            task.spawn(value16, p62)
          end
        end
        function v85.OnChanged(p64, p65)
          table.insert(v85.Callbacks, p65)
          task.spawn(p65, v85.Value)
          return v85
        end
        local function f25()
          v85.Open = false
          f6_24.Visible = false
          f6_24.Size = UDim2.new(1, 0, 0, 0)
          f11(f6_23, { Rotation = 90 })
          f11(f8_4, { Color = v29.Line })
        end
        function v85:SetValues(p66)
          v85.Values = p66 or {}
          v86 = {}
          for index15, value17 in ipairs(f6_25:GetChildren()) do
            if value17:IsA("TextButton") then
              value17:Destroy()
            end
          end
          for index16, value18 in ipairs(v85.Values) do
            local Value18 = value18
            local f6_26 = f6("TextButton", {
              Size = UDim2.new(1, 0, 0, 26),
              BackgroundColor3 = v29.Raised,
              BorderSizePixel = 0,
              Font = Enum.Font.GothamMedium,
              TextSize = 12,
              TextColor3 = v29.SubText,
              TextXAlignment = Enum.TextXAlignment.Left,
              TextTruncate = Enum.TextTruncate.AtEnd,
              Text = "",
              AutoButtonColor = false,
              LayoutOrder = index16,
            }, f6_25)
            f7(f6_26, UDim_2)
            local f8_5 = f8(f6_26, v29.Line, 1, 1)
            local UDim2_2 = UDim2.new(1, -24, 1, 0)
            local UDim2_3 = UDim2.fromOffset(12, 0)
            local ToString = tostring(Value18)
            v86[Value18] = {
              Frame = f6_26,
              Edge = f8_5,
              Label = f6("TextLabel", {
                Size = UDim2_2,
                Position = UDim2_3,
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamMedium,
                TextSize = 12,
                TextColor3 = v29.SubText,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Text = ToString,
              }, f6_26),
            }
            f12(f6_26.MouseButton1Click, function()
              v85:SetValue(Value18)
              f25()
            end)
          end
          f24()
        end
        f12(f6_22.MouseButton1Click, function()
          v85.Open = not v85.Open
          if v85.Open then
            local MathClamp_2 = math.clamp(#v85.Values * 29 + 10, 36, 168)
            f6_24.Visible = true
            f6_24.Size = UDim2.new(1, 0, 0, 0)
            f11(f6_24, { Size = UDim2.new(1, 0, 0, MathClamp_2) })
            f11(f6_23, { Rotation = 270 })
            f11(f8_4, { Color = v29.Accent })
          else
            f25()
          end
        end)
        v85:SetValues(P61.Values or {})
        v85:SetValue(P61.Default, true)
        if P61.Default ~= nil and P61.Callback then
          task.spawn(P61.Callback, P61.Default)
        end
        v30.Options[p60] = v85
        return v85
      end
      function v54:AddInput(p67, p68)
        local P68 = p68
        P68 = P68 or {}
        local f19_5 = f19(0, true)
        f10(f19_5, 6)
        f15(f19_5, P68.Tooltip)
        f20(f19_5, P68.Text or p67)
        local UDim2_4 = UDim2.new(1, 0, 0, 30)
        local f6_27 = f6("TextBox", {
          Size = UDim2_4,
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.Text,
          PlaceholderColor3 = v29.Faint,
          PlaceholderText = P68.Placeholder or "",
          TextXAlignment = Enum.TextXAlignment.Left,
          ClearTextOnFocus = false,
          Text = P68.Default or "",
          LayoutOrder = 1,
        }, f19_5)
        f7(f6_27, UDim_2)
        local f8_6 = f8(f6_27, v29.Line, 1)
        f9(f6_27, 14, 14, 0, 0)
        local v94 = {
          Value = P68.Default or "",
          Type = "Input",
          Index = p67,
          Callbacks = {},
        }
        local function f26(p69)
          v94.Value = p69
          if P68.Callback then
            task.spawn(P68.Callback, p69)
          end
          for index17, value19 in ipairs(v94.Callbacks) do
            task.spawn(value19, p69)
          end
        end
        function v94:SetValue(p70, p71)
          local ToString_2 = tostring(p70 or "")
          f6_27.Text = ToString_2
          if p71 then
            v94.Value = ToString_2
            return
          end
          f26(ToString_2)
        end
        function v94.OnChanged(p72, p73)
          table.insert(v94.Callbacks, p73)
          task.spawn(p73, v94.Value)
          return v94
        end
        f12(f6_27.Focused, function() f11(f8_6, { Color = v29.Accent }) end)
        f12(f6_27.FocusLost, function()
          f11(f8_6, { Color = v29.Line })
          local Text = f6_27.Text
          if P68.Numeric and Text ~= "" and not tonumber(Text) then
            f6_27.Text = v94.Value
            return
          end
          f26(Text)
        end)
        if not P68.Finished then
          f12(f6_27:GetPropertyChangedSignal("Text"), function()
            if f6_27:IsFocused() then
              local Text_2 = f6_27.Text
              if P68.Numeric and Text_2 ~= "" and not tonumber(Text_2) then
                return
              end
              f26(Text_2)
              return
            end
          end)
        end
        v30.Options[p67] = v94
        return v94
      end
      function v54:AddTextBox(p74, p75)
        local P75 = p75
        P75 = P75 or {}
        local f19_6 = f19(0, true)
        f10(f19_6, 6)
        f15(f19_6, P75.Tooltip)
        f20(f19_6, P75.Text or p74)
        local f6_28 = f6("Frame", {
          Size = UDim2.new(1, 0, 0, P75.Height or 140),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          LayoutOrder = 1,
        }, f19_6)
        f7(f6_28, UDim.new(0, 10))
        local f8_7 = f8(f6_28, v29.Line, 1)
        local f6_29 = f6("TextBox", {
          Size = UDim2.fromScale(1, 1),
          BackgroundTransparency = 1,
          Font = Enum.Font.Code,
          TextSize = 12,
          TextColor3 = v29.Text,
          PlaceholderColor3 = v29.Faint,
          PlaceholderText = P75.Placeholder or "",
          TextXAlignment = Enum.TextXAlignment.Left,
          TextYAlignment = Enum.TextYAlignment.Top,
          ClearTextOnFocus = false,
          MultiLine = true,
          TextWrapped = false,
          Text = P75.Default or "",
        }, f6_28)
        f9(f6_29, 12, 12, 10, 10)
        local v101 = {
          Value = P75.Default or "",
          Type = "TextBox",
          Index = p74,
          Callbacks = {},
        }
        local function f27(p76)
          v101.Value = p76
          if P75.Callback then
            task.spawn(P75.Callback, p76)
          end
          for index18, value20 in ipairs(v101.Callbacks) do
            task.spawn(value20, p76)
          end
        end
        function v101:SetValue(p77, p78)
          local ToString_3 = tostring(p77 or "")
          f6_29.Text = ToString_3
          if p78 then
            v101.Value = ToString_3
            return
          end
          f27(ToString_3)
        end
        function v101:GetValue()
          return f6_29.Text
        end
        function v101.OnChanged(p79, p80)
          table.insert(v101.Callbacks, p80)
          return v101
        end
        f12(f6_29.Focused, function() f11(f8_7, { Color = v29.Accent }) end)
        f12(f6_29.FocusLost, function() f11(f8_7, { Color = v29.Line }) end)
        if not P75.Finished then
          f12(f6_29:GetPropertyChangedSignal("Text"), function()
            if f6_29:IsFocused() then
              f27(f6_29.Text)
            end
          end)
        end
        v30.Options[p74] = v101
        return v101
      end
      function v54:AddButton(p81, p82)
        local text5, func
        if type(p81) == "table" then
          text5 = p81.Text
          func = p81.Func or p81.Callback
        else
          func = p82
          text5 = p81
        end
        local f19_7 = f19(32)
        local f6_30 = f6("TextButton", {
          Size = UDim2.fromScale(1, 1),
          BackgroundColor3 = v29.Raised,
          BorderSizePixel = 0,
          Font = Enum.Font.GothamBold,
          TextSize = 12,
          TextColor3 = v29.Text,
          Text = text5 or "Button",
          AutoButtonColor = false,
        }, f19_7)
        f7(f6_30, UDim_2)
        local f8_8 = f8(f6_30, v29.Line, 1)
        f12(f6_30.MouseEnter, function()
          f11(f6_30, { BackgroundColor3 = v29.AccentSoft })
          f11(f8_8, { Color = v29.Accent })
        end)
        f12(f6_30.MouseLeave, function()
          f11(f6_30, { BackgroundColor3 = v29.Raised })
          f11(f8_8, { Color = v29.Line })
        end)
        f12(f6_30.MouseButton1Click, function()
          f11(f6_30, { BackgroundColor3 = v29.Accent }, 0.08)
          task.delay(0.1, function() f11(f6_30, { BackgroundColor3 = v29.Raised }) end)
          if func then
            task.spawn(func)
          end
        end)
        local v106 = { Instance = f6_30 }
        function v106:SetText(text6)
          f6_30.Text = text6
        end
        return v106
      end
      function v54:AddDivider()
        local f19_8 = f19(9)
        local f6_31 = f6("Frame", {
          AnchorPoint = Vector2.new(0, 0.5),
          Position = UDim2.new(0, 0, 0.5, 0),
          Size = UDim2.new(1, 0, 0, 1),
          BackgroundColor3 = v29.LineSoft,
          BorderSizePixel = 0,
        }, f19_8)
        f7(f6_31, UDim_2)
        return { Instance = f6_31 }
      end
      function v54:AddLabel(p83, p84)
        local f19_9 = f19(0, true)
        local f6_32 = f6("TextLabel", {
          Size = UDim2.new(1, 0, 0, 0),
          AutomaticSize = Enum.AutomaticSize.Y,
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.SubText,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextWrapped = p84 and true or false,
          Text = p83 or "",
        }, f19_9)
        local v111 = { Instance = f6_32 }
        function v111:SetText(text7)
          f6_32.Text = text7
          return v111
        end
        function v111:AddKeyPicker(p85, p86)
          local P86 = p86
          P86 = P86 or {}
          f6_32.Size = UDim2.new(1, -66, 0, 0)
          local f6_33 = f6("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, 0, 0, 0),
            Size = UDim2.fromOffset(62, 22),
            BackgroundColor3 = v29.Sunken,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = v29.Accent,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = "",
            AutoButtonColor = false,
          }, f19_9)
          f7(f6_33, UDim_2)
          local f8_9 = f8(f6_33, v29.Line, 1)
          local v115 = {
            Value = P86.Default or "",
            Mode = P86.Mode or "Toggle",
            Type = "KeyPicker",
            Index = p85,
            Label = P86.Text or p83 or p85,
            NoUI = P86.NoUI and true or false,
            Active = false,
            Callbacks = {},
            Listening = false,
          }
          local function f28()
            f6_33.Text = v115.Listening and "..." or v115.Value ~= "" and v115.Value or "None"
            f11(f8_9, { Color = v115.Listening and v29.Accent or v29.Line })
          end
          function v115:SetValue(p87, p88)
            local P87 = p87
            if type(P87) == "table" then
              v115.Mode = P87[2] or v115.Mode
              P87 = P87[1]
            end
            v115.Value = tostring(P87 or "")
            f28()
            f16()
            if not p88 then
              for index19, value21 in ipairs(v115.Callbacks) do
                task.spawn(value21, v115.Value)
              end
            end
          end
          function v115.OnChanged(p89, p90)
            table.insert(v115.Callbacks, p90)
            return v115
          end
          function v115:GetState()
            return v115.Active
          end
          f12(f6_33.MouseButton1Click, function()
            v115.Listening = true
            f28()
          end)
          f12(userInputService.InputBegan, function(p91, p92)
            if v115.Listening then
              if p91.UserInputType == Enum.UserInputType.Keyboard then
                v115.Listening = false
                if p91.KeyCode == Enum.KeyCode.Backspace then
                  v115:SetValue("")
                else
                  v115:SetValue(p91.KeyCode.Name)
                end
              end
              return
            end
            if p92 or v115.Value == "" then
              return
            elseif userInputService:GetFocusedTextBox() then
              return
            elseif p91.UserInputType ~= Enum.UserInputType.Keyboard then
              return
            else
              if p91.KeyCode.Name ~= v115.Value then
                return
              end
              if v115.Mode == "Toggle" then
                v115.Active = not v115.Active
              else
                v115.Active = true
              end
              if P86.Callback then
                task.spawn(P86.Callback, v115.Active)
              end
              return
            end
          end)
          f12(userInputService.InputEnded, function(p93)
            if v115.Mode == "Hold" and p93.UserInputType == Enum.UserInputType.Keyboard
              and p93.KeyCode.Name == v115.Value then
              v115.Active = false
              if P86.Callback then
                task.spawn(P86.Callback, false)
              end
            end
          end)
          table.insert(v33, v115)
          v115:SetValue(P86.Default or "", true)
          v30.Options[p85] = v115
          return v115
        end
        return v111
      end
      return v54
    end
    local v117, v118, v119, v120, v121
    function v30:CreateWindow(p94)
      local v122 = p94 or {}
      v117 = f6("Frame", {
        Name = f13(),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(724, 516),
        BackgroundColor3 = v29.Shell,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
      }, f6_3)
      f7(v117, UDim.new(0, v30.CornerRadius), true)
      f8(v117, v29.Accent, 2)
      do
        local winStroke = v117:FindFirstChildOfClass("UIStroke")
        local grad = f6("UIGradient", {
          Rotation = 0,
          Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, v29.Accent),
            ColorSequenceKeypoint.new(0.5, v29.Line),
            ColorSequenceKeypoint.new(1, v29.Accent),
          }),
        }, winStroke)
        f12(runService.RenderStepped, function(dt)
          grad.Rotation = (grad.Rotation + dt * 45) % 360
        end)
      end
      local f6_34 = f6("UIScale", { Scale = 1 }, v117)
      local function f29()
        if not v118 then
          return
        else
          local AbsoluteSize = f6_3.AbsoluteSize
          if AbsoluteSize.X < 1 or AbsoluteSize.Y < 1 then
            local CurrentCamera = workspace.CurrentCamera
            AbsoluteSize = CurrentCamera and CurrentCamera.ViewportSize
              or Vector2.new(1280, 720)
          end
          local MathMin = math.min(1, (AbsoluteSize.X - 24) / 724, (AbsoluteSize.Y - 24) / 516)
          v118.Scale = math.clamp(math.min(v30.DPI or 1, MathMin), 0.35, 2)
          return
        end
      end
      v118 = f6_34
      v30.Refit = f29
      f12(f6_3:GetPropertyChangedSignal("AbsoluteSize"), f29)
      task.defer(f29)
      v30.WindowFrame = v117
      local function clampWindow()
        if not v117 or not v117.Parent or not v117.Visible then return end
        local gui = v117.Parent
        local view = gui.AbsoluteSize
        if view.X < 1 or view.Y < 1 then return end
        local size = v117.AbsoluteSize
        local topLeft = v117.AbsolutePosition - gui.AbsolutePosition
        local margin = 8
        local nx = math.clamp(topLeft.X, margin, math.max(margin, view.X - size.X - margin))
        local ny = math.clamp(topLeft.Y, margin, math.max(margin, view.Y - size.Y - margin))
        if math.abs(nx - topLeft.X) > 0.5 or math.abs(ny - topLeft.Y) > 0.5 then
          local pos = v117.Position
          v117.Position = UDim2.new(
            pos.X.Scale, pos.X.Offset + (nx - topLeft.X), pos.Y.Scale,
            pos.Y.Offset + (ny - topLeft.Y)
          )
        end
      end
      v30.ClampWindow = clampWindow
      f12(v117:GetPropertyChangedSignal("Visible"), function()
        if v117.Visible then
          task.defer(clampWindow)
          task.delay(0.4, clampWindow)
        end
      end)
      f12(v117:GetPropertyChangedSignal("Visible"), function()
        if v117.Visible then
          local target = v117.Position
          v117.Position = target + UDim2.fromOffset(0, 18)
          f11(v117, { Position = target }, 0.35)
        end
      end)
      f12(f6_3:GetPropertyChangedSignal("AbsoluteSize"), function()
        task.defer(clampWindow)
      end)
      task.spawn(function()
        while v117 and v117.Parent and not v30.Unloaded do
          if not v30.WindowDragging then clampWindow() end
          task.wait(0.2)
        end
      end)
      f6(
        "UIGradient", { Rotation = 90, Color = ColorSequence.new(v29.ShellTop, v29.Shell) },
        v117
      )
      local f6_35 = f6(
        "Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 }, v117
      )
      f17(f6_35, v117)
      local f6_36 = f6("ImageLabel", {
        Position = UDim2.fromOffset(16, 10),
        Size = UDim2.fromOffset(36, 36),
        BackgroundColor3 = v29.Raised,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Image = (type(v122.Icon) == "string" and v122.Icon)
          or (v122.Icon and "rbxassetid://" .. tostring(v122.Icon)) or "",
      }, f6_35)
      f7(f6_36, UDim_2)
      f8(f6_36, v29.Accent, 2)
      pcall(function()
        local PP = P
        if PP and PP.bindImage and v122.Icon == PP.image then PP.bindImage(f6_36) end
      end)
      f6("TextLabel", {
        Position = UDim2.fromOffset(62, 10),
        Size = UDim2.fromOffset(240, 16),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = v29.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = v122.Title or "Menu",
      }, f6_35)
      f6("TextLabel", {
        Position = UDim2.fromOffset(62, 28),
        Size = UDim2.fromOffset(300, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextColor3 = v29.Faint,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = v122.Footer or "",
      }, f6_35)
      local f6_37 = f6("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -18, 0.5, 0),
        Size = UDim2.fromOffset(26, 26),
        BackgroundColor3 = v29.Raised,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = v29.SubText,
        Text = "X",
        AutoButtonColor = false,
      }, f6_35)
      f7(f6_37, UDim_2)
      local f8_10 = f8(f6_37, v29.Line, 1)
      f12(f6_37.MouseEnter, function()
        f11(f6_37, { BackgroundColor3 = v29.AccentSoft })
        f11(f8_10, { Color = v29.Accent })
      end)
      f12(f6_37.MouseLeave, function()
        f11(f6_37, { BackgroundColor3 = v29.Raised })
        f11(f8_10, { Color = v29.Line })
      end)
      f12(f6_37.MouseButton1Click, function() v117.Visible = false end)
      do
        local Stats = game:GetService("Stats")
        local chip = f6("TextLabel", {
          AnchorPoint = Vector2.new(1, 0.5),
          Position = UDim2.new(1, -86, 0.5, 0),
          Size = UDim2.fromOffset(132, 22),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          Font = Enum.Font.GothamBold,
          TextSize = 10,
          TextColor3 = v29.AccentSoft,
          Text = "-- FPS   --ms",
        }, f6_35)
        f7(chip, UDim.new(1, 0))
        f8(chip, v29.Line, 1)
        if v30.ThemeListeners then
          table.insert(v30.ThemeListeners, function(theme)
            chip.BackgroundColor3 = theme.Sunken
            chip.TextColor3 = theme.AccentSoft
          end)
        end
        local frames, acc = 0, 0
        f12(runService.RenderStepped, function(dt)
          frames = frames + 1
          acc = acc + dt
          if acc < 0.5 then return end
          local fps = math.floor(frames / acc + 0.5)
          frames, acc = 0, 0
          if not v117.Visible then return end
          local ping = 0
          pcall(function()
            ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
          end)
          chip.Text = fps .. " FPS   " .. ping .. "ms"
        end)
      end
      do
        local headLine = f6("Frame", {
          Position = UDim2.fromOffset(0, 55),
          Size = UDim2.new(1, 0, 0, 2),
          BackgroundColor3 = v29.Accent,
          BorderSizePixel = 0,
        }, v117)
        f6("UIGradient", {
          Color = ColorSequence.new(v29.AccentSoft, v29.Accent),
          Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.25, 0),
            NumberSequenceKeypoint.new(0.75, 0),
            NumberSequenceKeypoint.new(1, 1),
          }),
        }, headLine)
      end
      v119 = f6("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 57),
        Size = UDim2.new(0, 170, 1, -57),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y,
      }, v117)
      f10(v119, 6)
      f9(v119, 14, 14, 14, 14)
      local f6_38 = f6("Frame", {
        Position = UDim2.fromOffset(170, 57),
        Size = UDim2.new(0, 1, 1, -57),
        BackgroundColor3 = v29.LineSoft,
        BorderSizePixel = 0,
      }, v117)
      v120 = f6("Frame", {
        Position = UDim2.fromOffset(171, 57),
        Size = UDim2.new(1, -171, 1, -57),
        BackgroundTransparency = 1,
      }, v117)
      do
        local card = f6("Frame", {
          AnchorPoint = Vector2.new(0, 1),
          Position = UDim2.new(0, 12, 1, -12),
          Size = UDim2.fromOffset(146, 64),
          BackgroundColor3 = v29.Raised,
          BorderSizePixel = 0,
          ZIndex = 3,
        }, v117)
        f7(card, UDim.new(0, 12))
        f8(card, v29.Accent, 1)
        local avatar = f6("ImageLabel", {
          Position = UDim2.fromOffset(8, 8),
          Size = UDim2.fromOffset(48, 48),
          BackgroundColor3 = v29.Sunken,
          BorderSizePixel = 0,
          ScaleType = Enum.ScaleType.Crop,
          Image = (type(v122.Icon) == "string" and v122.Icon) or "",
          ZIndex = 4,
        }, card)
        f7(avatar, UDim.new(0, 10))
        f8(avatar, v29.Accent, 1.5)
        pcall(function()
          local PP = P
          if PP and PP.bindImage and v122.Icon == PP.image then PP.bindImage(avatar) end
        end)
        f6("TextLabel", {
          Position = UDim2.fromOffset(64, 12),
          Size = UDim2.new(1, -68, 0, 16),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamBold,
          TextSize = 12,
          TextColor3 = v29.Text,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = "Noir Menu",
          ZIndex = 4,
        }, card)
        v30.EditionLabel = f6("TextLabel", {
          Position = UDim2.fromOffset(64, 30),
          Size = UDim2.new(1, -68, 0, 14),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 10,
          TextColor3 = v29.Accent,
          TextXAlignment = Enum.TextXAlignment.Left,
          Text = "Noir Edition",
          ZIndex = 4,
        }, card)
      end
      local v130 = false
      local Size = v117.Size
      local f6_39 = f6("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -50, 0.5, 0),
        Size = UDim2.fromOffset(26, 26),
        BackgroundColor3 = v29.Raised,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = v29.SubText,
        Text = "-",
        AutoButtonColor = false,
      }, f6_35)
      f7(f6_39, UDim_2)
      local f8_11 = f8(f6_39, v29.Line, 1)
      f12(f6_39.MouseEnter, function()
        f11(f6_39, { BackgroundColor3 = v29.AccentSoft })
        f11(f8_11, { Color = v29.Accent })
      end)
      f12(f6_39.MouseLeave, function()
        f11(f6_39, { BackgroundColor3 = v29.Raised })
        f11(f8_11, { Color = v29.Line })
      end)
      local function f30(p95)
        v130 = p95 and true or false
        f6_39.Text = v130 and "+" or "-"
        if not v130 then
          v119.Visible = true
          f6_38.Visible = true
          v120.Visible = true
        end
        f11(
          v117, { Size = v130 and UDim2.new(Size.X.Scale, Size.X.Offset, 0, 56) or Size }, 0.22
        )
        if v130 then
          task.delay(0.24, function()
            if v130 then
              v119.Visible = false
              f6_38.Visible = false
              v120.Visible = false
            end
          end)
        end
      end
      f12(f6_39.MouseButton1Click, function() f30(not v130) end)
      local v133 = { Instance = v117 }
      function v133.SetMinimized(p96, p97)
        f30(p97)
      end
      function v133.IsMinimized(p98)
        return v130
      end
      function v133:AddTab(text8)
        local f6_40 = f6("TextButton", {
          Size = UDim2.new(1, 0, 0, 34),
          BackgroundColor3 = v29.Panel,
          BackgroundTransparency = 1,
          BorderSizePixel = 0,
          Text = "",
          AutoButtonColor = false,
          LayoutOrder = #v34 + 1,
        }, v119)
        f7(f6_40, UDim_2)
        local f8_12 = f8(f6_40, v29.Line, 1, 1)
        local f6_41 = f6("Frame", {
          AnchorPoint = Vector2.new(0, 0.5),
          Position = UDim2.new(0, 11, 0.5, 0),
          Size = UDim2.fromOffset(3, 0),
          BackgroundColor3 = v29.Accent,
          BorderSizePixel = 0,
        }, f6_40)
        f7(f6_41, UDim_2)
        local f6_42 = f6("TextLabel", {
          Position = UDim2.fromOffset(24, 0),
          Size = UDim2.new(1, -34, 1, 0),
          BackgroundTransparency = 1,
          Font = Enum.Font.GothamMedium,
          TextSize = 12,
          TextColor3 = v29.SubText,
          TextXAlignment = Enum.TextXAlignment.Left,
          TextTruncate = Enum.TextTruncate.AtEnd,
          Text = text8,
        }, f6_40)
        local underline = f6("Frame", {
          AnchorPoint = Vector2.new(0, 1),
          Position = UDim2.new(0, 24, 1, -5),
          Size = UDim2.fromOffset(0, 1),
          BackgroundColor3 = Color3.new(1, 1, 1),
          BackgroundTransparency = 0.62,
          BorderSizePixel = 0,
        }, f6_40)
        local f6_43 = f6("Frame", {
          Size = UDim2.fromScale(1, 1),
          BackgroundTransparency = 1,
          Visible = false,
        }, v120)
        f9(f6_43, 14, 14, 14, 0)
        local f6_44 = f6("ScrollingFrame", {
          Size = UDim2.new(0.5, -7, 1, 0),
          BackgroundTransparency = 1,
          BorderSizePixel = 0,
          CanvasSize = UDim2.new(),
          AutomaticCanvasSize = Enum.AutomaticSize.Y,
          ScrollBarThickness = 2,
          ScrollBarImageColor3 = v29.Line,
          ScrollingDirection = Enum.ScrollingDirection.Y,
        }, f6_43)
        f10(f6_44, 12)
        f9(f6_44, 2, 8, 2, 16)
        local f6_45 = f6("ScrollingFrame", {
          Position = UDim2.new(0.5, 7, 0, 0),
          Size = UDim2.new(0.5, -7, 1, 0),
          BackgroundTransparency = 1,
          BorderSizePixel = 0,
          CanvasSize = UDim2.new(),
          AutomaticCanvasSize = Enum.AutomaticSize.Y,
          ScrollBarThickness = 2,
          ScrollBarImageColor3 = v29.Line,
          ScrollingDirection = Enum.ScrollingDirection.Y,
        }, f6_43)
        f10(f6_45, 12)
        f9(f6_45, 2, 8, 2, 16)
        local v141 = {
          Page = f6_43,
          Left = f6_44,
          Right = f6_45,
          Button = f6_40,
        }
        function v141:Select()
          for index20, value22 in ipairs(v34) do
            value22.Page.Visible = false
            f11(value22.Button, { BackgroundTransparency = 1 })
            f11(value22.Edge, { Transparency = 1 })
            f11(value22.Label, { TextColor3 = v29.SubText })
            f11(value22.Mark, { Size = UDim2.fromOffset(3, 0) })
            if value22.Under then f11(value22.Under, { Size = UDim2.fromOffset(0, 1) }, 0.18) end
            if value22.Label then f11(value22.Label, { Position = UDim2.fromOffset(24, 0) }, 0.2) end
          end
          f6_43.Visible = true
          f6_43.Position = UDim2.fromOffset(0, 14)
          f11(f6_43, { Position = UDim2.fromOffset(0, 0) }, 0.3)
          f11(underline, { Size = UDim2.fromOffset(math.max(16, f6_42.TextBounds.X), 1) }, 0.35)
          f11(f6_42, { Position = UDim2.fromOffset(28, 0) }, 0.2)
          f11(f6_40, { BackgroundTransparency = 0.86, BackgroundColor3 = v29.Accent })
          f11(f8_12, { Transparency = 0.45, Color = v29.Accent })
          f11(f6_42, { TextColor3 = v29.Text })
          f11(f6_41, { Size = UDim2.fromOffset(3, 16) })
          v121 = v141
        end
        local function f31(p99, p100)
          local f6_46 = f6("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = v29.Panel,
            BorderSizePixel = 0,
            LayoutOrder = #p99:GetChildren(),
          }, p99)
          f7(f6_46, UDim.new(0, v30.CornerRadius), true)
          f8(f6_46, v29.LineSoft, 1)
          f9(f6_46, 14, 14, 12, 14)
          local f6_47 = f6("Frame", {
            Size = UDim2.new(1, 0, 0, 20),
            BackgroundTransparency = 1,
            LayoutOrder = 0,
          }, f6_46)
          f7(f6("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.fromOffset(3, 13),
            BackgroundColor3 = v29.Accent,
            BorderSizePixel = 0,
          }, f6_47), UDim_2)
          f6("TextLabel", {
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -12, 1, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextColor3 = v29.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = p100 or "",
          }, f6_47)
          local f6_48 = f6("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = 1,
          }, f6_46)
          f10(f6_48, 9)
          f9(f6_48, 0, 0, 8, 0)
          f10(f6_46, 0)
          return f18(f6_48)
        end
        function v141:AddLeftGroupbox(p101)
          return f31(f6_44, p101)
        end
        function v141:AddRightGroupbox(p102)
          return f31(f6_45, p102)
        end
        f12(f6_40.MouseButton1Click, function() v141:Select() end)
        f12(f6_40.MouseEnter, function()
          if v121 ~= v141 then
            f11(f6_40, { BackgroundTransparency = 0.92, BackgroundColor3 = v29.Text })
          end
        end)
        f12(f6_40.MouseLeave, function()
          if v121 ~= v141 then
            f11(f6_40, { BackgroundTransparency = 1 })
          end
        end)
        table.insert(v34, {
          Page = f6_43,
          Button = f6_40,
          Edge = f8_12,
          Label = f6_42,
          Mark = f6_41,
          Under = underline,
        })
        if #v34 == 1 then
          v141:Select()
        end
        return v141
      end
      function v133:SetCornerRadius(p103)
        v30.CornerRadius = p103
        for index21, value23 in ipairs(v32) do
          value23.CornerRadius = UDim.new(0, p103)
        end
      end
      function v133.Toggle(p104)
        v117.Visible = not v117.Visible
      end
      v30.Window = v133
      v30:SetNotifySide(v122.NotifySide or "Right")
      v117.Visible = true
      v117.Size = UDim2.fromOffset(724, 460)
      f11(v117, { Size = UDim2.fromOffset(724, 516) }, 0.28)
      return v133
    end
    f12(userInputService.InputBegan, function(p105, p106)
      if p106 or v30.Unloaded or not v117 then
        return
      elseif p105.UserInputType ~= Enum.UserInputType.Keyboard then
        return
      elseif userInputService:GetFocusedTextBox() then
        return
      else
        local DefaultToggleKey = v30.ToggleKeybind and v30.ToggleKeybind.Value or v30.DefaultToggleKey
        if DefaultToggleKey ~= "" and p105.KeyCode.Name == DefaultToggleKey then
          v117.Visible = not v117.Visible
        end
        return
      end
    end)
    do
      local PRESETS = {}
      local ORDER = {
        { "Noir", 0 },
      }
      v30.ThemeNames = {}
      v30.ThemeListeners = {}
      v30.CurrentTheme = "Noir"
      v30.MenuTransparency = 0
      for _, item in ipairs(ORDER) do
        PRESETS[item[1]] = P.mkTheme(item[2])
        table.insert(v30.ThemeNames, item[1])
      end
      local function near(a, b)
        return math.abs(a.R - b.R) < 0.006 and math.abs(a.G - b.G) < 0.006
          and math.abs(a.B - b.B) < 0.006
      end
      local function mapColor(col, old, new)
        for key, oldColor in pairs(old) do
          if near(col, oldColor) then return new[key] end
        end
        return nil
      end
      local function recolor(inst, old, new)
        if inst:IsA("GuiObject") then
          local n = mapColor(inst.BackgroundColor3, old, new)
          if n then inst.BackgroundColor3 = n end
          if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
            local t = mapColor(inst.TextColor3, old, new)
            if t then inst.TextColor3 = t end
          end
          if inst:IsA("ScrollingFrame") then
            local s = mapColor(inst.ScrollBarImageColor3, old, new)
            if s then inst.ScrollBarImageColor3 = s end
          end
        elseif inst:IsA("UIStroke") then
          local n = mapColor(inst.Color, old, new)
          if n then inst.Color = n end
        elseif inst:IsA("UIGradient") then
          local kps = {}
          for _, kp in ipairs(inst.Color.Keypoints) do
            table.insert(
              kps, ColorSequenceKeypoint.new(kp.Time, mapColor(kp.Value, old, new) or kp.Value)
            )
          end
          inst.Color = ColorSequence.new(kps)
        end
      end
      function v30:SetTheme(name)
        local preset = PRESETS[name]
        if not preset then return end
        local old = {}
        for key, value in pairs(v29) do old[key] = value end
        for key, value in pairs(preset) do v29[key] = value end
        v30.CurrentTheme = name
        pcall(function() P.setImageTheme(name) end)
        if v30.EditionLabel then
          v30.EditionLabel.Text = name .. " Edition"
        end
        for _, inst in ipairs(f6_3:GetDescendants()) do
          pcall(recolor, inst, old, preset)
        end
        for _, fn in ipairs(v30.ThemeListeners) do
          pcall(fn, v29)
        end
      end
      local function applyAlpha(inst)
        if not inst:IsA("GuiObject") then return end
        local col = inst.BackgroundColor3
        local isSurface = near(col, v29.Shell) or near(col, v29.Panel)
          or near(col, v29.Raised) or near(col, v29.Sunken)
        if not isSurface then return end
        local base = inst:GetAttribute("PBase")
        if base == nil then
          base = inst.BackgroundTransparency
          if base >= 0.95 then return end
          inst:SetAttribute("PBase", base)
        end
        inst.BackgroundTransparency = base + (1 - base) * v30.MenuTransparency
      end
      local watching = false
      function v30:SetTransparency(alpha)
        v30.MenuTransparency = math.clamp(tonumber(alpha) or 0, 0, 0.85)
        if not v117 then return end
        applyAlpha(v117)
        for _, inst in ipairs(v117:GetDescendants()) do
          pcall(applyAlpha, inst)
        end
        if not watching then
          watching = true
          f12(v117.DescendantAdded, function(inst)
            task.defer(function()
              if v30.MenuTransparency > 0 then pcall(applyAlpha, inst) end
            end)
          end)
        end
      end
    end
    function v30:SetDPIScale(p107)
      v30.DPI = math.clamp((tonumber(p107) or 100) / 100, 0.5, 2)
      if v30.Refit then
        v30.Refit()
      elseif v118 then
        v118.Scale = v30.DPI
      end
    end
    function v30:Unload()
      v30.Unloaded = true
      for _, conn in ipairs(v31) do
        pcall(function() conn:Disconnect() end)
      end
      v31 = {}
      pcall(function() f6_3:Destroy() end)
    end
    local function f32()
      local w = rawget(_G, "writefile") or writefile
      local r = rawget(_G, "readfile") or readfile
      if type(w) ~= "function" or type(r) ~= "function" then
        return nil
      end
      local l = rawget(_G, "listfiles") or listfiles
      local ex = rawget(_G, "isfile") or isfile
      local fo = rawget(_G, "isfolder") or isfolder
      local mk = rawget(_G, "makefolder") or makefolder
      local rm = rawget(_G, "delfile") or delfile
      return {
        write = w,
        read = r,
        list = type(l) == "function" and l or nil,
        exists = type(ex) == "function" and ex or nil,
        folder = type(fo) == "function" and fo or nil,
        mkdir = type(mk) == "function" and mk or nil,
        remove = type(rm) == "function" and rm or nil,
      }
    end
    function v30:SetConfigFolder(p108)
      v35 = p108
    end
    local function f33(p109)
      if not p109.mkdir then return end
      for _, d in ipairs({ v35, v35 .. "/configs" }) do
        local has = false
        if p109.folder then
          local ok, r = pcall(p109.folder, d)
          has = ok and r and true or false
        end
        if not has then pcall(p109.mkdir, d) end
      end
    end
    local function cleanName(n)
      n = tostring(n or "")
      n = n:gsub("[%c\\/:*?\"<>|]", "")
      n = n:gsub("^%s+", ""):gsub("%s+$", "")
      return n:sub(1, 40)
    end
    local function idxRead(fs)
      local out, seen = {}, {}
      local ok, raw = pcall(fs.read, v35 .. "/configs.idx")
      if ok and type(raw) == "string" then
        for name in string.gmatch(raw, "[^\r\n]+") do
          if not seen[name] then
            seen[name] = true
            out[#out + 1] = name
          end
        end
      end
      return out
    end
    local function idxWrite(fs, names)
      pcall(fs.write, v35 .. "/configs.idx", table.concat(names, "\n"))
    end
    local function idxAdd(fs, name)
      local t = idxRead(fs)
      for _, n in ipairs(t) do
        if n == name then return end
      end
      t[#t + 1] = name
      idxWrite(fs, t)
    end
    local function idxRemove(fs, name)
      local o = {}
      for _, n in ipairs(idxRead(fs)) do
        if n ~= name then o[#o + 1] = n end
      end
      idxWrite(fs, o)
    end
    local function f34()
      local v152 = { toggles = {}, options = {} }
      for key3, value26 in pairs(v30.Toggles) do
        v152.toggles[key3] = value26.Value
      end
      for key4, value27 in pairs(v30.Options) do
        if value27.Type == "KeyPicker" then
          v152.options[key4] = { value27.Value, value27.Mode }
        else
          v152.options[key4] = value27.Value
        end
      end
      return v152
    end
    local function f35(p110)
      local P = P
      if type(p110.floatpos) == "table" and P and P.FloatPos then
        for n, v in pairs(p110.floatpos) do
          pcall(function()
            if type(v) == "table" and tonumber(v[1]) and tonumber(v[2]) then
              local x, y = math.clamp(tonumber(v[1]), 0, 1), math.clamp(tonumber(v[2]), 0, 1)
              P.FloatPos[n] = { x, y }
              if P.FloatBtns and P.FloatBtns[n] then P.FloatBtns[n].setPos(x, y) end
            end
          end)
        end
        if P.SaveFloatPos and not v30.Booting then pcall(P.SaveFloatPos) end
      end
      for k, val in pairs(p110.toggles or {}) do
        local el = v30.Toggles[k]
        if el then pcall(el.SetValue, el, val) end
      end
      for k, val in pairs(p110.options or {}) do
        local el = v30.Options[k]
        if el and el.SetValue then pcall(el.SetValue, el, val) end
      end
    end
    function v30:SaveConfig(p111)
      local fs = f32()
      if not fs then return false, "nofs" end
      local name = cleanName(p111)
      if name == "" then return false, "noname" end
      f33(fs)
      local okE, enc = pcall(httpService.JSONEncode, httpService, v30.SaveData())
      if not okE or type(enc) ~= "string" then return false, "encode" end
      local path = v35 .. "/configs/" .. name .. ".json"
      local okW = pcall(fs.write, path, enc)
      if not okW then
        f33(fs)
        okW = pcall(fs.write, path, enc)
      end
      if not okW then return false, "write" end
      local okR, back = pcall(fs.read, path)
      if not okR or back ~= enc then return false, "verify" end
      idxAdd(fs, name)
      return true, name
    end
    function v30:LoadConfig(p112)
      local fs = f32()
      local name = cleanName(p112)
      if not fs or name == "" then return false end
      local ok, raw = pcall(fs.read, v35 .. "/configs/" .. name .. ".json")
      if not ok or type(raw) ~= "string" or raw == "" then return false end
      local ok2, data = pcall(httpService.JSONDecode, httpService, raw)
      if not ok2 or type(data) ~= "table" then return false end
      f35(v30.ManualFilter(data))
      return true
    end
    function v30:ListConfigs()
      local out = {}
      local fs = f32()
      if not fs then return out end
      f33(fs)
      if fs.list then
        local ok, files = pcall(fs.list, v35 .. "/configs")
        if ok and type(files) == "table" then
          local seen = {}
          for _, f in ipairs(files) do
            local n = type(f) == "string" and string.match(f, "([^/\\]+)%.json$")
            if n and not seen[n] then
              seen[n] = true
              out[#out + 1] = n
            end
          end
          table.sort(out)
          if #out > 0 then return out end
        end
      end
      for _, n in ipairs(idxRead(fs)) do
        local has = true
        if fs.exists then
          local o, r = pcall(fs.exists, v35 .. "/configs/" .. n .. ".json")
          has = o and r and true or false
        end
        if has then out[#out + 1] = n end
      end
      return out
    end
    function v30:LoadAutoloadConfig()
      local fs = f32()
      if not fs then return end
      local ok, name = pcall(fs.read, v35 .. "/autoload.txt")
      if ok and type(name) == "string" then
        name = cleanName(name)
        if name ~= "" then v30:LoadConfig(name) end
      end
    end
    function v30:LoadAutosave()
      local fs = f32()
      if not fs then return false end
      local ok, raw = pcall(fs.read, v35 .. "/autosave.json")
      if not ok or type(raw) ~= "string" or raw == "" then return false end
      local ok2, data = pcall(httpService.JSONDecode, httpService, raw)
      if not ok2 or type(data) ~= "table" then return false end
      f35(v30.AutoFilter(data))
      return true
    end
    v30.AutosaveSkip, v30.AutosaveOnly = {}, {}
    function v30.AutoFilter(p)
      local on, out = v30.AutosaveOnly, { toggles = {}, options = {} }
      for k, v in pairs(p.toggles or {}) do if on[k] then out.toggles[k] = v end end
      for k, v in pairs(p.options or {}) do if on[k] then out.options[k] = v end end
      return out
    end
    function v30.IsManual(k)
      return not (v30.AutosaveOnly[k] or v30.AutosaveSkip[k] or k == "ConfigName" or k == "ConfigList")
    end
    function v30.ManualFilter(p)
      local out = { toggles = {}, options = {}, floatpos = p.floatpos }
      for _, sec in ipairs({ "toggles", "options" }) do
        for k, v in pairs(p[sec] or {}) do if v30.IsManual(k) then out[sec][k] = v end end
      end
      return out
    end
    function v30.SaveData()
      local d = v30.ManualFilter(f34())
      d.floatpos = P and P.FloatPos
      return d
    end
    function v30.AutoSame(a, b)
      if a == b then return true end
      if type(a) == "table" and type(b) == "table" then
        local ok1, ea = pcall(httpService.JSONEncode, httpService, a)
        local ok2, eb = pcall(httpService.JSONEncode, httpService, b)
        return ok1 and ok2 and ea == eb
      end
      return false
    end
    function v30.HubIsOn()
      return v546 and v546.Hub and v546.Hub.on and true or false
    end
    function v30:StartAutosave()
      if v30.AutosaveStarted then return end
      local fs = f32()
      if not fs then return end
      v30.AutosaveStarted = true
      f33(fs)
      local path = v35 .. "/autosave.json"
      local persist = v30.AutoFilter(f34())
      local seen = v30.AutoFilter(f34())
      do
        local ok, raw = pcall(fs.read, path)
        if ok and type(raw) == "string" and raw ~= "" then
          local ok2, data = pcall(httpService.JSONDecode, httpService, raw)
          if ok2 and type(data) == "table" then
            local old = v30.AutoFilter(data)
            for _, sec in ipairs({ "toggles", "options" }) do
              for k, v in pairs(old[sec]) do
                if persist[sec][k] == nil then persist[sec][k] = v end
              end
            end
          end
        end
      end
      local last
      local function step()
        if v30.Unloaded then return end
        local cur = v30.AutoFilter(f34())
        for _, sec in ipairs({ "toggles", "options" }) do
          for k, v in pairs(cur[sec]) do
            if not v30.AutoSame(v, seen[sec][k]) then persist[sec][k] = v end
          end
        end
        seen = cur
        local ok, enc = pcall(httpService.JSONEncode, httpService, persist)
        if not ok or enc == last then return end
        local w = pcall(fs.write, path, enc)
        if not w then
          f33(fs)
          w = pcall(fs.write, path, enc)
        end
        if w then last = enc end
      end
      v30.AutosaveStep = step
      task.spawn(function()
        pcall(step)
        while not v30.Unloaded do
          task.wait(1)
          if v30.Unloaded then break end
          pcall(step)
        end
      end)
    end
    function v30:BuildConfigSection(p113)
      local AddRightGroupbox = p113:AddRightGroupbox("Configuration")
      local fs = f32()
      local addInput, addDropdown, addLabel
      if not fs then
        AddRightGroupbox:AddLabel("This executor has no file API (writefile/readfile), saves are off", true)
        return AddRightGroupbox
      end
      local function setAuto(n)
        pcall(fs.write, v35 .. "/autoload.txt", n)
        addLabel:SetText("Autoload: " .. (n ~= "" and n or "none"))
      end
      local function refresh(sel)
        addDropdown:SetValues(v30:ListConfigs())
        if sel then addDropdown:SetValue(sel, true) end
      end
      local function saveAs(name, verb)
        local ok, res = v30:SaveConfig(name)
        if ok then
          setAuto(res)
          refresh(res)
          v30:Notify(verb .. " config " .. res)
        elseif res == "noname" then
          v30:Notify("Digite um nome para a config")
        else
          v30:Notify("Falha ao salvar a config (" .. tostring(res) .. ")")
        end
      end
      addInput = AddRightGroupbox:AddInput("ConfigName", {
        Default = "",
        Text = "Config name",
        Placeholder = "default",
      })
      addDropdown = AddRightGroupbox:AddDropdown("ConfigList", {
        Values = v30:ListConfigs(),
        Default = nil,
        Text = "Saved configs",
      })
      AddRightGroupbox:AddButton({
        Text = "Create",
        Func = function() saveAs(addInput.Value, "Saved") end,
      })
      AddRightGroupbox:AddButton({
        Text = "Load",
        Func = function()
          local n = addDropdown.Value
          if not n then v30:Notify("Selecione uma config") return end
          if v30:LoadConfig(n) then
            v30:Notify("Loaded config " .. n)
          else
            v30:Notify("Falha ao carregar " .. n)
          end
        end,
      })
      AddRightGroupbox:AddButton({
        Text = "Overwrite",
        Func = function()
          local n = addDropdown.Value
          if not n then v30:Notify("Selecione uma config") return end
          saveAs(n, "Overwrote")
        end,
      })
      AddRightGroupbox:AddButton({
        Text = "Delete",
        Func = function()
          local n = addDropdown.Value
          if not n then v30:Notify("Selecione uma config") return end
          if not fs.remove then v30:Notify("Executor sem delfile") return end
          pcall(fs.remove, v35 .. "/configs/" .. n .. ".json")
          idxRemove(fs, n)
          local okA, cur = pcall(fs.read, v35 .. "/autoload.txt")
          if okA and type(cur) == "string" and cleanName(cur) == n then setAuto("") end
          refresh()
          addDropdown:SetValue(nil, true)
          v30:Notify("Deleted config")
        end,
      })
      AddRightGroupbox:AddButton({
        Text = "Refresh list",
        Func = function() refresh() end,
      })
      addLabel = AddRightGroupbox:AddLabel("Autoload: none", true)
      AddRightGroupbox:AddButton({
        Text = "Set as autoload",
        Func = function()
          local n = addDropdown.Value
          if n then
            setAuto(n)
            v30:Notify("Autoload: " .. n)
          else
            v30:Notify("Selecione uma config")
          end
        end,
      })
      AddRightGroupbox:AddButton({
        Text = "Clear autoload",
        Func = function() setAuto("") end,
      })
      local okA, cur = pcall(fs.read, v35 .. "/autoload.txt")
      if okA and type(cur) == "string" and cleanName(cur) ~= "" then
        addLabel:SetText("Autoload: " .. cleanName(cur))
      end
      return AddRightGroupbox
    end
    return v30
  end
  v174 = f5()
end
do
  local NOIR_SESSION = (type(getgenv) == "function" and getgenv() or _G).NOIR_SESSION
  if type(NOIR_SESSION) == "table" then
    NOIR_SESSION.ui = v174
  end
  options = v174.Options
  toggles = v174.Toggles
  v174.ForceCheckbox = false
  v174.ShowToggleFrameInKeybinds = true
  localPlayer2 = players.LocalPlayer
  currentCamera2 = workspaceService.CurrentCamera
  v175 = require(replicatedFirst.Controllers.AnimationController)
  v176 = string.char(math.random(97, 122), math.random(97, 122), math.random(97, 122))
    .. tostring(math.random(100000, 999999))
  v177 = string.char(math.random(97, 122), math.random(97, 122), math.random(97, 122))
    .. tostring(math.random(100000, 999999))
  local NOIR_SESSION_2 = (type(getgenv) == "function" and getgenv() or _G).NOIR_SESSION
  if type(NOIR_SESSION_2) == "table" and type(NOIR_SESSION_2.tags) == "table" then
    table.insert(NOIR_SESSION_2.tags, v176)
    table.insert(NOIR_SESSION_2.tags, v177)
  end
end
local function f36(p114)
  local NOIR_SESSION_3 = (type(getgenv) == "function" and getgenv() or _G).NOIR_SESSION
  if type(NOIR_SESSION_3) == "table" and type(NOIR_SESSION_3.links) == "table" then
    table.insert(NOIR_SESSION_3.links, p114)
  end
  return p114
end
v178 = false
v179 = 5
local Color3_2 = Color3.fromRGB(0, 0, 255)
local function f37()
  for index24, value31 in ipairs(workspaceService:GetChildren()) do
    if value31:IsA("Model") and value31.Name:match("^CLIENT_BALL_%d+$") then
      local noirBALL = value31:FindFirstChild((P and P.BallTag or "Part"))
      if noirBALL then
        noirBALL:Destroy()
      end
    end
  end
end
local function f38(p115)
  for index25, value32 in ipairs(p115:GetDescendants()) do
    if value32:IsA("BasePart") then
      return value32
    end
  end
  return nil
end
local Color = Color3_2
local transparency = 0.3
local function f39(p116)
  if not v178 then
    return
  end
  for index26, value33 in ipairs(workspaceService:GetChildren()) do
    if value33:IsA("Model") and value33.Name:match("^CLIENT_BALL_%d+$") then
      local noirBALL2 = value33:FindFirstChild((P and P.BallTag or "Part"))
      if not noirBALL2 then
        local f38_2 = f38(value33)
        if f38_2 then
          local Part = Instance.new("Part")
          Part.Name = (P and P.BallTag or "Part")
          Part.Shape = Enum.PartType.Ball
          Part.Size = Vector3.new(2, 2, 2) * p116
          Part.CFrame = f38_2.CFrame
          Part.Anchored = true
          Part.CanCollide = false
          Part.Transparency = transparency
          Part.Material = Enum.Material.ForceField
          Part.Color = Color
          Part.Parent = value33
        end
      else
        noirBALL2.Size = Vector3.new(2, 2, 2) * p116
        noirBALL2.Color = Color
        noirBALL2.Transparency = transparency
      end
    end
  end
end
do
  local function f40()
    if not v178 then
      return
    end
    for index27, value34 in ipairs(workspaceService:GetChildren()) do
      if value34:IsA("Model") and value34.Name:match("^CLIENT_BALL_%d+$") then
        local noirBALL4 = value34:FindFirstChild((P and P.BallTag or "Part"))
        local f38_3 = f38(value34)
        if noirBALL4 and f38_3 then
          noirBALL4.CFrame = f38_3.CFrame
        end
      end
    end
  end
  workspaceService.ChildAdded:Connect(function(child)
    if child:IsA("Model") and child.Name:match("^CLIENT_BALL_%d+$") then
      task.wait(0.1)
      if v178 then
        f39(v179)
      end
    end
  end)
  runService.RenderStepped:Connect(function() f40() end)
  function enableHitbox()
    v178 = true
    f39(v179)
  end
  function disableHitbox()
    v178 = false
    f37()
  end
  function isHitboxEnabled()
    return v178
  end
  function setHitboxScale(p117)
    v179 = p117 or 5
    if v178 then
      f39(v179)
    end
  end
  function getHitboxScale()
    return v179
  end
  function setHitboxColor(p118)
    Color = p118 or Color3.fromRGB(0, 0, 255)
    if v178 then
      f39(v179)
    end
  end
  function setHitboxTransparency(p119)
    transparency = p119 or 0.3
    if v178 then
      f39(v179)
    end
  end
  _G.enableHitbox = enableHitbox
  _G.disableHitbox = disableHitbox
end
_G.isHitboxEnabled = isHitboxEnabled
_G.setHitboxScale = setHitboxScale
_G.getHitboxScale = getHitboxScale
_G.setHitboxColor = setHitboxColor
_G.setHitboxTransparency = setHitboxTransparency
v182 = false
v183 = false
v184 = false
v185 = false
v186 = false
v187 = false
v188 = false
v189 = false
v190 = false
v191 = false
v192 = false
v193 = false
v194 = {}
v195 = {}
v196 = false
v197 = false
v198 = false
v199 = false
v200 = 16
v201 = false
v202 = false
scoreEffect = "SupernovaScoreEffect"
v203 = false
v204 = false
v205 = {}
v206 = false
v207 = "UltimateChampionPlayerCard"
v208 = false
v209 = false
v210 = {}
jersey = "DragonTuxedoJersey"
v211 = {}
ball = "ClassicBall"
v212 = {}
v213 = false
v214 = false
v215 = {}
v216 = {}
v217 = "Normal"
v218 = "Normal"
v219 = false
v220 = false
v221 = false
do
  v222 = false
  v223 = false
  v224 = false
  v225 = false
  v226 = {}
  v227 = {}
  v228 = {}
  v231 = setmetatable({}, { __mode = "k" })
  ballService = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService
  serve = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.GameService.RF.Serve
end
effects = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.Effects
doMove = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.DoMove
stopAllEmotes = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.AnimationService.RE.StopAllEmotes
effect = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.GameService.RE.Effect
local v232 = {
  NameTag = "Noir Protection",
  Title = "<font color='#FF0000'><b>Pro</b></font>",
  NotifConn = nil,
  NotifConn2 = nil,
  CardLoopConn = nil,
  CharWatcher = nil,
  Enabled = false,
}
function v232.effName()
  if v235 and v235.Enabled and v235.Name and v235.Name ~= "" then
    return v235.Name
  end
  return v232.NameTag
end
function v232.effTitle()
  if v235 and v235.Enabled and v235.Title then
    return v235.Title
  end
  return v232.Title
end
function v232.swapOne(text, find, repl)
  if type(text) ~= "string" or not find or find == "" or not repl then
    return text, false
  end
  local lowT, lowF = text:lower(), find:lower()
  if lowT:find(repl:lower(), 1, true) and repl:lower():find(lowF, 1, true) then
    return text, false
  end
  local out, pos, changed = {}, 1, false
  while true do
    local a, b = lowT:find(lowF, pos, true)
    if not a then break end
    out[#out + 1] = text:sub(pos, a - 1)
    out[#out + 1] = repl
    pos = b + 1
    changed = true
  end
  if not changed then return text, false end
  out[#out + 1] = text:sub(pos)
  return table.concat(out), true
end
function v232.swap(text, new, plr)
  plr = plr or localPlayer2
  if not plr then return text, false end
  local changed1, changed2
  text, changed1 = v232.swapOne(text, plr.Name, new)
  if plr.DisplayName ~= "" and plr.DisplayName ~= plr.Name then
    text, changed2 = v232.swapOne(text, plr.DisplayName, new)
  end
  return text, (changed1 or changed2) and true or false
end
local function f41()
  if not v232.Enabled then
    return
  end
  if localPlayer2 and localPlayer2.Character then
    local Nametag = localPlayer2.Character:FindFirstChild("Nametag")
    if Nametag then
      local PlayerName = Nametag:FindFirstChild("PlayerName")
      if PlayerName and PlayerName:IsA("TextLabel") then
        PlayerName.Text = v232.effName()
      end
    end
  end
end
local function f42()
  if not v232.Enabled then
    return
  end
  if localPlayer2 then
    localPlayer2:SetAttribute("User_Title", v232.effTitle())
  end
end
local function f43()
  if v232.CardLoopConn then
    v232.CardLoopConn:Disconnect()
    v232.CardLoopConn = nil
  end
end
local f44
local function f45()
  if v232.NotifConn then
    v232.NotifConn:Disconnect()
    v232.NotifConn = nil
  end
  if v232.NotifConn2 then
    v232.NotifConn2:Disconnect()
    v232.NotifConn2 = nil
  end
  if not v232.Enabled then
    return
  elseif not localPlayer2 then
    return
  else
    local Interface = localPlayer2.PlayerGui:FindFirstChild("Interface")
    if Interface then
      Interface = Interface:FindFirstChild("Persistent")
      if Interface then
        Interface = Interface:FindFirstChild("Notifications")
      end
    end
    if not Interface then
      return
    end
    for index28, value35 in ipairs(Interface:GetChildren()) do
      f44(value35)
    end
    v232.NotifConn = Interface.ChildAdded:Connect(function(child2) f44(child2) end)
    v232.NotifConn2 = Interface.DescendantAdded:Connect(function(descendant)
      if descendant:IsA("TextLabel") then
        if not v232.Enabled then
          return
        else
          if not localPlayer2 then
            return
          end
          local text9 = descendant.Text or ""
          local new9, ch9 = v232.swap(text9, v232.effName())
          if ch9 then descendant.Text = new9 end
          return
        end
      else
        return
      end
    end)
    return
  end
end
function f44(p120)
  if not v232.Enabled then
    return
  elseif not p120 then
    return
  elseif not localPlayer2 then
    return
  else
    local TextLabel = p120:FindFirstChild("TextLabel")
    if not TextLabel then
      for index29, value36 in ipairs(p120:GetDescendants()) do
        if value36:IsA("TextLabel") then
          TextLabel = value36
          break
        end
      end
    end
    if not TextLabel then
      return
    else
      local text10 = TextLabel.Text or ""
      local new10, ch10 = v232.swap(text10, v232.effName())
      if ch10 then TextLabel.Text = new10 end
      return
    end
  end
end
local function f46()
  if not v232.Enabled then
    return
  else
    local StringUpper = string.upper(localPlayer2.Name)
    local Interface_2 = localPlayer2.PlayerGui:FindFirstChild("Interface")
    if Interface_2 then
      local Persistent = Interface_2:FindFirstChild("Persistent")
      if Persistent then
        for index30, value37 in ipairs(Persistent:GetChildren()) do
          if value37.Name == "FlashPlayerCardFrame" then
            local Username = value37:FindFirstChild("Username", true)
            if Username and Username:IsA("TextLabel") then
              local StringUpper_2 = string.upper(Username.Text or "")
              local dn = string.upper(localPlayer2.DisplayName or "")
              if string.find(StringUpper_2, StringUpper, 1, true)
                or (dn ~= "" and string.find(StringUpper_2, dn, 1, true)) then
                Username.Text = v232.effName()
              end
            end
          end
        end
      end
    end
    return
  end
end
local function f47()
  if v232.CardLoopConn then
    v232.CardLoopConn:Disconnect()
    v232.CardLoopConn = nil
  end
  if not v232.Enabled then
    return
  end
  v232.CardLoopConn = runService.Heartbeat:Connect(function() f46() end)
end
local f48
local function f49(p121)
  v232.Enabled = p121 and true or false
  if p121 then
    f41()
    f42()
    f45()
    f47()
    f48()
    f46()
  else
    if v232.NotifConn then
      v232.NotifConn:Disconnect()
      v232.NotifConn = nil
    end
    if v232.NotifConn2 then
      v232.NotifConn2:Disconnect()
      v232.NotifConn2 = nil
    end
    if v232.CharWatcher then
      v232.CharWatcher:Disconnect()
      v232.CharWatcher = nil
    end
    f43()
    if localPlayer2.Character then
      local Nametag_2 = localPlayer2.Character:FindFirstChild("Nametag")
      if Nametag_2 then
        local PlayerName_2 = Nametag_2:FindFirstChild("PlayerName")
        if PlayerName_2 and PlayerName_2:IsA("TextLabel") then
          PlayerName_2.Text = localPlayer2.Name
        end
      end
    end
    localPlayer2:SetAttribute("User_Title", "")
  end
end
function f48()
  if v232.CharWatcher then
    v232.CharWatcher:Disconnect()
    v232.CharWatcher = nil
  end
  if not v232.Enabled then
    return
  end
  v232.CharWatcher = localPlayer2.CharacterAdded:Connect(function()
    task.wait(0.5)
    f41()
    f42()
    f45()
  end)
end
f41()
f42()
f45()
f47()
f48()
f46()
_G.Protect = {
  Toggle = f49,
  Update = function()
    f41()
    f42()
    f46()
  end,
  SetName = function(nameTag) v232.NameTag = nameTag end,
  SetTitle = function(title) v232.Title = title end,
  IsEnabled = function() return v232.Enabled end,
}
_G.NOIRMENU = {
  Enable = function() f49(true) end,
  Disable = function() f49(false) end,
  SetNameTag = function(nameTag2)
    v232.NameTag = nameTag2
    f41()
  end,
  SetTitle = function(title2)
    v232.Title = title2
    f42()
  end,
  IsEnabled = function() return v232.Enabled end,
}
v235 = {
  Enabled = false,
  Name = "CUSTOM NAME",
  Title = "<font color='#00FF00'><b>Custom</b></font>",
  NotifConn = nil,
  NotifConn2 = nil,
  CardLoopConn = nil,
  CharWatcher = nil,
  HubOwned = false,
  LoopGen = 0,
}
function v235.updateNametag()
  if not v235.Enabled then
    return
  end
  if localPlayer2 and localPlayer2.Character then
    local Nametag_3 = localPlayer2.Character:FindFirstChild("Nametag")
    if Nametag_3 then
      local PlayerName_3 = Nametag_3:FindFirstChild("PlayerName")
      if PlayerName_3 and PlayerName_3:IsA("TextLabel") and PlayerName_3.Text ~= v235.Name then
        PlayerName_3.Text = v235.Name
      end
    end
  end
end
function v235.updateTitle()
  if not v235.Enabled then
    return
  end
  if localPlayer2 then
    localPlayer2:SetAttribute("User_Title", v235.Title)
  end
end
function v235.processNotification(p122)
  if not v235.Enabled then
    return
  elseif not p122 then
    return
  elseif not localPlayer2 then
    return
  else
    local TextLabel_2 = p122:FindFirstChild("TextLabel")
    if not TextLabel_2 then
      for index31, value38 in ipairs(p122:GetDescendants()) do
        if value38:IsA("TextLabel") then
          TextLabel_2 = value38
          break
        end
      end
    end
    if not TextLabel_2 then
      return
    else
      local text11 = TextLabel_2.Text or ""
      local new11, ch11 = v232.swap(text11, v235.Name)
      if ch11 then TextLabel_2.Text = new11 end
      return
    end
  end
end
function v235.setupNotifications()
  if v235.NotifConn then
    v235.NotifConn:Disconnect()
    v235.NotifConn = nil
  end
  if v235.NotifConn2 then
    v235.NotifConn2:Disconnect()
    v235.NotifConn2 = nil
  end
  if not v235.Enabled then
    return
  elseif not localPlayer2 then
    return
  else
    local Interface_3 = localPlayer2.PlayerGui:FindFirstChild("Interface")
    if Interface_3 then
      Interface_3 = Interface_3:FindFirstChild("Persistent")
      if Interface_3 then
        Interface_3 = Interface_3:FindFirstChild("Notifications")
      end
    end
    if not Interface_3 then
      return
    end
    for index32, value39 in ipairs(Interface_3:GetChildren()) do
      v235.processNotification(value39)
    end
    v235.NotifConn = Interface_3.ChildAdded:Connect(function(child3)
      v235.processNotification(child3)
    end)
    v235.NotifConn2 = Interface_3.DescendantAdded:Connect(function(descendant2)
      if descendant2:IsA("TextLabel") then
        if not v235.Enabled then
          return
        else
          if not localPlayer2 then
            return
          end
          local text12 = descendant2.Text or ""
          local new12, ch12 = v232.swap(text12, v235.Name)
          if ch12 then descendant2.Text = new12 end
          return
        end
      else
        return
      end
    end)
    return
  end
end
function v235.protectPlayerCard()
  if not v235.Enabled then
    return
  else
    local StringUpper_3 = string.upper(localPlayer2.Name)
    local Interface_4 = localPlayer2.PlayerGui:FindFirstChild("Interface")
    if Interface_4 then
      local Persistent_2 = Interface_4:FindFirstChild("Persistent")
      if Persistent_2 then
        for index33, value40 in ipairs(Persistent_2:GetChildren()) do
          if value40.Name == "FlashPlayerCardFrame" then
            local Username_2 = value40:FindFirstChild("Username", true)
            if Username_2 and Username_2:IsA("TextLabel") then
              local StringUpper_4 = string.upper(Username_2.Text or "")
              local dn2 = string.upper(localPlayer2.DisplayName or "")
              if string.find(StringUpper_4, StringUpper_3, 1, true)
                or (dn2 ~= "" and string.find(StringUpper_4, dn2, 1, true)) then
                Username_2.Text = v235.Name
              end
            end
          end
        end
      end
    end
    return
  end
end
function v235.startCardLoop()
  if v235.CardLoopConn then
    v235.CardLoopConn:Disconnect()
    v235.CardLoopConn = nil
  end
  if not v235.Enabled then
    return
  end
  v235.CardLoopConn = runService.Heartbeat:Connect(function() v235.protectPlayerCard() end)
end
function v235.stopCardLoop()
  if v235.CardLoopConn then
    v235.CardLoopConn:Disconnect()
    v235.CardLoopConn = nil
  end
end
function v235.installCharacterWatcher()
  if v235.CharWatcher then
    v235.CharWatcher:Disconnect()
    v235.CharWatcher = nil
  end
  if not v235.Enabled then
    return
  end
  v235.CharWatcher = localPlayer2.CharacterAdded:Connect(function()
    task.wait(0.5)
    v235.updateNametag()
    v235.updateTitle()
    v235.setupNotifications()
  end)
end
function v235.startLoop()
  v235.LoopGen = v235.LoopGen + 1
  local gen = v235.LoopGen
  task.spawn(function()
    local n = 0
    while v235.Enabled and v235.LoopGen == gen do
      pcall(v235.updateNametag)
      pcall(function()
        if localPlayer2:GetAttribute("User_Title") ~= v235.Title then v235.updateTitle() end
      end)
      n = n + 1
      if n % 4 == 0 and v232.mask then pcall(v232.mask.rescan) end
      task.wait(0.5)
    end
  end)
end
function v235.toggle(p123)
  v235.Enabled = p123 and true or false
  if p123 then
    v235.startLoop()
  else
    v235.LoopGen = v235.LoopGen + 1
  end
  if p123 then
    pcall(function()
      if v235.HubOwned then return end
      local o = v174.Options
      if o.customprotectname and o.customprotectname.Value ~= "" then
        v235.Name = o.customprotectname.Value
      end
      if o.customprotecttitle and o.customprotecttitle.Value ~= "" then
        v235.Title = o.customprotecttitle.Value
      end
    end)
    v235.updateNametag()
    v235.updateTitle()
    v235.setupNotifications()
    v235.startCardLoop()
    v235.installCharacterWatcher()
    v235.protectPlayerCard()
    if v232.mask then v232.mask.rescan() end
  else
    if v235.NotifConn then
      v235.NotifConn:Disconnect()
      v235.NotifConn = nil
    end
    if v235.NotifConn2 then
      v235.NotifConn2:Disconnect()
      v235.NotifConn2 = nil
    end
    if v235.CharWatcher then
      v235.CharWatcher:Disconnect()
      v235.CharWatcher = nil
    end
    v235.stopCardLoop()
    if v232.mask then pcall(v232.mask.rescan) end
    if localPlayer2.Character then
      local Nametag_4 = localPlayer2.Character:FindFirstChild("Nametag")
      if Nametag_4 then
        local PlayerName_4 = Nametag_4:FindFirstChild("PlayerName")
        if PlayerName_4 and PlayerName_4:IsA("TextLabel") then
          PlayerName_4.Text = localPlayer2.Name
        end
      end
    end
    localPlayer2:SetAttribute("User_Title", "")
  end
end
function v235.setName(p124)
  v235.Name = p124 or "CUSTOM NAME"
  if v235.Enabled then
    v235.updateNametag()
    v235.protectPlayerCard()
    if v232.mask then v232.mask.rescan() end
  end
end
function v235.setTitle(p125)
  v235.Title = p125 or ""
  if v235.Enabled then
    v235.updateTitle()
  end
end
_G.CustomProtect = v235
v232.mask = {
  started = false,
  labels = setmetatable({}, { __mode = "k" }),
  conns = {},
  cache = nil,
  cacheT = 0,
}
function v232.mask.entries()
  local m = v232.mask
  local now = os.clock()
  if m.cache and now - m.cacheT < 0.5 then
    return m.cache
  end
  local list = {}
  local S = P and P.Share
  for _, plr in ipairs(game:GetService("Players"):GetPlayers()) do
    local nm
    if plr == localPlayer2 then
      if v235.Enabled and v235.Name and v235.Name ~= "" then
        nm = v235.Name
      elseif v232.Enabled and v232.NameTag then
        nm = v232.NameTag
      end
    elseif S and S.active and S.see then
      local st = S.remote and S.remote[plr.UserId]
      nm = st and st.name
    end
    if nm then
      list[#list + 1] = {
        plr = plr,
        name = nm,
        lowName = plr.Name:lower(),
        lowDisplay = (plr.DisplayName ~= "" and plr.DisplayName:lower()) or nil,
      }
    end
  end
  m.cache, m.cacheT = list, now
  return list
end
v232.mask.state = setmetatable({}, { __mode = "k" })
function v232.mask.fix(lbl)
  local m = v232.mask
  local text = lbl.Text
  if type(text) ~= "string" then return end
  local st = m.state[lbl]
  local base = (st and st.applied == text) and st.orig or text
  local out = base
  if base ~= "" then
    local list = m.entries()
    if #list > 0 then
      local low = out:lower()
      for _, e in ipairs(list) do
        if low:find(e.lowName, 1, true) or (e.lowDisplay and low:find(e.lowDisplay, 1, true)) then
          local new, ch = v232.swap(out, e.name, e.plr)
          if ch then
            out = new
            low = out:lower()
          end
        end
      end
    end
  end
  if out == base then
    m.state[lbl] = nil
    if text ~= base then lbl.Text = base end
  else
    m.state[lbl] = { orig = base, applied = out }
    if text ~= out then lbl.Text = out end
  end
end
function v232.mask.hook(lbl)
  local m = v232.mask
  if m.labels[lbl] then return end
  m.labels[lbl] = true
  pcall(m.fix, lbl)
  lbl:GetPropertyChangedSignal("Text"):Connect(function() pcall(m.fix, lbl) end)
end
function v232.mask.rescan()
  local m = v232.mask
  m.cache = nil
  for lbl in pairs(m.labels) do
    pcall(m.fix, lbl)
  end
end
function v232.mask.start()
  local m = v232.mask
  if m.started then return end
  m.started = true
  task.spawn(function()
    local function watch(root, withButtons)
      local function isText(d)
        return d:IsA("TextLabel") or (withButtons and d:IsA("TextButton"))
      end
      for _, d in ipairs(root:GetDescendants()) do
        if isText(d) then m.hook(d) end
      end
      m.conns[#m.conns + 1] = root.DescendantAdded:Connect(function(d)
        if isText(d) then m.hook(d) end
      end)
    end
    watch(localPlayer2:WaitForChild("PlayerGui"), false)
    pcall(function()
      watch(game:GetService("CoreGui"), true)
    end)
  end)
end
v232.mask.start()
v238 = { EffectEnabled = false, CardEnabled = false, BallEnabled = false }
do
  local function f51()
    local f50_2 = f50("Ball")
    if f50_2 then
      ball = f50_2
      if v220 then
        sweep()
      end
    end
  end
  local function f52()
    local f50_3 = f50("ScoreEffect")
    if f50_3 then
      scoreEffect = f50_3
    end
  end
  function f50(p126)
    if v546 and v546.Hub and v546.Hub.on then
      local hp = v546.Hub.pick(p126)
      if hp then return hp end
    end
    local favKey = (p126 == "ScoreEffect" and "fav_effects")
      or (p126 == "PlayerCard" and "fav_cards") or nil
    if favKey and v546 and v546.FavOn and v546.FavOn[favKey] then
      local favs = v546.FavList(favKey)
      if #favs > 0 then
        return favs[math.random(1, #favs)]
      end
    end
    local findFirstChild3
    if type(p126) == "string" then
      findFirstChild3 = replicatedStorage.Assets:FindFirstChild(p126)
      if not findFirstChild3 then
        findFirstChild3 = replicatedStorage:FindFirstChild(p126)
      end
      if not findFirstChild3 then
        findFirstChild3 = replicatedStorage.Content:FindFirstChild(p126)
      end
    end
    if not findFirstChild3 then
      return nil
    else
      local v239 = {}
      for index34, value41 in ipairs(findFirstChild3:GetChildren()) do
        if value41:IsA("ModuleScript") or value41:IsA("Model") or value41:IsA("Folder") then
          table.insert(v239, value41.Name)
        end
      end
      if #v239 == 0 then
        return nil
      end
      return v239[math.random(1, #v239)]
    end
  end
  local function f53(p127)
    if not v238.EffectEnabled then
      return
    end
    if p127.Name == "HitIndicator" then
      f52()
    end
  end
  local function f54(p128)
    if not v238.BallEnabled then
      return
    end
    if p128:IsA("Model") and p128.Name:match("^CLIENT_BALL_") then
      task.wait(0.1)
      f51()
    end
  end
  workspace.ChildAdded:Connect(function(child4) f54(child4) end)
  workspace.DescendantAdded:Connect(function(descendant3) f53(descendant3) end)
  task.wait(1)
  for index35, value42 in ipairs(workspace:GetChildren()) do
    f54(value42)
  end
  for index36, value43 in ipairs(workspace:GetDescendants()) do
    f53(value43)
  end
end
local f55
function v228.isOwnCardText(text)
  local up = string.upper(text or "")
  if up == "" then
    return false
  end
  if string.find(up, string.upper(localPlayer2.Name), 1, true) then
    return true
  end
  if localPlayer2.DisplayName ~= "" and string.find(up, string.upper(localPlayer2.DisplayName), 1, true) then
    return true
  end
  if v235 and v235.Enabled and v235.Name and up == string.upper(v235.Name) then
    return true
  end
  if v232 and v232.Enabled and v232.NameTag and up == string.upper(v232.NameTag) then
    return true
  end
  return false
end
v228.CH = {}
function v228.CH.remote()
  local ok, remote = pcall(function()
    return replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.PlayerCardService.RE.OnFlashCard
  end)
  return ok and remote or nil
end
function v228.CH.isMine(args)
  for i = 1, args.n do
    local v = args[i]
    if v == localPlayer2 then
      return true
    end
    if type(v) == "table" then
      local p = v.Player
      if p == localPlayer2 then
        return true
      end
      if (typeof(p) == "Instance" or type(p) == "string") and tostring(p) == localPlayer2.Name then
        return true
      end
    end
  end
  return false
end
function v228.CH.wrap()
  if v228.CH.own then
    return true
  end
  local remote = v228.CH.remote()
  if not remote or type(getconnections) ~= "function" then
    return false
  end
  local ok, conns = pcall(getconnections, remote.OnClientEvent)
  if not ok or type(conns) ~= "table" then
    return false
  end
  local handlers = {}
  for _, c in ipairs(conns) do
    local fn = c.Function
    if type(fn) == "function" then
      handlers[#handlers + 1] = { conn = c, fn = fn }
    end
  end
  if #handlers == 0 then
    return false
  end
  for _, h in ipairs(handlers) do
    pcall(function() h.conn:Disable() end)
  end
  v228.CH.orig = handlers
  v228.CH.own = remote.OnClientEvent:Connect(function(...)
    local args = table.pack(...)
    if (v206 or v238.CardEnabled) and v228.CH.isMine(args) and type(args[1]) == "table" then
      local payload = args[1]
      local ctx = payload.Context
      local placement = type(ctx) == "table" and ctx.PlacementId or nil
      if placement == nil or placement == "ScoredPoint" then
        if (v238.CardEnabled or (v546 and v546.Hub and v546.Hub.on and v546.Hub.sel and #v546.Hub.sel.Cards > 0)) then
          local randomCard = f50("PlayerCard")
          if randomCard then
            v207 = randomCard
          end
        end
        local copy = {}
        for k, val in pairs(payload) do
          copy[k] = val
        end
        copy.PlayerCardItemId = v207
        args[1] = copy
      end
    elseif v228.CH.friendHook and type(args[1]) == "table" then
      pcall(v228.CH.friendHook, args)
    end
    for _, h in ipairs(v228.CH.orig) do
      task.spawn(h.fn, table.unpack(args, 1, args.n))
    end
  end)
  return true
end
function v228.CH.unwrap()
  if v228.CH.own then
    v228.CH.own:Disconnect()
    v228.CH.own = nil
  end
  for _, h in ipairs(v228.CH.orig or {}) do
    pcall(function() h.conn:Enable() end)
  end
  v228.CH.orig = nil
end
local function f56()
  if v209 then
    return
  end
  if not v206 and not v238.CardEnabled then
    return
  end
  local Interface_5 = localPlayer2.PlayerGui:FindFirstChild("Interface")
  local Persistent_3 = Interface_5 and Interface_5:FindFirstChild("Persistent")
  if not Persistent_3 then
    return
  end
  local matchingFrames = {}
  for _, frame in ipairs(Persistent_3:GetChildren()) do
    if frame.Name == "FlashPlayerCardFrame" then
      local username = frame:FindFirstChild("Username", true)
      if username and username:IsA("TextLabel") and v228.isOwnCardText(username.Text) then
        table.insert(matchingFrames, frame)
      end
    end
  end
  if #matchingFrames == 0 then
    return
  end
  if v228.__cardFiredFor == matchingFrames[1] then
    return
  end
  if (v238.CardEnabled or (v546 and v546.Hub and v546.Hub.on and v546.Hub.sel and #v546.Hub.sel.Cards > 0)) then
    local randomCard = f50("PlayerCard")
    if randomCard then
      v207 = randomCard
    end
  end
  v228.__cardFiredFor = matchingFrames[1]
  for _, frame in ipairs(matchingFrames) do
    if frame and frame.Parent then
      frame:Destroy()
    end
  end
  task.wait(0.1)
  f55()
end
function f55()
  if v208 or v209 then
    return
  else
    local OnFlashCard = v228.CH.remote()
    if OnFlashCard and firesignal then
      v209 = true
      v208 = true
      firesignal(OnFlashCard.OnClientEvent, {
        PlayerCardItemId = v207,
        Context = { Custom = {}, PlacementId = "ScoredPoint" },
        Player = localPlayer2,
      })
      task.wait(0.3)
      v208 = false
      v209 = false
    end
    return
  end
end
local connect2
local function f57()
  if not (P.Share and P.Share.active) then
    v228.CH.unwrap()
  end
  if connect2 then
    connect2:Disconnect()
    connect2 = nil
  end
  v228.__cardFiredFor = nil
  v208 = false
  v209 = false
end
local function f58()
  if connect2 or v228.CH.own then
    return
  end
  if v228.CH.wrap() then
    return
  end
  local Interface_6 = localPlayer2.PlayerGui:FindFirstChild("Interface")
  if Interface_6 then
    local Persistent_4 = Interface_6:FindFirstChild("Persistent")
    if Persistent_4 then
      connect2 = Persistent_4.ChildAdded:Connect(function(child5)
        if child5.Name == "FlashPlayerCardFrame" then
          task.wait(0.1)
          f56()
        end
      end)
    end
  end
end
_G.PlayerCard = {
  Enable = f58,
  Disable = f57,
  SetCard = function(p129) v207 = p129 end,
  GetCard = function() return v207 end,
  Fire = f55,
  Apply = function(p130)
    if p130 and p130 ~= "" then
      v207 = p130
    end
    if not v206 then
      v174:Notify("Turn PlayerCard Changer on first")
      return
    end
    v228.__cardFiredFor = nil
    f55()
  end,
}
v243 = {
  enabled = false,
  wasInRange = false,
  cooldownActive = false,
  radius = 20,
  connection = nil,
  charConnection = nil,
}
function v243.getNearestBall()
  local MathHuge = math.huge
  local Character_5 = localPlayer2.Character
  local v244
  if not Character_5 then
    return nil, nil
  else
    local HumanoidRootPart = Character_5:FindFirstChild("HumanoidRootPart")
    if not HumanoidRootPart then
      return nil, nil
    end
    for index40, value47 in ipairs(workspaceService:GetChildren()) do
      if value47:IsA("Model") and value47.Name:match("^CLIENT_BALL_%d+$") then
        for index41, value48 in ipairs(value47:GetDescendants()) do
          if value48:IsA("BasePart") then
            local Magnitude = (value48.Position - HumanoidRootPart.Position).Magnitude
            if Magnitude < MathHuge then
              v244 = value48
              MathHuge = Magnitude
            end
            break
          end
        end
      end
    end
    return v244, MathHuge
  end
end
function v243.isOnGround()
  local Character_6 = localPlayer2.Character
  if not Character_6 then
    return false
  else
    local Humanoid = Character_6:FindFirstChild("Humanoid")
    if not Humanoid then
      return false
    end
    return Humanoid.FloorMaterial ~= Enum.Material.Air
  end
end
function v243.triggerCooldown()
  v243.cooldownActive = true
  v243.wasInRange = true
  task.delay(5, function()
    v243.cooldownActive = false
    v243.wasInRange = false
  end)
end
do
  function v243.step()
    if not v243.enabled then
      return
    elseif v243.cooldownActive then
      return
    else
      local Character_7 = localPlayer2.Character
      if not Character_7 then
        return
      else
        local Humanoid_2 = Character_7:FindFirstChild("Humanoid")
        if not Humanoid_2 then
          return
        end
        if Humanoid_2:GetState() == Enum.HumanoidStateType.Jumping
          or Humanoid_2:GetState() == Enum.HumanoidStateType.Freefall or Humanoid_2.Jump == true then
          v243.wasInRange = false
          return
        elseif not v243.isOnGround() then
          v243.wasInRange = false
          return
        else
          local v245, v246 = v243.getNearestBall()
          if not v245 then
            v243.wasInRange = false
            return
          else
            local v247 = v246 <= v243.radius
            if v247 and not v243.wasInRange then
              if firesignal then
                firesignal(doMove.OnClientEvent, "Set", false, false)
                firesignal(stopAllEmotes.OnClientEvent)
              end
              v243.triggerCooldown()
            end
            v243.wasInRange = v247
            return
          end
        end
      end
    end
  end
  function v243.start()
    if v243.connection then
      return
    end
    v243.connection = runService.Heartbeat:Connect(v243.step)
    f36(v243.connection)
    if not v243.charConnection then
      v243.charConnection = localPlayer2.CharacterAdded:Connect(function()
        v243.wasInRange = false
        v243.cooldownActive = false
      end)
      f36(v243.charConnection)
    end
  end
  function v243.stop()
    if v243.connection then
      v243.connection:Disconnect()
      v243.connection = nil
    end
    if v243.charConnection then
      v243.charConnection:Disconnect()
      v243.charConnection = nil
    end
    v243.wasInRange = false
    v243.cooldownActive = false
  end
  function v243.setRadius(p135)
    v243.radius = p135 or 20
  end
  _G.AutoReceive = {
    SetEnabled = function(p136)
      v243.enabled = p136
      if p136 then
        v243.start()
      else
        v243.stop()
      end
    end,
    IsEnabled = function() return v243.enabled end,
    SetRadius = function(p137) v243.setRadius(p137) end,
  }
  local function f59()
    v212 = {}
    local Assets = replicatedStorage:FindFirstChild("Assets")
    local Ball = Assets and Assets:FindFirstChild("Ball")
    if Ball then
      for index42, value49 in ipairs(Ball:GetChildren()) do
        if value49:IsA("Model") then
          table.insert(v212, value49.Name)
        end
      end
    end
    table.sort(v212)
    if #v212 == 0 then
      table.insert(v212, "ClassicBall")
      table.insert(v212, "ExtremeBall")
      table.insert(v212, "MediumBall")
    end
    return v212
  end
  local function f60()
    v210 = {}
    local Entities = replicatedStorage.Content.Item.Entities
    if Entities then
      for index43, value50 in ipairs(Entities:GetChildren()) do
        if value50:IsA("ModuleScript") then
          local Name = value50.Name
          if string.match(Name, "Card") or string.match(Name, "PlayerCard") then
            table.insert(v210, Name)
          end
        end
      end
    end
    table.sort(v210)
    if #v210 == 0 then
      table.insert(v210, "ContentCreatorPlayerCard")
      table.insert(v210, "UltimateChampionPlayerCard")
      table.insert(v210, "ProPlayerCard")
    end
    return v210
  end
  local function f61()
    v205 = {}
    local ScoreEffect = replicatedStorage.Assets:FindFirstChild("ScoreEffect")
    if ScoreEffect then
      for index44, value51 in ipairs(ScoreEffect:GetChildren()) do
        if value51:IsA("ModuleScript") then
          table.insert(v205, value51.Name)
        end
      end
    end
    local Effects = replicatedStorage.Assets:FindFirstChild("Effects")
    if Effects then
      for index45, value52 in ipairs({ "GroundHit1", "GroundHit2", "SupernovaScoreEffect" }) do
        if Effects:FindFirstChild(value52) then
          table.insert(v205, value52)
        end
      end
    end
    table.sort(v205)
    if #v205 == 0 then
      table.insert(v205, "SupernovaScoreEffect")
      table.insert(v205, "GroundHit1")
      table.insert(v205, "GroundHit2")
    end
    return v205
  end
  v205 = f61()
  local function f62()
    local GetRawMetatable = P.ncMT()
    local namecall = GetRawMetatable.__namecall
    setreadonly(GetRawMetatable, false)
    function GetRawMetatable.__namecall(p138, ...)
      local GetNamecallMethod = getnamecallmethod()
      local v250 = ...
      if p138 == ballService.RF.Interact and GetNamecallMethod == "InvokeServer" then
        if type(v250) == "table" and v250.Move == "Spike" then
          if v222 and firesignal and localPlayer2 and localPlayer2.Character then
            firesignal(effects.OnClientEvent, {
              Character = localPlayer2.Character,
              Sound = "PowerSpike",
              Effect = "SpecialChargeSpikeVFX",
            })
            if P.Share then P.Share.send("spike", "SpecialChargeSpikeVFX") end
          elseif v223 and firesignal and localPlayer2 and localPlayer2.Character then
            firesignal(effects.OnClientEvent, {
              Character = localPlayer2.Character,
              Sound = "PowerSpike",
              Effect = "HidariSpikeVFX",
            })
            if P.Share then P.Share.send("spike", "HidariSpikeVFX") end
          end
        end
        return namecall(p138, v250)
      end
      return namecall(p138, ...)
    end
    setreadonly(GetRawMetatable, true)
  end
  v210 = f60()
  v212 = f59()
  if getrawmetatable and setreadonly and getnamecallmethod then
    f62()
  end
end
local function f63()
  local MathHuge_2 = math.huge
  local Character_8 = localPlayer2.Character
  local v251
  if not Character_8 then
    return nil
  else
    local HumanoidRootPart_2 = Character_8:FindFirstChild("HumanoidRootPart")
    if not HumanoidRootPart_2 then
      return nil
    end
    for index46, value53 in ipairs(workspaceService:GetChildren()) do
      if value53:IsA("Model") and value53.Name:match("^CLIENT_BALL_%d+$") then
        for index47, value54 in ipairs(value53:GetDescendants()) do
          if value54:IsA("BasePart") then
            local Magnitude_2 = (value54.Position - HumanoidRootPart_2.Position).Magnitude
            if Magnitude_2 < MathHuge_2 then
              MathHuge_2 = Magnitude_2
              v251 = value54
            end
            break
          end
        end
      end
    end
    return v251
  end
end
local function f64()
  v182 = true
  if v183 then
    return
  end
  local namecall2
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  else
    local GetRawMetatable_2 = P.ncMT()
    namecall2 = GetRawMetatable_2.__namecall
    setreadonly(GetRawMetatable_2, false)
    function GetRawMetatable_2.__namecall(p139, ...)
      local GetNamecallMethod_2 = getnamecallmethod()
      local v254 = ...
      if p139 == ballService.RF.Interact and GetNamecallMethod_2 == "InvokeServer" then
        if type(v254) == "table" and v254.Move == "Spike" and v182 then
          local LookVector = currentCamera2.CFrame.LookVector
          v254.LookVector = LookVector
          v254.Direction = LookVector
          if v254.MoveDirection then
            v254.MoveDirection = LookVector
          end
        end
        return namecall2(p139, v254)
      end
      return namecall2(p139, ...)
    end
    setreadonly(GetRawMetatable_2, true)
    v183 = true
    return
  end
end
local function f65()
  for index48, value55 in ipairs(workspaceService:GetChildren()) do
    if value55:IsA("Model") and value55.Name:match("^CLIENT_BALL_%d+$") then
      local Match = value55.Name:match("%d+")
      if Match then
        return tonumber(Match)
      end
    end
  end
  return nil
end
local function f66()
  v182 = false
end
v255 = { enabled = false, side = "Auto", reach = "All", backMargin = 0.5 }
local function f67()
  v184 = true
  if v185 then
    return
  end
  local namecall3
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  else
    local GetRawMetatable_3 = P.ncMT()
    namecall3 = GetRawMetatable_3.__namecall
    setreadonly(GetRawMetatable_3, false)
    function GetRawMetatable_3.__namecall(p140, ...)
      local GetNamecallMethod_3 = getnamecallmethod()
      local v258 = ...
      if p140 == ballService.RF.Interact and GetNamecallMethod_3 == "InvokeServer" then
        if type(v258) == "table" and v258.Move == "Spike" and v184 then
          if v258.TiltDirection and v258.LookVector then
            local TiltDirection = v258.TiltDirection
            if math.abs(TiltDirection.X) > 0.01 or math.abs(TiltDirection.Z) > 0.01 then
              local LookVector_2 = v258.LookVector
              local Vector3_2 = Vector3.new(TiltDirection.X, 0, TiltDirection.Z)
              v258.LookVector = Vector3.new(
                LookVector_2.X + Vector3_2.X * 0.3, LookVector_2.Y, LookVector_2.Z + Vector3_2.Z * 0.3
              ).Unit
              v258.TiltDirection = Vector3.new(
                TiltDirection.X * 1.35, TiltDirection.Y, TiltDirection.Z * 1.35
              )
            end
          end
        end
        return namecall3(p140, v258)
      end
      return namecall3(p140, ...)
    end
    setreadonly(GetRawMetatable_3, true)
    v185 = true
    return
  end
end
local function f68()
  v184 = false
end
do
  function v255.physics()
    local v259, v260 = pcall(require, replicatedStorage.Common.Physics)
    return v259 and v260 or nil
  end
  function v255.bounds()
    local Physics = v255.physics()
    local map, court
    if Physics and Physics._getCourtlines then
      local v262, v263 = pcall(Physics._getCourtlines)
      if v262 and v263 and v263:IsA("BasePart") then
        return v263.Position, v263.Size * 0.5, v263.Position.Y
      end
      map = workspaceService:FindFirstChild("Map")
      court = map and map:FindFirstChild("Court")
      if court then
        return court.Position, court.Size * 0.5 - Vector3.new(1, 0, 1), court.Position.Y + court.Size.Y * 0.5
      end
      return nil
    end
    map = workspaceService:FindFirstChild("Map")
    court = map and map:FindFirstChild("Court")
    if court then
      return court.Position, court.Size * 0.5 - Vector3.new(1, 0, 1), court.Position.Y + court.Size.Y * 0.5
    end
    return nil
  end
  function v255.trackBall(p141, p142, p143)
    if p143 <= 0 then
      return
    end
    v255.drift = (p141.Position - p142) / p143
  end
  function v255.origin()
    local f63_2 = f63()
    local Character_9 = localPlayer2.Character
      and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
    if not f63_2 then
      return Character_9 and Character_9.Position or Vector3.zero
    else
      local v265 = not Character_9
      local drift = v255.drift
      if v265 or typeof(drift) ~= "Vector3" or drift.Magnitude < 1 then
        return f63_2.Position
      else
        local Position = f63_2.Position - Character_9.Position
        local AssemblyLinearVelocity = drift - Character_9.AssemblyLinearVelocity
        local Dot = AssemblyLinearVelocity:Dot(AssemblyLinearVelocity)
        if Dot < 1 then
          return f63_2.Position
        else
          local Dot_2 = Position:Dot(AssemblyLinearVelocity)
          local MathClamp_3 = math.clamp(-Dot_2 / Dot, 0, 0.45)
          return f63_2.Position + drift * MathClamp_3
        end
      end
    end
  end
  local function f69()
    local Character_10 = localPlayer2.Character
      and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
    local v269 = not Character_10
    local v270, v271, v272 = v255.bounds()
    local v273
    if v269 or not v270 then
      return nil
    else
      -- margem até a linha: no modo Back mira quase em cima da linha do canto
      local edge = v255.reach == "Back" and v255.backMargin or 2
      local MathMax = math.max(v271.X - edge, 1)
      local MathMax_2 = math.max(v271.Z - edge, 1)
      local Map = workspaceService:FindFirstChild("Map")
      local BallCollideOnly = Map and Map:FindFirstChild("BallCollideOnly")
      local Net = BallCollideOnly and BallCollideOnly:FindFirstChild("Net")
      local Z = Net and Net.Position.Z or v270.Z
      local Value_2 = localPlayer2.Team and localPlayer2.Team:GetAttribute("Index")
      if Value_2 == 1 then
        v273 = 1
      elseif Value_2 == 2 then
        v273 = -1
      else
        v273 = Character_10.Position.Z < Z and 1 or -1
      end
      local v276 = v270.Z + v273 * MathMax_2
      local v277 = v270.X + v273 * MathMax
      local v278 = v270.X - v273 * MathMax
      local Origin = v255.origin()
      local MathAbs = math.abs(Character_10.Position.Z - Z)
      local Clamp_2 = 1 - math.clamp(MathAbs / (v271.Z / 3), 0, 1)
      v255.lean = Clamp_2
      local v282 = v270.Z + v273 * MathMax_2 * 0.3
      local reach = v255.reach
      local v283 = reach == "Nearest"
      local V283 = v283
      V283 = v283 or reach ~= "Back" and Clamp_2 > 0
      local side = v255.side
      if side == "Left" then
        return Vector3.new(v277, v272, V283 and v282 or v276)
      elseif side == "Right" then
        return Vector3.new(v278, v272, V283 and v282 or v276)
      else
        local v285 = {}
        if reach ~= "Nearest" then
          v285[#v285 + 1] = { at = Vector3.new(v277, v272, v276), reward = 0 }
          v285[#v285 + 1] = { at = Vector3.new(v278, v272, v276), reward = 0 }
        end
        if V283 then
          v285[#v285 + 1] = { at = Vector3.new(v277, v272, v282), reward = 0.45 * Clamp_2 }
          v285[#v285 + 1] = { at = Vector3.new(v278, v272, v282), reward = 0.45 * Clamp_2 }
        end
        local currentCamera3 = workspaceService.CurrentCamera or currentCamera2
        local LookVector_3 = currentCamera3 and currentCamera3.CFrame.LookVector
          or Character_10.CFrame.LookVector
        local Vector3_3 = Vector3.new(LookVector_3.X, 0, LookVector_3.Z)
        if Vector3_3.Magnitude < 0.01 then
          return v285[1].at
        else
          local Unit = Vector3_3.Unit
          local Physics_2 = v255.physics()
          local GetCourtlines = Physics_2 and Physics_2._getCourtlines and Physics_2._getCourtlines()
          local v287 = {}
          for index50, value56 in ipairs(players:GetPlayers()) do
            if value56 ~= localPlayer2
              and (not localPlayer2.Team or value56.Team ~= localPlayer2.Team) then
              local Character_11 = value56.Character
              local Character9 = Character_11
              Character9 = Character_11
                and value56.Character:FindFirstChild("HumanoidRootPart")
              if Character9 then
                v287[#v287 + 1] = Vector3.new(
                  Character9.Position.X, v272, Character9.Position.Z
                )
              end
            end
          end
          local v288 = {}
          for index51, value57 in ipairs(v285) do
            local v289 = true
            if GetCourtlines and Physics_2.isPositionInCourt then
              local v290, v291 = pcall(
                Physics_2.isPositionInCourt, value57.at, GetCourtlines, 0, nil
              )
              v289 = not v290 or v291
            end
            if v289 then
              local Vector3_4 = Vector3.new(value57.at.X - Origin.X, 0, value57.at.Z - Origin.Z)
              if Vector3_4.Magnitude > 0.01 then
                local Dot_3 = Vector3_4.Unit:Dot(Unit)
                v288[#v288 + 1] = { spot = value57.at, dot = Dot_3, reward = value57.reward }
              end
            end
          end
          if #v288 == 0 then
            return v285[1].at
          else
            local v292 = nil
            for index52, value58 in ipairs(v288) do
              if not v292 or value58.dot > v292.dot then
                v292 = value58
              end
            end
            local X_2 = v292.spot.X >= v270.X
            local spot = nil
            local v294 = nil
            for index53, value59 in ipairs(v288) do
              if value59.spot.X >= v270.X == X_2 then
                local v295 = 60
                for index54, value60 in ipairs(v287) do
                  local Magnitude_3 = (value60 - value59.spot).Magnitude
                  if Magnitude_3 < v295 then
                    v295 = Magnitude_3
                  end
                end
                local MathMin_2 = math.min(v295, 45) / 45 + value59.reward
                if not v294 or MathMin_2 > v294 then
                  v294 = MathMin_2
                  spot = value59.spot
                end
              end
            end
            return spot or v292.spot
          end
        end
      end
    end
  end
  function v255.facing()
    local f69_2 = f69()
    if not f69_2 then
      return nil
    else
      local Origin_2 = v255.origin()
      local Vector3_5 = Vector3.new(f69_2.X - Origin_2.X, 0, f69_2.Z - Origin_2.Z)
      local Character_12 = localPlayer2.Character
        and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
      if Character_12 then
        local Map_2 = workspaceService:FindFirstChild("Map")
        local BallCollideOnly_2 = Map_2 and Map_2:FindFirstChild("BallCollideOnly")
        local Net_2 = BallCollideOnly_2 and BallCollideOnly_2:FindFirstChild("Net")
        local Z_2 = Net_2 and Net_2.Position.Z
        if Z_2 then
          local v299 = Character_12.Position.Z > Z_2 and 1 or -1
          if Vector3_5.Z * v299 >= 0 then
            Vector3_5 = Vector3.new(
              f69_2.X - Character_12.Position.X, 0, f69_2.Z - Character_12.Position.Z
            )
          end
          if Vector3_5.Z * v299 >= 0 then
            Vector3_5 = Vector3.new(Vector3_5.X, 0, -v299 * math.max(math.abs(Vector3_5.Z), 1))
          end
        end
      end
      if Vector3_5.Magnitude < 0.01 then
        return nil
      end
      return Vector3_5.Unit
    end
  end
  function v255.installAim()
    if v255.aimed then
      return
    end
    local namecall4
    if not (getrawmetatable and setreadonly and getnamecallmethod) then
      return
    else
      local GetRawMetatable_4 = P.ncMT()
      namecall4 = GetRawMetatable_4.__namecall
      setreadonly(GetRawMetatable_4, false)
      function GetRawMetatable_4.__namecall(p144, ...)
        local GetNamecallMethod_4 = getnamecallmethod()
        local v302 = { ... }
        if p144 == ballService.RF.Interact and GetNamecallMethod_4 == "InvokeServer" then
          local v303 = v302[1]
          if v255.enabled and type(v303) == "table"
            and (v303.Move == "Spike" or v303.Move == "ServeSpike") then
            local steer = v255.steer
            if typeof(steer) == "Vector3" then
              local Vector3_6 = Vector3.new(steer.X, 0, steer.Z)
              if Vector3_6.Magnitude > 0.01 then
                local New_2 = (Vector3_6.Unit - Vector3.new(0, 0.35, 0)).Unit
                v303.LookVector = New_2
                v303.Direction = New_2
              end
            end
          end
          return namecall4(p144, v303)
        end
        return namecall4(p144, unpack(v302))
      end
      setreadonly(GetRawMetatable_4, true)
      v255.aimed = true
      return
    end
  end
end
local namecall5, v304
local function f70()
  v186 = true
  if v187 then
    return
  end
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  end
  v304 = P.ncMT()
  namecall5 = v304.__namecall
  setreadonly(v304, false)
  function v304.__namecall(p145, ...)
    local GetNamecallMethod_5 = getnamecallmethod()
    local v306 = { ... }
    if p145 == ballService.RF.Interact and GetNamecallMethod_5 == "InvokeServer" then
      local v307 = v306[1]
      if type(v307) == "table" and v307.Move == "Spike" and v186 then
        v307.Charge = 1
        v307.SpecialCharge = 1
        v307.HoldDuration = 1
        if type(v307.CustomClient) == "table" then
          v307.CustomClient.HoldDuration = 1
        else
          v307.CustomClient = { HoldDuration = 1 }
        end
      end
      return namecall5(p145, unpack(v306))
    end
    return namecall5(p145, ...)
  end
  setreadonly(v304, true)
  v187 = true
end
local function f71()
  v186 = false
end
local v344 = {
  active = false,
  links = {},
  damped = {},
  paused = {},
  loud = {
    [Enum.AnimationPriority.Action] = true,
    [Enum.AnimationPriority.Action2] = true,
    [Enum.AnimationPriority.Action3] = true,
    [Enum.AnimationPriority.Action4] = true,
  },
}
function v344.gag(p155)
  if type(getconnections) ~= "function" then
    return
  else
    local v345, v346 = pcall(getconnections, p155)
    if not v345 or type(v346) ~= "table" then
      return
    end
    for index61, value67 in ipairs(v346) do
      local Value67 = value67
      pcall(function()
        if Value67.Enabled ~= false then
          Value67:Disable()
          v344.paused[#v344.paused + 1] = Value67
        end
      end)
    end
    return
  end
end
function v344.quiet(p156)
  if not p156:IsA("Sound") then
    return
  end
  v344.damped[#v344.damped + 1] = { inst = p156, level = p156.Volume }
  pcall(function()
    p156.Volume = 0
    p156:Stop()
  end)
end
function v344.start()
  if v344.active then
    return
  else
    v344.active = true
    v344.gag(effects.OnClientEvent)
    v344.gag(effect.OnClientEvent)
    v344.animUntil = os.clock() + 0.2
    local Character_20 = localPlayer2.Character
    local Character17 = Character_20
      and Character_20:FindFirstChildWhichIsA("Animator", true)
    if Character17 then
      for index62, value68 in ipairs(Character17:GetPlayingAnimationTracks()) do
      end
      local AnimationPlayed = Character17.AnimationPlayed
      v344.links[#v344.links + 1] = AnimationPlayed:Connect(function(p157)
        if not v344.active or os.clock() > v344.animUntil then
          return
        end
      end)
    end
    for index63, value69 in ipairs({ workspaceService, soundService, Character_20 }) do
      if value69 then
        local DescendantAdded = value69.DescendantAdded
        v344.links[#v344.links + 1] = DescendantAdded:Connect(function(p158)
          if v344.active then
            v344.quiet(p158)
          end
        end)
      end
    end
    return
  end
end
function v344.stop()
  if not v344.active then
    return
  end
  v344.active = false
  for index64, value70 in ipairs(v344.links) do
    local Value70 = value70
    pcall(function() Value70:Disconnect() end)
  end
  v344.links = {}
  for index65, value71 in ipairs(v344.paused) do
    local Value71 = value71
    pcall(function() Value71:Enable() end)
  end
  v344.paused = {}
  for index66, value72 in ipairs(v344.damped) do
    local Value72 = value72
    if Value72.inst.Parent then
      pcall(function() Value72.inst.Volume = Value72.level end)
    end
  end
  v344.damped = {}
end
local function f73()
  local Character_21 = localPlayer2.Character
    and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
  local v351
  if not Character_21 then
    return nil
  else
    local v352, v353, v354 = v255.bounds()
    if not v352 then
      return nil
    else
      local Map_3 = workspaceService:FindFirstChild("Map")
      local BallCollideOnly_3 = Map_3 and Map_3:FindFirstChild("BallCollideOnly")
      local Net_3 = BallCollideOnly_3 and BallCollideOnly_3:FindFirstChild("Net")
      local Z_3 = Net_3 and Net_3.Position.Z or v352.Z
      local v355 = Net_3 and Net_3.Position.Y + Net_3.Size.Y * 0.5 or v354
      local Value_4 = localPlayer2.Team and localPlayer2.Team:GetAttribute("Index")
      if Value_4 == 1 then
        v351 = 1
      elseif Value_4 == 2 then
        v351 = -1
      else
        v351 = Character_21.Position.Z < Z_3 and 1 or -1
      end
      local f63_3 = f63()
      local Position_6 = f63_3 and f63_3.Position
      local Position7 = Position_6
      Position7 = Position_6 or Character_21.Position + Vector3.new(0, 6, 0)
      local MathAbs_2 = math.abs(Z_3 - Position7.Z)
      local MathMax_3 = math.max(MathAbs_2, 2)
      local MathClamp_4 = math.clamp(0.45 * (Position7.Y - v355) / MathMax_3, -0.05, 0.3)
      local MathMax_4 = math.max(v353.Z - 2, 1)
      local Vector3_11 = Vector3.new(
        v352.X + (Position7.X - v352.X) * 0.25, v354, v352.Z + v351 * MathMax_4 * 0.55
      )
      local Vector3_12 = Vector3.new(Vector3_11.X - Position7.X, 0, Vector3_11.Z - Position7.Z)
      if Vector3_12.Magnitude < 0.01 then
        return nil
      end
      return (Vector3_12.Unit - Vector3.new(0, MathClamp_4, 0)).Unit
    end
  end
end
local v362 = { steer = nil, expiry = 0, hooked = false }
local connect3
local function f74()
  if connect3 then
    connect3:Disconnect()
    connect3 = nil
  end
  v196 = false
end
function v362.install()
  if v362.hooked then
    return
  end
  local namecall6
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  else
    local GetRawMetatable_6 = P.ncMT()
    namecall6 = GetRawMetatable_6.__namecall
    setreadonly(GetRawMetatable_6, false)
    function GetRawMetatable_6.__namecall(p159, ...)
      local v364 = { ... }
      local GetNamecallMethod_7 = getnamecallmethod()
      if p159 == ballService.RF.Interact and GetNamecallMethod_7 == "InvokeServer" then
        local v366 = v364[1]
        local steer2 = v362.steer
        if type(v366) == "table" and typeof(steer2) == "Vector3" and os.clock() < v362.expiry then
          if v366.Move == "Spike" or v366.Move == "ServeSpike" then
            v366.LookVector = steer2
            v366.Direction = steer2
            local Vector3_13 = Vector3.new(steer2.X, 0, steer2.Z)
            if typeof(v366.TiltDirection) == "Vector3" and Vector3_13.Magnitude > 0.01 then
              local Vector3_14 = Vector3.new(v366.TiltDirection.X, 0, v366.TiltDirection.Z).Magnitude
              if Vector3_14 > 0.05 then
                local v367 = Vector3_13.Unit * Vector3_14
                v366.TiltDirection = Vector3.new(v367.X, v366.TiltDirection.Y, v367.Z)
              end
            end
          end
        end
        return namecall6(p159, v366)
      end
      return namecall6(p159, unpack(v364))
    end
    setreadonly(GetRawMetatable_6, true)
    v362.hooked = true
    return
  end
end
local function f75()
  local v368
  if not v188 then
    return
  elseif not firesignal then
    return
  else
    local DoMove = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.DoMove
    v344.start()
    v368 = v178
    v178 = true
    f39(300)
    local f73_2 = f73() or currentCamera2.CFrame.LookVector
    v362.steer = f73_2
    v362.expiry = os.clock() + 0.8
    v362.install()
    firesignal(DoMove.OnClientEvent, "Spike", false, false, f73_2)
    task.spawn(function()
      task.wait(0.3)
      v178 = v368
      if v368 then
        f39(v179)
      else
        f37()
      end
      v344.stop()
    end)
    return
  end
end
local function f76()
  if connect3 then
    return
  end
  local DoMove_2 = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.DoMove
  connect3 = userInputService.JumpRequest:Connect(function()
    if v196 then
      task.wait(0.03)
      if firesignal then
        firesignal(DoMove_2.OnClientEvent, "Spike", false, false)
      end
    end
  end)
  v196 = true
end
do
  local function f77()
    local ScreenGui_2 = Instance.new("ScreenGui")
    ScreenGui_2.Name = v176
    hidegui(ScreenGui_2)
    ScreenGui_2.ResetOnSpawn = false
    textButton2 = Instance.new("TextButton")
    textButton2.Size = UDim2.new(0, 50, 0, 50)
    textButton2.Position = UDim2.new(0.5, -25, 0.85, -25)
    textButton2.BackgroundColor3 = Color3.fromRGB(255, 165, 0)
    textButton2.Text = "Spike"
    textButton2.TextColor3 = Color3.fromRGB(255, 255, 255)
    textButton2.TextScaled = true
    textButton2.Font = Enum.Font.GothamBold
    textButton2.Parent = ScreenGui_2
    textButton2.BackgroundTransparency = 0.2
    textButton2.BorderSizePixel = 0
    textButton2.Selectable = false
    local UICorner_4 = Instance.new("UICorner")
    UICorner_4.CornerRadius = UDim.new(1, 0)
    UICorner_4.Parent = textButton2
    local v369 = false
    local position8, position9
    textButton2.InputBegan:Connect(function(input)
      if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        v369 = true
        position8 = input.Position
        position9 = textButton2.Position
        input.Changed:Connect(function()
          if input.UserInputState == Enum.UserInputState.End then
            v369 = false
          end
        end)
      end
    end)
    textButton2.InputChanged:Connect(function(input2)
      if v369
        and (input2.UserInputType == Enum.UserInputType.MouseMovement
          or input2.UserInputType == Enum.UserInputType.Touch) then
        local v370 = input2.Position - position8
        textButton2.Position = UDim2.new(
          position9.X.Scale, position9.X.Offset + v370.X, position9.Y.Scale,
          position9.Y.Offset + v370.Y
        )
      end
    end)
    textButton2.MouseButton1Click:Connect(function() f75() end)
    textButton2.Visible = false
    return textButton2
  end
  textButton2 = f77()
  f36(userInputService.JumpRequest:Connect(function()
    if not v224 and not v225 then
      return
    end
    local Character_22 = localPlayer2.Character
    local v371
    if not Character_22 or not Character_22.PrimaryPart then
      return
    elseif os.clock() - (v228.__kazanaAt or 0) < 0.35 then
      return
    else
      v228.__kazanaAt = os.clock()
      v371 = v225
      if P.Share then
        P.Share.send("kazana", v371 and "KazanaWhite" or "KazanaBlue")
      end
      local Effects_2 = replicatedStorage.Assets:FindFirstChild("Effects")
      local Effects3 = Effects_2
        and Effects_2:FindFirstChild(v371 and "KazanaWhite" or "KazanaBlue")
      if not Effects3 then
        return
      end
      v2090 = getthreadidentity and getthreadidentity()
      pcall(function()
        require(Effects3)(Character_22)
        require(replicatedStorage.Tools.Sound).fromName(v371 and "Kazana_White" or "Kazana_Blue")({})
      end)
      return
    end
  end))
end
local f78
local function f79()
  if not v191 then
    return
  else
    local Character_23 = localPlayer2.Character
    if not Character_23 then
      return
    else
      local HumanoidRootPart_9 = Character_23:FindFirstChild("HumanoidRootPart")
      if not HumanoidRootPart_9 then
        return
      else
        local v372 = 10
        local unit4 = nil
        local f63_4 = f63()
        if f63_4 then
          local Vector3_15 = Vector3.new(
            f63_4.Position.X - HumanoidRootPart_9.Position.X, 0,
            f63_4.Position.Z - HumanoidRootPart_9.Position.Z
          )
          if Vector3_15.Magnitude > 0.01 then
            unit4 = Vector3_15.Unit
            v372 = math.clamp(Vector3_15.Magnitude - 1, 0, 16)
          end
        end
        if not unit4 then
          local LookVector_5 = currentCamera2.CFrame.LookVector
          unit4 = Vector3.new(LookVector_5.X, 0, LookVector_5.Z).Unit
        end
        f78(unit4)
        tweenService:Create(HumanoidRootPart_9, TweenInfo.new(0.2, Enum.EasingStyle.Linear), {
          CFrame = CFrame.new(HumanoidRootPart_9.Position + unit4 * v372)
            * CFrame.Angles(0, math.rad(HumanoidRootPart_9.Orientation.Y), 0),
        }):Play()
        return
      end
    end
  end
end
function f78(direction)
  pcall(function()
    require(replicatedStorage.Content.Effect):Play("KuraiDashFX")({
      Player = localPlayer2,
      Direction = direction,
    })
  end)
end
local function f80()
  local ScreenGui_3 = Instance.new("ScreenGui")
  ScreenGui_3.Name = v176
  hidegui(ScreenGui_3)
  ScreenGui_3.ResetOnSpawn = false
  textButton3 = Instance.new("TextButton")
  textButton3.Size = UDim2.new(0, 50, 0, 50)
  textButton3.Position = UDim2.new(0.15, -25, 0.8, -25)
  textButton3.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
  textButton3.Text = "Dash"
  textButton3.TextColor3 = Color3.fromRGB(255, 255, 255)
  textButton3.TextScaled = true
  textButton3.Font = Enum.Font.GothamBold
  textButton3.Parent = ScreenGui_3
  textButton3.BackgroundTransparency = 0.2
  textButton3.BorderSizePixel = 0
  textButton3.Selectable = false
  local UICorner_5 = Instance.new("UICorner")
  UICorner_5.CornerRadius = UDim.new(1, 0)
  UICorner_5.Parent = textButton3
  local v375 = false
  local position10, position11
  textButton3.InputBegan:Connect(function(input3)
    if input3.UserInputType == Enum.UserInputType.MouseButton1
      or input3.UserInputType == Enum.UserInputType.Touch then
      v375 = true
      position10 = input3.Position
      position11 = textButton3.Position
      input3.Changed:Connect(function()
        if input3.UserInputState == Enum.UserInputState.End then
          v375 = false
        end
      end)
    end
  end)
  textButton3.InputChanged:Connect(function(input4)
    if v375
      and (input4.UserInputType == Enum.UserInputType.MouseMovement
        or input4.UserInputType == Enum.UserInputType.Touch) then
      local v376 = input4.Position - position10
      textButton3.Position = UDim2.new(
        position11.X.Scale, position11.X.Offset + v376.X, position11.Y.Scale,
        position11.Y.Offset + v376.Y
      )
    end
  end)
  textButton3.MouseButton1Click:Connect(f79)
  textButton3.Visible = false
  return textButton3
end
local function f81()
  if not ballService then
    return
  else
    local f65_3 = f65()
    if not f65_3 then
      return
    else
      local Vector3_16 = Vector3.new(0, -1, 0)
      local Interact_2 = ballService.RF.Interact
      if Interact_2 then
        Interact_2:InvokeServer({
          Charge = 1,
          Move = "Block",
          SpecialCharge = 0,
          TiltDirection = Vector3.new(-0.1260179579258, 1, 0.99202799797058),
          LookVector = Vector3_16,
          MoveDirection = Vector3.new(0, 0, 0),
          ClientCanRunSpecial = false,
          From = "Client",
          BallId = f65_3,
          Timestamp = tick(),
          CustomClient = {},
        })
      end
      return
    end
  end
end
f80()
local function f82()
  local ScreenGui_4 = Instance.new("ScreenGui")
  ScreenGui_4.Name = v176
  hidegui(ScreenGui_4)
  ScreenGui_4.ResetOnSpawn = false
  textButton4 = Instance.new("TextButton")
  textButton4.Size = UDim2.new(0, 50, 0, 50)
  textButton4.Position = UDim2.new(0.35, -25, 0.8, -25)
  textButton4.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
  textButton4.Text = "Stop"
  textButton4.TextColor3 = Color3.fromRGB(255, 255, 255)
  textButton4.TextScaled = true
  textButton4.Font = Enum.Font.GothamBold
  textButton4.Parent = ScreenGui_4
  textButton4.BackgroundTransparency = 0.2
  textButton4.BorderSizePixel = 0
  textButton4.Selectable = false
  local UICorner_6 = Instance.new("UICorner")
  UICorner_6.CornerRadius = UDim.new(1, 0)
  UICorner_6.Parent = textButton4
  local v378 = false
  local position12, position13
  textButton4.InputBegan:Connect(function(input5)
    if input5.UserInputType == Enum.UserInputType.MouseButton1
      or input5.UserInputType == Enum.UserInputType.Touch then
      v378 = true
      position12 = input5.Position
      position13 = textButton4.Position
      input5.Changed:Connect(function()
        if input5.UserInputState == Enum.UserInputState.End then
          v378 = false
        end
      end)
    end
  end)
  textButton4.InputChanged:Connect(function(input6)
    if v378
      and (input6.UserInputType == Enum.UserInputType.MouseMovement
        or input6.UserInputType == Enum.UserInputType.Touch) then
      local v379 = input6.Position - position12
      textButton4.Position = UDim2.new(
        position13.X.Scale, position13.X.Offset + v379.X, position13.Y.Scale,
        position13.Y.Offset + v379.Y
      )
    end
  end)
  textButton4.MouseButton1Click:Connect(function() f81() end)
  textButton4.Visible = v189
  return textButton4
end
do
  local function f83()
    local v380 = {
      enabled = false,
      move = "Auto",
      netRange = 9,
      lateral = 14,
      reach = 16,
      delay = 0.05,
      cooldown = 0.5,
      autoJump = true,
    }
    local v381 = false
    local v382 = 0
    local function f84(p160)
      return (pcall(p160))
    end
    local v384, gameController
    local function f85()
      if v384 and gameController then
        return true
      end
      f84(function()
        v384 = require(replicatedFirst.Controllers.GameController.Handlers)
        gameController = require(replicatedStorage.Packages.Knit).GetController("GameController")
      end)
      return v384 ~= nil and gameController ~= nil
    end
    local function f86()
      local Tagged = collectionService:GetTagged("Net")[1]
      if Tagged and Tagged:IsA("BasePart") then
        return Tagged
      else
        local Map_4 = workspaceService:FindFirstChild("Map")
        local BallCollideOnly_4 = Map_4 and Map_4:FindFirstChild("BallCollideOnly")
        return BallCollideOnly_4 and BallCollideOnly_4:FindFirstChild("Net")
      end
    end
    local function f87(p161, p162)
      local Team_3 = localPlayer2.Team
      local Value_5 = Team_3 and Team_3:GetAttribute("Index")
      if Value_5 == 1 then
        return -1
      end
      if Value_5 == 2 then
        return 1
      end
      return p161.Position.Z >= p162 and 1 or -1
    end
    local function f88(p163, p164)
      local Z_4 = p164.Position.Z
      local v386 = p164.Position.Y + p164.Size.Y * 0.5
      local f87_2 = f87(p163, Z_4)
      local v388 = (p163.Position.Z - Z_4) * f87_2
      if v388 < 0 or v388 > v380.netRange then
        return nil
      else
        local f63_5 = f63()
        if not f63_5 then
          return nil
        elseif f63_5.Position.Y < v386 - 3 then
          return nil
        elseif math.abs(f63_5.Position.Z - Z_4) > v380.netRange + 6 then
          return nil
        elseif math.abs(f63_5.Position.X - p163.Position.X) > v380.lateral then
          return nil
        else
          local Team_4 = localPlayer2.Team
          for index69, value73 in ipairs(players:GetPlayers()) do
            if value73 ~= localPlayer2 and (Team_4 == nil or value73.Team ~= Team_4) then
              local Character_24 = value73.Character
              local Character20 = Character_24
              Character20 = Character_24
                and Character_24:FindFirstChild("HumanoidRootPart")
              if Character20 and Character_24:GetAttribute("Jumping") then
                local v390 = (Character20.Position.Z - Z_4) * f87_2
                if v390 < 0 and -v390 <= v380.netRange + 4
                  and (f63_5.Position - Character20.Position).Magnitude <= v380.reach
                  and math.abs(Character20.Position.X - p163.Position.X) <= v380.lateral then
                  return f63_5, Z_4, f87_2
                end
              end
            end
          end
          return nil
        end
      end
    end
    local function f89(p165, p166, p167)
      if v380.move ~= "Auto" then
        return v380.move
      end
      if (p165.Position.Z - p166) * p167 > 0 then
        return "Spike"
      end
      return "Block"
    end
    local function f90(actionName)
      if not f85() then
        return
      end
      local States = v384.States
      if States.IsBusy:get() or States.IsStunned:get() or States.IsServing:get() then
        return
      end
      if not States.IsPlaying:get() then
        return
      end
      if replicatedStorage:GetAttribute("ServedByTeam") then
        return
      end
      v381 = true
      task.spawn(function()
        if v380.autoJump and not States.IsJumping:get() then
          f84(function() gameController:PerformJump() end)
        end
        if v380.delay > 0 then
          task.wait(v380.delay)
        end
        f84(function()
          gameController:DoMove({
            ActionName = actionName,
            IsAerial = true,
            InputState = Enum.UserInputState.Begin,
            Metadata = {},
          })
        end)
        v382 = os.clock()
        v381 = false
      end)
    end
    f36(runService.Heartbeat:Connect(function()
      if not v380.enabled or v381 then
        return
      elseif os.clock() - v382 < v380.cooldown then
        return
      else
        local Character_25 = localPlayer2.Character
        local Character21 = Character_25
          and Character_25:FindFirstChild("HumanoidRootPart")
        if not Character21 then
          return
        else
          local f86_2 = f86()
          if not f86_2 then
            return
          else
            local v392, v393, v394 = f88(Character21, f86_2)
            if not v392 then
              return
            end
            f90(f89(v392, v393, v394))
            return
          end
        end
      end
    end))
    return { state = v380 }
  end
  v395 = f83()
end
local f91
local function f92()
  local unit5
  if not ballService then
    return
  else
    local f65_4 = f65()
    if not f65_4 then
      return
    else
      local f91_2 = f91()
      if not f91_2 then
        return
      else
        local HumanoidRootPart_10 = f91_2.Character:FindFirstChild("HumanoidRootPart")
        local Character_26 = localPlayer2.Character
          and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
        if not HumanoidRootPart_10 or not Character_26 then
          return
        else
          local Unit_3 = (HumanoidRootPart_10.Position - Character_26.Position).Unit
          local Vector3_17 = Vector3.new(Unit_3.X, 1, Unit_3.Z)
          local Vector3_18 = Vector3.new(Unit_3.X, 0, Unit_3.Z)
          if Vector3_18.Magnitude > 0 then
            unit5 = Vector3_18.Unit
          else
            unit5 = Vector3.new(0.1756955832243, 9.2147594443759e-8, -0.98444455862045)
          end
          local Interact_3 = ballService.RF.Interact
          if Interact_3 then
            Interact_3:InvokeServer({
              Charge = 1,
              Move = "JumpSet",
              SpecialCharge = 0.99999963647062,
              TiltDirection = Vector3_17,
              LookVector = unit5,
              MoveDirection = Vector3.new(0, 0, 0),
              ClientCanRunSpecial = false,
              From = "Client",
              Timestamp = tick(),
              BallId = f65_4,
              CustomClient = {},
            })
          end
          return
        end
      end
    end
  end
end
function f91()
  local MathHuge_5 = math.huge
  local Character_27 = localPlayer2.Character
    and localPlayer2.Character:FindFirstChild("HumanoidRootPart")
  if not Character_27 then
    return nil
  end
  local v398
  for index70, value74 in ipairs(players:GetPlayers()) do
    if value74 ~= localPlayer2 and value74.Team == localPlayer2.Team then
      local Character_28 = value74.Character
      if Character_28 then
        local HumanoidRootPart_11 = Character_28:FindFirstChild("HumanoidRootPart")
        if HumanoidRootPart_11 then
          local Magnitude_6 = (HumanoidRootPart_11.Position - Character_27.Position).Magnitude
          if Magnitude_6 < MathHuge_5 then
            MathHuge_5 = Magnitude_6
            v398 = value74
          end
        end
      end
    end
  end
  return v398
end
local function f93()
  local ScreenGui_5 = Instance.new("ScreenGui")
  ScreenGui_5.Name = v176
  hidegui(ScreenGui_5)
  ScreenGui_5.ResetOnSpawn = false
  textButton5 = Instance.new("TextButton")
  textButton5.Size = UDim2.new(0, 50, 0, 50)
  textButton5.Position = UDim2.new(0.65, -25, 0.8, -25)
  textButton5.BackgroundColor3 = Color3.fromRGB(50, 150, 255)
  textButton5.Text = "Aim"
  textButton5.TextColor3 = Color3.fromRGB(255, 255, 255)
  textButton5.TextScaled = true
  textButton5.Font = Enum.Font.GothamBold
  textButton5.Parent = ScreenGui_5
  textButton5.BackgroundTransparency = 0.2
  textButton5.BorderSizePixel = 0
  textButton5.Selectable = false
  local UICorner_7 = Instance.new("UICorner")
  UICorner_7.CornerRadius = UDim.new(1, 0)
  UICorner_7.Parent = textButton5
  local v399 = false
  local position14, position15
  textButton5.InputBegan:Connect(function(input7)
    if input7.UserInputType == Enum.UserInputType.MouseButton1
      or input7.UserInputType == Enum.UserInputType.Touch then
      v399 = true
      position14 = input7.Position
      position15 = textButton5.Position
      input7.Changed:Connect(function()
        if input7.UserInputState == Enum.UserInputState.End then
          v399 = false
        end
      end)
    end
  end)
  textButton5.InputChanged:Connect(function(input8)
    if v399
      and (input8.UserInputType == Enum.UserInputType.MouseMovement
        or input8.UserInputType == Enum.UserInputType.Touch) then
      local v400 = input8.Position - position14
      textButton5.Position = UDim2.new(
        position15.X.Scale, position15.X.Offset + v400.X, position15.Y.Scale,
        position15.Y.Offset + v400.Y
      )
    end
  end)
  textButton5.MouseButton1Click:Connect(function() f92() end)
  textButton5.Visible = v190
  return textButton5
end
do
  f36(runService.RenderStepped:Connect(function()
    if not v199 then
      if bodyVelocity then
        bodyVelocity:Destroy()
        bodyVelocity = nil
      end
      return
    else
      local Character_29 = localPlayer2.Character
      local Humanoid_5 = Character_29 and Character_29:FindFirstChildOfClass("Humanoid")
      local Character23 = Character_29
      Character23 = Character_29 and Character_29:FindFirstChild("HumanoidRootPart")
      local v401 = not Humanoid_5
      local HumanoidRootPart21 = Character23
      if v401 or not HumanoidRootPart21 then
        return
      else
        if not bodyVelocity or bodyVelocity.Parent ~= HumanoidRootPart21 then
          if bodyVelocity then
            bodyVelocity:Destroy()
          end
          bodyVelocity = Instance.new("BodyVelocity")
          bodyVelocity.Name = v176
          bodyVelocity.MaxForce = Vector3.zero
          bodyVelocity.Velocity = Vector3.zero
          bodyVelocity.P = 12500
          bodyVelocity:SetAttribute("NoirOwned", true)
          bodyVelocity.Parent = HumanoidRootPart21
        end
        local MoveDirection = Humanoid_5.MoveDirection
        if MoveDirection.Magnitude == 0 then
          if v228.__controls == nil then
            local v403, v404 = pcall(function()
              return require(localPlayer2.PlayerScripts.PlayerModule):GetControls()
            end)
            v228.__controls = v403 and v404 or false
          end
          if v228.__controls then
            local v405, vectorToWorldSpace = pcall(
              v228.__controls.GetMoveVector, v228.__controls
            )
            if v405 and typeof(vectorToWorldSpace) == "Vector3"
              and vectorToWorldSpace.Magnitude > 0 then
              local CurrentCamera_2 = workspaceService.CurrentCamera
              if CurrentCamera_2 then
                vectorToWorldSpace = CurrentCamera_2.CFrame:VectorToWorldSpace(vectorToWorldSpace)
              end
              MoveDirection = Vector3.new(vectorToWorldSpace.X, 0, vectorToWorldSpace.Z)
            end
          end
        end
        if Humanoid_5.FloorMaterial == Enum.Material.Air and MoveDirection.Magnitude > 0 then
          bodyVelocity.MaxForce = Vector3.new(math.huge, 0, math.huge)
          bodyVelocity.Velocity = MoveDirection.Unit * v200
        else
          bodyVelocity.MaxForce = Vector3.zero
          bodyVelocity.Velocity = Vector3.zero
        end
        return
      end
    end
  end))
  local function f94(p168)
    if not p168.Character or v194[p168] then
      return
    else
      local Color3_3 = Color3.fromRGB(255, 72, 72)
      local Highlight = Instance.new("Highlight")
      Highlight.Name = v176
      Highlight.Adornee = p168.Character
      Highlight.FillColor = Color3_3
      Highlight.FillTransparency = 0.72
      Highlight.OutlineTransparency = 0
      Highlight.OutlineColor = Color3_3
      Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
      Highlight.Parent = p168.Character
      v194[p168] = Highlight
      return
    end
  end
  local function f95(p169)
    if p169 == localPlayer2 then
      return false
    end
    if not p169.Team or not localPlayer2.Team then
      return false
    end
    return p169.Team ~= localPlayer2.Team
  end
  local function f97(p170)
    if v195[p170] then
      for key9, value75 in pairs(v195[p170]) do
        value75:Disconnect()
      end
      v195[p170] = nil
    end
    f96(p170)
  end
  function f96(p171)
    if v194[p171] then
      v194[p171]:Destroy()
      v194[p171] = nil
    end
  end
  local function f98(p172)
    if p172 == localPlayer2 then
      return
    else
      local function f99(p173)
        f97(p172)
        local Humanoid_6 = p173:WaitForChild("Humanoid", 3)
        if not Humanoid_6 or not p173:FindFirstChild("Head") then
          return
        else
          local Connection_2 = Humanoid_6.StateChanged:Connect(function(p174, p175)
            if not v193 or not f95(p172) then
              f96(p172)
              return
            end
            if p175 == Enum.HumanoidStateType.Jumping or p175 == Enum.HumanoidStateType.Freefall then
              f94(p172)
            elseif p175 == Enum.HumanoidStateType.Landed
              or p175 == Enum.HumanoidStateType.Running then
              f96(p172)
            end
          end)
          local Connection_3 = runService.Heartbeat:Connect(function()
            if not v193 or not p172.Character or not f95(p172) then
              f96(p172)
              return
            else
              local GetState = Humanoid_6:GetState()
              if GetState == Enum.HumanoidStateType.Jumping
                or GetState == Enum.HumanoidStateType.Freefall then
                f94(p172)
              else
                f96(p172)
              end
              return
            end
          end)
          v195[p172] = { f36(Connection_2), f36(Connection_3) }
          return
        end
      end
      if p172.Character then
        f99(p172.Character)
      end
      f36(p172.CharacterAdded:Connect(f99))
      return
    end
  end
  for index71, value76 in ipairs(players:GetPlayers()) do
    f98(value76)
  end
  f36(players.PlayerAdded:Connect(f98))
end
local function f100()
  v197 = false
end
local namecall7, v406
local function f101()
  v197 = true
  if v198 then
    return
  end
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  end
  v406 = P.ncMT()
  namecall7 = v406.__namecall
  setreadonly(v406, false)
  function v406.__namecall(p176, ...)
    local GetNamecallMethod_8 = getnamecallmethod()
    local v408 = p176 == serve
    local V408 = v408
    local v410 = { ... }
    if v408 then
      V408 = GetNamecallMethod_8 == "InvokeServer" and v197
    end
    if V408 then
      v410[2] = 5
      return namecall7(p176, unpack(v410))
    end
    return namecall7(p176, ...)
  end
  setreadonly(v406, true)
  v198 = true
end
local connect6
local function f102()
  local primaryPart, humanoid6, metadata, gameController2, v411
  if not v192 then
    return
  else
    local Character_30 = localPlayer2.Character
    if not Character_30 or not Character_30.PrimaryPart then
      return
    end
    primaryPart = Character_30.PrimaryPart
    humanoid6 = Character_30:FindFirstChildOfClass("Humanoid")
    if not humanoid6 or humanoid6.Health <= 0 then
      return
    end
    metadata = { Acceleration = -10000, TerminalVelocity = -300, Duration = 2 }
    gameController2 = nil
    v2368 = getthreadidentity and getthreadidentity()
    pcall(function()
      local Module_2 = require(replicatedStorage.Content.Ability.LeadFeet)
      if type(Module_2) == "table" and type(Module_2.Metadata) == "table" then
        metadata = Module_2.Metadata
      end
      gameController2 = require(replicatedStorage.Packages.Knit).GetController("GameController")
      if gameController2 then
        gameController2.IsBusy:set(false)
      end
      require(replicatedStorage.Content.Effect):Play("LeadFeetFX")({ Player = localPlayer2 })
      require(replicatedFirst.Controllers.GameController.Actions.Move.Jump).stop()
      if gameController2 then
        gameController2.IsBusy:set(true)
      end
    end)
    if connect6 then
      connect6:Disconnect()
      connect6 = nil
    end
    v411 = os.clock() + (metadata.Duration or 2)
    connect6 = runService.Heartbeat:Connect(function(delta)
      if not primaryPart.Parent or humanoid6.FloorMaterial ~= Enum.Material.Air
        or os.clock() >= v411 then
        if gameController2 then
          gameController2.IsBusy:set(false)
        end
        if connect6 then
          connect6:Disconnect()
          connect6 = nil
        end
        return
      else
        local AssemblyLinearVelocity_2 = primaryPart.AssemblyLinearVelocity
        local MathMax_5 = math.max(AssemblyLinearVelocity_2.Y
          + (metadata.Acceleration or -10000) * delta, metadata.TerminalVelocity or -300)
        primaryPart.AssemblyLinearVelocity = Vector3.new(
          AssemblyLinearVelocity_2.X, MathMax_5, AssemblyLinearVelocity_2.Z
        )
        return
      end
    end)
    return
  end
end
do
  local function f103()
    local ScreenGui_6 = Instance.new("ScreenGui")
    ScreenGui_6.Name = v176
    hidegui(ScreenGui_6)
    ScreenGui_6.ResetOnSpawn = false
    textButton6 = Instance.new("TextButton")
    textButton6.Size = UDim2.new(0, 50, 0, 50)
    textButton6.Position = UDim2.new(0.25, -25, 0.8, -25)
    textButton6.BackgroundColor3 = Color3.fromRGB(0, 255, 200)
    textButton6.Text = "LF"
    textButton6.TextColor3 = Color3.fromRGB(255, 255, 255)
    textButton6.TextScaled = true
    textButton6.Font = Enum.Font.GothamBold
    textButton6.Parent = ScreenGui_6
    textButton6.BackgroundTransparency = 0.2
    textButton6.BorderSizePixel = 0
    textButton6.Selectable = false
    local UICorner_8 = Instance.new("UICorner")
    UICorner_8.CornerRadius = UDim.new(1, 0)
    UICorner_8.Parent = textButton6
    local v414 = false
    local position16, position17
    textButton6.InputBegan:Connect(function(input9)
      if input9.UserInputType == Enum.UserInputType.MouseButton1
        or input9.UserInputType == Enum.UserInputType.Touch then
        v414 = true
        position16 = input9.Position
        position17 = textButton6.Position
        input9.Changed:Connect(function()
          if input9.UserInputState == Enum.UserInputState.End then
            v414 = false
          end
        end)
      end
    end)
    textButton6.InputChanged:Connect(function(input10)
      if v414
        and (input10.UserInputType == Enum.UserInputType.MouseMovement
          or input10.UserInputType == Enum.UserInputType.Touch) then
        local v415 = input10.Position - position16
        textButton6.Position = UDim2.new(
          position17.X.Scale, position17.X.Offset + v415.X, position17.Y.Scale,
          position17.Y.Offset + v415.Y
        )
      end
    end)
    textButton6.MouseButton1Click:Connect(f102)
    textButton6.Visible = false
    return textButton6
  end
  f103()
  local function f104()
    v211 = {}
    local Module_3 = require(replicatedStorage.Content.Item)
    local Entities_2 = replicatedStorage.Content.Item:FindFirstChild("Entities")
    if Entities_2 and Module_3 and Module_3.Type then
      for index72, value77 in ipairs(Entities_2:GetChildren()) do
        if value77:IsA("ModuleScript") then
          local Module_4 = require(value77)
          if Module_4 and type(Module_4) == "table" and Module_4.Type == Module_3.Type.Jersey then
            table.insert(v211, tostring(Module_4.Id or value77.Name))
          end
        end
      end
    end
    if #v211 == 0 then
      local Assets_2 = replicatedStorage.Assets
        and replicatedStorage.Assets:FindFirstChild("Jersey")
      if Assets_2 then
        for index73, value78 in ipairs(Assets_2:GetChildren()) do
          table.insert(v211, value78.Name)
        end
      end
    end
    table.sort(v211)
    return v211
  end
  f104()
end
local function f105(p177)
  local Character_31 = localPlayer2.Character
  if not Character_31 or not Character_31:FindFirstChild("UpperTorso") then
    return false
  end
  local Assets_3 = replicatedStorage:FindFirstChild("Assets")
  Assets_3 = Assets_3 and Assets_3:FindFirstChild("Jersey")
  if not Assets_3 then
    return false
  else
    if not v228.__jerseyHook then
      v228.__jerseyHook = localPlayer2.CharacterAdded:Connect(function(character26)
        v418 = nil
        if character26:WaitForChild("UpperTorso", 10) and v219 then
          task.wait(1)
          f105(jersey)
        end
      end)
    end
    local function f106()
      for index74, value79 in ipairs(Character_31:GetChildren()) do
        if value79.Name == "JerseyFront" or value79.Name == "JerseyBack"
          or value79.Name == "_jerseyInstances" or value79:IsA("Clothing")
          or value79:IsA("ShirtGraphic") then
          value79:Destroy()
        end
      end
    end
    if not v219 then
      local v419 = v226[Character_31]
      if v419 then
        f106()
        for index75, value80 in ipairs(v419) do
          local Clone = value80:Clone()
          if Clone:IsA("SurfaceGui") then
            Clone.Adornee = Character_31:FindFirstChild("UpperTorso")
          end
          Clone.Parent = Character_31
        end
        v226[Character_31] = nil
      end
      v418 = nil
      return true
    else
      if not v226[Character_31] then
        local v420 = {}
        for index76, value81 in ipairs(Character_31:GetChildren()) do
          if value81.Name == "JerseyFront" or value81.Name == "JerseyBack"
            or value81:IsA("Clothing") or value81:IsA("ShirtGraphic") then
            table.insert(v420, value81:Clone())
          end
        end
        v226[Character_31] = v420
      end
      local function f107()
        local Shirt = Character_31:FindFirstChildOfClass("Shirt")
        if not Shirt then
          return nil
        end
        for index77, value82 in ipairs(Assets_3:GetChildren()) do
          for index78, value83 in ipairs(value82:GetChildren()) do
            local Shirt_2 = value83:FindFirstChild("Shirt")
            if Shirt_2 and Shirt_2:IsA("Shirt") and Shirt_2.ShirtTemplate == Shirt.ShirtTemplate then
              return value83.Name
            end
          end
        end
        return nil
      end
      local v421, v422 = pcall(require, replicatedStorage.Tools.Jersey)
      if not v421 or type(v422) ~= "table" or not v422.set then
        return false
      else
        v418 = v418 or f107()
        local v423, v424 = pcall(v422.set, {
          Player = localPlayer2,
          Character = Character_31,
          Id = p177 or jersey,
          TeamName = v418,
        })
        if not v423 then
          warn("[NoirMenu] jersey apply failed: " .. tostring(v424))
          return false
        end
        return true
      end
    end
  end
end
local function f108()
  local Assets_4 = replicatedStorage:FindFirstChild("Assets")
  Assets_4 = Assets_4 and Assets_4:FindFirstChild("Ball")
  local f109
  if not Assets_4 then
    return
  else
    function f109(p178)
      local v425 = v227[p178]
      if v425 then
        v425:Destroy()
        v227[p178] = nil
      end
      local v426 = v226[p178]
      if v426 then
        for key10, value84 in pairs(v426) do
          local Key10 = key10
          local Value84 = value84
          if Key10.Parent then
            pcall(function() Key10[Value84.field] = Value84.value end)
          end
        end
        v226[p178] = nil
      end
    end
    local function f110(p179)
      local PrimaryPart = p179.PrimaryPart
      local PrimaryPart2 = PrimaryPart
      PrimaryPart2 = PrimaryPart or p179:FindFirstChildWhichIsA("BasePart")
      local Assets3 = Assets_4
      local BasePart2 = PrimaryPart2
      local v431 = not BasePart2
      local Child = Assets3:FindFirstChild(ball)
      local v432
      if v431 or not Child then
        return
      else
        f109(p179)
        local GetDescendants = p179.GetDescendants
        v432 = {}
        local function f111(p180, p181, p182)
          v432[p180] = { field = p181, value = p180[p181] }
          p180[p181] = p182
        end
        for index79, value85 in ipairs(GetDescendants(p179)) do
          if value85:IsA("BasePart") then
            if value85.Name ~= v176 then
              f111(value85, "Transparency", 1)
            end
          elseif value85:IsA("Decal") or value85:IsA("Texture") then
            f111(value85, "Transparency", 1)
          elseif value85:IsA("Trail") or value85:IsA("ParticleEmitter") or value85:IsA("Beam")
            or value85:IsA("Light") or value85:IsA("Smoke") or value85:IsA("Fire")
            or value85:IsA("Sparkles") then
            f111(value85, "Enabled", false)
          end
        end
        v226[p179] = v432
        local Clone_2 = Child:Clone()
        Clone_2.Name = v177
        Clone_2.Parent = p179
        local v433 = {}
        if Clone_2:IsA("BasePart") then
          v433[#v433 + 1] = Clone_2
        end
        for index80, value86 in ipairs(Clone_2:GetDescendants()) do
          if value86:IsA("BasePart") then
            v433[#v433 + 1] = value86
          end
        end
        local IsType_2 = Clone_2:IsA("Model") and Clone_2.PrimaryPart or nil
        if not IsType_2 then
          local v434 = nil
          for index81, value87 in ipairs(v433) do
            if value87:IsA("BasePart") then
              local Z_5 = value87.Size.X * value87.Size.Y * value87.Size.Z
              local MathAbs_3 = math.abs(value87.Size.X - value87.Size.Y) < 0.5
              local V436 = MathAbs_3
              V436 = MathAbs_3 and math.abs(value87.Size.Y - value87.Size.Z) < 0.5
              local V435 = Z_5
              if value87:IsA("Part") and value87.Shape == Enum.PartType.Ball then
                V435 = V435 * 6
              elseif V436 then
                V435 = V435 * 3
              end
              if not v434 or V435 > v434 then
                IsType_2 = value87
                v434 = V435
              end
            end
          end
        end
        if IsType_2 then
          local ToObjectSpace = Clone_2:GetPivot():ToObjectSpace(IsType_2.CFrame)
          Clone_2:PivotTo(BasePart2.CFrame * ToObjectSpace:Inverse())
        else
          Clone_2:PivotTo(BasePart2.CFrame)
        end
        for index82, value88 in ipairs(v433) do
          value88.Anchored = false
          value88.CanCollide = false
          value88.CanQuery = false
          value88.CanTouch = false
          value88.Massless = true
          local WeldConstraint = Instance.new("WeldConstraint")
          WeldConstraint.Part0 = BasePart2
          WeldConstraint.Part1 = value88
          WeldConstraint.Parent = value88
        end
        v227[p179] = Clone_2
        return
      end
    end
    local v439 = {}
    for key11 in pairs(v227) do
      table.insert(v439, key11)
    end
    for index83, value89 in ipairs(v439) do
      f109(value89)
    end
    if not v220 then
      return
    end
    for index84, value90 in ipairs(workspaceService:GetChildren()) do
      if value90:IsA("Model") and value90.Name:match("^CLIENT_BALL_") then
        f110(value90)
      end
    end
    if not v228.__ballHook then
      v228.__ballHook = workspaceService.ChildAdded:Connect(function(child6)
        if not v220 or not child6:IsA("Model") or not child6.Name:match("^CLIENT_BALL_") then
          return
        end
        task.spawn(function()
          local count3 = 0
          while true do
            count3 = 1 + count3
            if not (40 >= count3) then
              break
            end
            if child6.PrimaryPart or child6:FindFirstChildWhichIsA("BasePart") then
              break
            end
            task.wait(0.05)
          end
          if v220 and child6.Parent then
            f108()
          end
        end)
      end)
    end
    return
  end
end
v440 = { enabled = false, hooked = false, charge = 1 }
function v440.effect(isStrong)
  local Character_32 = localPlayer2.Character
  local v441 = not Character_32
  local superDive
  if v441 or not Character_32.PrimaryPart then
    return
  else
    local Assets_5 = replicatedStorage:FindFirstChild("Assets")
    local Effects_3 = Assets_5 and Assets_5:FindFirstChild("Effects")
    superDive = Effects_3 and Effects_3:FindFirstChild("SuperDive")
    if not superDive then
      return
    end
    v2599 = getthreadidentity and getthreadidentity()
    pcall(function() task.spawn(require(superDive), Character_32, { IsStrong = isStrong }) end)
    return
  end
end
function v440.install()
  local dive
  if v440.hooked then
    return
  else
    local v442, v443 = pcall(require, replicatedStorage.Packages.Knit)
    if not v442 then
      return
    else
      local v444, v445 = pcall(v443.GetController, "GameController")
      if not v444 or type(v445) ~= "table" or type(v445.Dive) ~= "function" then
        return
      end
      dive = v445.Dive
      function v445.Dive(p183, p184, ...)
        local P184 = p184
        if not v440.enabled then
          return dive(p183, P184, ...)
        else
          local MathClamp_5 = math.clamp(v440.charge, 0, 1)
          local v448, v449 = pcall(require, replicatedStorage.Content.Style.Kimiro.Special)
          local Metadata = v448 and type(v449) == "table" and v449.Metadata
          if type(Metadata) == "table" then
            P184 = type(P184) == "table" and P184 or {}
            P184.MaxForce = Metadata.MaxForce
            P184.TimeScale = Metadata.TimeScale
            P184.StretchSpeedFactor = Metadata.StretchSpeedFactor
            P184.EasingStyle = Metadata.EasingStyle
            P184.Debounce = Metadata.Debounce
            if not P184.Target and typeof(Metadata.Power) == "NumberRange" then
              local Character_33 = localPlayer2.Character
              local Character28 = Character_33
              Character28 = Character_33 and Character_33:FindFirstChildOfClass("Humanoid")
              local moveDirection2 = Character28 and Character28.MoveDirection or Vector3.zero
              if moveDirection2.Magnitude < 0.5 and Character_33 then
                moveDirection2 = Character_33:GetPivot().LookVector
              end
              local Vector3_19 = Vector3.new(moveDirection2.X, 0, moveDirection2.Z)
              if Vector3_19.Magnitude > 0.01 then
                P184.Target = Vector3_19.Unit
                  * (Metadata.Power.Min + (Metadata.Power.Max - Metadata.Power.Min) * MathClamp_5)
              end
            end
          end
          local dive_2 = dive(p183, P184, ...)
          if dive_2 ~= nil then
            v440.effect(MathClamp_5 >= 0.5)
          end
          return dive_2
        end
      end
      v440.hooked = true
      return
    end
  end
end
v451 = { real = nil, want = {} }
function v451.mark(p185, p186)
  v451.want[p185] = p186 or nil
  if p186 then
    v451.wear()
  end
  local v452, v453 = pcall(require, replicatedStorage.Packages.Knit)
  local v454
  if not v452 then
    return
  else
    local v455, v456 = pcall(v453.GetController, "InventoryController")
    if not v455 or type(v456) ~= "table" or not v456.Inventory then
      return
    else
      local v457, v458 = pcall(function() return v456.Inventory:get() end)
      if not v457 or type(v458) ~= "table" then
        return
      else
        local TypeName_4 = type(getgenv) == "function" and getgenv() or _G
        local TypeName_5 = type(TypeName_4.NOIR_SESSION) == "table" and TypeName_4.NOIR_SESSION
          or nil
        if not v451.real then
          local vault2 = TypeName_5 and TypeName_5.vault or nil
          if vault2 and vault2.inventory then
            v451.real = vault2.inventory
            v451.realTitle = vault2.title
            v451.realEquipped = vault2.equipped or {}
          else
            local v459 = {}
            for key12, value91 in pairs(v458) do
              v459[key12] = value91
            end
            v451.real = v459
            v451.realTitle = localPlayer2:GetAttribute("User_Title")
            local v460, v461 = pcall(function() return v456.Equipped:get() end)
            local v462 = {}
            if v460 and type(v461) == "table" then
              for key13, value92 in pairs(v461) do
                v462[key13] = value92
              end
            end
            v451.realEquipped = v462
            if TypeName_5 then
              TypeName_5.vault = {
                inventory = v451.real,
                title = v451.realTitle,
                equipped = v451.realEquipped,
              }
            end
          end
        end
        local v463 = false
        local v464, v465, v466 = pairs(v451.want)
        if v464(v465, v466) then
          v463 = true
        end
        if not v463 then
          pcall(function() v456.Inventory:set(v451.real) end)
          v451.real = nil
          if TypeName_5 then
            TypeName_5.vault = nil
          end
          return
        else
          local v467, v468 = pcall(require, replicatedStorage.Content.Item)
          local Item = replicatedStorage.Content.Item
          local v469 = not v467
          local Entities_3 = Item:FindFirstChild("Entities")
          if v469 or not Entities_3 then
            return
          end
          v454 = {}
          for key14, value93 in pairs(v451.real) do
            v454[key14] = value93
          end
          for index85, value94 in ipairs(Entities_3:GetChildren()) do
            if value94:IsA("ModuleScript") and not v454[value94.Name] then
              local v470, v471 = pcall(require, value94)
              if v470 and type(v471) == "table" and v471.Type then
                for key15 in pairs(v451.want) do
                  if v471.Type == v468.Type[key15] then
                    v454[value94.Name] = 1
                    break
                  end
                end
              end
            end
          end
          pcall(function() v456.Inventory:set(v454) end)
          return
        end
      end
    end
  end
end
function v451.typeOf(p187)
  local Entities_4 = replicatedStorage.Content.Item:FindFirstChild("Entities")
  local Child_2 = Entities_4 and Entities_4:FindFirstChild(p187)
  if not Child_2 then
    return nil
  else
    local v472, v473 = pcall(require, Child_2)
    if v472 and type(v473) == "table" and v473.Type then
      return v473.Type, v473
    end
    return nil
  end
end
function v451.paint(p188, p189, p190)
  local realEquipped = v451.realEquipped or {}
  if p188 == "Title" then
    pcall(function()
      localPlayer2:SetAttribute(
        "User_Title", p189 and (p190 and p190.DisplayName or p189) or v451.realTitle
      )
    end)
  elseif p188 == "ScoreEffect" then
    scoreEffect = p189 or realEquipped.ScoreEffect or "SupernovaScoreEffect"
  elseif p188 == "Ball" then
    ball = p189 or realEquipped.Ball or "ClassicBall"
    task.spawn(function() pcall(f108) end)
  elseif p188 == "Jersey" then
    jersey = p189 or realEquipped.Jersey or "DragonTuxedoJersey"
    v418 = nil
    task.spawn(function() pcall(f105, jersey) end)
  elseif p188 == "PlayerCard" then
    if p189 then
      v207 = p189
    end
  end
end
function v451.setSlot(p191, p192)
  local v474, v475 = pcall(require, replicatedStorage.Packages.Knit)
  local v476
  if not v474 then
    return
  else
    local v477
    v477, v476 = pcall(v475.GetController, "InventoryController")
    if not v477 or type(v476) ~= "table" or not v476.Equipped then
      return
    else
      local v478, v479 = pcall(function() return v476.Equipped:get() end)
      if not v478 or type(v479) ~= "table" then
        return
      end
      return
    end
  end
end
function v451.currentSlot(p193)
  local v480, v481 = pcall(require, replicatedStorage.Packages.Knit)
  local v482
  if not v480 then
    return nil
  else
    local v483
    v483, v482 = pcall(v481.GetController, "InventoryController")
    if not v483 or type(v482) ~= "table" or not v482.Equipped then
      return nil
    else
      local v484, v485 = pcall(function() return v482.Equipped:get() end)
      if v484 and type(v485) == "table" then
        return v485[p193]
      end
      return nil
    end
  end
end
function v451.dress(p194)
  local v486, v487 = v451.typeOf(p194)
  if not v486 then
    return false
  end
  if v486 == "Title" or v486 == "ScoreEffect" or v486 == "Ball" or v486 == "Jersey"
    or v486 == "PlayerCard" then
    v451.paint(v486, p194, v487)
    v451.setSlot(v486, p194)
    return true
  end
  if v486 ~= "ProfileArt" then
    return false
  end
  v451.setSlot(v486, p194)
  return true
end
function v451.revert(p195)
  local realEquipped2 = v451.realEquipped and v451.realEquipped[p195] or nil
  v451.paint(p195, nil)
  v451.setSlot(p195, realEquipped2)
end
function v451.wear()
  if v451.worn then
    return
  end
  local v488, namecall8
  if not (getrawmetatable and setreadonly and getnamecallmethod) then
    return
  else
    local v489
    v489, v488 = pcall(function()
      return replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.InventoryService.RF.Equip
    end)
    if not v489 or not v488 then
      return
    else
      local GetRawMetatable_7 = P.ncMT()
      namecall8 = GetRawMetatable_7.__namecall
      setreadonly(GetRawMetatable_7, false)
      function GetRawMetatable_7.__namecall(p196, ...)
        local v491 = { ... }
        if p196 == v488 and getnamecallmethod() == "InvokeServer" then
          local v492 = v491[1]
          if type(v492) == "string" and v451.real then
            local v493, v494 = v451.typeOf(v492)
            if not v451.real[v492] then
              if v493 and v451.currentSlot(v493) == v492 then
                v451.revert(v493)
                return true
              end
              v451.dress(v492)
              return true
            elseif v493 then
              v451.paint(v493, v492, v494)
            end
          end
          return namecall8(p196, unpack(v491))
        end
        return namecall8(p196, unpack(v491))
      end
      setreadonly(GetRawMetatable_7, true)
      v451.worn = true
      return
    end
  end
end
v495 = {
  enabled = false,
  marker = nil,
  label = nil,
  tracked = nil,
  last = nil,
  stamp = 0,
  drift = Vector3.zero,
}
function v495.clear()
  if v495.marker then
    v495.marker:Destroy()
    v495.marker = nil
    v495.label = nil
  end
  v495.tracked = nil
  v495.last = nil
  v495.drift = Vector3.zero
end
function v495.build()
  local Part_2 = Instance.new("Part")
  Part_2.Name = v176
  Part_2.Shape = Enum.PartType.Cylinder
  Part_2.Size = Vector3.new(0.2, 7, 7)
  Part_2.Anchored = true
  Part_2.CanCollide = false
  Part_2.CanQuery = false
  Part_2.CanTouch = false
  Part_2.Material = Enum.Material.Neon
  Part_2.Transparency = 0.35
  Part_2.CastShadow = false
  Part_2.Parent = currentCamera2
  local BillboardGui = Instance.new("BillboardGui")
  BillboardGui.Size = UDim2.new(0, 90, 0, 30)
  BillboardGui.StudsOffset = Vector3.new(0, 4, 0)
  BillboardGui.AlwaysOnTop = true
  BillboardGui.Parent = Part_2
  local TextLabel_4 = Instance.new("TextLabel")
  TextLabel_4.Size = UDim2.fromScale(1, 1)
  TextLabel_4.BackgroundTransparency = 1
  TextLabel_4.TextScaled = true
  TextLabel_4.Font = Enum.Font.GothamBold
  TextLabel_4.TextStrokeTransparency = 0
  TextLabel_4.Parent = BillboardGui
  v495.marker = Part_2
  v495.label = TextLabel_4
end
function v495.gravity()
  local v496, v497 = pcall(function()
    local Module_5 = require(replicatedStorage.Configuration.Game)
    local Module_6 = require(replicatedStorage.Common.State)
    return Module_6.get(replicatedStorage, Module_6.Id.Modifier, "BallGravity", Module_5.Physics.Gravity)
  end)
  if v496 and type(v497) == "number" and v497 > 0 then
    return v497
  end
  return 17
end
function v495.velocity(p197)
  local v500, v501 = pcall(require, replicatedStorage.Packages.Knit)
  if v500 then
    local v502, v503 = pcall(v501.GetController, "BallController")
    if v502 and type(v503) == "table" and type(v503.ActiveBalls) == "table" then
      for key17, value96 in pairs(v503.ActiveBalls) do
        local Ball_2 = value96.Ball
        if Ball_2 and Ball_2.Parent and Ball_2:IsAncestorOf(p197)
          and typeof(value96.Velocity) == "Vector3" then
          return value96.Velocity
        end
      end
    end
    return v495.drift
  end
  return v495.drift
end
function v495.solve(p198, p199, p200, p201)
  local v504 = p198.Y - p201
  if v504 < 0 then
    return nil
  else
    local v505 = p199.Y * p199.Y + 2 * p200 * v504
    if v505 < 0 then
      return nil
    else
      local Sqrt = (p199.Y + math.sqrt(v505)) / p200
      if Sqrt ~= Sqrt or Sqrt <= 0 or Sqrt > 15 then
        return nil
      end
      return Sqrt
    end
  end
end
function v495.netHit(p202, p203, p204, p205)
  local Map_5 = workspaceService:FindFirstChild("Map")
  local BallCollideOnly_5 = Map_5 and Map_5:FindFirstChild("BallCollideOnly")
  local Net_4 = BallCollideOnly_5 and BallCollideOnly_5:FindFirstChild("Net")
  if not Net_4 then
    return false
  else
    local Z_6 = Net_4.Position.Z - p202.Z
    if math.abs(p203.Z) < 0.01 then
      return false
    else
      local Z_7 = Z_6 / p203.Z
      if Z_7 <= 0 or Z_7 >= p205 then
        return false
      else
        local v509 = p202.Y + p203.Y * Z_7 - 0.5 * p204 * Z_7 * Z_7
        local v510 = p202.X + p203.X * Z_7
        if v509 > Net_4.Position.Y + Net_4.Size.Y * 0.5
          or v509 < Net_4.Position.Y - Net_4.Size.Y * 0.5 then
          return false
        end
        return math.abs(v510 - Net_4.Position.X) <= Net_4.Size.X * 0.5
      end
    end
  end
end
function v495.predict(p206)
  local v511, v512 = pcall(require, replicatedStorage.Common.Physics)
  if not v511 then
    return nil
  else
    local Gravity = v495.gravity()
    local Position_7 = p206.Position
    local Velocity = v495.velocity(p206)
    if typeof(Velocity) ~= "Vector3" then
      return nil
    else
      local LastFloorHeight = v512.LastFloorHeight
      if not LastFloorHeight then
        local v515, v516 = pcall(v512.calculateFloorHeight, Position_7, true)
        LastFloorHeight = v515 and v516 or nil
      end
      if not LastFloorHeight then
        return nil
      else
        local Solve = v495.solve(Position_7, Velocity, Gravity, LastFloorHeight)
        if not Solve then
          return nil
        else
          local Vector3_20 = Vector3.new(
            Position_7.X + Velocity.X * Solve, LastFloorHeight, Position_7.Z + Velocity.Z * Solve
          )
          local v518, v519 = pcall(
            v512.calculateFloorHeight, Vector3.new(Vector3_20.X, Position_7.Y, Vector3_20.Z), true
          )
          if v518 and type(v519) == "number" and math.abs(v519 - LastFloorHeight) > 0.05 then
            local Solve_2 = v495.solve(Position_7, Velocity, Gravity, v519)
            if Solve_2 then
              Solve = Solve_2
              Vector3_20 = Vector3.new(
                Position_7.X + Velocity.X * Solve, v519, Position_7.Z + Velocity.Z * Solve
              )
            end
          end
          return Vector3_20, v512, Solve, v495.netHit(Position_7, Velocity, Gravity, Solve)
        end
      end
    end
  end
end
local RenderStepped = runService.RenderStepped
local function f112(p207)
  v201 = p207
  if not p207 then
    local Character_34 = localPlayer2.Character
    if Character_34 then
      local Humanoid_7 = Character_34:FindFirstChild("Humanoid")
      if Humanoid_7 then
        Humanoid_7.AutoRotate = false
      end
    end
  end
end
f36(RenderStepped:Connect(function()
  local v521, color5
  if not v495.enabled then
    if v495.marker then
      v495.clear()
    end
    return
  else
    local f63_6 = f63()
    if not f63_6 then
      if v495.marker then
        v495.marker.Transparency = 1
      end
      v495.last = nil
      return
    else
      local OsClock = os.clock()
      if v495.tracked == f63_6 and v495.last and OsClock > v495.stamp then
        v495.drift = (f63_6.Position - v495.last) / (OsClock - v495.stamp)
      end
      v495.tracked = f63_6
      v495.last = f63_6.Position
      v495.stamp = OsClock
      local v524, v525, v526, v527 = v495.predict(f63_6)
      if not v524 then
        if v495.marker then
          v495.marker.Transparency = 1
        end
        return
      else
        if not v495.marker then
          v495.build()
        end
        local GetCourtlines_2 = v525._getCourtlines and v525._getCourtlines()
        local v528 = true
        if GetCourtlines_2 and v525.isPositionInCourt then
          local v529, v530 = pcall(v525.isPositionInCourt, v524, nil, f63_6.Size.X * 0.5, nil)
          v528 = not v529 or v530
        end
        if v527 then
          color5 = Color3.fromRGB(250, 180, 40)
          v521 = "NET"
        elseif v528 then
          color5 = Color3.fromRGB(60, 220, 90)
          v521 = "IN"
        else
          local Color3_4 = Color3.fromRGB(235, 60, 60)
          v521 = "OUT"
          color5 = Color3_4
        end
        local MathClamp_6 = math.clamp(1 - v526 / 2, 0, 1)
        local v532 = 6 + MathClamp_6 * 3
        v495.marker.Size = Vector3.new(0.2, v532, v532)
        v495.marker.Transparency = 0.35 - MathClamp_6 * 0.15
        v495.marker.Color = color5
        v495.marker.CFrame = CFrame.new(v524 + Vector3.new(0, 0.1, 0))
          * CFrame.Angles(0, 0, math.rad(90))
        v495.label.Text = v521 .. "  " .. string.format("%.1fs", v526)
        v495.label.TextColor3 = color5
        return
      end
    end
  end
end))
local connect7, connect8, connect9, HG = nil, nil, nil, {}
function HG.involved(args)
  local Name = localPlayer2.Name
  for i = 1, args.n do
    local v = args[i]
    if v ~= nil and typeof(v) ~= "boolean" and typeof(v) ~= "number" and tostring(v) == Name then
      return true
    end
  end
  return false
end
function HG.opponentSide(player)
  player = player or localPlayer2
  local map = workspaceService:FindFirstChild("Map")
  local bco = map and map:FindFirstChild("BallCollideOnly")
  local net = bco and bco:FindFirstChild("Net")
  if not net then
    return nil, nil
  end
  local idx = player.Team and player.Team:GetAttribute("Index")
  if idx == 1 then
    return net.Position.Z, 1
  elseif idx == 2 then
    return net.Position.Z, -1
  end
  local char = player.Character
  local root = char and char:FindFirstChild("HumanoidRootPart")
  if not root then
    return nil, nil
  end
  return net.Position.Z, (root.Position.Z < net.Position.Z) and 1 or -1
end
function HG.onOpponentSide(position, player)
  local netZ, sign = HG.opponentSide(player)
  if not netZ then
    return true
  end
  return (position.Z - netZ) * sign > 0
end
function HG.isMyPoint(position, isOut, player)
  if typeof(position) ~= "Vector3" or isOut == true then
    return false
  end
  return HG.onOpponentSide(position, player)
end
function HG.remember(args)
  HG.history = HG.history or {}
  table.insert(HG.history, { spot = args[1], hard = args[2], effect = args[5] })
  if #HG.history > 10 then
    table.remove(HG.history, 1)
  end
end
function HG.replayData(data)
  if type(data) ~= "table" or not data.IsReplay or not v202 or typeof(data.Position) ~= "Vector3" then
    return data
  end
  local history = HG.history or {}
  for i = #history, 1, -1 do
    local point = history[i]
    if (point.spot - data.Position).Magnitude <= 1 then
      local copy = table.clone(data)
      copy.ScoreEffect = point.effect
      copy.IsHardHit = point.hard
      copy.Character = copy.Character or localPlayer2.Character
      return copy
    end
  end
  return data
end
function HG.watchReplay()
  if HG.landing then
    return
  end
  local ok, landing = pcall(function()
    return require(game:GetService("ReplicatedFirst").Controllers.GameController.Effects.Registry.HitGround)
  end)
  if not ok or type(landing) ~= "table" or type(landing.play) ~= "function" then
    return
  end
  local original = landing.play
  local hooked, err = pcall(function()
    landing.play = function(data, ...)
      local safe, changed = pcall(HG.replayData, data)
      return original(safe and changed or data, ...)
    end
  end)
  if not hooked then
    return
  end
  HG.landing, HG.landingPlay = landing, original
end
function HG.wrap(remote)
  if HG.own then
    return true
  end
  if type(getconnections) ~= "function" then
    return false
  end
  local ok, conns = pcall(getconnections, remote.OnClientEvent)
  if not ok or type(conns) ~= "table" then
    return false
  end
  local handlers = {}
  for _, c in ipairs(conns) do
    local fn = c.Function
    if type(fn) == "function" then
      handlers[#handlers + 1] = { conn = c, fn = fn }
    end
  end
  if #handlers == 0 then
    return false
  end
  for _, h in ipairs(handlers) do
    pcall(function() h.conn:Disable() end)
  end
  HG.orig = handlers
  HG.own = remote.OnClientEvent:Connect(function(...)
    local args = table.pack(...)
    if v202 and HG.involved(args) and HG.isMyPoint(args[1], args[3]) then
      if v238 and v238.EffectEnabled and f50 then
        local okr, rolled = pcall(f50, "ScoreEffect")
        if okr and rolled then scoreEffect = rolled end
      end
      local eff = scoreEffect
      if eff == "GroundHit1" or eff == "GroundHit2" then
        args[2] = (eff == "GroundHit2")
        args[5] = nil
      else
        args[2] = true
        args[5] = eff
      end
      HG.remember(args)
    elseif HG.friendHook then
      pcall(HG.friendHook, args)
    end
    for _, h in ipairs(HG.orig) do
      task.spawn(h.fn, table.unpack(args, 1, args.n))
    end
  end)
  return true
end
function HG.unwrap()
  if HG.own then
    HG.own:Disconnect()
    HG.own = nil
  end
  for _, h in ipairs(HG.orig or {}) do
    pcall(function() h.conn:Enable() end)
  end
  HG.orig = nil
end
local function f113()
  HG.watchReplay()
  if connect7 or HG.own then
    return
  end
  v203 = false
  v204 = false
  local HitGround = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.HitGround
  if HG.wrap(HitGround) then
    return
  end
  HG.legacy = HitGround.OnClientEvent:Connect(function(...)
    local v533 = { ... }
    local Name_2 = localPlayer2.Name
    for key18, value97 in pairs(v533) do
      if tostring(value97) == Name_2 then
        v204 = true
        break
      end
    end
  end)
  local f114
  function f114(p208)
    if v203 then
      return
    elseif not v204 then
      return
    elseif not v202 then
      return
    elseif not HG.isMyPoint(p208, false) then
      v203 = false
      v204 = false
      return
    else
      v203 = true
      local Child_3 = workspace:FindFirstChild(localPlayer2.Name)
        or workspace:FindFirstChild("uwuwuwiiwuw6")
      local ScoreEffect_2 = scoreEffect
      local v535 = true
      if ScoreEffect_2 == "GroundHit1" or ScoreEffect_2 == "GroundHit2" then
        local v536 = ScoreEffect_2 == "GroundHit2"
        ScoreEffect_2 = nil
        v535 = v536
      end
      if firesignal then
        local data = table.pack(
          p208, v535, false, 5, ScoreEffect_2, Child_3,
          Vector3.new(-0.0000020885916001134, 1, -0.000004710930170404)
        )
        HG.remember(data)
        firesignal(HitGround.OnClientEvent, table.unpack(data, 1, data.n))
      end
      task.wait(0.5)
      v203 = false
      v204 = false
      return
    end
  end
  connect7 = workspace.ChildAdded:Connect(function(child7)
    if child7.Name == "HitIndicator" then
      if child7.Color == Color3.fromRGB(0, 255, 0) then
        f114(child7.Position)
      end
    end
  end)
  connect8 = workspace.DescendantAdded:Connect(function(descendant4)
    if descendant4.Name == "HitIndicator" and descendant4:IsA("BasePart") then
      if descendant4.Color == Color3.fromRGB(0, 255, 0) then
        f114(descendant4.Position)
      end
    end
  end)
  connect9 = workspace.DescendantRemoving:Connect(function(descendant5)
    if descendant5.Name == "HitIndicator" then
      v203 = false
      v204 = false
    end
  end)
end
local function f115()
  if HG.landing then
    HG.landing.play = HG.landingPlay
    HG.landing, HG.landingPlay = nil, nil
  end
  HG.history = nil
  if not (P.Share and P.Share.active) then
    HG.unwrap()
  end
  if HG.legacy then
    HG.legacy:Disconnect()
    HG.legacy = nil
  end
  if connect7 then
    connect7:Disconnect()
    connect7 = nil
  end
  if connect8 then
    connect8:Disconnect()
    connect8 = nil
  end
  if connect9 then
    connect9:Disconnect()
    connect9 = nil
  end
  v203 = false
  v204 = false
end
do
  local connect10
  local function f116(p209)
    local Humanoid_8 = p209:WaitForChild("Humanoid")
    local HumanoidRootPart_12 = p209:WaitForChild("HumanoidRootPart")
    if connect10 then
      connect10:Disconnect()
      connect10 = nil
    end
    connect10 = Humanoid_8:GetPropertyChangedSignal("Jump"):Connect(function()
      if Humanoid_8.Jump and (v201 or v255.enabled) then
        task.defer(function()
          local enabled = v255.enabled and f63()
          local Position_8 = enabled and enabled.Position
          local OsClock_2 = os.clock()
          task.wait(0.03)
          if enabled and Position_8 and enabled.Parent then
            v255.trackBall(enabled, Position_8, os.clock() - OsClock_2)
          end
          local Facing = v255.enabled and v255.facing()
          if not Facing and v201 then
            Facing = Vector3.new(
              currentCamera2.CFrame.LookVector.X, 0, currentCamera2.CFrame.LookVector.Z
            )
          end
          if Facing and Facing.Magnitude > 0 then
            v255.steer = Facing
            if v201 or v255.enabled then
              HumanoidRootPart_12.CFrame = CFrame.lookAt(HumanoidRootPart_12.Position, HumanoidRootPart_12.Position
                + Facing.Unit)
              Humanoid_8.AutoRotate = false
            end
          end
        end)
      else
        Humanoid_8.AutoRotate = false
      end
    end)
  end
  if localPlayer2.Character then
    f116(localPlayer2.Character)
  end
  f36(localPlayer2.CharacterAdded:Connect(f116))
  local function f117()
    if not v221 then
      return
    else
      local Character_35 = localPlayer2.Character
      if not Character_35 then
        return
      else
        local Humanoid_9 = Character_35:FindFirstChildOfClass("Humanoid")
        if not Humanoid_9 then
          return
        end
        if v175 and v175.PlayAnimation then
          Humanoid_9.Jump = true
          v175:PlayAnimation("SpikeJump")
          task.delay(0.28, function() v175:PlayAnimation("Spike") end)
        end
        return
      end
    end
  end
  f36(userInputService.JumpRequest:Connect(function()
    if v221 then
      f117()
    end
  end))
end
local function f118()
  coroutine.wrap(function()
    while v214 do
      local Text_3 = localPlayer2.PlayerGui.Interface.Lobby.Abilities.TopPanel.DisplayName.Text
      for index86, value98 in ipairs(v216) do
        if Text_3 == value98 then
          v214 = false
          return
        end
      end
      local v538 = { v218 == "Lucky" }
      local AbilityService = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.AbilityService
      if AbilityService then
        local RF_2 = AbilityService:FindFirstChild("RF")
        if RF_2 then
          local Roll = RF_2:FindFirstChild("Roll")
          if Roll then
            Roll:InvokeServer(unpack(v538))
          end
        end
      end
      task.wait(0)
    end
  end)()
end
local qualityLevel, savedQualityLevel, antiLagConn, antiLagPump
local function f119()
  if antiLagConn then
    antiLagConn:Disconnect()
    antiLagConn = nil
  end
  if antiLagPump then
    antiLagPump:Disconnect()
    antiLagPump = nil
  end
  for key19, value99 in pairs(v231) do
    for key20, value100 in pairs(value99) do
      key19[key20] = value100
    end
  end
  v231 = setmetatable({}, { __mode = "k" })
  if qualityLevel ~= nil then
    settings().Rendering.QualityLevel = qualityLevel
    qualityLevel = nil
  end
  if savedQualityLevel ~= nil then
    local UserSettings_2 = UserSettings()
    UserSettings_2:GetService("UserGameSettings").SavedQualityLevel = savedQualityLevel
    savedQualityLevel = nil
  end
end
local function f120()
  local function readProp(o, p) return o[p] end
  local function f121(p210, p211)
    local v540, v541 = pcall(readProp, p210, p211)
    if v540 then
      return v541
    end
    return nil
  end
  local function f122(p212, p213, p214)
    p212[p213] = p214
  end
  local function f123(p215, p216)
    if not p215 then
      return
    else
      local v542 = v231[p215]
      if not v542 then
        v542 = {}
        v231[p215] = v542
      end
      if v542[p216] == nil then
        local f121_2 = f121(p215, p216)
        if f121_2 == nil then
          return false
        end
        v542[p216] = f121_2
        return true
      end
      return true
    end
  end
  local function f124(p217, p218, p219)
    if not p217 then
      return
    end
    local rec = v231[p217]
    if rec and rec[p218] ~= nil then
      return
    end
    if not f123(p217, p218) then
      return
    end
    f122(p217, p218, p219)
  end
  local function f125(p220)
    if not p220 then
      return true
    elseif p220:GetAttribute("NoirESP") then
      return true
    else
      local Character_36 = localPlayer2.Character
      if Character_36 and p220:IsDescendantOf(Character_36) then
        return true
      end
      return false
    end
  end
  local function f126(p221)
    if f125(p221) then
      return
    end
    if p221:IsA("BasePart") then
      f124(p221, "Material", Enum.Material.SmoothPlastic)
      f124(p221, "Reflectance", 0)
      f124(p221, "CastShadow", false)
      if p221:IsA("MeshPart") then
        f124(p221, "RenderFidelity", Enum.RenderFidelity.Performance)
        f124(p221, "TextureID", "")
      end
    elseif p221:IsA("Decal") or p221:IsA("Texture") then
      f124(p221, "Transparency", 1)
    elseif p221:IsA("ParticleEmitter") or p221:IsA("Trail") or p221:IsA("Beam")
      or p221:IsA("Smoke") or p221:IsA("Fire") or p221:IsA("Sparkles") then
      f124(p221, "Enabled", false)
    elseif p221:IsA("PointLight") or p221:IsA("SpotLight") or p221:IsA("SurfaceLight") then
      f124(p221, "Enabled", false)
    elseif p221:IsA("SpecialMesh") then
      f124(p221, "TextureId", "")
    elseif p221:IsA("SurfaceAppearance") then
      f124(p221, "ColorMap", "")
      f124(p221, "MetalnessMap", "")
      f124(p221, "NormalMap", "")
      f124(p221, "RoughnessMap", "")
    end
  end
  local function f127()
    f124(lighting, "Technology", Enum.Technology.Compatibility)
    f124(lighting, "GlobalShadows", false)
    f124(lighting, "FogEnd", 1000000000)
    f124(lighting, "ShadowSoftness", 0)
    for index87, value101 in ipairs(lighting:GetChildren()) do
      if value101:IsA("PostEffect") then
        f124(value101, "Enabled", false)
      elseif value101:IsA("Atmosphere") then
        f124(value101, "Density", 0)
        f124(value101, "Haze", 0)
        f124(value101, "Glare", 0)
      elseif value101:IsA("Sky") then
        f124(value101, "CelestialBodiesShown", false)
        f124(value101, "StarCount", 0)
      end
    end
  end
  local function f128()
    local Terrain = workspace:FindFirstChildOfClass("Terrain")
    if not Terrain then
      return
    end
    f124(Terrain, "Decoration", false)
    f124(Terrain, "WaterWaveSize", 0)
    f124(Terrain, "WaterWaveSpeed", 0)
    f124(Terrain, "WaterReflectance", 0)
    f124(Terrain, "WaterTransparency", 1)
  end
  local function f129()
    local Settings = settings().Rendering
    if qualityLevel == nil then
      qualityLevel = Settings.QualityLevel
    end
    Settings.QualityLevel = Enum.QualityLevel.Level01
    local UserGameSettings = UserSettings():GetService("UserGameSettings")
    if savedQualityLevel == nil then
      savedQualityLevel = UserGameSettings.SavedQualityLevel
    end
    UserGameSettings.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
  end
  f129()
  f127()
  f128()
  if antiLagConn then antiLagConn:Disconnect() end
  if antiLagPump then antiLagPump:Disconnect() end
  local queue = workspace:GetDescendants()
  local head, tail = 1, #queue
  antiLagConn = workspace.DescendantAdded:Connect(function(descendant6)
    tail = tail + 1
    queue[tail] = descendant6
  end)
  local BUDGET = 0.006
  antiLagPump = game:GetService("RunService").Heartbeat:Connect(function()
    if head > tail then
      if tail > 0 then
        queue, head, tail = {}, 1, 0
      end
      return
    end
    local t0, n = os.clock(), 0
    while head <= tail do
      local inst = queue[head]
      queue[head] = nil
      head = head + 1
      if inst and inst.Parent then pcall(f126, inst) end
      n = n + 1
      if n % 25 == 0 and os.clock() - t0 > BUDGET then break end
    end
  end)
end
local function f130()
  coroutine.wrap(function()
    while v213 do
      local Text_4 = localPlayer2.PlayerGui.Interface.Lobby.Styles.TopPanel.DisplayName.Text
      for index89, value103 in ipairs(v215) do
        if Text_4 == value103 then
          v213 = false
          return
        end
      end
      local v544 = { v217 == "Lucky" }
      local StyleService = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.StyleService
      if StyleService then
        local RF_3 = StyleService:FindFirstChild("RF")
        if RF_3 then
          local Roll_2 = RF_3:FindFirstChild("Roll")
          if Roll_2 then
            Roll_2:InvokeServer(unpack(v544))
          end
        end
      end
      task.wait(0)
    end
  end)()
end
do
  local S = {
    URL = "wss://putinha-sync.onrender.com",
    active = false, share = false, see = false,
    remote = {}, jerseyFor = {}, teamName = {}, lastFx = {}, guiConns = {},
    gen = 0, lastSig = nil, lastSent = 0,
    queue = {}, lastNote = {}, needRescan = false, rescanAt = 0, backoff = 3,
    jerseys = true, vfx = true, settleAt = 0,
  }
  P.Share = S
  local Players = game:GetService("Players")
  local HttpService = game:GetService("HttpService")
  function S.note(msg)
    local now = os.clock()
    if S.lastNote[msg] and now - S.lastNote[msg] < 8 then return end
    S.lastNote[msg] = now
    pcall(function() v174:Notify(msg) end)
  end
  function S.log(msg)
    pcall(function()
      if not appendfile then return end
      if S.logN == nil then
        S.logN = 0
        if makefolder then pcall(makefolder, "NoirMenu") end
        if writefile then writefile("NoirMenu/friendsync.log", "") end
      end
      S.logN = S.logN + 1
      if S.logN > 800 then return end
      appendfile("NoirMenu/friendsync.log", string.format("%.2f %s\n", os.clock(), msg))
    end)
  end
  function S.str(v, n)
    if type(v) == "string" and #v <= n then return v end
    return nil
  end
  function S.url()
    local url = _G.NOIR_SHARE_URL or S.URL or ""
    url = (tostring(url):gsub("%s+", ""))
    url = (url:gsub("/+$", ""))
    return (url:gsub("^http", "ws"))
  end
  function S.room()
    return "global|" .. game.JobId
  end
  function S.out(msg)
    if not (S.active and S.sock) then return end
    msg.room = S.room()
    msg.uid = Players.LocalPlayer.UserId
    local ok, json = pcall(HttpService.JSONEncode, HttpService, msg)
    if ok then pcall(function() S.sock:Send(json) end) end
  end
  function S.send(kind, value)
    if S.active and S.share then S.out({ t = kind, v = value }) end
  end
  function S.buildState()
    local nameOverride
    if v235 and v235.Enabled and v235.Name then
      nameOverride = tostring(v235.Name)
    elseif v232 and v232.Enabled and v232.NameTag then
      nameOverride = tostring(v232.NameTag)
    end
    return {
      t = "state",
      scoreEffect = v202 and scoreEffect or nil,
      card = (v206 or (v238 and v238.CardEnabled)) and v207 or nil,
      jersey = v219 and jersey or nil,
      title = tostring(Players.LocalPlayer:GetAttribute("User_Title") or ""),
      name = nameOverride,
      lvl = (P.HubLvl and P.HubLvl()) or nil,
    }
  end
  function S.onMsg(m)
    if type(m) ~= "table" or type(m.uid) ~= "number" then return end
    if m.uid == Players.LocalPlayer.UserId or m.room ~= S.room() then return end
    if not S.see then return end
    local uid = m.uid
    S.log("msg " .. tostring(m.t) .. " uid=" .. tostring(uid))
    if m.t == "state" then
      if not S.remote[uid] then
        local n = 0
        for _ in pairs(S.remote) do n = n + 1 end
        if n >= 30 then return end
      end
      local oldName = S.remote[uid] and S.remote[uid].name
      S.remote[uid] = {
        scoreEffect = S.str(m.scoreEffect, 64),
        card = S.str(m.card, 64),
        jersey = S.str(m.jersey, 64),
        title = S.str(m.title, 300),
        name = S.str(m.name, 40),
        lvl = (S.str(m.lvl, 12) or ""):match("%d+"),
      }
      if oldName ~= S.remote[uid].name then
        S.needRescan = true
      end
    elseif m.t == "bye" then
      S.remote[uid] = nil
      S.jerseyFor[uid] = nil
    elseif m.t == "spike" then
      S.playSpike(uid, S.str(m.v, 40))
    elseif m.t == "kazana" then
      S.playKazana(uid, S.str(m.v, 40))
    end
  end
  function S.watchGui() end
  function S.onRaw(raw)
    if type(raw) ~= "string" or #raw > 4096 then return end
    local q = S.queue
    if #q >= 100 then table.remove(q, 1) end
    q[#q + 1] = raw
  end
  function S.pump()
    local q = S.queue
    if #q == 0 then return end
    S.queue = {}
    for i = math.max(1, #q - 39), #q do
      local ok, m = pcall(HttpService.JSONDecode, HttpService, q[i])
      if ok then pcall(S.onMsg, m) end
    end
  end
  function S.limited(uid, key, gap)
    local k = key .. uid
    local now = os.clock()
    if now - (S.lastFx[k] or 0) < gap then return true end
    S.lastFx[k] = now
    return false
  end
  function S.playSpike(uid, effect)
    if effect ~= "SpecialChargeSpikeVFX" and effect ~= "HidariSpikeVFX" then return end
    if not S.vfx or os.clock() < S.settleAt then return end
    if not firesignal or not effects or S.limited(uid, "spike", 0.15) then return end
    S.log("spike " .. tostring(uid))
    local plr = Players:GetPlayerByUserId(uid)
    local char = plr and plr.Character
    if not char then return end
    pcall(function()
      firesignal(effects.OnClientEvent, {
        Character = char, Sound = "PowerSpike", Effect = effect,
      })
    end)
  end
  function S.playKazana(uid, name)
    if name ~= "KazanaBlue" and name ~= "KazanaWhite" then return end
    if not S.vfx or os.clock() < S.settleAt then return end
    if S.limited(uid, "kazana", 0.35) then return end
    S.log("kazana " .. tostring(uid))
    local plr = Players:GetPlayerByUserId(uid)
    local char = plr and plr.Character
    if not char or not char.PrimaryPart then return end
    local folder = replicatedStorage.Assets:FindFirstChild("Effects")
    local fx = folder and folder:FindFirstChild(name)
    if not fx then return end
    pcall(function()
      require(fx)(char)
      require(replicatedStorage.Tools.Sound).fromName(
        name == "KazanaWhite" and "Kazana_White" or "Kazana_Blue"
      )({})
    end)
  end
  function S.applyJersey(plr, char, id)
    S.log("jersey wait " .. tostring(plr.UserId))
    char:WaitForChild("UpperTorso", 10)
    task.wait(3)
    if not (S.jerseys and S.active) or plr.Character ~= char then return end
    local ok, J = pcall(require, replicatedStorage.Tools.Jersey)
    if not ok or type(J) ~= "table" or not J.set then return end
    if not S.teamName[plr.UserId] then
      local shirt = char:FindFirstChildOfClass("Shirt")
      local assets = replicatedStorage:FindFirstChild("Assets")
      assets = assets and assets:FindFirstChild("Jersey")
      if shirt and assets then
        for _, a in ipairs(assets:GetChildren()) do
          for _, b in ipairs(a:GetChildren()) do
            local sh = b:FindFirstChild("Shirt")
            if sh and sh:IsA("Shirt") and sh.ShirtTemplate == shirt.ShirtTemplate then
              S.teamName[plr.UserId] = b.Name
            end
          end
        end
      end
    end
    S.log("jersey set " .. tostring(plr.UserId))
    pcall(J.set, {
      Player = plr, Character = char, Id = id, TeamName = S.teamName[plr.UserId],
    })
    S.log("jersey done " .. tostring(plr.UserId))
  end
  function S.apply(uid)
    local st = S.remote[uid]
    local plr = Players:GetPlayerByUserId(uid)
    if not st or not plr then return end
    if st.title and st.title ~= "" and plr:GetAttribute("User_Title") ~= st.title then
      S.log("apply title " .. tostring(uid))
      plr:SetAttribute("User_Title", st.title)
    end
    local char = plr.Character
    if not char then return end
    if st.name then
      local tag = char:FindFirstChild("Nametag")
      local pn = tag and tag:FindFirstChild("PlayerName")
      if pn and pn:IsA("TextLabel") and pn.Text ~= st.name then
        pn.Text = st.name
      end
    end
    if st.lvl then
      local tag = char:FindFirstChild("Nametag")
      local box = tag and tag:FindFirstChild("Container")
      local pl = box and box:FindFirstChild("PlayerLvl")
      if pl and pl:IsA("TextLabel") then
        local function fix()
          local cur = S.remote[uid]
          if cur and cur.lvl and pl.Text ~= "Lvl " .. cur.lvl .. " - " then
            pl.Text = "Lvl " .. cur.lvl .. " - "
          end
        end
        fix()
        S.lvlHooked = S.lvlHooked or setmetatable({}, { __mode = "k" })
        if not S.lvlHooked[pl] then
          S.lvlHooked[pl] = true
          local busy = false
          local hookConn = pl:GetPropertyChangedSignal("Text"):Connect(function()
            if busy then return end
            busy = true
            pcall(fix)
            busy = false
          end)
          S.guiConns[#S.guiConns + 1] = hookConn
        end
      end
    end
    if st.jersey and S.jerseys then
      local j = S.jerseyFor[uid]
      if not j or j.char ~= char or j.id ~= st.jersey then
        S.jerseyFor[uid] = { char = char, id = st.jersey }
        task.spawn(S.applyJersey, plr, char, st.jersey)
      end
    end
  end
  function S.hitHook(args)
    if not (S.active and S.see) then return end
    for uid, st in pairs(S.remote) do
      local eff = st.scoreEffect
      local plr = eff and Players:GetPlayerByUserId(uid)
      if plr then
        local involved = false
        for i = 1, args.n do
          local v = args[i]
          if v ~= nil and typeof(v) ~= "boolean" and typeof(v) ~= "number"
            and tostring(v) == plr.Name then
            involved = true
            break
          end
        end
        if involved and HG.isMyPoint(args[1], args[3], plr) then
          if eff == "GroundHit1" or eff == "GroundHit2" then
            args[2] = (eff == "GroundHit2")
            args[5] = nil
          else
            args[2] = true
            args[5] = eff
          end
          return
        end
      end
    end
  end
  function S.cardHook(args)
    if not (S.active and S.see) then return end
    local payload = args[1]
    local p = payload.Player
    if typeof(p) ~= "Instance" or not p:IsA("Player") or p == Players.LocalPlayer then return end
    local st = S.remote[p.UserId]
    if not st or not st.card then return end
    local ctx = payload.Context
    local placement = type(ctx) == "table" and ctx.PlacementId or nil
    if placement ~= nil and placement ~= "ScoredPoint" then return end
    local copy = {}
    for k, val in pairs(payload) do copy[k] = val end
    copy.PlayerCardItemId = st.card
    args[1] = copy
  end
  function S.install()
    S.log("install begin")
    local ok, HitGround = pcall(function()
      return replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RE.HitGround
    end)
    if ok and HitGround and not HG.own then
      S.log("HG.wrap begin")
      HG.wrap(HitGround)
      S.log("HG.wrap end")
    end
    HG.friendHook = S.hitHook
    if not v228.CH.own then
      S.log("CH.wrap begin")
      v228.CH.wrap()
      S.log("CH.wrap end")
    end
    v228.CH.friendHook = S.cardHook
    if not S.charHooked then
      S.charHooked = true
      pcall(function()
        Players.LocalPlayer.CharacterAdded:Connect(function()
          S.settleAt = os.clock() + 4
        end)
      end)
    end
    S.log("install end")
  end
  function S.uninstall()
    HG.friendHook = nil
    v228.CH.friendHook = nil
    if not v202 then HG.unwrap() end
    if not (v206 or (v238 and v238.CardEnabled)) then v228.CH.unwrap() end
  end
  function S.tick(gen)
    local n = 0
    while S.active and S.gen == gen do
      n = n + 1
      pcall(function()
        S.pump()
        if n % 3 == 0 then
          if S.share then
            local st = S.buildState()
            local sig = table.concat({
              tostring(st.scoreEffect), tostring(st.card), tostring(st.jersey),
              tostring(st.title), tostring(st.name), tostring(st.lvl),
            }, "|")
            if sig ~= S.lastSig or os.clock() - S.lastSent > 5 then
              S.lastSig = sig
              S.lastSent = os.clock()
              S.out(st)
            end
          end
          if S.see and os.clock() >= S.settleAt then
            for uid in pairs(S.remote) do pcall(S.apply, uid) end
          end
        end
        if S.needRescan and os.clock() - S.rescanAt > 1 then
          S.needRescan = false
          S.rescanAt = os.clock()
          S.log("rescan begin")
          if v232.mask then pcall(v232.mask.rescan) end
          S.log("rescan end")
        end
      end)
      task.wait(0.2)
    end
  end
  function S.disconnect()
    S.gen = S.gen + 1
    if S.sock then
      local sock = S.sock
      S.sock = nil
      pcall(function() sock:Close() end)
    end
    S.remote = {}
    S.jerseyFor = {}
    S.queue = {}
    for _, c in ipairs(S.guiConns) do pcall(function() c:Disconnect() end) end
    S.guiConns = {}
    S.lvlHooked = nil
  end
  function S.connect()
    S.disconnect()
    local url = S.url()
    if url == "" then
      S.note("Friend Sync: server not configured (set URL in the script)")
      return
    end
    if not (WebSocket and WebSocket.connect) then
      S.note("Friend Sync: your executor has no WebSocket support")
      return
    end
    local gen = S.gen
    task.spawn(function()
      S.log("ws connect begin")
      local ok, sock = pcall(WebSocket.connect, url)
      S.log("ws connect end ok=" .. tostring(ok))
      if S.gen ~= gen or not S.active then
        if ok and sock then pcall(function() sock:Close() end) end
        return
      end
      if not ok or not sock then
        S.note("Friend Sync: server unreachable, retrying...")
        S.backoff = math.min((S.backoff or 3) * 2, 60)
        task.delay(S.backoff, function()
          if S.active and S.gen == gen then S.connect() end
        end)
        return
      end
      S.sock = sock
      S.settleAt = os.clock() + 3
      local openedAt = os.clock()
      pcall(function()
        sock.OnMessage:Connect(function(raw) S.onRaw(raw) end)
      end)
      pcall(function()
        sock.OnClose:Connect(function()
          if S.sock == sock then
            S.sock = nil
            if S.active and S.gen == gen then
              if os.clock() - openedAt > 30 then
                S.backoff = 3
              else
                S.backoff = math.min((S.backoff or 3) * 2, 60)
              end
              S.log("ws closed")
              S.note("Friend Sync: disconnected, retrying...")
              task.delay(S.backoff, function()
                if S.active and S.gen == gen then S.connect() end
              end)
            end
          end
        end)
      end)
      S.lastSig = nil
      S.out({ t = "hello" })
      task.spawn(S.tick, gen)
      S.note("Friend Sync: connecting")
    end)
  end
  function S.update()
    local want = S.share or S.see
    if want and not S.active then
      S.active = true
      S.install()
      S.connect()
    elseif not want and S.active then
      S.active = false
      S.disconnect()
      S.uninstall()
    end
  end
  table.insert(P.UnloadHooks, function()
    S.share, S.see = false, false
    S.update()
  end)
end
noirHUBWindow = v174:CreateWindow({
  Title = "Noir Menu",
  Footer = "Volleyball Legends",
  Icon = P.image,
  NotifySide = "Right",
})
_G.NOIR_WINDOW = noirHUBWindow
v545 = {
  Main = noirHUBWindow:AddTab("Main"),
  Character = noirHUBWindow:AddTab("Character"),
  Visuals = noirHUBWindow:AddTab("Visuals"),
  Changers = noirHUBWindow:AddTab("Changers"),
  Misc = noirHUBWindow:AddTab("Misc"),
  GameJoin = noirHUBWindow:AddTab("Game Join"),
  Info = noirHUBWindow:AddTab("Info"),
  ["UI Settings"] = noirHUBWindow:AddTab("UI Settings"),
}
v546 = {}
v546.LeftGroupBox = v545.Main:AddLeftGroupbox("Spike Settings")
v546.CornerGroup = v545.Main:AddLeftGroupbox("Auto Corner")
v546.CounterGroup = v545.Main:AddLeftGroupbox("Auto Counter")
v546.LeftGroupBox:AddToggle("maxcharge", {
  Text = "Max charge(Flutuante)",
  Tooltip = "Shows a floating MAX button that toggles max spike charge",
  Default = false,
  Callback = function(value)
    P.MaxCharge.setButton(value, function(msg) v174:Notify(msg) end)
  end,
})
do
  local P = P
  local M = { on = false, sel = {} }
  P.Macro = M
  local ITEMS = {
    { "maxcharge_hook", "Max Charge", true },
    { "hitboxenable", "Hitbox", true },
    { "redirectspike", "Redirect Spike" },
    { "newspike", "New Spike" },
    { "fakespike", "Fake Spike" },
    { "autocorner", "Auto Corner" },
    { "autocounter", "Auto Counter" },
    { "autoreceive", "Auto Receive" },
    { "maxserve", "Max Serve" },
    { "maxchargepc", "Max Charge Pc" },
  }
  local TAGS = { autoreceive = "correcting" }
  local RISKY = {
    hitboxenable = true, redirectspike = true, newspike = true, fakespike = true,
  }
  local function setItem(id, v)
    if id == "maxcharge_hook" then
      local mc = P.MaxCharge
      mc.notify = mc.notify or function(msg) v174:Notify(msg) end
      return mc.setEnabled(v)
    end
    local t = v174.Toggles[id]
    if t and t.Value ~= v then t:SetValue(v) end
    return true
  end
  function M.set(v)
    M.on = v and true or false
    for _, it in ipairs(ITEMS) do
      if M.sel[it[1]] then pcall(setItem, it[1], M.on) end
    end
  end
  function M.setButton(visible)
    if visible then
      if not M.btn then
        M.btn = P.FloatButton({
          name = "NoirMacroButton",
          text = "MACRO",
          pos = UDim2.new(0.5, 52, 0.78, 0),
          isOn = function() return M.on end,
          onClick = function() M.set(not M.on) end,
        })
      end
      M.btn.setVisible(true)
    else
      if M.on then M.set(false) end
      if M.btn then M.btn.setVisible(false) end
    end
  end
  table.insert(P.UnloadHooks, function()
    if M.on then pcall(M.set, false) end
    if M.btn then M.btn.destroy() M.btn = nil end
  end)
  v546.MacroGroup = v545.Main:AddRightGroupbox("Macro")
  v546.MacroGroup:AddToggle("macro_float", {
    Text = "Macro (Flutuante)",
    Tooltip = "Mostra um botao flutuante que liga/desliga todas as funcoes marcadas abaixo de uma vez",
    Default = false,
    Callback = function(value) M.setButton(value) end,
  })
  v546.MacroGroup:AddLabel("Funcoes do macro:")
  for _, it in ipairs(ITEMS) do
    local id = it[1]
    M.sel[id] = it[3] or false
    v546.MacroGroup:AddToggle("macro_sel_" .. id, {
      Text = it[2],
      Risk = RISKY[id],
      Tag = TAGS[id],
      Default = it[3] or false,
      Callback = function(value)
        value = value and true or false
        M.sel[id] = value
        if M.on then pcall(setItem, id, value) end
      end,
    })
  end
end
v546.LeftGroupBox:AddToggle("redirectspike", {
  Risk = true,
  Text = "Redirect Spike",
  Tooltip = "Redirect spike to camera direction",
  Default = false,
  Callback = function(value104)
    if value104 then
      f64()
    else
      f66()
    end
  end,
})
v546.LeftGroupBox:AddLabel("Redirect Spike bind"):AddKeyPicker("redirectspikebind", {
  Default = "Z",
  Mode = "Press",
  Text = "Redirect Spike",
  Callback = function()
    local redirectspike = toggles.redirectspike
    if redirectspike then
      redirectspike:SetValue(not redirectspike.Value)
    end
  end,
})
v546.CornerGroup:AddToggle("autocorner", {
  Text = "Auto Corner",
  Tooltip = "Aims to the corner sides of the enemy's goal",
  Default = false,
  Callback = function(value105)
    v255.enabled = value105
    if value105 then
      v255.installAim()
    end
  end,
})
v546.CornerGroup:AddDropdown("autocornerside", {
  Values = { "Auto", "Left", "Right" },
  Default = "Auto",
  Text = "Corner Side",
  Callback = function(value106) v255.side = value106 end,
})
v546.CornerGroup:AddDropdown("autocornerreach", {
  Values = { "All", "Back", "Nearest" },
  Default = "All",
  Text = "Corner Depth",
  Callback = function(value107) v255.reach = value107 end,
})
v546.CornerGroup:AddLabel("Auto Corner bind"):AddKeyPicker("autocornerbind", {
  Default = "C",
  Mode = "Press",
  Text = "Auto Corner",
  Callback = function()
    local autocorner = toggles.autocorner
    if autocorner then
      autocorner:SetValue(not autocorner.Value)
    end
  end,
})
v546.LeftGroupBox:AddToggle("newspike", {
  Risk = true,
  Text = "Silent Spike",
  Tooltip = "Spike with no animation or sound",
  Default = false,
  Callback = function(value108)
    v188 = value108
    if textButton2 then
      textButton2.Visible = value108
    end
  end,
})
v546.LeftGroupBox:AddLabel("Silent Spike bind"):AddKeyPicker("newspikebind", {
  Default = "R",
  Mode = "Press",
  Text = "Silent Spike",
  Callback = function() f75() end,
})
v546.LeftGroupBox:AddToggle("sanju", {
  Risk = true,
  Text = "Sanju Tilt",
  Tooltip = "Sanju tilt effect",
  Default = false,
  Callback = function(value109)
    if value109 then
      f67()
    else
      f68()
    end
  end,
})
v546.LeftGroupBox:AddToggle("maxchargepc", {
  Text = "Max charge Pc",
  Tooltip = "Max charge your special",
  Default = false,
  Callback = function(value110)
    if value110 then
      f70()
    else
      f71()
    end
  end,
})
v546.LeftGroupBox:AddLabel("Max charge Pc bind"):AddKeyPicker("maxchargepcbind", {
  Default = "B",
  Mode = "Press",
  Text = "Max charge Pc",
  Callback = function()
    local maxchargepc = toggles.maxchargepc
    if maxchargepc then
      maxchargepc:SetValue(not maxchargepc.Value)
    end
  end,
})
v546.LeftGroupBox:AddToggle("fakespike", {
  Risk = true,
  Text = "Fake Spike",
  Tooltip = "Auto fake spike when jumping",
  Default = false,
  Callback = function(value112) v221 = value112 end,
})
v546.CounterGroup:AddToggle("autocounter", {
  Text = "Auto Counter",
  Tooltip = "Counters an enemy spike when both of you are at the net",
  Default = false,
  Callback = function(value113) v395.state.enabled = value113 end,
})
v546.CounterGroup:AddDropdown("autocountermove", {
  Values = { "Auto", "Block", "Spike" },
  Default = "Auto",
  Text = "Counter Move",
  Tooltip = "Auto: block while the ball is still on their half, spike once it crosses",
  Callback = function(value114) v395.state.move = value114 end,
})
v546.CounterGroup:AddSlider("autocounternetrange", {
  Text = "Counter Net Range",
  Default = 9,
  Min = 3,
  Max = 20,
  Rounding = 1,
  Callback = function(value115) v395.state.netRange = value115 end,
})
v546.CounterGroup:AddSlider("autocounterlateral", {
  Text = "Counter Width",
  Default = 14,
  Min = 4,
  Max = 30,
  Rounding = 1,
  Callback = function(value116) v395.state.lateral = value116 end,
})
v546.CounterGroup:AddSlider("autocounterdelay", {
  Text = "Counter Delay",
  Default = 0.05,
  Min = 0,
  Max = 0.5,
  Rounding = 2,
  Callback = function(value117) v395.state.delay = value117 end,
})
v546.CounterGroup:AddToggle("autocounterjump", {
  Text = "Counter Auto Jump",
  Tooltip = "Jump before the counter, the block hitbox dies the moment you land",
  Default = true,
  Callback = function(value118) v395.state.autoJump = value118 end,
})
v546.CounterGroup:AddLabel("Auto Counter bind"):AddKeyPicker("autocounterbind", {
  Default = "N",
  Mode = "Press",
  Text = "Auto Counter",
  Callback = function()
    local autocounter = toggles.autocounter
    if autocounter then
      autocounter:SetValue(not autocounter.Value)
    end
  end,
})
v546.HitboxGroup = v545.Main:AddRightGroupbox("Hitbox Settings")
v546.HitboxGroup:AddToggle("hitboxenable", {
  Risk = true,
  Text = "Enable Hitbox",
  Tooltip = "Turn Hitbox ON/OFF",
  Default = false,
  Callback = function(value123)
    if value123 then
      enableHitbox()
    else
      disableHitbox()
    end
  end,
})
v546.HitboxGroup:AddLabel("Hitbox bind"):AddKeyPicker("hitboxbind", {
  Default = "H",
  Mode = "Press",
  Text = "Hitbox",
  Callback = function()
    local hitboxenable = toggles.hitboxenable
    if hitboxenable then
      hitboxenable:SetValue(not hitboxenable.Value)
    end
  end,
})
v546.HitboxGroup:AddSlider("hitboxsize", {
  Text = "Hitbox Size",
  Tooltip = "Reach in studs, the server refuses anything past 20",
  Default = 5,
  Min = 0,
  Max = 20,
  Rounding = 1,
  Callback = function(value124) setHitboxScale(value124) end,
})
v546.HitboxGroup:AddDropdown("hitboxcolor", {
  Values = {
    "Invisible", "White", "Green", "Blue", "Red", "Yellow", "Purple", "Orange", "Pink",
  },
  Default = "Blue",
  Text = "Hitbox Color",
  Callback = function(value125)
    local Color3_5 = Color3.fromRGB(255, 255, 255)
    local Color3_6 = Color3.fromRGB(255, 255, 255)
    local Color3_7 = Color3.fromRGB(0, 255, 0)
    local Color3_8 = Color3.fromRGB(0, 0, 255)
    local Color3_9 = Color3.fromRGB(255, 0, 0)
    local Color3_10 = Color3.fromRGB(255, 255, 0)
    local Color3_11 = Color3.fromRGB(128, 0, 128)
    local Color3_12 = Color3.fromRGB(255, 165, 0)
    local Color3_13 = Color3.fromRGB(255, 105, 180)
    local v547 = {
      Invisible = 1,
      White = 0.3,
      Green = 0.3,
      Blue = 0.3,
      Red = 0.3,
      Yellow = 0.3,
      Purple = 0.3,
      Orange = 0.3,
      Pink = 0.3,
    }
    setHitboxColor(({
      Invisible = Color3_5,
      White = Color3_6,
      Green = Color3_7,
      Blue = Color3_8,
      Red = Color3_9,
      Yellow = Color3_10,
      Purple = Color3_11,
      Orange = Color3_12,
      Pink = Color3_13,
    })[value125] or Color3.fromRGB(0, 0, 255))
    setHitboxTransparency(v547[value125] or 0.3)
    if v178 then
      f39(v179)
    end
  end,
})
v546.HitboxGroup:AddButton({ Text = "Remove Hitboxes", Func = function() f37() end })
v546.HitboxGroup:AddButton({
  Text = "Show Stop Ball",
  Func = function()
    v189 = not v189
    if textButton4 then
      textButton4.Visible = v189
    else
      textButton4 = f82()
    end
  end,
})
v546.HitboxGroup:AddButton({
  Text = "Show Aim",
  Func = function()
    v190 = not v190
    if textButton5 then
      textButton5.Visible = v190
    else
      textButton5 = f93()
    end
  end,
})
v546.PerfGroup = v545.Main:AddLeftGroupbox("Performance")
v546.PerfGroup:AddToggle("antilag", {
  Text = "Anti-Lag",
  Tooltip = "Reduce graphics for better performance",
  Default = false,
  Callback = function(value126)
    if value126 then
      f120()
    else
      f119()
    end
  end,
})
v546.MoveGroup = v545.Main:AddRightGroupbox("Movement Skills")
v546.MoveGroup:AddToggle("desync", {
  Text = "Desync",
  Tooltip = "Desync movement",
  Default = false,
  Callback = function(value127)
    if value127 then
      f76()
    else
      f74()
    end
  end,
})
v546.MoveGroup:AddLabel("Desync bind"):AddKeyPicker("desyncbind", {
  Default = "H",
  Mode = "Press",
  Text = "Desync",
  Callback = function()
    local desync = toggles.desync
    if desync then
      desync:SetValue(not desync.Value)
    end
  end,
})
v546.MoveGroup:AddToggle("autoreceive", {
  Tag = "correcting",
  Text = "Auto Receive",
  Tooltip = "Auto receive the ball when grounded and in range",
  Default = false,
  Callback = function(value128)
    v243.enabled = value128
    if value128 then
      v243.start()
    else
      v243.stop()
    end
  end,
})
v546.MoveGroup:AddSlider("autoreceiverange", {
  Text = "Receive Range",
  Default = 20,
  Min = 3,
  Max = 50,
  Rounding = 1,
  Callback = function(value129) v243.setRadius(value129) end,
})
v546.MoveGroup:AddLabel("Auto Receive bind"):AddKeyPicker("autoreceivebind", {
  Default = "X",
  Mode = "Press",
  Text = "Auto Receive",
  Callback = function()
    local autoreceive = toggles.autoreceive
    if autoreceive then
      autoreceive:SetValue(not autoreceive.Value)
    end
  end,
})
v546.MoveGroup:AddToggle("kisukidive", {
  Risk = true,
  Text = "Kisuki Dive",
  Tooltip = "Kisuki super dive",
  Default = false,
  Callback = function(value130)
    v440.enabled = value130
    if value130 then
      v440.install()
    end
  end,
})
v546.MoveGroup:AddSlider("kisukicharge", {
  Text = "Dive Charge",
  Tooltip = "Lerps Kimiro's real 19.5-45 power range, past 0.5 the FX go strong",
  Default = 1,
  Min = 0,
  Max = 1,
  Rounding = 2,
  Callback = function(value131) v440.charge = value131 end,
})
v546.MoveGroup:AddToggle("akaridash", {
  Risk = true,
  Text = "Akari Dash",
  Tooltip = "Dash into the ball",
  Default = false,
  Callback = function(value132)
    v191 = value132
    if textButton3 then
      textButton3.Visible = value132
    end
  end,
})
v546.MoveGroup:AddLabel("Akari Dash bind"):AddKeyPicker("akaridashbind", {
  Default = "F",
  Mode = "Press",
  Text = "Akari Dash",
  Callback = function() f79() end,
})
v546.MoveGroup:AddToggle("leadfeet", {
  Risk = true,
  Text = "Lead Feet",
  Tooltip = "Slams you down at the ability's own -10000 acceleration",
  Default = false,
  Callback = function(value133)
    v192 = value133
    if textButton6 then
      textButton6.Visible = value133
    end
  end,
})
v546.MoveGroup:AddLabel("Lead Feet bind"):AddKeyPicker("leadfeetbind", {
  Default = "G",
  Mode = "Press",
  Text = "Lead Feet",
  Callback = function() f102() end,
})
v546.MaxServeGroup = v545.Main:AddLeftGroupbox("Max Serve")
v546.MaxServeGroup:AddToggle("maxserve", {
  Text = "Max Serve",
  Tooltip = "Max serve power",
  Default = false,
  Callback = function(value134)
    if value134 then
      f101()
    else
      f100()
    end
  end,
})
v546.MaxServeGroup:AddToggle("esp", {
  Text = "Jump ESP",
  Tooltip = "Highlight enemies while they are jumping",
  Default = false,
  Callback = function(value135)
    v193 = value135
    if not value135 then
      for key21 in pairs(v194) do
        f96(key21)
      end
    end
  end,
})
v546.DataGroup = v545.Main:AddRightGroupbox("Data")
v546.DataGroup:AddButton({
  Text = "Data Rollback",
  Func = function()
    replicatedStorage:WaitForChild("Packages"):WaitForChild("_Index"):WaitForChild("sleitnick_knit@1.7.0"):WaitForChild("knit"):WaitForChild("Services"):WaitForChild("SettingsService"):WaitForChild("RF"):WaitForChild("UpdateKeybind"):InvokeServer(
      "MouseButton1", true, "Spike​\143"
    )
    teleportService:Teleport(game.PlaceId)
  end,
})
v546.CharAttrGroup = v545.Character:AddLeftGroupbox("Attributes")
v546.CharAttrGroup:AddInput("divespeed", {
  Default = "",
  Numeric = true,
  Finished = true,
  Text = "Dive Speed",
  Placeholder = "0.95",
  Callback = function(value136)
    local ToNumber_2 = tonumber(value136)
    if ToNumber_2 then
      localPlayer2:SetAttribute("Multiplier_DiveSpeed", ToNumber_2)
    end
  end,
})
v546.CharAttrGroup:AddInput("jumppower", {
  Default = "",
  Numeric = true,
  Finished = true,
  Text = "Jump Power",
  Placeholder = "1.1",
  Callback = function(value137)
    local ToNumber_3 = tonumber(value137)
    if ToNumber_3 then
      localPlayer2:SetAttribute("Multiplier_JumpPower", ToNumber_3)
    end
  end,
})
v546.CharAttrGroup:AddInput("speed", {
  Default = "",
  Numeric = true,
  Finished = true,
  Text = "Speed",
  Placeholder = "0.85",
  Callback = function(value138)
    local ToNumber_4 = tonumber(value138)
    if ToNumber_4 then
      localPlayer2:SetAttribute("Multiplier_Speed", ToNumber_4)
    end
  end,
})
v546.CharMoveGroup = v545.Character:AddRightGroupbox("Air Movement")
v546.EspLineGroup = v545.Visuals:AddRightGroupbox("ESP Line")
v546.CharMoveGroup:AddToggle("airmove", {
  Text = "Air Movement",
  Tooltip = "Move in the air",
  Default = false,
  Callback = function(value141)
    local v552 = not value141
    v199 = value141
    if v552 and bodyVelocity then
      bodyVelocity:Destroy()
      bodyVelocity = nil
    end
  end,
})
v546.CharMoveGroup:AddSlider("airspeed", {
  Text = "Air Movement Speed",
  Default = 16,
  Min = 0,
  Max = 100,
  Rounding = 0,
  Callback = function(value142) v200 = value142 end,
})
v546.CharMoveGroup:AddToggle("autoshiftlock", {
  Text = "Auto Shift Lock",
  Tooltip = "Auto rotate to camera when jumping",
  Default = false,
  Callback = function(value143) f112(value143) end,
})
v546.EspLineGroup:AddToggle("characterlines", {
  Text = "Esp Line",
  Tooltip = "Show colored lines to enemies",
  Default = false,
  Callback = function(value144)
    local el = P.EspLine
    el.enabled = value144
    if value144 then
      el.start()
    else
      el.stop()
    end
  end,
})
v546.EspLineGroup:AddSlider("linethickness", {
  Text = "Line Thickness",
  Default = 0.18,
  Min = 0.05,
  Max = 1,
  Rounding = 2,
  Callback = function(value145) P.EspLine.setThickness(value145) end,
})
v546.EspLineGroup:AddDropdown("linecolor", {
  Values = P.EspLine.colorNames,
  Default = "Green",
  Text = "Line Color",
  Callback = function(value) P.EspLine.setColor(value) end,
})
v545.Visuals:AddRightGroupbox("Ball Prediction"):AddToggle("ballmarker", {
  Text = "Landing Marker",
  Tooltip = "Predict where the ball land and say if it's out or not",
  Default = false,
  Callback = function(value146)
    v495.enabled = value146
    if not value146 then
      v495.clear()
    end
  end,
})
do
  local P = P
  local RunService = game:GetService("RunService")
  local Y_SCALE, DOT_SCALE = 0.333, 0.0115
  local SHAPES = { "Bolinha", "Cruz", "Cruz + Ponto", "X", "Anel", "Anel + Ponto", "Quadrado" }
  local COLORS = {
    Branco = Color3.fromRGB(255, 255, 255), Vermelho = Color3.fromRGB(255, 60, 60),
    Verde = Color3.fromRGB(60, 255, 100), Azul = Color3.fromRGB(70, 140, 255),
    Amarelo = Color3.fromRGB(255, 225, 50), Ciano = Color3.fromRGB(50, 240, 255),
    Rosa = Color3.fromRGB(255, 90, 200), Preto = Color3.fromRGB(20, 20, 20),
  }
  local COLOR_NAMES = { "Branco", "Vermelho", "Verde", "Azul", "Amarelo", "Ciano", "Rosa", "Preto" }
  local C = { on = false, shape = "Bolinha", color = "Branco", scale = 100, offset = 0, parts = {}, conns = {} }
  local function current()
    return COLORS[C.color] or COLORS.Branco
  end
  local function remove()
    for _, c in ipairs(C.conns) do c:Disconnect() end
    C.conns, C.parts = {}, {}
    if C.gui then C.gui:Destroy() end
    C.gui = nil
  end
  local function piece(root, x, y, w, h, radius, rot, ring)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.Position = UDim2.new(0.5, x, 0.5, y)
    f.Size = UDim2.fromOffset(w, h)
    f.Rotation = rot or 0
    f.BorderSizePixel = 0
    f.BackgroundTransparency = ring and 1 or 0
    f.BackgroundColor3 = current()
    f.Parent = root
    if radius then
      local round = Instance.new("UICorner")
      round.CornerRadius = UDim.new(radius, 0)
      round.Parent = f
    end
    local line = Instance.new("UIStroke")
    line.Thickness = ring and ring or 1
    line.Color = ring and current() or Color3.new(0, 0, 0)
    line.Transparency = ring and 0 or 0.35
    line.Parent = f
    C.parts[#C.parts + 1] = { frame = f, stroke = line, ring = ring ~= nil }
  end
  local function draw()
    remove()
    if not C.on then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = P.RandName()
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end)
    gui.DisplayOrder = 50
    P.SafeParent(gui)
    pcall(function() P.TrackGui(gui) end)
    C.gui = gui
    local root = Instance.new("Frame")
    root.BackgroundTransparency = 1
    root.Size = UDim2.new()
    root.Position = UDim2.new(0.5, 0, Y_SCALE, C.offset)
    root.Parent = gui
    local cam = workspace.CurrentCamera
    local height = cam and cam.ViewportSize.Y or 720
    local d = math.max(3, math.floor(height * DOT_SCALE * C.scale / 100 + 0.5))
    local t = math.max(2, math.floor(d / 4 + 0.5))
    local len, gap = math.floor(d * 1.2), math.floor(d * 0.5)
    local off = gap + len / 2
    local shape = C.shape
    if shape == "Bolinha" then
      piece(root, 0, 0, d, d, 1)
    elseif shape == "Cruz" or shape == "Cruz + Ponto" then
      piece(root, 0, -off, t, len)
      piece(root, 0, off, t, len)
      piece(root, -off, 0, len, t)
      piece(root, off, 0, len, t)
    elseif shape == "X" then
      piece(root, 0, 0, t, d * 2.5, nil, 45)
      piece(root, 0, 0, t, d * 2.5, nil, -45)
    elseif shape == "Anel" or shape == "Anel + Ponto" then
      piece(root, 0, 0, d * 2, d * 2, 1, 0, t)
    elseif shape == "Quadrado" then
      piece(root, 0, 0, d, d)
    end
    if shape == "Cruz + Ponto" or shape == "Anel + Ponto" then
      local dot = math.max(2, math.floor(d / 2))
      piece(root, 0, 0, dot, dot, 1)
    end
    if cam then
      C.conns[#C.conns + 1] = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function() task.defer(draw) end)
    end
  end
  table.insert(P.UnloadHooks, function() C.on = false remove() end)
  local box = v545.Visuals:AddRightGroupbox("Crosshair")
  box:AddToggle("consolecrosshair", {
    Text = "Console Crosshair",
    Tooltip = "Mira na mesma posicao da do console",
    Default = false,
    Callback = function(value) C.on = value draw() end,
  })
  box:AddDropdown("consolecrosshair_shape", {
    Text = "Formato", Values = SHAPES, Default = "Bolinha",
    Callback = function(value) C.shape = value draw() end,
  })
  box:AddDropdown("consolecrosshair_color", {
    Text = "Cor", Values = COLOR_NAMES, Default = "Branco",
    Callback = function(value) C.color = value draw() end,
  })
  box:AddSlider("consolecrosshair_size", {
    Text = "Tamanho (%)", Default = 100, Min = 50, Max = 250, Rounding = 0,
    Callback = function(value) C.scale = value draw() end,
  })
  box:AddSlider("consolecrosshair_offset", {
    Text = "Ajuste de altura", Default = 0, Min = -60, Max = 60, Rounding = 0,
    Callback = function(value) C.offset = value draw() end,
  })
end
v546.Snapshot = function(list)
  local copy = {}
  for i, v in ipairs(list or {}) do copy[i] = v end
  return copy
end
v546.FullLists = {
  effectselect = v546.Snapshot(v205),
  cardselect = v546.Snapshot(v210),
  ballskinselect = v546.Snapshot(v212),
  jerseyselect = v546.Snapshot(v211),
}
v546.FilterList = function(optId, text)
  local opt = options[optId]
  local full = v546.FullLists[optId]
  if not opt or not full or not opt.SetValues then return end
  text = string.lower(tostring(text or ""))
  local out = {}
  for _, name in ipairs(full) do
    if text == "" or string.find(string.lower(name), text, 1, true) then
      out[#out + 1] = name
    end
  end
  if #out == 0 then out = full end
  pcall(function() opt:SetValues(out) end)
end
v546.QuickGroup = v545.Visuals:AddRightGroupbox("Painel Rapido")
do
  local keys = { "scoreeffect", "playercard", "autoapplyjersey", "autoapplyball" }
  local statusLabel = v546.QuickGroup:AddLabel("Changers ativos: 0/" .. #keys)
  v546.QuickGroup:AddButton({
    Text = "Ativar todos os changers",
    Func = function()
      for _, k in ipairs(keys) do
        local tg = toggles[k]
        if tg and not tg.Value then tg:SetValue(true) end
      end
      v174:Notify("Todos os changers ativados")
    end,
  })
  v546.QuickGroup:AddButton({
    Text = "Desativar todos",
    Func = function()
      for _, k in ipairs(keys) do
        local tg = toggles[k]
        if tg and tg.Value then tg:SetValue(false) end
      end
      v174:Notify("Todos os changers desativados")
    end,
  })
  task.spawn(function()
    while not v174.Unloaded do
      local n = 0
      for _, k in ipairs(keys) do
        local tg = toggles[k]
        if tg and tg.Value then n = n + 1 end
      end
      pcall(function() statusLabel:SetText("Changers ativos: " .. n .. "/" .. #keys) end)
      task.wait(0.5)
    end
  end)
end
v546.Unlock = {}
v546.FavOn = {}
function v546.FavList(key)
  local out = {}
  local opt = options[key]
  local full = (key == "fav_effects" and v546.FullLists.effectselect) or v546.FullLists.cardselect
  local valid = {}
  for _, n in ipairs(full or {}) do valid[n] = true end
  for raw in string.gmatch((opt and opt.Value) or "", "[^,]+") do
    local name = raw:match("^%s*(.-)%s*$")
    if valid[name] then out[#out + 1] = name end
  end
  return out
end
do
  local U = v546.Unlock
  function U.toggleFav(kind, name)
    local key = kind == "effect" and "fav_effects" or "fav_cards"
    local opt = options[key]
    if not opt then return end
    local list, has = {}, false
    for raw in string.gmatch(opt.Value or "", "[^,]+") do
      local n = raw:match("^%s*(.-)%s*$")
      if n == name then
        has = true
      elseif n ~= "" then
        list[#list + 1] = n
      end
    end
    if not has then list[#list + 1] = name end
    pcall(function() opt:SetValue(table.concat(list, ",")) end)
    v174:Notify((has and "Removed from favorites: " or "Favorited: ") .. name)
  end
end
v546.FavGroup = v545.Visuals:AddRightGroupbox("Random Favorites")
v546.FavGroup:AddInput("fav_effects", {
  Default = "", Text = "Favorite effects", Placeholder = "use the buttons below",
  Callback = function() end,
})
v546.FavGroup:AddButton({
  Text = "Favorite / unfavorite selected effect",
  Func = function()
    local name = options.effectselect and options.effectselect.Value
    if name then v546.Unlock.toggleFav("effect", name) end
  end,
})
v546.FavGroup:AddButton({
  Text = "Clear favorite effects",
  Func = function() pcall(function() options.fav_effects:SetValue("") end) end,
})
v546.FavGroup:AddToggle("fav_random_effects", {
  Text = "Random Favorite Effects",
  Tooltip = "At each point, shows a random effect from your favorites only",
  Default = false,
  Callback = function(value)
    v546.FavOn.fav_effects = value
    if value and #v546.FavList("fav_effects") == 0 then
      v174:Notify("Favorite some effects first")
    end
    pcall(function() toggles.randomeffect:SetValue(value) end)
    if value then pcall(function() toggles.scoreeffect:SetValue(true) end) end
  end,
})
v546.FavGroup:AddInput("fav_cards", {
  Default = "", Text = "Favorite cards", Placeholder = "use the buttons below",
  Callback = function() end,
})
v546.FavGroup:AddButton({
  Text = "Favorite / unfavorite selected card",
  Func = function()
    local name = options.cardselect and options.cardselect.Value
    if name then v546.Unlock.toggleFav("card", name) end
  end,
})
v546.FavGroup:AddButton({
  Text = "Clear favorite cards",
  Func = function() pcall(function() options.fav_cards:SetValue("") end) end,
})
v546.FavGroup:AddToggle("fav_random_cards", {
  Text = "Random Favorite Cards",
  Tooltip = "At each point, shows a random card from your favorites only",
  Default = false,
  Callback = function(value)
    v546.FavOn.fav_cards = value
    if value and #v546.FavList("fav_cards") == 0 then
      v174:Notify("Favorite some cards first")
    end
    pcall(v546.SetRandomCard, value)
  end,
})
v546.VisualScoreGroup = v545.Changers:AddLeftGroupbox("Score Effect")
v546.VisualScoreGroup:AddToggle("scoreeffect", {
  Text = "ScoreEffect Changer",
  Tooltip = "Change score effect",
  Default = false,
  Callback = function(value148)
    v202 = value148
    if value148 then
      f113()
    else
      f115()
    end
    v451.mark("ScoreEffect", value148)
  end,
})
v546.VisualScoreGroup:AddDropdown("effectselect", {
  Values = v205,
  Default = v205[1] or "SupernovaScoreEffect",
  Text = "Select Score Effect",
  Callback = function(value147)
    if value147 then
      scoreEffect = value147
    end
  end,
})
v546.VisualScoreGroup:AddInput("effectselectsearch", {
  Default = "",
  Text = "Buscar efeito",
  Placeholder = "digite pra filtrar a lista",
  Callback = function(value) v546.FilterList("effectselect", value) end,
})
v546.VisualScoreGroup:AddToggle("randomeffect", {
  Text = "Random Effect",
  Tooltip = "Pick random effect when HitIndicator appears",
  Default = false,
  Callback = function(value149) v238.EffectEnabled = value149 end,
})
v546.VisualProtectGroup = v545.Visuals:AddRightGroupbox("Protection")
v546.VisualProtectGroup:AddToggle("tshanimation", {
  Text = "TSH Animation",
  Tooltip = "PowerSpike + SpecialChargeSpikeVFX on spike",
  Default = false,
  Callback = function(value151) v222 = value151 end,
})
v546.VisualProtectGroup:AddToggle("hidarianimation", {
  Text = "Hidari Animation",
  Tooltip = "PowerSpike + HidariSpikeVFX on spike",
  Default = false,
  Callback = function(value152) v223 = value152 end,
})
v546.VisualProtectGroup:AddToggle("kazanabluejump", {
  Text = "Kazana Blue Jump",
  Tooltip = "Fires KazanaBlue on jump",
  Default = false,
  Callback = function(value153) v224 = value153 end,
})
v546.VisualProtectGroup:AddToggle("kazanawhitejump", {
  Text = "Kazana White Jump",
  Tooltip = "Fires KazanaWhite on jump",
  Default = false,
  Callback = function(value154) v225 = value154 end,
})
v546.ShareGroup = v545.Visuals:AddRightGroupbox("Friend Sync")
v546.ShareGroup:AddToggle("share_send", {
  Text = "Share My Visuals",
  Tooltip = "Friends with the menu see your effects, card, jersey, title and animations",
  Default = false,
  Callback = function(value)
    P.Share.share = value
    P.Share.update()
  end,
})
v546.ShareGroup:AddToggle("share_see", {
  Text = "Show Other Players",
  Tooltip = "Shows the visuals shared by other menu users",
  Default = false,
  Callback = function(value)
    P.Share.see = value
    P.Share.update()
  end,
})
v546.ShareGroup:AddButton({
  Text = "Reconnect",
  Func = function()
    local S = P.Share
    if S.active then S.connect() end
  end,
})
v546.CustomProtectGroup = v545.Visuals:AddLeftGroupbox("Custom Protect")
v546.CustomProtectGroup:AddToggle("customprotect", {
  Text = "Custom Protect",
  Tooltip = "Independent protect with your own name and title",
  Default = false,
  Callback = function(value155)
    if v235.HubOwned and not value155 then return end
    v235.toggle(value155)
  end,
})
v546.CustomProtectGroup:AddInput("customprotectname", {
  Default = "CUSTOM NAME",
  Text = "Name",
  Placeholder = "CUSTOM NAME",
  Callback = function(value156)
    if v235.HubOwned then return end
    v235.setName(value156)
  end,
})
v546.CustomProtectGroup:AddInput("customprotecttitle", {
  Default = "<font color='#00FF00'><b>Custom</b></font>",
  Text = "Title (rich text OK)",
  Placeholder = "<font color='#00FF00'><b>Custom</b></font>",
  Callback = function(value157)
    if v235.HubOwned then return end
    v235.setTitle(value157)
  end,
})
v546.CustomProtectGroup:AddButton({
  Text = "Apply now",
  Func = function()
    v235.setName(options.customprotectname.Value)
    v235.setTitle(options.customprotecttitle.Value)
    if v235.Enabled then
      v235.updateNametag()
      v235.updateTitle()
      v235.protectPlayerCard()
      v174:Notify("Custom Protect applied")
    else
      v174:Notify("Turn the toggle on first")
    end
  end,
})
v546.PlayerCardGroup = v545.Changers:AddLeftGroupbox("Player Card")
v546.PlayerCardGroup:AddToggle("playercard", {
  Text = "PlayerCard Changer",
  Tooltip = "Change player card",
  Default = false,
  Callback = function(value159)
    v206 = value159
    if value159 then
      f58()
    elseif not v238.CardEnabled then
      f57()
    end
  end,
})
v546.PlayerCardGroup:AddDropdown("cardselect", {
  Values = v210,
  Default = v210[1] or "UltimateChampionPlayerCard",
  Text = "Select Player Card",
  Callback = function(value158)
    if value158 then
      v207 = value158
      pcall(function() _G.PlayerCard.Apply(value158) end)
    end
  end,
})
v546.PlayerCardGroup:AddInput("cardselectsearch", {
  Default = "",
  Text = "Buscar card",
  Placeholder = "digite pra filtrar a lista",
  Callback = function(value) v546.FilterList("cardselect", value) end,
})
function v546.SetRandomCard(value160)
  v238.CardEnabled = value160
  if value160 then
    local f50_5 = f50("PlayerCard")
    if f50_5 then
      v207 = f50_5
    end
    if not v206 then
      f58()
    end
  elseif not v206 then
    f57()
  end
end
v546.BallSkinGroup = v545.Changers:AddRightGroupbox("Ball Changer")
v546.BallSkinGroup:AddToggle("autoapplyball", {
  Text = "Auto Apply Ball",
  Tooltip = "Automatically apply selected ball skin",
  Default = false,
  Callback = function(value163)
    v220 = value163
    f108()
    v451.mark("Ball", value163)
  end,
})
v546.BallSkinGroup:AddDropdown("ballskinselect", {
  Values = v212,
  Default = v212[1] or "ClassicBall",
  Text = "Select Ball Skin",
  Callback = function(value162)
    if value162 then
      ball = value162
    end
  end,
})
v546.BallSkinGroup:AddInput("ballskinselectsearch", {
  Default = "",
  Text = "Buscar bola",
  Placeholder = "digite pra filtrar a lista",
  Callback = function(value) v546.FilterList("ballskinselect", value) end,
})
v546.BallSkinGroup:AddToggle("randomball", {
  Text = "Random Ball",
  Tooltip = "Pick random ball when ball spawns",
  Default = false,
  Callback = function(value164) v238.BallEnabled = value164 end,
})
v546.JerseyGroup = v545.Changers:AddRightGroupbox("Jersey Changer")
v546.JerseyGroup:AddToggle("autoapplyjersey", {
  Text = "Auto Apply Jersey",
  Tooltip = "Automatically apply selected jersey",
  Default = false,
  Callback = function(value166)
    v219 = value166
    f105(jersey)
  end,
})
function v546.ApplyJersey(name)
  if not name then return end
  local now = os.clock()
  if v546.JerseyLast == name and now - (v546.JerseyLastT or 0) < 0.4 then return end
  v546.JerseyLast, v546.JerseyLastT = name, now
  pcall(f105, name)
end
v546.JerseyGroup:AddDropdown("jerseyselect", {
  Values = v211,
  Default = v211[1] or "DragonTuxedoJersey",
  Text = "Select Jersey",
  Callback = function(value165)
    if value165 then
      jersey = value165
      if v219 then task.spawn(v546.ApplyJersey, value165) end
    end
  end,
})
v546.JerseyGroup:AddInput("jerseyselectsearch", {
  Default = "",
  Text = "Buscar jersey",
  Placeholder = "digite pra filtrar a lista",
  Callback = function(value) v546.FilterList("jerseyselect", value) end,
})
v546.Hub = {
  on = false, tab = "Effects", conns = {}, misc = {}, token = 0,
  sel = { Effects = {}, Cards = {}, Balls = {}, Jerseys = {} },
  scale = 0.9, alpha = 0.04,
  stats = { lvl = "", yen = "", gems = "", event = "", xp = "", streak = "" },
  vn = { name = "NoirMenu", title = "NoirMenu" },
  icons = {}, iconCache = {},
}
P.HubLvl = function()
  local h = v546.Hub
  if not (h and h.on and h.stats) then return nil end
  return tostring(h.stats.lvl or ""):match("%d+")
end
;(function()
  local H = v546.Hub
  local Players = game:GetService("Players")
  local UIS = game:GetService("UserInputService")
  local RunService = game:GetService("RunService")
  local TweenService = game:GetService("TweenService")
  local lp = Players.LocalPlayer
  local KEYS = {
    Effects = { list = "effectselect", opt = "effectselect", tog = "scoreeffect", rnd = "randomeffect", pick = "ScoreEffect", folder = "ScoreEffect", glyph = "*", title = "Score Effects" },
    Cards   = { list = "cardselect", opt = "cardselect", tog = "playercard", rnd = "randomcard", pick = "PlayerCard", folder = "PlayerCard", glyph = "#", title = "Playercards" },
    Balls   = { list = "ballskinselect", opt = "ballskinselect", tog = "autoapplyball", rnd = "randomball", pick = "Ball", folder = "Ball", glyph = "o", title = "Balls" },
    Jerseys = { list = "jerseyselect", opt = "jerseyselect", tog = "autoapplyjersey", rnd = nil, pick = "Jersey", folder = "Jersey", glyph = "T", title = "Jerseys" },
  }
  local TABS = { { "Effects", "Effects" }, { "Cards", "Cards" }, { "Balls", "Balls" }, { "Jerseys", "Jerseys" }, { "Name", "Name" }, { "Extras", "Extras" }, { "Config", "Config" } }
  local function pretty(n)
    n = tostring(n):gsub("ScoreEffect$", ""):gsub("PlayerCard$", ""):gsub("Jersey$", ""):gsub("Ball$", "")
    n = n:gsub("(%l)(%u)", "%1 %2"):gsub("(%a)(%d)", "%1 %2"):gsub("(%d)(%a)", "%1 %2"):gsub("_", " ")
    return n ~= "" and n or tostring(n)
  end
  local function norm(x)
    return (tostring(x):lower():gsub("scoreeffect", ""):gsub("playercard", ""):gsub("jersey", ""):gsub("ball", ""):gsub("[^%w]", ""))
  end
  local RORD, sorted = { S = 1, G = 2, L = 3, E = 4, R = 5, C = 6 }, {}
  local function lst(k)
    local l, c = v546.FullLists[KEYS[k].list] or {}, sorted[k]
    if not c or c.src ~= l or c.n ~= #l then
      local t, R = table.clone(l), H.RAR or {}
      table.sort(t, function(a, b)
        local x, y = RORD[R[a]] or 9, RORD[R[b]] or 9
        if x ~= y then return x < y end
        return a < b
      end)
      c = { src = l, n = #l, list = t }
      sorted[k] = c
    end
    return c.list
  end
  function H.pick(pk)
    if not H.on then return nil end
    local k
    for kk, K in pairs(KEYS) do if K.pick == pk then k = kk end end
    if not k then return nil end
    local items, total = H.sel[k], 0
    if #items == 0 then return nil end
    for _, it in ipairs(items) do total = total + math.max(it.pct, 0) end
    if total <= 0 then return items[math.random(1, #items)].name end
    local r, acc = math.random() * total, 0
    for _, it in ipairs(items) do
      acc = acc + math.max(it.pct, 0)
      if r <= acc then return it.name end
    end
    return items[#items].name
  end
  local function tog(n, v)
    pcall(function() if toggles[n] and toggles[n].Value ~= v then toggles[n]:SetValue(v) end end)
  end
  function H.inject(k, name)
    if not (H.on and name) then return end
    local K = KEYS[k]
    local prev
    pcall(function() prev = options[K.opt].Value end)
    if k == "Jerseys" then jersey = name end
    tog(K.tog, true)
    if k == "Effects" then
      scoreEffect = name
    elseif k == "Cards" then
      v207 = name
    elseif k == "Balls" then
      ball = name
    else
      jersey = name
    end
    pcall(function() options[K.opt]:SetValue(name) end)
    if prev == name then
      if k == "Cards" then pcall(function() _G.PlayerCard.Apply(name) end)
      elseif k == "Balls" then pcall(f108)
      elseif k == "Jerseys" then v546.ApplyJersey(name) end
    end
    H.status("Aplicado: " .. pretty(name))
  end
  function H.applyKind(k)
    if not H.on then return end
    local K, items = KEYS[k], H.sel[k]
    if #items == 0 then
      if v174.Booting then return end
      if K.rnd then tog(K.rnd, false) end
      tog(K.tog, false)
      return
    end
    H.inject(k, H.pick(K.pick) or items[1].name)
    if K.rnd then tog(K.rnd, #items > 1) end
  end
  function H.equalize(k)
    local items = H.sel[k]
    for _, it in ipairs(items) do it.pct = 100 / #items end
  end
  function H.normalize(k)
    local items, total = H.sel[k], 0
    if #items == 0 then return end
    for _, it in ipairs(items) do total = total + it.pct end
    if total <= 0 then H.equalize(k) return end
    for _, it in ipairs(items) do it.pct = it.pct / total * 100 end
  end
  H.ICONS = {
    Effects = {
      ["2026ScoreEffect"] = "79743197246053",
      ["AtomicExplosionScoreEffect"] = "127352453760275",
      ["AuroraScoreEffect"] = "135232516173269",
      ["BallPortalScoreEffect"] = "110531605760031",
      ["BananaSlipScoreEffect"] = "79013157071919",
      ["BeachSpiralScoreEffect"] = "138073238252497",
      ["BeachSplashScoreEffect"] = "104462508379476",
      ["BinaryScoreEffect"] = "109438895071998",
      ["BlackHoleScoreEffect"] = "135478978344528",
      ["BlueHeartScoreEffect"] = "73182625945383",
      ["BotFaceEmojiScoreEffect"] = "109998305696797",
      ["BubbleScoreEffect"] = "108999319593660",
      ["BunnyHopScoreEffect"] = "122708067375289",
      ["CandyCaneScoreEffect"] = "107801360810311",
      ["CandyCrunchScoreEffect"] = "80508389540795",
      ["CannonBallRainScoreEffect"] = "106424743465724",
      ["CauldronSplashScoreEffect"] = "117025223584108",
      ["ChickScoreEffect"] = "80696457979058",
      ["ChocolateBeamScoreEffect"] = "129264572977764",
      ["ChocolateEggHatchingScoreEffect"] = "77019224904336",
      ["ChocolateSpiralScoreEffect"] = "115842641854160",
      ["ChocolateSplashScoreEffect"] = "111558331118231",
      ["CloudburstScoreEffect"] = "88707009965363",
      ["ColonThreeScoreEffect"] = "115253853275098",
      ["ColorfulFireScoreEffect"] = "77992454060605",
      ["CombiningHeartsScoreEffect"] = "90887425160343",
      ["ConfettiBurstScoreEffect"] = "121762897006603",
      ["CookieSplashScoreEffect"] = "85325385958293",
      ["CoolBunnyScoreEffect"] = "133452925271860",
      ["CoralScoreEffect"] = "87028193015184",
      ["CosmicSpiralScoreEffect"] = "86580754516526",
      ["CrabBeamScoreEffect"] = "127115506362415",
      ["CrabScurryScoreEffect"] = "139022587779864",
      ["CryoFlareScoreEffect"] = "77527858125775",
      ["CyberWaveScoreEffect"] = "112009532718971",
      ["DarkStarScoreEffect"] = "80969254104205",
      ["DiamondScoreEffect"] = "89438709237452",
      ["DivineStrikeScoreEffect"] = "93795024900305",
      ["EasterBeamScoreEffect"] = "73277554785967",
      ["EasterEggBasketScoreEffect"] = "109802398794155",
      ["EasterSwirlScoreEffect"] = "109129622498574",
      ["EggHatchScoreEffect"] = "130606971075231",
      ["EggMeteorScoreEffect"] = "111603021715972",
      ["EggRainScoreEffect"] = "76296816910699",
      ["ElectricScoreEffect"] = "112224416615011",
      ["EverybodyDanceScoreEffect"] = "120332761384472",
      ["FallingAcornScoreEffect"] = "105492186896039",
      ["FallingAnchorScoreEffect"] = "129276960861079",
      ["FallingAnvilScoreEffect"] = "80265486139986",
      ["FallingPianoScoreEffect"] = "97624913798073",
      ["FistSlamScoreEffect"] = "72751649231999",
      ["FlameScoreEffect"] = "131310324108535",
      ["FlamethrowerScoreEffect"] = "112943693073004",
      ["FloppyFishScoreEffect"] = "125693864381803",
      ["FountainScoreEffect"] = "102375148670786",
      ["FourLeafCloverSpiralScoreEffect"] = "114761193615506",
      ["GenieLampScoreEffect"] = "77100994468984",
      ["GiantEggDropScoreEffect"] = "116142905768372",
      ["GiantPlayerScoreEffect"] = "101372213434698",
      ["GiantSoccerKickScoreEffect"] = "135981401159142",
      ["GiantTongueScoreEffect"] = "74260191852672",
      ["GlowStickDanceScoreEffect"] = "98370717778961",
      ["GobbleStormScoreEffect"] = "135716311675959",
      ["GoldCoinPopScoreEffect"] = "74779857065417",
      ["GoldScoreEffect"] = "119754800329648",
      ["GoldenConfettiBurstScoreEffect"] = "132329503674545",
      ["GoldenEggPopScoreEffect"] = "103066092409508",
      ["GoldenWaveScoreEffect"] = "80205292621204",
      ["GravyWaveScoreEffect"] = "86030471297505",
      ["GreenEnergyScoreEffect"] = "113984734256719",
      ["GroundCrackScoreEffect"] = "84139654888522",
      ["HeartBeamScoreEffect"] = "114705408243503",
      ["HeartBubbleScoreEffect"] = "98123910420793",
      ["HeartScoreEffect"] = "98123910420793",
      ["HoneyScoreEffect"] = "96161646020041",
      ["IceCreamScoreEffect"] = "93577143877427",
      ["IceScoreEffect"] = "82623236943661",
      ["JohnDoeScoreEffect"] = "92122211444907",
      ["KittySpiralScoreEffect"] = "104013932332098",
      ["KrakenPullScoreEffect"] = "125151650209619",
      ["LaughingScoreEffect"] = "91958552459692",
      ["LavaSplashScoreEffect"] = "71805180948989",
      ["LeafExplosionScoreEffect"] = "103447902954665",
      ["Level100ScoreEffect"] = "109505746700360",
      ["Level200ScoreEffect"] = "73263773123067",
      ["LightShowScoreEffect"] = "128473543492557",
      ["LightningStrikeScoreEffect"] = "116384310485429",
      ["LuckyCloverScoreEffect"] = "101177894946550",
      ["LuckyStrikeScoreEffect"] = "107626469481818",
      ["MagicBurstScoreEffect"] = "126872189711771",
      ["MegaSunbeamScoreEffect"] = "122128336735487",
      ["MetaBlastScoreEffect"] = "133445826183309",
      ["MeteorScoreEffect"] = "126212157026656",
      ["MoneyExplosionScoreEffect"] = "115020684744990",
      ["MoonlightBeamScoreEffect"] = "133162601865274",
      ["MusicNoteStormScoreEffect"] = "80838467868838",
      ["NewYearsWrathScoreEffect"] = "116791485492052",
      ["NinjaStarScoreEffect"] = "85126233482090",
      ["NorthStarScoreEffect"] = "132598786519794",
      ["NukeScoreEffect"] = "74386662979836",
      ["OceanicSpiralScoreEffect"] = "103284239396729",
      ["PalmTreeHammockScoreEffect"] = "118783887273210",
      ["PastelRainbowScoreEffect"] = "95440190689149",
      ["PastelSwirlScoreEffect"] = "122775633476569",
      ["PineappleScoreEffect"] = "134963801440633",
      ["PinkCosmicSpiralScoreEffect"] = "104337319688740",
      ["PinkHeartScoreEffect"] = "121128565157448",
      ["PixelExplosionScoreEffect"] = "119310374004831",
      ["PlayerBubbleScoreEffect"] = "123359939678901",
      ["PlushieScoreEffect"] = "86506768571857",
      ["PotExplosionScoreEffect"] = "114309208387480",
      ["PotionSplashScoreEffect"] = "133291953378717",
      ["PumpkinPieBurstScoreEffect"] = "100324944895428",
      ["PumpkinSmashScoreEffect"] = "112686123124275",
      ["RainbowScoreEffect"] = "70732743793238",
      ["RainbowStrikeScoreEffect"] = "113435679142445",
      ["RandomFavoriteScoreEffect"] = "87966064533834",
      ["RankedWinsScoreEffect"] = "82013210317827",
      ["RedDragonScoreEffect"] = "110149792646687",
      ["RosePetalScoreEffect"] = "76968245011789",
      ["SantasWrathScoreEffect"] = "114193832689607",
      ["SeaCreatureExplosionScoreEffect"] = "104576609557713",
      ["Season0ProScoreEffect"] = "88205528887540",
      ["Season10ProScoreEffect"] = "128536230371025",
      ["Season11ProScoreEffect"] = "91482680703885",
      ["Season12ProScoreEffect"] = "139134971421928",
      ["Season13ProScoreEffect"] = "102237426197021",
      ["Season14ProScoreEffect"] = "72079774198424",
      ["Season15ProScoreEffect"] = "90798252468352",
      ["Season16ProScoreEffect"] = "125974259751843",
      ["Season17ProScoreEffect"] = "87866464995335",
      ["Season18ProScoreEffect"] = "84602068278354",
      ["Season1ProScoreEffect"] = "102386819813413",
      ["Season2ProScoreEffect"] = "134032018695833",
      ["Season3ProScoreEffect"] = "108892956643001",
      ["Season4ProScoreEffect"] = "140173232174404",
      ["Season5ProScoreEffect"] = "108429001741130",
      ["Season6ProScoreEffect"] = "95356022486454",
      ["Season7ProScoreEffect"] = "134053428900549",
      ["Season8ProScoreEffect"] = "111475181451017",
      ["Season9ProScoreEffect"] = "139400779910684",
      ["ShockwaveBlastScoreEffect"] = "97871101260113",
      ["SixSeven2ScoreEffect"] = "115694693264139",
      ["SixSevenScoreEffect"] = "95068879306955",
      ["SkullScoreEffect"] = "113587016807598",
      ["SnowTornadoScoreEffect"] = "84871141167998",
      ["SpellCasterScoreEffect"] = "114408080174522",
      ["SpiderInfestationScoreEffect"] = "119262758500333",
      ["SpiritExplosionScoreEffect"] = "91837262515659",
      ["SpringSunScoreEffect"] = "76637029989845",
      ["StPatricksBurstScoreEffect"] = "131034251212991",
      ["StormyWaveScoreEffect"] = "101183022828850",
      ["StrobeLightScoreEffect"] = "75065862411701",
      ["SupernovaScoreEffect"] = "128314477203907",
      ["TapDancerScoreEffect"] = "84640092273562",
      ["ThunderstormScoreEffect"] = "90037078843863",
      ["TimeStopperEasterScoreEffect"] = "90472970186276",
      ["TimeStopperScoreEffect"] = "75729078428593",
      ["TongueScoreEffect"] = "139927571933505",
      ["TrampolineScoreEffect"] = "75863092786021",
      ["TreasureChestScoreEffect"] = "102045681117954",
      ["TsunamiScoreEffect"] = "108701738123774",
      ["VioletBeamScoreEffect"] = "114668063358188",
      ["WaterSplashScoreEffect"] = "80775178263026",
      ["WatermelonSmashScoreEffect"] = "133509834052749",
      ["WhirlpoolScoreEffect"] = "134703216388664",
      ["WindBurstScoreEffect"] = "104569859242285",
      ["WolfEmojiScoreEffect"] = "140542381111205",
      ["XDScoreEffect"] = "94028149199885",
    },
    Cards = {
      ["2026PlayerCard"] = "72784599315738",
      ["AbsoluteCinemaPlayerCard"] = "86033643113265",
      ["AceCardsPlayerCard"] = "105035232991666",
      ["AceMilestonePlayerCard"] = "107748243492350",
      ["AlexPlayerCard"] = "132875444287209",
      ["ArgentinaPlayerCard"] = "72468363102492",
      ["AtmPlayerCard"] = "105329340839684",
      ["AuroraPlayerCard"] = "128849320988549",
      ["BasicBricksPlayerCard"] = "83392564858382",
      ["BasicChevronPlayerCard"] = "116057801487153",
      ["BasicStarsPlayerCard"] = "104184847565162",
      ["BasicVolleyballsPlayerCard"] = "103414783041903",
      ["BasicWavesPlayerCard"] = "119039390235748",
      ["BasicZigZagPlayerCard"] = "123554640843758",
      ["BinaryPlayerCard"] = "77977912759829",
      ["BlockKnightPlayerCard"] = "72381250323000",
      ["BlueFlamethrowerPlayerCard"] = "81119382760066",
      ["BrainrotBallerPlayerCard"] = "108181849435477",
      ["BubblePlayerCard"] = "74635975785092",
      ["BunnyPlayerCard"] = "92918202351100",
      ["CardsPlayerCard"] = "138746115592030",
      ["ChocolateEggsPlayerCard"] = "113342835578837",
      ["ChocolatePlayerCard"] = "133582970775264",
      ["ChristmasTreePlayerCard"] = "140310195811256",
      ["Classic1PlayerCard"] = "88837527755661",
      ["Classic2PlayerCard"] = "104225834719691",
      ["CollectorPlayerCard"] = "127784653293710",
      ["ColonThreePlayerCard"] = "115509652981365",
      ["ContentCreatorPlayerCard"] = "137660180844782",
      ["CursedKrakenPlayerCard"] = "111447946891229",
      ["CursedPlayerCard"] = "124864039285143",
      ["CursedTournamentTop1PlayerCard"] = "92680867327228",
      ["CyberWavePlayerCard"] = "115546843397941",
      ["DiverPlayerCard"] = "138681054757446",
      ["DondredPlayerCard"] = "91963416671122",
      ["FallPlayerCard"] = "97633388410348",
      ["FireworkScorePlayerCard"] = "70759308733841",
      ["GeniePlayerCard"] = "75152151629388",
      ["GetAJobPlayerCard"] = "91963416671122",
      ["GetSlimedPlayerCard"] = "104092900427209",
      ["GiantPlayerCard"] = "81576560954445",
      ["GiantTonguePlayerCard"] = "86198327091155",
      ["GoatPlayerCard"] = "94878005191692",
      ["GreatWallPlayerCard"] = "82834254780175",
      ["GreenEnergyPlayerCard"] = "74098008386917",
      ["HakkaOnePlayerCard"] = "75223104674488",
      ["HakkaTwoPlayerCard"] = "73541337621384",
      ["HighSetPlayerCard"] = "95650644670377",
      ["HoneyPlayerCard"] = "133771099021979",
      ["HotSummerPlayerCard"] = "77013792118069",
      ["IAmHimPlayerCard"] = "104004858619220",
      ["IHelpOutPlayerCard"] = "114476131535710",
      ["JerryPlayerCard"] = "87305274692497",
      ["JinkoPlayerCard"] = "84588343936617",
      ["KPOWPlayerCard"] = "83046258483873",
      ["KareemPlayerCard"] = "123081807790867",
      ["KazanaPlayerCard"] = "117509533095790",
      ["KuraiPlayerCard"] = "117663534248338",
      ["LikeItPlayerCard"] = "84433987148923",
      ["LoadBarPlayerCard"] = "136584068976232",
      ["LockerRoomPlayerCard"] = "112633972727852",
      ["LuckyPlayerCard"] = "103597232703837",
      ["MoonlightPlayerCard"] = "87528399416732",
      ["NinjaPlayerCard"] = "118186545953641",
      ["NoahAndKareemStreamPlayerCard"] = "140470514931697",
      ["NoahPlayerCard"] = "109426488118081",
      ["NorthStarPlayerCard"] = "138530314490188",
      ["OceanPlayerCard"] = "120384989396088",
      ["OutlawPlayerCard"] = "112781032976033",
      ["PalmTreePlayerCard"] = "104225149513898",
      ["PerfectAcePlayerCard"] = "93460255526743",
      ["PinkGalaxyPlayerCard"] = "96757556040960",
      ["PirateShipPlayerCard"] = "113657581798914",
      ["PlacePlayerCard"] = "138302083935647",
      ["PlushiePlayerCard"] = "111586434630495",
      ["ProPlayerCard"] = "78124611496029",
      ["ProtoriPlayerCard"] = "86516097487088",
      ["RainbowPlayerCard"] = "116247134625012",
      ["RandomFavoritePlayerCard"] = "98859731283241",
      ["RankedDiamondPlayerCard"] = "72377658398434",
      ["RankedGoldPlayerCard"] = "97285800060133",
      ["RarityGemsPlayerCard"] = "93043526063729",
      ["RedLightningEyesPlayerCard"] = "93080191170827",
      ["RianPlayerCard"] = "115480263361863",
      ["RoastTurkeyPlayerCard"] = "119751132747177",
      ["RosePlayerCard"] = "91375449466950",
      ["SaloonPlayerCard"] = "129018213235142",
      ["SamuraiPlayerCard"] = "133623532515401",
      ["Season11UltimateChampionPlayerCard"] = "140310195811256",
      ["Season12RankedPlayerCard"] = "71047266906124",
      ["Season13RankedPlayerCard"] = "71047266906124",
      ["Season14RankedPlayerCard"] = "71047266906124",
      ["Season15RankedPlayerCard"] = "71047266906124",
      ["Season16RankedPlayerCard"] = "71047266906124",
      ["Season17RankedPlayerCard"] = "71047266906124",
      ["Season18RankedPlayerCard"] = "71047266906124",
      ["Season19RankedPlayerCard"] = "71047266906124",
      ["Season20RankedPlayerCard"] = "71047266906124",
      ["SharkPlayerCard"] = "111082714138483",
      ["ShiroPlayerCard"] = "88235015721293",
      ["ShockwaveBlastPlayerCard"] = "124463975356884",
      ["SixSevenPlayerCard"] = "95240960434585",
      ["SkeletonPlayerCard"] = "124244272258849",
      ["SlamSetPlayerCard"] = "103838943423013",
      ["SnowmanPlayerCard"] = "76403626744869",
      ["SpainPlayerCard"] = "123911886797149",
      ["SpikyCamoPlayerCard"] = "109149251278202",
      ["SpringPlayerCard"] = "98948081948361",
      ["StonksPlayerCard"] = "85941226062503",
      ["StrobelightPlayerCard"] = "122374407705125",
      ["TaichouPlayerCard"] = "104278992258071",
      ["TesterPlayerCard"] = "127314816679847",
      ["ThomasPlayerCard"] = "98859731283241",
      ["ThunderstormPlayerCard"] = "99384699337111",
      ["TimeStopperPlayerCard"] = "73107708965170",
      ["TimesSquarePlayerCard"] = "107290411987278",
      ["TreasureMapPlayerCard"] = "88635495449944",
      ["UltimateChampionPlayerCard"] = "103292613576913",
      ["ValentinesDayPlayerCard"] = "96019324235336",
      ["WhatASavePlayerCard"] = "135178044818294",
      ["YenRainPlayerCard"] = "99970061472408",
      ["YoganPlayerCard"] = "107876191836575",
      ["ZombieHandPlayerCard"] = "135956722518225",
    },
    Balls = {
      ["BronzeRibcageBall"] = "95763853589496",
      ["CrackedBall"] = "76774136486670",
      ["DemonBall"] = "81145439650503",
      ["DiamondBall"] = "72671424188595",
      ["DiamondRibcageBall"] = "132720769921236",
      ["ElectrifiedBall"] = "77469501791945",
      ["FlameBall"] = "99842342062337",
      ["GamerBall"] = "130938579729735",
      ["GhostBall"] = "97525151599460",
      ["GodBall"] = "75192901107086",
      ["GoldRibcageBall"] = "120754806579197",
      ["GoldenBall"] = "111460556839737",
      ["HackerBall"] = "101514627336296",
      ["HauntedBall"] = "134232964005044",
      ["HologramBall"] = "92879485623826",
      ["MoneyBall"] = "96395654039496",
      ["NebulaBall"] = "109998584393302",
      ["PhantomBall"] = "74693877913254",
      ["PhoenixBall"] = "92686123202297",
      ["PhonkBall"] = "130938579729735",
      ["PolyhedralBall"] = "110923544743353",
      ["PurplePhoenixBall"] = "104158082041468",
      ["RainbowBall"] = "132352262957507",
      ["SaturnBall"] = "74096306670834",
      ["SilverRibcageBall"] = "70620498751263",
      ["Snowball"] = "97818881664343",
      ["SpiritBall"] = "89670772031826",
      ["TimeBall"] = "117664934137569",
      ["WaterBall"] = "94057061182222",
    },
    Jerseys = {
      ["BlueOnesieJersey"] = "93085199257464",
      ["ClassicJersey"] = "116096773053478",
      ["CursedTournamentTop100Jersey"] = "127402799465388",
      ["CursedTournamentTop1Jersey"] = "127402799465388",
      ["CursedTournamentTop1KJersey"] = "127402799465388",
      ["DragonTuxedoJersey"] = "80954367566093",
      ["PajamasJersey"] = "73515737995241",
      ["PastelJersey"] = "113388156554953",
      ["PinkOnesieJersey"] = "79862901697938",
      ["PirateJersey"] = "112368798136022",
      ["RainbowJersey"] = "112368798136022",
      ["RefJersey"] = "11320760672",
      ["SheriffJersey"] = "118544642926606",
      ["SkeletonJerseySeason19"] = "128331374691982",
      ["SparkleTimeJersey"] = "90814817391229",
      ["T1TournamentJersey"] = "128147474715506",
      ["TournamentTop100BeachJersey"] = "112879854498522",
      ["TournamentTop10BeachJersey"] = "112879854498522",
      ["TournamentTop1BeachJersey"] = "112879854498522",
      ["TuxedoJersey"] = "113388156554953",
      ["VampireJersey"] = "117564151662641",
    },
  }
  H.RAR = {["2026ChocolateEggBall"]="E", ["2026EasterEggBall"]="C", ["2026PlayerCard"]="C", ["2026ScoreEffect"]="R", ["3StrikeGodTitle"]="S", ["AbilityPotionConsumable"]="L", ["AbsoluteCinemaPlayerCard"]="C", ["AceCardsPlayerCard"]="C", ["AceMilestonePlayerCard"]="C", ["AcornBall"]="C", ["AlexPlayerCard"]="S", ["AlienBall"]="E", ["AllStarCreatorTitle"]="L", ["AngelHeadBall"]="G", ["AngelTitle"]="L", ["AngelicBall"]="E", ["AngryEmojiBall"]="L", ["AnimeVolleyBall"]="G", ["ArgentinaPlayerCard"]="C", ["ArgentinaTitle"]="L", ["ArrowBall"]="C", ["ArtistTitle"]="S", ["AtmPlayerCard"]="C", ["AtomicExplosionScoreEffect"]="G", ["AuraPotionConsumable"]="G", ["AuroraBall"]="L", ["AuroraPlayerCard"]="C", ["AuroraScoreEffect"]="L", ["AverageEloTop100Season0Title"]="E", ["AverageEloTop100Season10Title"]="E", ["AverageEloTop100Season11Title"]="E", ["AverageEloTop100Season12Title"]="E", ["AverageEloTop100Season13Title"]="E", ["AverageEloTop100Season14Title"]="E", ["AverageEloTop100Season15Title"]="E", ["AverageEloTop100Season16Title"]="E", ["AverageEloTop100Season17Title"]="E", ["AverageEloTop100Season18Title"]="E", ["AverageEloTop100Season19Title"]="E", ["AverageEloTop100Season1Title"]="E", ["AverageEloTop100Season2Title"]="E", ["AverageEloTop100Season3Title"]="E", ["AverageEloTop100Season4Title"]="E", ["AverageEloTop100Season5Title"]="E", ["AverageEloTop100Season6Title"]="E", ["AverageEloTop100Season7Title"]="E", ["AverageEloTop100Season8Title"]="E", ["AverageEloTop100Season9Title"]="E", ["AverageEloTop10Season0Title"]="E", ["AverageEloTop10Season10Title"]="E", ["AverageEloTop10Season11Title"]="E", ["AverageEloTop10Season12Title"]="E", ["AverageEloTop10Season13Title"]="E", ["AverageEloTop10Season14Title"]="E", ["AverageEloTop10Season15Title"]="E", ["AverageEloTop10Season16Title"]="E", ["AverageEloTop10Season17Title"]="E", ["AverageEloTop10Season18Title"]="E", ["AverageEloTop10Season19Title"]="E", ["AverageEloTop10Season1Title"]="E", ["AverageEloTop10Season2Title"]="E", ["AverageEloTop10Season3Title"]="E", ["AverageEloTop10Season4Title"]="E", ["AverageEloTop10Season5Title"]="E", ["AverageEloTop10Season6Title"]="E", ["AverageEloTop10Season7Title"]="E", ["AverageEloTop10Season8Title"]="E", ["AverageEloTop10Season9Title"]="E", ["AverageEloTop1Season0Title"]="E", ["AverageEloTop1Season10Title"]="E", ["AverageEloTop1Season11Title"]="E", ["AverageEloTop1Season12Title"]="E", ["AverageEloTop1Season13Title"]="E", ["AverageEloTop1Season14Title"]="E", ["AverageEloTop1Season15Title"]="E", ["AverageEloTop1Season16Title"]="E", ["AverageEloTop1Season17Title"]="E", ["AverageEloTop1Season18Title"]="E", ["AverageEloTop1Season19Title"]="E", ["AverageEloTop1Season1Title"]="E", ["AverageEloTop1Season2Title"]="E", ["AverageEloTop1Season3Title"]="E", ["AverageEloTop1Season4Title"]="E", ["AverageEloTop1Season5Title"]="E", ["AverageEloTop1Season6Title"]="E", ["AverageEloTop1Season7Title"]="E", ["AverageEloTop1Season8Title"]="E", ["AverageEloTop1Season9Title"]="E", ["AverageEloTop25Season0Title"]="E", ["AverageEloTop25Season10Title"]="E", ["AverageEloTop25Season11Title"]="E", ["AverageEloTop25Season12Title"]="E", ["AverageEloTop25Season13Title"]="E", ["AverageEloTop25Season14Title"]="E", ["AverageEloTop25Season15Title"]="E", ["AverageEloTop25Season16Title"]="E", ["AverageEloTop25Season17Title"]="E", ["AverageEloTop25Season18Title"]="E", ["AverageEloTop25Season19Title"]="E", ["AverageEloTop25Season1Title"]="E", ["AverageEloTop25Season2Title"]="E", ["AverageEloTop25Season3Title"]="E", ["AverageEloTop25Season4Title"]="E", ["AverageEloTop25Season5Title"]="E", ["AverageEloTop25Season6Title"]="E", ["AverageEloTop25Season7Title"]="E", ["AverageEloTop25Season8Title"]="E", ["AverageEloTop25Season9Title"]="E", ["BackflipEmote"]="G", ["BallPortalScoreEffect"]="G", ["BananaBall"]="L", ["BananaSlipEmote"]="R", ["BananaSlipScoreEffect"]="E", ["BasicBricksPlayerCard"]="C", ["BasicChevronPlayerCard"]="C", ["BasicStarsPlayerCard"]="C", ["BasicVolleyballsPlayerCard"]="C", ["BasicWavesPlayerCard"]="C", ["BasicZigZagPlayerCard"]="C", ["Basketball"]="E", ["BeachBall"]="G", ["BeachBallCollabEmote"]="C", ["BeachBallEmote"]="R", ["BeachGlobeBall"]="E", ["BeachSpiralScoreEffect"]="L", ["BeachSplashScoreEffect"]="R", ["BeachVibesTitle"]="L", ["BeatOfMadnessScoreEffect"]="G", ["BecomeSpiderEmote"]="G", ["BinaryPlayerCard"]="C", ["BinaryScoreEffect"]="G", ["BirdEmote"]="G", ["BlackBall"]="R", ["BlackHoleScoreEffect"]="G", ["BlockChatBubble"]="C", ["BlockKnightPlayerCard"]="C", ["BlockPowerPotionConsumable"]="R", ["BloodMoonProfileArt"]="L", ["BloodMoonScoreEffect"]="G", ["BlueAndYellowBall"]="C", ["BlueFlamethrowerPlayerCard"]="C", ["BlueHeartScoreEffect"]="E", ["BlueHeartTitle"]="C", ["BlueOnesieJersey"]="G", ["BooBall"]="C", ["BoomEmote"]="C", ["BotFaceEmojiScoreEffect"]="L", ["BottleShootoutScoreEffect"]="L", ["BottleStandoffEmote"]="L", ["BouncyPotionConsumable"]="R", ["BrainBall"]="E", ["BrainrotBallerPlayerCard"]="C", ["BreakdanceEmote"]="E", ["BronzeCannonBall"]="C", ["BronzeCloverBall"]="C", ["BronzeCoconutBall"]="C", ["BronzeEggBall"]="C", ["BronzeFestivalBall"]="C", ["BronzeHeartBall"]="C", ["BronzeMiningBall"]="C", ["BronzeOrnamentBall"]="C", ["BronzeRibcageBall"]="C", ["BronzeSeashellBall"]="C", ["BroomEmote"]="L", ["BubblePlayerCard"]="C", ["BubbleScoreEffect"]="E", ["BullRideEmote"]="E", ["BunnyBall"]="C", ["BunnyEggConsumable"]="C", ["BunnyHopEmote"]="R", ["BunnyHopScoreEffect"]="G", ["BunnyPlayerCard"]="C", ["BunnyTitle"]="C", ["CactusBall"]="C", ["CakeBall"]="L", ["CalculatedChatBubble"]="C", ["CameraBall"]="S", ["CandleBall"]="E", ["CandleWaxIngredient"]="L", ["CandyCaneScoreEffect"]="E", ["CandyCrunchScoreEffect"]="E", ["CannonBallRainScoreEffect"]="L", ["CannonCollabEmote"]="L", ["CardsPlayerCard"]="C", ["CarrotEmote"]="R", ["CartwheelEmote"]="E", ["CauldronBall"]="L", ["CauldronSplashScoreEffect"]="R", ["CelebrationEmote"]="C", ["CelestialOrbBall"]="G", ["ChaosModeTop100Season14Title"]="E", ["ChaosModeTop100Season15Title"]="E", ["ChaosModeTop100Season16Title"]="E", ["ChaosModeTop100Season17Title"]="E", ["ChaosModeTop10Season14Title"]="E", ["ChaosModeTop10Season15Title"]="E", ["ChaosModeTop10Season16Title"]="E", ["ChaosModeTop10Season17Title"]="E", ["ChaosModeTop1Season14Title"]="E", ["ChaosModeTop1Season15Title"]="E", ["ChaosModeTop1Season16Title"]="E", ["ChaosModeTop1Season17Title"]="E", ["ChaosModeTop25Season14Title"]="E", ["ChaosModeTop25Season15Title"]="E", ["ChaosModeTop25Season16Title"]="E", ["ChaosModeTop25Season17Title"]="E", ["ChickScoreEffect"]="L", ["ChocolateBeamScoreEffect"]="R", ["ChocolateBunnyHeadBall"]="E", ["ChocolateCoveredBall"]="R", ["ChocolateCoveredNerdBall"]="E", ["ChocolateEggConsumable"]="E", ["ChocolateEggHatchingScoreEffect"]="L", ["ChocolateEggsPlayerCard"]="C", ["ChocolateHeartBall"]="R", ["ChocolatePlayerCard"]="C", ["ChocolateSpiralScoreEffect"]="L", ["ChocolateSplashScoreEffect"]="E", ["ChocolateTitle"]="E", ["ChristmasLightsBall"]="R", ["ChristmasTreePlayerCard"]="C", ["Classic1PlayerCard"]="C", ["Classic2PlayerCard"]="C", ["ClassicBall"]="C", ["ClassicJersey"]="C", ["ClassicProfileArt"]="C", ["ClassicWinScreen"]="R", ["CleanSweepEmote"]="L", ["CloudburstScoreEffect"]="E", ["CloverBall"]="R", ["ClownBall"]="E", ["CoalBall"]="S", ["CoalIngredient"]="C", ["CoconutBall"]="G", ["CoinFlipEmote"]="G", ["CoinIngredient"]="L", ["CollectorPlayerCard"]="C", ["ColonThreePlayerCard"]="C", ["ColonThreeScoreEffect"]="E", ["ColorfulFireScoreEffect"]="L", ["CombiningHeartsScoreEffect"]="G", ["ConfettiBurstScoreEffect"]="R", ["ConfettiTitle"]="L", ["ContentCreatorManagerTitle"]="L", ["ContentCreatorPlayerCard"]="L", ["ContentCreatorTitle"]="L", ["CookieSplashScoreEffect"]="E", ["CoolBunnyScoreEffect"]="L", ["CopyBirdEmote"]="G", ["CopySkateboardEmote"]="G", ["CoralReefBall"]="R", ["CoralScoreEffect"]="R", ["CosmicSpiralScoreEffect"]="G", ["CrabBall"]="E", ["CrabBeamScoreEffect"]="G", ["CrabRaveEmote"]="L", ["CrabScurryScoreEffect"]="E", ["CrackedBall"]="G", ["CrackedEasterEggBall"]="R", ["CraftyBall"]="C", ["CryoFlareBall"]="L", ["CryoFlareScoreEffect"]="E", ["CursedBooTitle"]="G", ["CursedCrateScoreEffect"]="L", ["CursedEvilTitle"]="G", ["CursedKrakenEyeBall"]="C", ["CursedKrakenPlayerCard"]="C", ["CursedPlayerCard"]="E", ["CursedScoreEffect"]="G", ["CursedTitle"]="L", ["CursedTournamentTop100Jersey"]="G", ["CursedTournamentTop100Title"]="G", ["CursedTournamentTop10KTitle"]="E", ["CursedTournamentTop1Jersey"]="G", ["CursedTournamentTop1KJersey"]="G", ["CursedTournamentTop1KTitle"]="L", ["CursedTournamentTop1PlayerCard"]="S", ["CursedTournamentTop1Title"]="S", ["CuteKittyBall"]="R", ["CyberWavePlayerCard"]="C", ["CyberWaveScoreEffect"]="G", ["DabEmote"]="C", ["DarkBatBall"]="R", ["DarkStarScoreEffect"]="G", ["DecoratedEasterEggBall"]="E", ["DefaultDanceEmote"]="G", ["DemonBall"]="G", ["DemonTitle"]="L", ["DeveloperTitle"]="S", ["DevilBall"]="L", ["DevilHeadBall"]="G", ["DiamondAcornBall"]="L", ["DiamondBall"]="G", ["DiamondCannonBall"]="L", ["DiamondCloverBall"]="L", ["DiamondCoconutBall"]="L", ["DiamondEggConsumable"]="L", ["DiamondEmote"]="L", ["DiamondEyeBall"]="E", ["DiamondFestivalBall"]="L", ["DiamondHeartBall"]="L", ["DiamondMiningBall"]="L", ["DiamondRibcageBall"]="L", ["DiamondSantaBall"]="L", ["DiamondScoreEffect"]="L", ["DiamondSeashellBall"]="L", ["DiamondSnowGlobeBall"]="E", ["DiamondSnowmanBall"]="E", ["DigInEmote"]="R", ["DiscoBall"]="R", ["DiverPlayerCard"]="C", ["DivineStrikeScoreEffect"]="G", ["DondredPlayerCard"]="S", ["DoubleExperiencePotionConsumable"]="L", ["DoubleYenPotionConsumable"]="L", ["DragonTuxedoJersey"]="G", ["DrumsetEmote"]="L", ["DustDevilScoreEffect"]="L", ["DynamiteScoreEffect"]="G", ["EasterBeamScoreEffect"]="E", ["EasterEggBasketScoreEffect"]="E", ["EasterEggConsumable"]="L", ["EasterSwirlScoreEffect"]="E", ["EatTurkeyEmote"]="C", ["EggHatchScoreEffect"]="E", ["EggMeteorScoreEffect"]="G", ["EggRainScoreEffect"]="E", ["EggSpikeEmote"]="G", ["EggThrowEmote"]="L", ["EggTitle"]="C", ["ElectricScoreEffect"]="E", ["ElectrifiedBall"]="G", ["EnchoWinScreen"]="S", ["EnergyPackConsumable"]="E", ["EverybodyDanceScoreEffect"]="G", ["EvilEyeBall"]="R", ["EvilLaughEmote"]="C", ["FakeSpikeEmote"]="L", ["FallPlayerCard"]="C", ["FallingAcornScoreEffect"]="C", ["FallingAnchorScoreEffect"]="E", ["FallingAnvilScoreEffect"]="E", ["FallingPianoScoreEffect"]="E", ["FeatherIngredient"]="C", ["FeikoTitle"]="G", ["FestivalBall"]="L", ["FestivalGuitarEmote"]="E", ["FireTitle"]="L", ["FireworkScorePlayerCard"]="C", ["FireworksProfileArt"]="E", ["FishFlopEmote"]="E", ["FistSlamScoreEffect"]="L", ["FlameBall"]="R", ["FlameScoreEffect"]="C", ["FlamethrowerEmote"]="G", ["FlamethrowerScoreEffect"]="E", ["FloatingDeadInTheWaterEmote"]="E", ["FloppyFishScoreEffect"]="L", ["FlossEmote"]="R", ["FlowerBall"]="E", ["FlowerBlossomBall"]="R", ["FountainScoreEffect"]="E", ["FourLeafCloverBall"]="R", ["FourLeafCloverSpiralScoreEffect"]="E", ["FoursTop100Season0Title"]="E", ["FoursTop100Season10Title"]="E", ["FoursTop100Season11Title"]="E", ["FoursTop100Season12Title"]="E", ["FoursTop100Season13Title"]="E", ["FoursTop100Season14Title"]="E", ["FoursTop100Season15Title"]="E", ["FoursTop100Season16Title"]="E", ["FoursTop100Season17Title"]="E", ["FoursTop100Season18Title"]="E", ["FoursTop100Season19Title"]="E", ["FoursTop100Season1Title"]="E", ["FoursTop100Season2Title"]="E", ["FoursTop100Season3Title"]="E", ["FoursTop100Season4Title"]="E", ["FoursTop100Season5Title"]="E", ["FoursTop100Season6Title"]="E", ["FoursTop100Season7Title"]="E", ["FoursTop100Season8Title"]="E", ["FoursTop100Season9Title"]="E", ["FoursTop10Season0Title"]="E", ["FoursTop10Season10Title"]="E", ["FoursTop10Season11Title"]="E", ["FoursTop10Season12Title"]="E", ["FoursTop10Season13Title"]="E", ["FoursTop10Season14Title"]="E", ["FoursTop10Season15Title"]="E", ["FoursTop10Season16Title"]="E", ["FoursTop10Season17Title"]="E", ["FoursTop10Season18Title"]="E", ["FoursTop10Season19Title"]="E", ["FoursTop10Season1Title"]="E", ["FoursTop10Season2Title"]="E", ["FoursTop10Season3Title"]="E", ["FoursTop10Season4Title"]="E", ["FoursTop10Season5Title"]="E", ["FoursTop10Season6Title"]="E", ["FoursTop10Season7Title"]="E", ["FoursTop10Season8Title"]="E", ["FoursTop10Season9Title"]="E", ["FoursTop1Season0Title"]="E", ["FoursTop1Season10Title"]="E", ["FoursTop1Season11Title"]="E", ["FoursTop1Season12Title"]="E", ["FoursTop1Season13Title"]="E", ["FoursTop1Season14Title"]="E", ["FoursTop1Season15Title"]="E", ["FoursTop1Season16Title"]="E", ["FoursTop1Season17Title"]="E", ["FoursTop1Season18Title"]="E", ["FoursTop1Season19Title"]="E", ["FoursTop1Season1Title"]="E", ["FoursTop1Season2Title"]="E", ["FoursTop1Season3Title"]="E", ["FoursTop1Season4Title"]="E", ["FoursTop1Season5Title"]="E", ["FoursTop1Season6Title"]="E", ["FoursTop1Season7Title"]="E", ["FoursTop1Season8Title"]="E", ["FoursTop1Season9Title"]="E", ["FoursTop25Season0Title"]="E", ["FoursTop25Season10Title"]="E", ["FoursTop25Season11Title"]="E", ["FoursTop25Season12Title"]="E", ["FoursTop25Season13Title"]="E", ["FoursTop25Season14Title"]="E", ["FoursTop25Season15Title"]="E", ["FoursTop25Season16Title"]="E", ["FoursTop25Season17Title"]="E", ["FoursTop25Season18Title"]="E", ["FoursTop25Season19Title"]="E", ["FoursTop25Season1Title"]="E", ["FoursTop25Season2Title"]="E", ["FoursTop25Season3Title"]="E", ["FoursTop25Season4Title"]="E", ["FoursTop25Season5Title"]="E", ["FoursTop25Season6Title"]="E", ["FoursTop25Season7Title"]="E", ["FoursTop25Season8Title"]="E", ["FoursTop25Season9Title"]="E", ["FrontFlipEmote"]="R", ["Frostball"]="R", ["GalaxyBall"]="E", ["GamerBall"]="G", ["GangnamEmote"]="R", ["GemIngredient"]="G", ["GenieLampScoreEffect"]="E", ["GeniePlayerCard"]="E", ["GetAJobPlayerCard"]="S", ["GetSlimedPlayerCard"]="C", ["GhostBall"]="L", ["GhostVortexScoreEffect"]="E", ["GiantBoulderThrowEmote"]="L", ["GiantEggDropScoreEffect"]="L", ["GiantPlayerCard"]="C", ["GiantPlayerScoreEffect"]="G", ["GiantSoccerKickScoreEffect"]="L", ["GiantTonguePlayerCard"]="S", ["GiantTongueScoreEffect"]="G", ["GiftBall"]="C", ["GingerbreadBall"]="L", ["GlassShardIngredient"]="R", ["GlowStickDanceEmote"]="L", ["GlowStickDanceScoreEffect"]="G", ["GoToHeavenEmote"]="C", ["GoatPlayerCard"]="C", ["GobbleGobbleEmote"]="G", ["GobbleStormScoreEffect"]="L", ["GodBall"]="G", ["GoldCannonBall"]="E", ["GoldCoconutBall"]="E", ["GoldCoinBall"]="R", ["GoldCoinPopScoreEffect"]="R", ["GoldFestivalBall"]="E", ["GoldHeartBall"]="E", ["GoldMiningBall"]="E", ["GoldRibcageBall"]="E", ["GoldScoreEffect"]="C", ["GoldSeashellBall"]="E", ["GoldenBall"]="G", ["GoldenClockBall"]="R", ["GoldenCloverBall"]="E", ["GoldenConfettiBurstScoreEffect"]="R", ["GoldenDiamondBall"]="G", ["GoldenEggBall"]="R", ["GoldenEggPopScoreEffect"]="G", ["GoldenPearlBall"]="L", ["GoldenSkullBall"]="R", ["GoldenSnowmanBall"]="E", ["GoldenStarBall"]="L", ["GoldenSunEggConsumable"]="G", ["GoldenWaveScoreEffect"]="G", ["GoodGameChatBubble"]="C", ["GoodGameWellPlayedChatBubble"]="C", ["GoodLuckChatBubble"]="C", ["GoodSaveChatBubble"]="C", ["GradientBall"]="L", ["GravyWaveScoreEffect"]="E", ["GreatWallPlayerCard"]="C", ["GreenEnergyPlayerCard"]="E", ["GreenEnergyScoreEffect"]="E", ["GriddyEmote"]="G", ["GroundCrackScoreEffect"]="L", ["GuitarEmote"]="C", ["HackerBall"]="L", ["HackerProfileArt"]="G", ["HakkaOnePlayerCard"]="C", ["HakkaRoboDogEmote"]="G", ["HakkaScoreEffect"]="G", ["HakkaSkateboardEmote"]="G", ["HakkaTwoPlayerCard"]="C", ["HakkaWinScreen"]="S", ["HamburgerBall"]="C", ["HauntedBall"]="L", ["HeadBall"]="L", ["HeadlessEmote"]="L", ["HeartAttackEmote"]="C", ["HeartBall"]="C", ["HeartBeamScoreEffect"]="L", ["HeartBubbleScoreEffect"]="E", ["HeartScoreEffect"]="R", ["HeartTitle"]="C", ["HeightPotionConsumable"]="L", ["HelicopterEmote"]="L", ["HighSetPlayerCard"]="C", ["HintoTitle"]="G", ["HologramBall"]="L", ["HolyHellBall"]="G", ["HoneyPlayerCard"]="C", ["HoneyScoreEffect"]="R", ["HoneycombIngredient"]="R", ["HorseshoeBall"]="C", ["HotSummerPlayerCard"]="C", ["HourglassBall"]="E", ["HowlEmote"]="R", ["IAmHimPlayerCard"]="E", ["IHelpOutPlayerCard"]="C", ["ISetChatBubble"]="C", ["IWinEmote"]="E", ["IbaraWinScreen"]="S", ["IceCreamBall"]="G", ["IceCreamScoreEffect"]="E", ["IceScoreEffect"]="G", ["InkIngredient"]="R", ["JellyfishBall"]="G", ["JerryPlayerCard"]="S", ["JesterWinScreen"]="S", ["JinkoEmote"]="E", ["JinkoPlayerCard"]="C", ["JinkoTitle"]="L", ["JohnDoeScoreEffect"]="G", ["JohnDoeTitle"]="C", ["JohnHoodScoreEffect"]="G", ["KPOWPlayerCard"]="C", ["KarasunoBall"]="C", ["KareemBall"]="S", ["KareemPlayerCard"]="S", ["KareemProfileArt"]="S", ["KazanaPlayerCard"]="C", ["KazanaTitle"]="L", ["KazanaWinScreen"]="S", ["KijoWinScreen"]="S", ["KittySpiralScoreEffect"]="L", ["KneeSlideEmote"]="L", ["KoiBall"]="L", ["KrakenPullScoreEffect"]="G", ["KumoWinScreen"]="S", ["KuraiPlayerCard"]="C", ["KuraiWinScreen"]="S", ["LEmote"]="L", ["LagChatBubble"]="C", ["LaughEmote"]="R", ["LaughingScoreEffect"]="L", ["LavaSplashScoreEffect"]="R", ["LayEggEmote"]="L", ["LeafExplosionScoreEffect"]="L", ["Level100ScoreEffect"]="G", ["Level150Ball"]="G", ["Level200ScoreEffect"]="G", ["Level50Ball"]="G", ["LifebuoyBall"]="R", ["LightShowScoreEffect"]="G", ["LightningStrikeScoreEffect"]="E", ["LikeItPlayerCard"]="C", ["LoadBarPlayerCard"]="C", ["LockerRoomPlayerCard"]="C", ["LuckPotionConsumable"]="G", ["LuckyCloverIngredient"]="L", ["LuckyCloverScoreEffect"]="R", ["LuckyPlayerCard"]="C", ["LuckyStrikeScoreEffect"]="L", ["LuckyTitle"]="C", ["MadBullScoreEffect"]="G", ["MagicBurstScoreEffect"]="E", ["MagicCrystalBall"]="L", ["MagicPackConsumable"]="E", ["MangoBall"]="R", ["MasteryChallengeSkipIngredient"]="G", ["MechBall"]="R", ["MegaSunbeamScoreEffect"]="G", ["MetaBlastScoreEffect"]="G", ["MeteorScoreEffect"]="G", ["MikageWinScreen"]="S", ["MoneyBagBall"]="L", ["MoneyBall"]="L", ["MoneyExplosionScoreEffect"]="L", ["MonkeyBall"]="G", ["MonsterMashEmote"]="G", ["MoonBall"]="E", ["MoonFireBall"]="L", ["MoonlightBeamScoreEffect"]="G", ["MoonlightPlayerCard"]="C", ["MushroomIngredient"]="C", ["MusicNoteStormScoreEffect"]="L", ["MyBadChatBubble"]="C", ["NebulaBall"]="L", ["NerdBall"]="C", ["NewYearsDragonBall"]="L", ["NewYearsWrathScoreEffect"]="L", ["NicePlayChatBubble"]="C", ["NiceTryChatBubble"]="C", ["NinjaBall"]="E", ["NinjaPlayerCard"]="C", ["NinjaStarScoreEffect"]="E", ["NoLifeTitle"]="S", ["NoahAndKareemStreamPlayerCard"]="R", ["NoahPlayerCard"]="S", ["NorthStarPlayerCard"]="C", ["NorthStarScoreEffect"]="E", ["NukeScoreEffect"]="R", ["OceanPlayerCard"]="C", ["OceanicSpiralScoreEffect"]="L", ["OnesMiniTop100Season12Title"]="E", ["OnesMiniTop100Season14Title"]="E", ["OnesMiniTop100Season15Title"]="E", ["OnesMiniTop100Season16Title"]="E", ["OnesMiniTop100Season17Title"]="E", ["OnesMiniTop100Season18Title"]="E", ["OnesMiniTop100Season19Title"]="E", ["OnesMiniTop10Season12Title"]="E", ["OnesMiniTop10Season14Title"]="E", ["OnesMiniTop10Season15Title"]="E", ["OnesMiniTop10Season16Title"]="E", ["OnesMiniTop10Season17Title"]="E", ["OnesMiniTop10Season18Title"]="E", ["OnesMiniTop10Season19Title"]="E", ["OnesMiniTop1Season12Title"]="E", ["OnesMiniTop1Season14Title"]="E", ["OnesMiniTop1Season15Title"]="E", ["OnesMiniTop1Season16Title"]="E", ["OnesMiniTop1Season17Title"]="E", ["OnesMiniTop1Season18Title"]="E", ["OnesMiniTop1Season19Title"]="E", ["OnesMiniTop25Season12Title"]="E", ["OnesMiniTop25Season14Title"]="E", ["OnesMiniTop25Season15Title"]="E", ["OnesMiniTop25Season16Title"]="E", ["OnesMiniTop25Season17Title"]="E", ["OnesMiniTop25Season18Title"]="E", ["OnesMiniTop25Season19Title"]="E", ["OnesTop100Season10Title"]="E", ["OnesTop100Season11Title"]="E", ["OnesTop100Season12Title"]="E", ["OnesTop100Season13Title"]="E", ["OnesTop100Season14Title"]="E", ["OnesTop100Season15Title"]="E", ["OnesTop100Season16Title"]="E", ["OnesTop100Season17Title"]="E", ["OnesTop100Season18Title"]="E", ["OnesTop100Season19Title"]="E", ["OnesTop100Season9Title"]="E", ["OnesTop10Season10Title"]="E", ["OnesTop10Season11Title"]="E", ["OnesTop10Season12Title"]="E", ["OnesTop10Season13Title"]="E", ["OnesTop10Season14Title"]="E", ["OnesTop10Season15Title"]="E", ["OnesTop10Season16Title"]="E", ["OnesTop10Season17Title"]="E", ["OnesTop10Season18Title"]="E", ["OnesTop10Season19Title"]="E", ["OnesTop10Season9Title"]="E", ["OnesTop1Season10Title"]="E", ["OnesTop1Season11Title"]="E", ["OnesTop1Season12Title"]="E", ["OnesTop1Season13Title"]="E", ["OnesTop1Season14Title"]="E", ["OnesTop1Season15Title"]="E", ["OnesTop1Season16Title"]="E", ["OnesTop1Season17Title"]="E", ["OnesTop1Season18Title"]="E", ["OnesTop1Season19Title"]="E", ["OnesTop1Season9Title"]="E", ["OnesTop25Season10Title"]="E", ["OnesTop25Season11Title"]="E", ["OnesTop25Season12Title"]="E", ["OnesTop25Season13Title"]="E", ["OnesTop25Season14Title"]="E", ["OnesTop25Season15Title"]="E", ["OnesTop25Season16Title"]="E", ["OnesTop25Season17Title"]="E", ["OnesTop25Season18Title"]="E", ["OnesTop25Season19Title"]="E", ["OnesTop25Season9Title"]="E", ["OofChatBubble"]="C", ["OopsChatBubble"]="C", ["OrnamentBall"]="C", ["OutlawPlayerCard"]="C", ["OvergrownCrystalBall"]="L", ["OwnerTitle"]="S", ["PaintSplatterBall"]="G", ["PajamasJersey"]="G", ["PalmTreeHammockScoreEffect"]="L", ["PalmTreePlayerCard"]="C", ["PalmTreeProfileArt"]="R", ["PartyHatBall"]="E", ["PartySunglassesBall"]="C", ["PastelJersey"]="E", ["PastelRainbowScoreEffect"]="E", ["PastelSwirlEggBall"]="R", ["PastelSwirlScoreEffect"]="L", ["PearlBall"]="E", ["PerfectAcePlayerCard"]="C", ["PhantomBall"]="L", ["PhoenixBall"]="G", ["PhonkBall"]="G", ["PinataBall"]="R", ["PineConeIngredient"]="C", ["PineappleBall"]="G", ["PineappleScoreEffect"]="L", ["PinkBall"]="E", ["PinkBlossomBall"]="L", ["PinkCosmicSpiralScoreEffect"]="L", ["PinkFlamingoBall"]="G", ["PinkGalaxyPlayerCard"]="L", ["PinkHeartScoreEffect"]="R", ["PinkOnesieJersey"]="G", ["PinkSummerHatBall"]="L", ["PirateHatBall"]="C", ["PirateJersey"]="E", ["PirateShipPlayerCard"]="C", ["PixelBall"]="R", ["PixelExplosionScoreEffect"]="E", ["PlacePlayerCard"]="S", ["PlayerBubbleScoreEffect"]="G", ["PlushiePlayerCard"]="L", ["PlushieScoreEffect"]="L", ["PolyhedralBall"]="G", ["PopcornEmote"]="C", ["PotExplosionScoreEffect"]="L", ["PotOfGoldBall"]="L", ["PotatoTitle"]="L", ["PotionBall"]="E", ["PotionSplashScoreEffect"]="E", ["ProBeachProfileArt"]="G", ["ProPlayerCard"]="C", ["ProtoriPlayerCard"]="S", ["PumpkinBall"]="R", ["PumpkinDribbleEmote"]="E", ["PumpkinPieBurstScoreEffect"]="G", ["PumpkinSmashScoreEffect"]="R", ["PurplePhoenixBall"]="G", ["PushupEmote"]="R", ["QALeadTitle"]="E", ["RainProfileArt"]="L", ["RainbowBall"]="G", ["RainbowJersey"]="G", ["RainbowPlayerCard"]="C", ["RainbowPrismBall"]="L", ["RainbowScoreEffect"]="L", ["RainbowStrikeScoreEffect"]="L", ["RandomFavoritePlayerCard"]="C", ["RandomFavoriteScoreEffect"]="C", ["RankedDiamondPlayerCard"]="C", ["RankedGoldPlayerCard"]="C", ["RankedStreaksTop100Season0Title"]="E", ["RankedStreaksTop100Season10Title"]="E", ["RankedStreaksTop100Season11Title"]="E", ["RankedStreaksTop100Season12Title"]="E", ["RankedStreaksTop100Season13Title"]="E", ["RankedStreaksTop100Season14Title"]="E", ["RankedStreaksTop100Season15Title"]="E", ["RankedStreaksTop100Season16Title"]="E", ["RankedStreaksTop100Season17Title"]="E", ["RankedStreaksTop100Season18Title"]="E", ["RankedStreaksTop100Season19Title"]="E", ["RankedStreaksTop100Season1Title"]="E", ["RankedStreaksTop100Season2Title"]="E", ["RankedStreaksTop100Season3Title"]="E", ["RankedStreaksTop100Season4Title"]="E", ["RankedStreaksTop100Season5Title"]="E", ["RankedStreaksTop100Season6Title"]="E", ["RankedStreaksTop100Season7Title"]="E", ["RankedStreaksTop100Season8Title"]="E", ["RankedStreaksTop100Season9Title"]="E", ["RankedStreaksTop10Season0Title"]="E", ["RankedStreaksTop10Season10Title"]="E", ["RankedStreaksTop10Season11Title"]="E", ["RankedStreaksTop10Season12Title"]="E", ["RankedStreaksTop10Season13Title"]="E", ["RankedStreaksTop10Season14Title"]="E", ["RankedStreaksTop10Season15Title"]="E", ["RankedStreaksTop10Season16Title"]="E", ["RankedStreaksTop10Season17Title"]="E", ["RankedStreaksTop10Season18Title"]="E", ["RankedStreaksTop10Season19Title"]="E", ["RankedStreaksTop10Season1Title"]="E", ["RankedStreaksTop10Season2Title"]="E", ["RankedStreaksTop10Season3Title"]="E", ["RankedStreaksTop10Season4Title"]="E", ["RankedStreaksTop10Season5Title"]="E", ["RankedStreaksTop10Season6Title"]="E", ["RankedStreaksTop10Season7Title"]="E", ["RankedStreaksTop10Season8Title"]="E", ["RankedStreaksTop10Season9Title"]="E", ["RankedStreaksTop1Season0Title"]="E", ["RankedStreaksTop1Season10Title"]="E", ["RankedStreaksTop1Season11Title"]="E", ["RankedStreaksTop1Season12Title"]="E", ["RankedStreaksTop1Season13Title"]="E", ["RankedStreaksTop1Season14Title"]="E", ["RankedStreaksTop1Season15Title"]="E", ["RankedStreaksTop1Season16Title"]="E", ["RankedStreaksTop1Season17Title"]="E", ["RankedStreaksTop1Season18Title"]="E", ["RankedStreaksTop1Season19Title"]="E", ["RankedStreaksTop1Season1Title"]="E", ["RankedStreaksTop1Season2Title"]="E", ["RankedStreaksTop1Season3Title"]="E", ["RankedStreaksTop1Season4Title"]="E", ["RankedStreaksTop1Season5Title"]="E", ["RankedStreaksTop1Season6Title"]="E", ["RankedStreaksTop1Season7Title"]="E", ["RankedStreaksTop1Season8Title"]="E", ["RankedStreaksTop1Season9Title"]="E", ["RankedStreaksTop25Season0Title"]="E", ["RankedStreaksTop25Season10Title"]="E", ["RankedStreaksTop25Season11Title"]="E", ["RankedStreaksTop25Season12Title"]="E", ["RankedStreaksTop25Season13Title"]="E", ["RankedStreaksTop25Season14Title"]="E", ["RankedStreaksTop25Season15Title"]="E", ["RankedStreaksTop25Season16Title"]="E", ["RankedStreaksTop25Season17Title"]="E", ["RankedStreaksTop25Season18Title"]="E", ["RankedStreaksTop25Season19Title"]="E", ["RankedStreaksTop25Season1Title"]="E", ["RankedStreaksTop25Season2Title"]="E", ["RankedStreaksTop25Season3Title"]="E", ["RankedStreaksTop25Season4Title"]="E", ["RankedStreaksTop25Season5Title"]="E", ["RankedStreaksTop25Season6Title"]="E", ["RankedStreaksTop25Season7Title"]="E", ["RankedStreaksTop25Season8Title"]="E", ["RankedStreaksTop25Season9Title"]="E", ["RankedWinsScoreEffect"]="L", ["RarityGemsPlayerCard"]="C", ["RattlingJawBall"]="G", ["ReaperBall"]="S", ["ReceiveChatBubble"]="C", ["RedDragonBall"]="R", ["RedDragonScoreEffect"]="G", ["RedEyeBall"]="E", ["RedGreenAndWhiteBall"]="R", ["RedLightningEyesPlayerCard"]="C", ["RefChatBubble"]="C", ["RefJersey"]="L", ["ReindeerBall"]="L", ["RianPlayerCard"]="S", ["RicochetTitle"]="G", ["RideAFireworkEmote"]="E", ["RikuWinScreen"]="S", ["RippedBall"]="E", ["RoastTurkeyPlayerCard"]="C", ["RobotDanceEmote"]="L", ["RocketTitle"]="L", ["RokettoWinScreen"]="S", ["RosePetalScoreEffect"]="E", ["RosePlayerCard"]="C", ["RowBoatCollabEmote"]="L", ["RubberDuckyBall"]="L", ["SadTromboneEmote"]="L", ["SadViolinEmote"]="L", ["SailorFlexEmote"]="E", ["SaloonPlayerCard"]="C", ["SamuraiPlayerCard"]="C", ["SamuraiWinScreen"]="S", ["SanjuTitle"]="G", ["SantaSledEmote"]="G", ["SantasWrathScoreEffect"]="G", ["SaturnBall"]="L", ["ScarecrowBall"]="E", ["ScubaEmote"]="E", ["SeaCreatureExplosionScoreEffect"]="L", ["Season0ProScoreEffect"]="G", ["Season10ProScoreEffect"]="G", ["Season11ProScoreEffect"]="G", ["Season11UltimateChampionPlayerCard"]="C", ["Season12ProScoreEffect"]="G", ["Season12RankTitle"]="R", ["Season12RankedPlayerCard"]="C", ["Season13ProScoreEffect"]="G", ["Season13RankTitle"]="R", ["Season13RankedPlayerCard"]="C", ["Season14ProScoreEffect"]="G", ["Season14RankTitle"]="R", ["Season14RankedPlayerCard"]="C", ["Season15ProScoreEffect"]="G", ["Season15RankTitle"]="R", ["Season15RankedPlayerCard"]="C", ["Season16ProScoreEffect"]="G", ["Season16RankTitle"]="R", ["Season16RankedPlayerCard"]="C", ["Season17ProScoreEffect"]="G", ["Season17RankTitle"]="R", ["Season17RankedPlayerCard"]="C", ["Season18ProScoreEffect"]="G", ["Season18RankTitle"]="R", ["Season18RankedPlayerCard"]="C", ["Season19ProScoreEffect"]="G", ["Season19RankTitle"]="R", ["Season19RankedPlayerCard"]="C", ["Season1ProScoreEffect"]="G", ["Season20RankTitle"]="R", ["Season20RankedPlayerCard"]="C", ["Season2ProScoreEffect"]="G", ["Season3ProScoreEffect"]="G", ["Season4ProScoreEffect"]="G", ["Season5ProScoreEffect"]="G", ["Season6ProScoreEffect"]="G", ["Season7ProScoreEffect"]="G", ["Season8ProScoreEffect"]="G", ["Season9ProScoreEffect"]="G", ["SeasonalTop100Season18Title"]="E", ["SeasonalTop100Season19Title"]="E", ["SeasonalTop10Season18Title"]="E", ["SeasonalTop10Season19Title"]="E", ["SeasonalTop1Season18Title"]="E", ["SeasonalTop1Season19Title"]="E", ["SeasonalTop25Season18Title"]="E", ["SeasonalTop25Season19Title"]="E", ["SetMeChatBubble"]="C", ["SetPowerPotionConsumable"]="R", ["SharkPlayerCard"]="C", ["ShellBall"]="L", ["SheriffJersey"]="E", ["ShieldBashEmote"]="E", ["ShinyBunnyEggConsumable"]="R", ["ShinyChocolateEggConsumable"]="L", ["ShiroPlayerCard"]="C", ["ShirudoWinScreen"]="S", ["ShockwaveBlastPlayerCard"]="C", ["ShockwaveBlastScoreEffect"]="E", ["SilverBall"]="C", ["SilverCannonBall"]="R", ["SilverCloverBall"]="R", ["SilverCoconutBall"]="R", ["SilverEggBall"]="R", ["SilverFestivalBall"]="R", ["SilverHeartBall"]="R", ["SilverLanternBall"]="R", ["SilverMikageHeadBall"]="R", ["SilverMiningBall"]="R", ["SilverRibbonBall"]="C", ["SilverRibcageBall"]="R", ["SilverSeashellBall"]="R", ["SilverTurkeyBall"]="E", ["SingerEmote"]="R", ["SixSeven2ScoreEffect"]="G", ["SixSevenEmote"]="G", ["SixSevenPlayerCard"]="C", ["SixSevenScoreEffect"]="E", ["SixesTop100Season0Title"]="E", ["SixesTop100Season10Title"]="E", ["SixesTop100Season11Title"]="E", ["SixesTop100Season12Title"]="E", ["SixesTop100Season13Title"]="E", ["SixesTop100Season14Title"]="E", ["SixesTop100Season15Title"]="E", ["SixesTop100Season16Title"]="E", ["SixesTop100Season17Title"]="E", ["SixesTop100Season18Title"]="E", ["SixesTop100Season19Title"]="E", ["SixesTop100Season1Title"]="E", ["SixesTop100Season2Title"]="E", ["SixesTop100Season3Title"]="E", ["SixesTop100Season4Title"]="E", ["SixesTop100Season5Title"]="E", ["SixesTop100Season6Title"]="E", ["SixesTop100Season7Title"]="E", ["SixesTop100Season8Title"]="E", ["SixesTop100Season9Title"]="E", ["SixesTop10Season0Title"]="E", ["SixesTop10Season10Title"]="E", ["SixesTop10Season11Title"]="E", ["SixesTop10Season12Title"]="E", ["SixesTop10Season13Title"]="E", ["SixesTop10Season14Title"]="E", ["SixesTop10Season15Title"]="E", ["SixesTop10Season16Title"]="E", ["SixesTop10Season17Title"]="E", ["SixesTop10Season18Title"]="E", ["SixesTop10Season19Title"]="E", ["SixesTop10Season1Title"]="E", ["SixesTop10Season2Title"]="E", ["SixesTop10Season3Title"]="E", ["SixesTop10Season4Title"]="E", ["SixesTop10Season5Title"]="E", ["SixesTop10Season6Title"]="E", ["SixesTop10Season7Title"]="E", ["SixesTop10Season8Title"]="E", ["SixesTop10Season9Title"]="E", ["SixesTop1Season0Title"]="E", ["SixesTop1Season10Title"]="E", ["SixesTop1Season11Title"]="E", ["SixesTop1Season12Title"]="E", ["SixesTop1Season13Title"]="E", ["SixesTop1Season14Title"]="E", ["SixesTop1Season15Title"]="E", ["SixesTop1Season16Title"]="E", ["SixesTop1Season17Title"]="E", ["SixesTop1Season18Title"]="E", ["SixesTop1Season19Title"]="E", ["SixesTop1Season1Title"]="E", ["SixesTop1Season2Title"]="E", ["SixesTop1Season3Title"]="E", ["SixesTop1Season4Title"]="E", ["SixesTop1Season5Title"]="E", ["SixesTop1Season6Title"]="E", ["SixesTop1Season7Title"]="E", ["SixesTop1Season8Title"]="E", ["SixesTop1Season9Title"]="E", ["SixesTop25Season0Title"]="E", ["SixesTop25Season10Title"]="E", ["SixesTop25Season11Title"]="E", ["SixesTop25Season12Title"]="E", ["SixesTop25Season13Title"]="E", ["SixesTop25Season14Title"]="E", ["SixesTop25Season15Title"]="E", ["SixesTop25Season16Title"]="E", ["SixesTop25Season17Title"]="E", ["SixesTop25Season18Title"]="E", ["SixesTop25Season19Title"]="E", ["SixesTop25Season1Title"]="E", ["SixesTop25Season2Title"]="E", ["SixesTop25Season3Title"]="E", ["SixesTop25Season4Title"]="E", ["SixesTop25Season5Title"]="E", ["SixesTop25Season6Title"]="E", ["SixesTop25Season7Title"]="E", ["SixesTop25Season8Title"]="E", ["SixesTop25Season9Title"]="E", ["SkateboardEmote"]="G", ["SkeletonGrabScoreEffect"]="L", ["SkeletonJerseySeason19"]="E", ["SkeletonPlayerCard"]="C", ["SkiEmote"]="E", ["SkullScoreEffect"]="E", ["SlamSetPlayerCard"]="C", ["SleepingEmote"]="G", ["SlimeBall"]="G", ["SlimeSplashScoreEffect"]="G", ["SlowClapEmote"]="C", ["SnowGlobeBall"]="C", ["SnowTornadoScoreEffect"]="L", ["Snowball"]="R", ["SnowballTossEmote"]="C", ["SnowmanBall"]="E", ["SnowmanPlayerCard"]="C", ["SoccerBall"]="R", ["SoulBall"]="C", ["SoulCatchEmote"]="G", ["SpainPlayerCard"]="C", ["SpainTitle"]="L", ["SparkleTimeJersey"]="G", ["SpeedPotionConsumable"]="R", ["SpellCasterScoreEffect"]="G", ["SpiderInfestationScoreEffect"]="L", ["SpikeChatBubble"]="C", ["SpikePowerPotionConsumable"]="L", ["SpikyBall"]="G", ["SpikyCamoPlayerCard"]="C", ["SpiritBall"]="G", ["SpiritExplosionScoreEffect"]="G", ["SpookyTitle"]="L", ["SpringPlayerCard"]="C", ["SpringSunScoreEffect"]="G", ["SpyglassEmote"]="C", ["StPatricksBurstScoreEffect"]="G", ["StaffTitle"]="L", ["StainedGlassBall"]="R", ["StonksPlayerCard"]="C", ["StormyWaveScoreEffect"]="L", ["StrobeLightScoreEffect"]="E", ["StrobelightPlayerCard"]="C", ["SubspaceBall"]="C", ["SummerHatBall"]="E", ["SummerPackConsumable"]="E", ["SunBall"]="G", ["SundownProfileArt"]="E", ["SunflowerTitle"]="E", ["SunglassesBall"]="E", ["SuperSunBall"]="L", ["SupernovaScoreEffect"]="G", ["T1TournamentJersey"]="G", ["T2Top1"]="G", ["TSKTitle"]="G", ["TaichouPlayerCard"]="C", ["TaichouTitle"]="L", ["TapDancerEmote"]="R", ["TapDancerScoreEffect"]="G", ["TenOutOfTenEmote"]="R", ["TennisBall"]="C", ["TesterPlayerCard"]="S", ["TesterTitle"]="E", ["ThanksgivingDinnerEmote"]="L", ["ThickPotionConsumable"]="R", ["ThomasPlayerCard"]="S", ["ThreesTop100Season0Title"]="E", ["ThreesTop100Season10Title"]="E", ["ThreesTop100Season11Title"]="E", ["ThreesTop100Season12Title"]="E", ["ThreesTop100Season13Title"]="E", ["ThreesTop100Season14Title"]="E", ["ThreesTop100Season15Title"]="E", ["ThreesTop100Season16Title"]="E", ["ThreesTop100Season17Title"]="E", ["ThreesTop100Season18Title"]="E", ["ThreesTop100Season19Title"]="E", ["ThreesTop100Season1Title"]="E", ["ThreesTop100Season2Title"]="E", ["ThreesTop100Season3Title"]="E", ["ThreesTop100Season4Title"]="E", ["ThreesTop100Season5Title"]="E", ["ThreesTop100Season6Title"]="E", ["ThreesTop100Season7Title"]="E", ["ThreesTop100Season8Title"]="E", ["ThreesTop100Season9Title"]="E", ["ThreesTop10Season0Title"]="E", ["ThreesTop10Season10Title"]="E", ["ThreesTop10Season11Title"]="E", ["ThreesTop10Season12Title"]="E", ["ThreesTop10Season13Title"]="E", ["ThreesTop10Season14Title"]="E", ["ThreesTop10Season15Title"]="E", ["ThreesTop10Season16Title"]="E", ["ThreesTop10Season17Title"]="E", ["ThreesTop10Season18Title"]="E", ["ThreesTop10Season19Title"]="E", ["ThreesTop10Season1Title"]="E", ["ThreesTop10Season2Title"]="E", ["ThreesTop10Season3Title"]="E", ["ThreesTop10Season4Title"]="E", ["ThreesTop10Season5Title"]="E", ["ThreesTop10Season6Title"]="E", ["ThreesTop10Season7Title"]="E", ["ThreesTop10Season8Title"]="E", ["ThreesTop10Season9Title"]="E", ["ThreesTop1Season0Title"]="E", ["ThreesTop1Season10Title"]="E", ["ThreesTop1Season11Title"]="E", ["ThreesTop1Season12Title"]="E", ["ThreesTop1Season13Title"]="E", ["ThreesTop1Season14Title"]="E", ["ThreesTop1Season15Title"]="E", ["ThreesTop1Season16Title"]="E", ["ThreesTop1Season17Title"]="E", ["ThreesTop1Season18Title"]="E", ["ThreesTop1Season19Title"]="E", ["ThreesTop1Season1Title"]="E", ["ThreesTop1Season2Title"]="E", ["ThreesTop1Season3Title"]="E", ["ThreesTop1Season4Title"]="E", ["ThreesTop1Season5Title"]="E", ["ThreesTop1Season6Title"]="E", ["ThreesTop1Season7Title"]="E", ["ThreesTop1Season8Title"]="E", ["ThreesTop1Season9Title"]="E", ["ThreesTop25Season0Title"]="E", ["ThreesTop25Season10Title"]="E", ["ThreesTop25Season11Title"]="E", ["ThreesTop25Season12Title"]="E", ["ThreesTop25Season13Title"]="E", ["ThreesTop25Season14Title"]="E", ["ThreesTop25Season15Title"]="E", ["ThreesTop25Season16Title"]="E", ["ThreesTop25Season17Title"]="E", ["ThreesTop25Season18Title"]="E", ["ThreesTop25Season19Title"]="E", ["ThreesTop25Season1Title"]="E", ["ThreesTop25Season2Title"]="E", ["ThreesTop25Season3Title"]="E", ["ThreesTop25Season4Title"]="E", ["ThreesTop25Season5Title"]="E", ["ThreesTop25Season6Title"]="E", ["ThreesTop25Season7Title"]="E", ["ThreesTop25Season8Title"]="E", ["ThreesTop25Season9Title"]="E", ["ThunderstormPlayerCard"]="L", ["ThunderstormScoreEffect"]="L", ["TigerBall"]="L", ["TikiDrumEmote"]="L", ["TimeBall"]="E", ["TimeStopperEasterScoreEffect"]="G", ["TimeStopperPlayerCard"]="C", ["TimeStopperScoreEffect"]="G", ["TimesSquarePlayerCard"]="C", ["TitaniumBall"]="R", ["TomatoThrowEmote"]="E", ["TongueEmote"]="R", ["TongueScoreEffect"]="L", ["Tournament1ChampionTitle"]="G", ["Tournament1LegendTitle"]="G", ["Tournament1MasterTitle"]="G", ["Tournament1ProTitle"]="G", ["Tournament2ChampionTitle"]="G", ["Tournament2LegendTitle"]="E", ["Tournament2MasterTitle"]="L", ["Tournament2ProTitle"]="R", ["TournamentTop100000BeachTitle"]="E", ["TournamentTop10000BeachTitle"]="E", ["TournamentTop1000BeachTitle"]="E", ["TournamentTop100BeachJersey"]="G", ["TournamentTop100BeachTitle"]="E", ["TournamentTop10BeachJersey"]="G", ["TournamentTop10BeachTitle"]="E", ["TournamentTop1BeachJersey"]="G", ["TournamentTop1BeachTitle"]="E", ["Tourney1Title"]="G", ["Tourney2Title"]="G", ["TourneyOGTitle"]="G", ["TourneyTopTenTitle"]="G", ["TourneyWeekTitle"]="G", ["TrampolineScoreEffect"]="G", ["TranslucentTurkeyBall"]="G", ["TreasureChestScoreEffect"]="E", ["TreasureMapPlayerCard"]="C", ["TrickOrTreatEmote"]="R", ["TrollFaceBall"]="G", ["TsunamiScoreEffect"]="G", ["TumbleweedBall"]="R", ["TurkeyBall"]="R", ["TurkeyExplodingEmote"]="L", ["TurkeyRideEmote"]="G", ["TurkeySquishEmote"]="E", ["TurkeyStampedeScoreEffect"]="G", ["TurkeyTitle"]="L", ["TuxedoBall"]="L", ["TuxedoJersey"]="G", ["TwosTop100Season0Title"]="E", ["TwosTop100Season10Title"]="E", ["TwosTop100Season11Title"]="E", ["TwosTop100Season12Title"]="E", ["TwosTop100Season13Title"]="E", ["TwosTop100Season14Title"]="E", ["TwosTop100Season15Title"]="E", ["TwosTop100Season16Title"]="E", ["TwosTop100Season17Title"]="E", ["TwosTop100Season18Title"]="E", ["TwosTop100Season19Title"]="E", ["TwosTop100Season1Title"]="E", ["TwosTop100Season2Title"]="E", ["TwosTop100Season3Title"]="E", ["TwosTop100Season4Title"]="E", ["TwosTop100Season5Title"]="E", ["TwosTop100Season6Title"]="E", ["TwosTop100Season7Title"]="E", ["TwosTop100Season8Title"]="E", ["TwosTop100Season9Title"]="E", ["TwosTop10Season0Title"]="E", ["TwosTop10Season10Title"]="E", ["TwosTop10Season11Title"]="E", ["TwosTop10Season12Title"]="E", ["TwosTop10Season13Title"]="E", ["TwosTop10Season14Title"]="E", ["TwosTop10Season15Title"]="E", ["TwosTop10Season16Title"]="E", ["TwosTop10Season17Title"]="E", ["TwosTop10Season18Title"]="E", ["TwosTop10Season19Title"]="E", ["TwosTop10Season1Title"]="E", ["TwosTop10Season2Title"]="E", ["TwosTop10Season3Title"]="E", ["TwosTop10Season4Title"]="E", ["TwosTop10Season5Title"]="E", ["TwosTop10Season6Title"]="E", ["TwosTop10Season7Title"]="E", ["TwosTop10Season8Title"]="E", ["TwosTop10Season9Title"]="E", ["TwosTop1Season0Title"]="E", ["TwosTop1Season10Title"]="E", ["TwosTop1Season11Title"]="E", ["TwosTop1Season12Title"]="E", ["TwosTop1Season13Title"]="E", ["TwosTop1Season14Title"]="E", ["TwosTop1Season15Title"]="E", ["TwosTop1Season16Title"]="E", ["TwosTop1Season17Title"]="E", ["TwosTop1Season18Title"]="E", ["TwosTop1Season19Title"]="E", ["TwosTop1Season1Title"]="E", ["TwosTop1Season2Title"]="E", ["TwosTop1Season3Title"]="E", ["TwosTop1Season4Title"]="E", ["TwosTop1Season5Title"]="E", ["TwosTop1Season6Title"]="E", ["TwosTop1Season7Title"]="E", ["TwosTop1Season8Title"]="E", ["TwosTop1Season9Title"]="E", ["TwosTop25Season0Title"]="E", ["TwosTop25Season10Title"]="E", ["TwosTop25Season11Title"]="E", ["TwosTop25Season12Title"]="E", ["TwosTop25Season13Title"]="E", ["TwosTop25Season14Title"]="E", ["TwosTop25Season15Title"]="E", ["TwosTop25Season16Title"]="E", ["TwosTop25Season17Title"]="E", ["TwosTop25Season18Title"]="E", ["TwosTop25Season19Title"]="E", ["TwosTop25Season1Title"]="E", ["TwosTop25Season2Title"]="E", ["TwosTop25Season3Title"]="E", ["TwosTop25Season4Title"]="E", ["TwosTop25Season5Title"]="E", ["TwosTop25Season6Title"]="E", ["TwosTop25Season7Title"]="E", ["TwosTop25Season8Title"]="E", ["TwosTop25Season9Title"]="E", ["UltimateChampionPlayerCard"]="C", ["UncTitle"]="L", ["VIPBall"]="G", ["VIPTitle"]="G", ["ValentineCardBall"]="R", ["ValentinesDayPlayerCard"]="C", ["VampireJersey"]="G", ["VenomIngredient"]="G", ["VibrantMagicProfileArt"]="G", ["VioletBeamScoreEffect"]="L", ["VolcanoEmote"]="R", ["VomitEmote"]="L", ["WandEmote"]="R", ["WaterBall"]="L", ["WaterSplashScoreEffect"]="L", ["WatermelonSmashScoreEffect"]="E", ["WatermelonTitle"]="C", ["WaveTitle"]="E", ["WhatASaveChatBubble"]="C", ["WhatASavePlayerCard"]="C", ["WhirlpoolScoreEffect"]="L", ["WhiteEggBall"]="C", ["WindBurstScoreEffect"]="E", ["WingedBall"]="R", ["WitchesBrewEmote"]="C", ["WizardHatBall"]="E", ["WolfEmojiScoreEffect"]="R", ["WormEmote"]="E", ["XDScoreEffect"]="L", ["XylophoneScoreEffect"]="G", ["YenPotionConsumable"]="L", ["YenRainPlayerCard"]="C", ["YesChatBubble"]="C", ["YoganPlayerCard"]="C", ["YoganWinScreen"]="S", ["ZombieHandPlayerCard"]="C"}
  H.RARCOL = {
    C = Color3.new(0.25, 0.8, 0), R = Color3.new(0, 0.6, 1), E = Color3.new(0.7, 0, 1),
    L = Color3.new(1, 0, 0), G = Color3.new(1, 0.9, 0), S = Color3.new(0.1, 0, 0.7),
  }
  H.viewQ = {}
  function H.makeView(thumb, name)
    local ok = pcall(function()
      local root = replicatedStorage:FindFirstChild("Assets")
      local f = root and root:FindFirstChild("Ball")
      local src = f and f:FindFirstChild(name)
      if not src then return end
      local m = src:Clone()
      for _, d in ipairs(m:GetDescendants()) do
        if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then d:Destroy() end
      end
      local vp = Instance.new("ViewportFrame")
      vp.Size, vp.Position, vp.BackgroundTransparency = UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), 1
      vp.Ambient, vp.LightColor = Color3.fromRGB(200, 200, 200), Color3.new(1, 1, 1)
      m.Parent = vp
      local cam = Instance.new("Camera")
      cam.Parent = vp
      vp.CurrentCamera = cam
      local cf, size = m:GetBoundingBox()
      local r = math.max(size.X, size.Y, size.Z, 0.1)
      local dist = r / (2 * math.tan(math.rad(cam.FieldOfView / 2))) * 1.1 + r * 0.5
      cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(1, 0.6, 1).Unit * dist, cf.Position)
      vp.Parent = thumb
      local g = thumb:FindFirstChild("Glyph")
      if g then g.TextTransparency = 1 end
    end)
    return ok
  end
  function H.flushViews(grid)
    if not grid or not grid.Parent then return end
    local top = grid.AbsolutePosition.Y - 90
    local bot = grid.AbsolutePosition.Y + grid.AbsoluteSize.Y + 90
    local made = 0
    for i = #H.viewQ, 1, -1 do
      local q = H.viewQ[i]
      if not q.thumb.Parent then
        table.remove(H.viewQ, i)
      else
        local y = q.thumb.AbsolutePosition.Y
        if y > top and y < bot and made < 6 then
          table.remove(H.viewQ, i)
          H.makeView(q.thumb, q.name)
          made = made + 1
        end
      end
    end
  end
  function H.loadIcons()
    if H.iconsLoaded then return end
    H.iconsLoaded = true
    task.spawn(function()
      pcall(function()
        local Entities = replicatedStorage.Content.Item:FindFirstChild("Entities")
        if not Entities then return end
        local n = 0
        for _, m in ipairs(Entities:GetChildren()) do
          if m:IsA("ModuleScript") then
            local ok, e = pcall(require, m)
            if ok and type(e) == "table" then
              local img
              local function scan(t, d)
                for key, v in pairs(t) do
                  if type(v) == "string" and v:find("^rbxassetid://%d+") and tostring(key):lower():find("icon") or (type(v) == "string" and v:find("^rbxassetid://%d+") and tostring(key):lower():find("image")) or (type(v) == "string" and v:find("^rbxassetid://%d+") and tostring(key):lower():find("thumb")) then
                    img = img or v
                  elseif type(v) == "table" and d < 2 then scan(v, d + 1) end
                end
              end
              scan(e, 0)
              if img then
                H.icons[norm(m.Name)] = img
                if e.Id ~= nil then H.icons[norm(e.Id)] = img end
              end
            end
            n = n + 1
            if n % 25 == 0 then task.wait() end
          end
        end
      end)
      if H.on and H.refresh then pcall(H.refresh) end
    end)
  end
  function H.assetIcon(k, name)
    local ok, img, tint = pcall(function()
      local root = replicatedStorage:FindFirstChild("Assets")
      if not root then return nil end
      local f = root:FindFirstChild(KEYS[k].folder)
      local a = (f and f:FindFirstChild(name)) or root:FindFirstChild(name, true)
      if not a then return nil end
      local list, found, tint2 = a:GetDescendants(), nil, nil
      table.insert(list, 1, a)
      for i = 1, math.min(#list, 250) do
        local d = list[i]
        local v
        if d:IsA("ImageLabel") or d:IsA("ImageButton") then v = d.Image
        elseif d:IsA("Decal") or d:IsA("Texture") then v = d.Texture
        elseif d:IsA("SurfaceAppearance") then v = d.ColorMap end
        if v and v ~= "" then return v, nil end
        if not found then
          if d:IsA("ParticleEmitter") and d.Texture ~= "" then found = d.Texture; tint2 = d.Color.Keypoints[1].Value
          elseif (d:IsA("Beam") or d:IsA("Trail")) and d.Texture ~= "" then found = d.Texture
          elseif d:IsA("MeshPart") and d.TextureID ~= "" then found = d.TextureID end
        end
      end
      return found, tint2
    end)
    if ok then return img, tint end
  end
  function H.getIcon(k, name)
    local c = H.iconCache[k .. name]
    if c ~= nil then return c[1], c[2] end
    local img, tint
    local fixed = H.ICONS[k] and H.ICONS[k][name]
    if fixed then img = "rbxassetid://" .. fixed end
    if not img then img = H.icons[norm(name)] end
    if not img and k ~= "Balls" then img, tint = H.assetIcon(k, name) end
    H.iconCache[k .. name] = { img or false, tint }
    return img, tint
  end
  local BG, PANEL, RAISED, LINE = Color3.fromRGB(8, 8, 8), Color3.fromRGB(16, 16, 16), Color3.fromRGB(30, 30, 30), Color3.fromRGB(78, 78, 78)
  local TEXT, DIM, WHITE = Color3.fromRGB(250, 250, 250), Color3.fromRGB(150, 150, 150), Color3.new(1, 1, 1)
  local ACC, ACC2, OK, BAD, OFF = Color3.fromRGB(120, 120, 120), Color3.fromRGB(235, 235, 235), Color3.fromRGB(235, 235, 235), Color3.fromRGB(96, 96, 96), Color3.fromRGB(44, 44, 44)
  local function mk(class, props, parent)
    local o = Instance.new(class)
    local themed
    for k2, v in pairs(props) do
      if k2 == "ThemeImage" then themed = v else o[k2] = v end
    end
    o.Parent = parent
    if themed then pcall(function() P.bindImage(o) end) end
    return o
  end
  local function corner(o, r) return mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
  local function grad(o, a, b, rot) return mk("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rot or 0 }, o) end
  local function line(o, tr) return mk("UIStroke", { Thickness = 1, Color = LINE, Transparency = tr or 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
  local function lbl(p, t, pos, size, ts, col, font, al)
    return mk("TextLabel", { Position = pos, Size = size, BackgroundTransparency = 1, Text = t, TextSize = ts, TextColor3 = col or TEXT, Font = font or Enum.Font.Gotham, TextXAlignment = al or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, p)
  end
  function H.status(t) if H.statusLbl then H.statusLbl.Text = t end end
  function H.build()
    if H.gui then return end
    local P = P
    local gui = mk("ScreenGui", { Name = "NoirEffects", ResetOnSpawn = false, DisplayOrder = 999, IgnoreGuiInset = true }, nil)
    pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    if not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end
    H.gui = gui
    pcall(function() P.TrackGui(gui) end)
    local function stroke(o, t)
      mk("UIStroke", { Thickness = t or 1.5, Color = ACC2, Transparency = 0.1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
    end
    local function tw(o, props, t, style)
      local tween = TweenService:Create(o, TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
      tween:Play()
      return tween
    end
    -- mantém a janela dentro da tela (mesma regra do menu principal)
    local function clampFrame(frame)
      if not frame or not frame.Parent then return end
      local gui = frame:FindFirstAncestorWhichIsA("ScreenGui") or H.gui
      if not gui then return end
      local view = gui.AbsoluteSize
      if view.X < 1 or view.Y < 1 then return end
      local size = frame.AbsoluteSize
      local topLeft = frame.AbsolutePosition - gui.AbsolutePosition
      local margin = 8
      local nx = math.clamp(topLeft.X, margin, math.max(margin, view.X - size.X - margin))
      local ny = math.clamp(topLeft.Y, margin, math.max(margin, view.Y - size.Y - margin))
      if math.abs(nx - topLeft.X) > 0.5 or math.abs(ny - topLeft.Y) > 0.5 then
        local pos = frame.Position
        frame.Position = UDim2.new(
          pos.X.Scale, pos.X.Offset + (nx - topLeft.X),
          pos.Y.Scale, pos.Y.Offset + (ny - topLeft.Y)
        )
      end
    end
    local function draggable(frame, handle)
      local drag, start, orig
      handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
          drag, start, orig = true, i.Position, frame.Position
          i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then drag = false end end)
        end
      end)
      UIS.InputChanged:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
          local d = i.Position - start
          frame.Position = UDim2.new(orig.X.Scale, orig.X.Offset + d.X, orig.Y.Scale, orig.Y.Offset + d.Y)
          clampFrame(frame)
        end
      end)
    end
    H.draggable = draggable
    local W, HT = 344, 338
    local main = mk("Frame", { Name = "Main", Size = UDim2.fromOffset(W, HT), Position = UDim2.new(1, -W - 14, 0, 14), BackgroundColor3 = WHITE, BackgroundTransparency = H.alpha, BorderSizePixel = 0, ClipsDescendants = true }, gui)
    corner(main, 16); stroke(main, 1.6)
    grad(main, Color3.fromRGB(24, 24, 24), Color3.fromRGB(6, 6, 6), 125)
    local scale = mk("UIScale", { Scale = H.scale }, main)
    H.main, H.uiscale = main, scale
    function H.clamp() clampFrame(main) end
    main:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(H.clamp) end)
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(H.clamp) end)
    task.defer(H.clamp)
    task.spawn(function()
      while main.Parent do
        pcall(H.clamp)
        task.wait(0.2)
      end
    end)
    function H.popIn()
      if not H.uiscale then return end
      local target = H.uiscale.Scale
      H.uiscale.Scale = target * 0.9
      tw(H.uiscale, { Scale = target }, 0.3, Enum.EasingStyle.Back)
    end
    local head = mk("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, main)
    local logo = mk("ImageLabel", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(10, 7), BackgroundColor3 = RAISED, Image = P.image or "", ThemeImage = true, ScaleType = Enum.ScaleType.Crop }, head)
    corner(logo, 15); stroke(logo, 1.5)
    lbl(head, "Noir Effects", UDim2.fromOffset(48, 5), UDim2.new(1, -140, 0, 20), 15, TEXT, Enum.Font.GothamBlack)
    lbl(head, "visual hub", UDim2.fromOffset(48, 25), UDim2.new(1, -140, 0, 12), 9, DIM)
    draggable(main, head)
    local function topBtn(txt, x, col, cb)
      local b = mk("TextButton", { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, x, 0, 10), BackgroundColor3 = col, Text = txt, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = WHITE, AutoButtonColor = false }, head)
      corner(b, 12); b.MouseButton1Click:Connect(cb)
      return b
    end
    mk("Frame", { Size = UDim2.new(1, -20, 0, 1), Position = UDim2.fromOffset(10, 44), BackgroundColor3 = LINE, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, main)
    local body = mk("Frame", { Name = "Body", Size = UDim2.new(1, 0, 1, -46), Position = UDim2.fromOffset(0, 46), BackgroundTransparency = 1 }, main)
    local collapsed, minBtn = false, nil
    topBtn("x", -34, BAD, function() pcall(function() toggles.hubvisual:SetValue(false) end) end)
    minBtn = topBtn("-", -64, RAISED, function()
      collapsed = not collapsed
      body.Visible = not collapsed
      main.Size = collapsed and UDim2.fromOffset(W, 44) or UDim2.fromOffset(W, HT)
      minBtn.Text = collapsed and "+" or "-"
    end)
    local tabBar = mk("ScrollingFrame", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X }, body)
    mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), VerticalAlignment = Enum.VerticalAlignment.Center }, tabBar)
    local tabBtns, labels = {}, {}
    for _, t in ipairs(TABS) do
      labels[t[1]] = t[2]
      local fill = mk("Frame", { Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = RAISED, BorderSizePixel = 0 }, tabBar)
      corner(fill, 12)
      local g = grad(fill, ACC, ACC2, 0)
      g.Enabled = false
      local b = mk("TextButton", { Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = t[2], Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = DIM, AutoButtonColor = false }, fill)
      mk("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, b)
      tabBtns[t[1]] = { f = fill, g = g, b = b }
      b.MouseButton1Click:Connect(function() H.tab = t[1]; H.refresh() end)
    end
    local content = mk("Frame", { Size = UDim2.new(1, -20, 1, -58), Position = UDim2.fromOffset(10, 38), BackgroundTransparency = 1 }, body)
    local dot = mk("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 11, 1, -14), BackgroundColor3 = ACC2, BorderSizePixel = 0 }, body)
    corner(dot, 3)
    H.statusLbl = lbl(body, "Hub ligado", UDim2.new(0, 22, 1, -17), UDim2.new(1, -130, 0, 14), 9, DIM)
    H.countLbl = lbl(body, "", UDim2.new(1, -110, 1, -17), UDim2.fromOffset(100, 14), 9, DIM, nil, Enum.TextXAlignment.Right)
    local itemsPage = mk("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, content)
    local search = mk("TextBox", { Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = PANEL, PlaceholderText = "Buscar...", PlaceholderColor3 = DIM, Text = "", ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = TEXT, TextXAlignment = Enum.TextXAlignment.Left }, itemsPage)
    corner(search, 9); line(search)
    mk("UIPadding", { PaddingLeft = UDim.new(0, 10) }, search)
    local grid = mk("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -65), Position = UDim2.fromOffset(0, 31), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACC, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, itemsPage)
    mk("UIGridLayout", { CellSize = UDim2.new(1 / 3, -7, 0, 84), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
    mk("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4) }, grid)
    local bar = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 1, -30), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, itemsPage)
    corner(bar, 10); line(bar)
    local sum = mk("TextButton", { Size = UDim2.new(1, -124, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, bar)
    local selTitle = lbl(sum, "", UDim2.fromOffset(10, 0), UDim2.new(1, -14, 1, 0), 10, TEXT, Enum.Font.GothamBold)
    local function sbtn(txt, x, w, col, cb)
      local b = mk("TextButton", { Size = UDim2.fromOffset(w, 22), Position = UDim2.new(1, x, 0.5, -11), BackgroundColor3 = col, Text = txt, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = WHITE, AutoButtonColor = false }, bar)
      corner(b, 7); b.MouseButton1Click:Connect(cb)
      return b
    end
    sbtn("Normalizar", -118, 70, Color3.fromRGB(64, 64, 64), function() H.normalize(H.tab); H.refresh() end)
    sbtn("Limpar", -44, 40, BAD, function() H.sel[H.tab] = {}; H.applyKind(H.tab); H.refresh() end)
    local drawer = mk("Frame", { Size = UDim2.new(1, 0, 0, 120), Position = UDim2.new(0, 0, 1, -154), BackgroundColor3 = PANEL, BorderSizePixel = 0, Visible = false, ZIndex = 5 }, itemsPage)
    corner(drawer, 10); line(drawer, 0.15)
    local empty = lbl(drawer, "Nada selecionado. Toque nos cards pra escolher.", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), 10, DIM)
    local selList = mk("ScrollingFrame", { Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, drawer)
    mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, selList)
    local drawerOpen = false
    sum.MouseButton1Click:Connect(function() drawerOpen = not drawerOpen; drawer.Visible = drawerOpen; H.refresh() end)
    local function page()
      local f = mk("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACC, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
      mk("UIListLayout", { Padding = UDim.new(0, 5) }, f)
      mk("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, f)
      return f
    end
    local cfg, namep, extra = page(), page(), page()
    local cur = cfg
    local function header(t)
      lbl(cur, string.upper(t), UDim2.new(), UDim2.new(1, 0, 0, 18), 10, ACC2, Enum.Font.GothamBlack)
    end
    local function row(h)
      local r = mk("Frame", { Size = UDim2.new(1, 0, 0, h or 32), BackgroundColor3 = RAISED, BorderSizePixel = 0 }, cur)
      corner(r, 9); line(r, 0.6)
      return r
    end
    local function note(t, h)
      mk("TextLabel", { Size = UDim2.new(1, 0, 0, h or 26), BackgroundTransparency = 1, Text = t, Font = Enum.Font.Gotham, TextSize = 9, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM }, cur)
    end
    local function field(label, key, hint, tbl, onChange)
      tbl = tbl or H.stats
      local r = row()
      lbl(r, label, UDim2.fromOffset(10, 0), UDim2.new(0.45, 0, 1, 0), 11, TEXT)
      local tb = mk("TextBox", { Size = UDim2.new(0.5, -10, 0, 22), Position = UDim2.new(0.5, 0, 0.5, -11), BackgroundColor3 = BG, Text = tbl[key], PlaceholderText = hint or "", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = TEXT, PlaceholderColor3 = DIM, ClearTextOnFocus = false }, r)
      corner(tb, 6); line(tb, 0.5)
      tb.FocusLost:Connect(function() tbl[key] = tb.Text; if onChange then onChange() else H.pushStats(true) end end)
    end
    local function switch(label, key, cb, default, desc)
      local r = row(desc and 46 or 32)
      if H.misc[key] == nil then H.misc[key] = default or false end
      lbl(r, label, UDim2.fromOffset(10, desc and 5 or 0), UDim2.new(1, -66, 0, desc and 18 or 32), 11, TEXT, Enum.Font.GothamMedium)
      if desc then
        mk("TextLabel", { Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -66, 0, 22), BackgroundTransparency = 1, Text = desc, Font = Enum.Font.Gotham, TextSize = 9, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = DIM }, r)
      end
      local sw = mk("TextButton", { Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -48, 0.5, -10), BackgroundColor3 = OFF, Text = "", AutoButtonColor = false }, r)
      corner(sw, 10)
      local sg = grad(sw, ACC, ACC2, 0)
      local knob = mk("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, sw)
      corner(knob, 7)
      local function draw()
        local on = H.misc[key] and true or false
        sg.Enabled = on
        sw.BackgroundColor3 = on and WHITE or OFF
        tw(knob, { Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3) }, 0.14)
      end
      sw.MouseButton1Click:Connect(function() H.misc[key] = not H.misc[key]; draw(); if cb then pcall(cb, H.misc[key]) end end)
      draw()
      if H.restoredMisc and H.misc[key] and not default and cb and key ~= "vname" then
        task.defer(function() pcall(cb, true) end)
      end
    end
    local function slider(label, minv, maxv, init, cb, fmt)
      local r = row(42)
      local lab = lbl(r, "", UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 14), 10, TEXT)
      local bar2 = mk("Frame", { Size = UDim2.new(1, -24, 0, 6), Position = UDim2.fromOffset(12, 28), BackgroundColor3 = BG, BorderSizePixel = 0 }, r)
      corner(bar2, 3)
      local fill = mk("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar2)
      corner(fill, 3); grad(fill, ACC, ACC2, 0)
      local knob = mk("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, bar2)
      corner(knob, 6)
      local function show(v)
        local a = math.clamp((v - minv) / (maxv - minv), 0, 1)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        lab.Text = label .. ": " .. string.format(fmt or "%.2f", v)
      end
      show(init)
      local dragging
      local function set(x)
        local a = math.clamp((x - bar2.AbsolutePosition.X) / math.max(bar2.AbsoluteSize.X, 1), 0, 1)
        local v = minv + (maxv - minv) * a
        show(v); cb(v)
      end
      r.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; set(i.Position.X) end end)
      UIS.InputChanged:Connect(function(i) if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then set(i.Position.X) end end)
      UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end end)
      return show
    end
    local function btn(txt, col, cb)
      local r = row(30)
      local b = mk("TextButton", { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 4), BackgroundColor3 = col, Text = txt, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false }, r)
      corner(b, 7); b.MouseButton1Click:Connect(cb)
      return b
    end
    local function banner(h, nameText, subText)
      local r = row(h)
      r.BackgroundColor3 = WHITE
      grad(r, Color3.fromRGB(34, 34, 34), Color3.fromRGB(92, 92, 92), 0)
      local av = mk("ImageLabel", { Size = UDim2.fromOffset(h - 14, h - 14), Position = UDim2.fromOffset(7, 7), BackgroundColor3 = BG, Image = P.image or "", ThemeImage = true, ScaleType = Enum.ScaleType.Crop }, r)
      corner(av, (h - 14) / 2)
      mk("UIStroke", { Thickness = 2, Color = ACC2 }, av)
      local nm = lbl(r, nameText, UDim2.fromOffset(h, 8), UDim2.new(1, -h - 8, 0, 20), 14, WHITE, Enum.Font.GothamBlack)
      local sb = lbl(r, subText, UDim2.fromOffset(h, h - 24), UDim2.new(1, -h - 8, 0, 16), 10, Color3.fromRGB(225, 225, 225))
      return nm, sb
    end
    banner(50, "Noir Effects", "efeitos, cards, bolas e jerseys visuais")
    header("Aparencia")
    slider("Opacidade do fundo", 0, 0.7, H.alpha, function(v) H.alpha = v; main.BackgroundTransparency = v end, "%.2f")
    btn("Resetar posicao", OFF, function() main.Position = UDim2.new(1, -W - 14, 0, 14) end)
    header("Stats visuais (so no seu client)")
    field("Level (LVL)", "lvl", "ex: 250")
    field("Yen", "yen", "ex: 99999999")
    field("Gems", "gems", "ex: 99999")
    field("Moeda do evento", "event", "ex: 5000")
    field("Barra de XP (0-100)", "xp", "ex: 75")
    field("Winstreak", "streak", "ex: 25")
    switch("Winstreak na nametag", "winstreak", function() H.pushStats(true) end)
    header("Miscelanea")
    switch("Boost FPS", "fps", function(v)
      pcall(function() settings().Rendering.QualityLevel = v and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic end)
      pcall(function() game:GetService("Lighting").GlobalShadows = not v end)
    end)
    header("Controles")
    do
      local r = row()
      lbl(r, "Tecla Hide All", UDim2.fromOffset(10, 0), UDim2.new(0.5, 0, 1, 0), 11, TEXT)
      local kb = mk("TextButton", { Size = UDim2.new(0.5, -10, 0, 22), Position = UDim2.new(0.5, 0, 0.5, -11), BackgroundColor3 = BG, Text = (P.HubHideKey ~= "" and P.HubHideKey) or "None", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = TEXT, AutoButtonColor = false }, r)
      corner(kb, 6); line(kb, 0.5)
      kb.MouseButton1Click:Connect(function() P.HubKeyListening = true; kb.Text = "..." end)
      local capConn
      capConn = UIS.InputBegan:Connect(function(i)
        if not P.HubKeyListening then return end
        if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
        P.HubKeyListening = false
        P.HubKeyJustSet = os.clock()
        P.HubHideKey = (i.KeyCode == Enum.KeyCode.Backspace) and "" or i.KeyCode.Name
        kb.Text = (P.HubHideKey ~= "" and P.HubHideKey) or "None"
      end)
      table.insert(P.UnloadHooks, function() pcall(function() capConn:Disconnect() end) end)
    end
    btn("Hide All (esconde todos os hubs)", OFF, function() pcall(P.ToggleHidden) end)
    btn("Unload (remove tudo)", BAD, function() task.spawn(function() pcall(function() v174:Unload() end) end) end)
    cur = namep
    do
      local nm, sb = banner(58, H.vn.name, H.vn.title)
      H.pvName, H.pvTitle = nm, sb
    end
    header("Visual Name")
    switch("Ativar Visual Name", "vname", function(v) H.setVisualName(v) end)
    H.vnDraft = H.vnDraft or { name = H.vn.name, title = H.vn.title }
    field("Nome", "name", "seu nome", H.vnDraft, function() end)
    field("Titulo", "title", "seu titulo", H.vnDraft, function() end)
    btn("Aplicar agora", Color3.fromRGB(64, 64, 64), function()
      H.vn.name = tostring(H.vnDraft.name or ""):sub(1, 40)
      H.vn.title = (tostring(H.vnDraft.title or ""):gsub("<[^>]->", ""))
      if not H.misc.vname then H.misc.vname = true; H.setVisualName(true) else H.applyName() end
      H.status("Visual Name aplicado: " .. tostring(H.vn.name))
    end)
    note("Aparece no nametag, titulo, card, TAB e ESC. Se o Friend Sync estiver ativo, o nome vai pros amigos automaticamente.")
    cur = extra
    header("Extras")
    switch("Sem Screen Shake", "noshake", function(v) H.setNoShake(v) end, false, "Remove o tremor de tela do jogo.")
    if H.misc.antipull == nil and H.misc.nograv ~= nil then H.misc.antipull = H.misc.nograv end
    switch("Anti Pull Effects", "antipull", function(v) H.setAntiPullEffects(v) end, false, "Blocks character-attached gravity and pull forces from effects while preserving normal world gravity.")
    note("Ficam salvos e voltam sozinhos quando o hub liga.")
    cur = cfg
    local token, lastTab = 0, nil
    local pages, origPos = { Name = namep, Extras = extra, Config = cfg }, {}
    local function slideIn(f)
      origPos[f] = origPos[f] or f.Position
      f.Position = origPos[f] + UDim2.fromOffset(0, 10)
      tw(f, { Position = origPos[f] }, 0.28)
    end
    H.refresh = function()
      token = token + 1
      local my = token
      for k, t in pairs(tabBtns) do
        local act, cnt = k == H.tab, H.sel[k] and #H.sel[k] or 0
        t.b.Text = (labels[k] or k) .. (cnt > 0 and (" " .. cnt) or "")
        t.g.Enabled = act
        t.f.BackgroundColor3 = act and WHITE or RAISED
        t.b.TextColor3 = act and WHITE or DIM
      end
      local isItems = KEYS[H.tab] ~= nil
      itemsPage.Visible = isItems
      for k, f in pairs(pages) do f.Visible = H.tab == k end
      if H.tab ~= lastTab then
        lastTab = H.tab
        slideIn(isItems and itemsPage or pages[H.tab])
      end
      drawer.Visible = isItems and drawerOpen
      if not isItems then return end
      H.viewQ = {}
      if not H.viewConn then
        H.viewConn = grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function() H.flushViews(grid) end)
        H.conns.view = H.viewConn
      end
      for _, c in ipairs(grid:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
      for _, c in ipairs(selList:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
      local k, K = H.tab, KEYS[H.tab]
      local q, items = string.lower(search.Text or ""), H.sel[H.tab]
      local function inSel(n) for _, it in ipairs(items) do if it.name == n then return it end end end
      local tot = 0
      for _, it in ipairs(items) do tot = tot + it.pct end
      H.countLbl.Text = #lst(k) .. " itens"
      empty.Visible = #items == 0
      selTitle.Text = string.format("%s: %d selecionados  -  %.0f%%", K.title, #items, tot)
      selTitle.TextColor3 = (#items > 0 and math.abs(tot - 100) < 0.01) and OK or Color3.fromRGB(165, 165, 165)
      for i, it in ipairs(items) do
        local r = mk("Frame", { Size = UDim2.new(1, -6, 0, 26), BackgroundColor3 = RAISED, BorderSizePixel = 0, LayoutOrder = i }, selList)
        corner(r, 7)
        lbl(r, pretty(it.name), UDim2.fromOffset(8, 0), UDim2.new(1, -96, 1, 0), 10, TEXT)
        local tb = mk("TextBox", { Size = UDim2.fromOffset(46, 18), Position = UDim2.new(1, -80, 0.5, -9), BackgroundColor3 = BG, Text = string.format("%.1f", it.pct), Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = TEXT, ClearTextOnFocus = false }, r)
        corner(tb, 5)
        tb.FocusLost:Connect(function() it.pct = math.clamp(tonumber(tb.Text) or it.pct, 0, 100); H.refresh() end)
        lbl(r, "%", UDim2.new(1, -32, 0, 0), UDim2.fromOffset(10, 26), 10, DIM, Enum.Font.GothamBold)
        local rm = mk("TextButton", { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -22, 0.5, -9), BackgroundColor3 = BAD, Text = "x", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = WHITE, AutoButtonColor = false }, r)
        corner(rm, 9)
        rm.MouseButton1Click:Connect(function() table.remove(items, i); H.equalize(k); H.applyKind(k); H.refresh() end)
      end
      task.spawn(function()
        local n = 0
        for i, name in ipairs(lst(k)) do
          if my ~= token then return end
          if q == "" or string.find(string.lower(pretty(name)), q, 1, true) or string.find(string.lower(name), q, 1, true) then
            local picked = inSel(name)
            local card = mk("TextButton", { BackgroundColor3 = RAISED, Text = "", AutoButtonColor = false, LayoutOrder = i }, grid)
            corner(card, 10)
            local st = mk("UIStroke", { Thickness = picked and 2 or 1, Color = picked and ACC2 or LINE, Transparency = picked and 0 or 0.5 }, card)
            local thumb = mk("Frame", { Size = UDim2.new(1, -10, 0, 50), Position = UDim2.fromOffset(5, 5), BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true }, card)
            corner(thumb, 8)
            grad(thumb, Color3.fromRGB(78, 78, 78), Color3.fromRGB(18, 18, 18), 35)
            local glyph = mk("TextLabel", { Name = "Glyph", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = K.glyph, Font = Enum.Font.GothamBlack, TextSize = 22, TextColor3 = WHITE, TextTransparency = 0.55 }, thumb)
            local img, tint = H.getIcon(k, name)
            if img then
              glyph.TextTransparency = 1
              local il = mk("ImageLabel", { Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Fit }, thumb)
              if tint then il.ImageColor3 = tint end
            elseif k == "Balls" then
              H.viewQ[#H.viewQ + 1] = { thumb = thumb, name = name }
            end
            local rar = H.RAR[name]
            local rc = H.RARCOL[rar or ""]
            if rc then
              local chip = mk("TextLabel", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = rc, Text = rar, Font = Enum.Font.GothamBlack, TextSize = 9, TextColor3 = WHITE, ZIndex = 3 }, thumb)
              corner(chip, 4)
              mk("Frame", { Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -3), BackgroundColor3 = rc, BorderSizePixel = 0, ZIndex = 3 }, thumb)
            end
            lbl(card, pretty(name), UDim2.fromOffset(6, 59), UDim2.new(1, -12, 0, 16), 10, TEXT, Enum.Font.GothamMedium)
            if picked then
              local ck = mk("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -23, 0, 9), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4 }, card)
              corner(ck, 8); grad(ck, ACC, ACC2, 45)
              mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "v", Font = Enum.Font.GothamBlack, TextSize = 10, TextColor3 = WHITE, ZIndex = 5 }, ck)
            end
            card.MouseEnter:Connect(function() card.BackgroundColor3 = Color3.fromRGB(46, 46, 46) end)
            card.MouseLeave:Connect(function() card.BackgroundColor3 = RAISED end)
            card.MouseButton1Click:Connect(function()
              local it = inSel(name)
              if it then
                for j, x in ipairs(items) do if x == it then table.remove(items, j) break end end
                H.equalize(k)
                H.applyKind(k)
              else
                items[#items + 1] = { name = name, pct = 0 }
                H.equalize(k)
                H.inject(k, name)
                if KEYS[k].rnd then tog(KEYS[k].rnd, #items > 1) end
              end
              H.refresh()
            end)
            n = n + 1
            if n % 8 == 0 then task.wait(); H.flushViews(grid) end
          end
        end
        H.flushViews(grid)
      end)
    end
    search:GetPropertyChangedSignal("Text"):Connect(function() if KEYS[H.tab] then H.refresh() end end)
    H.refresh()
  end
  function H.setScale(v, fromSlider)
    H.scale = math.clamp(v, 0.5, 1.6)
    if H.uiscale then H.uiscale.Scale = H.scale end
    if H.setSizeSlider and not fromSlider then pcall(H.setSizeSlider, H.scale) end
  end
  function H.applyName()
    H.vn.name = tostring(H.vn.name or ""):sub(1, 40)
    if H.pvName then H.pvName.Text = tostring(H.vn.name) end
    if H.pvTitle then H.pvTitle.Text = tostring(H.vn.title) end
    if H.misc.vname then
      pcall(function() v235.setName(H.vn.name); v235.setTitle(H.vn.title) end)
    end
  end
  function H.setVisualName(on)
    H.misc.vname = on
    if on then
      v235.HubOwned = true
      pcall(function()
        v235.toggle(true)
        v235.setName(H.vn.name)
        v235.setTitle(H.vn.title)
      end)
    else
      v235.HubOwned = false
      pcall(function() v235.toggle(false) end)
    end
    H.applyName()
  end
  local ABB = { "", "K", "M", "B", "T", "QA", "QI", "SX", "SP", "OC", "NO", "DC", "UD", "DD", "TD", "QAD", "QID", "SXD", "SPD", "OCD", "NOD", "VG", "UVG" }
  local function abbr(n)
    n = math.floor(n)
    if n <= 0 then return "0" end
    local e = math.floor(math.log10(n))
    local k = e - e % 3
    return (math.floor(n / 10 ^ k * 10) / 10) .. (ABB[k / 3 + 1] or "")
  end
  local function commas(n)
    local s = tostring(math.floor(n))
    local r = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (r:gsub("^,", ""))
  end
  local function parse(t)
    local s = tostring(t or ""):gsub("[,%s]", "")
    return tonumber(s)
  end
  local function fmt(raw, com)
    local n = parse(raw)
    if n then return com and commas(n) or abbr(n) end
    return raw
  end
  H.hookConns = {}
  H.hooked = setmetatable({}, { __mode = "k" })
  function H.hook(inst, prop, fn)
    local m = H.hooked[inst]
    if not m then m = {}; H.hooked[inst] = m end
    if m[prop] then return end
    m[prop] = true
    local ok, conn = pcall(function()
      return inst:GetPropertyChangedSignal(prop):Connect(function()
        if H.on then pcall(fn) end
      end)
    end)
    if ok and conn then H.hookConns[#H.hookConns + 1] = conn end
  end
  function H.unhookAll()
    for _, c in ipairs(H.hookConns) do pcall(function() c:Disconnect() end) end
    H.hookConns = {}
    H.hooked = setmetatable({}, { __mode = "k" })
  end
  function H.hudText(e)
    local S = H.stats
    if e.key == "YenAmountButton" and S.yen ~= "" then return fmt(S.yen, e.com)
    elseif e.key == "GemsAmountButton" and S.gems ~= "" then return fmt(S.gems, e.com)
    elseif e.key == "SeasonalCurrencyButton" and S.event ~= "" then return fmt(S.event, e.com)
    elseif e.key == "PlayerLevelButton" then
      local ln = tostring(S.lvl):match("%d+")
      if ln then return "LVL " .. ln end
    end
    return nil
  end
  function H.applyHudEntry(e)
    if not H.on or not e.lbl.Parent then return end
    local txt = H.hudText(e)
    if txt and e.lbl.Text ~= txt then e.lbl.Text = txt end
    if e.key == "PlayerLevelButton" and e.bar and e.bar.Parent then
      local p = parse(H.stats.xp)
      if p then
        local sz = e.bar.Size
        local want = math.clamp(p, 0, 100) / 100
        if math.abs(sz.X.Scale - want) > 0.001 then
          e.bar.Size = UDim2.new(want, sz.X.Offset, sz.Y.Scale, sz.Y.Offset)
        end
      end
    end
  end
  function H.scanHud()
    local pg = lp:FindFirstChild("PlayerGui")
    local ui = pg and pg:FindFirstChild("Interface")
    local list = {}
    if ui then
      for _, d in ipairs(ui:GetDescendants()) do
        local n = d.Name
        if n == "YenAmountButton" or n == "GemsAmountButton" or n == "SeasonalCurrencyButton" or n == "PlayerLevelButton" then
          local amt = d:FindFirstChild("Amount")
          if amt and amt:IsA("TextLabel") then
            local full = amt:GetFullName()
            local bb = d:FindFirstChild("BarBack")
            local e = {
              key = n, lbl = amt,
              com = (full:find("RoundOverStats", 1, true) or full:find("BottomPanel", 1, true)) and true or false,
              bar = bb and bb:FindFirstChild("Bar"),
            }
            list[#list + 1] = e
            H.hook(e.lbl, "Text", function() H.applyHudEntry(e) end)
            if e.bar then H.hook(e.bar, "Size", function() H.applyHudEntry(e) end) end
          end
        end
      end
    end
    H.hud = list
    for i = #H.hookConns, 1, -1 do
      if not H.hookConns[i].Connected then table.remove(H.hookConns, i) end
    end
  end
  function H.applyNametag()
    if not H.on then return end
    local nt = lp.Character and lp.Character:FindFirstChild("Nametag")
    local c = nt and nt:FindFirstChild("Container")
    if not c then return end
    local S = H.stats
    local ln = tostring(S.lvl):match("%d+")
    local pl = c:FindFirstChild("PlayerLvl")
    if ln and pl and pl:IsA("TextLabel") then
      local want = "Lvl " .. ln .. " - "
      if pl.Text ~= want then pl.Text = want end
    end
    local sn = parse(S.streak)
    local st = c:FindFirstChild("Streak")
    if H.misc.winstreak and sn and st then
      local lab = st:FindFirstChild("LvlStyle")
      local want = tostring(math.floor(sn))
      if lab and lab.Text ~= want then lab.Text = want end
      local vis = sn > 1
      if st.Visible ~= vis then st.Visible = vis end
    end
  end
  function H.hookNametag()
    local nt = lp.Character and lp.Character:FindFirstChild("Nametag")
    local c = nt and nt:FindFirstChild("Container")
    if not c then return end
    local pl = c:FindFirstChild("PlayerLvl")
    if pl then H.hook(pl, "Text", H.applyNametag) end
    local st = c:FindFirstChild("Streak")
    if st then
      H.hook(st, "Visible", H.applyNametag)
      local lab = st:FindFirstChild("LvlStyle")
      if lab then H.hook(lab, "Text", H.applyNametag) end
    end
  end
  function H.pushStats(force)
    if not H.on then return end
    if force or not H.hud or (os.clock() - (H.lastScan or 0)) > 2 then H.scanHud(); H.lastScan = os.clock() end
    for _, e in ipairs(H.hud or {}) do H.applyHudEntry(e) end
    H.hookNametag()
    H.applyNametag()
  end
  function H.start()
    H.build()
    pcall(function() P.SetGuiEnabled(H.gui, true) end)
    if H.gui and not (P and P.IsHidden and P.IsHidden()) then H.gui.Enabled = true end
    H.loadIcons()
    if H.misc.vname then H.setVisualName(true) end
    task.spawn(function()
      local lastJ = os.clock()
      while H.on and not v174.Unloaded do
        H.pushStats()
        if #H.sel.Jerseys > 1 and os.clock() - lastJ > 30 then
          lastJ = os.clock()
          H.inject("Jerseys", H.pick("Jersey"))
        end
        task.wait(0.3)
      end
    end)
    H.conns.char = lp.CharacterAdded:Connect(function()
      task.wait(1.5)
      if H.on and #H.sel.Jerseys > 1 then H.inject("Jerseys", H.pick("Jersey")) end
    end)
    if H.misc.noshake then H.setNoShake(true) end
    if H.misc.antipull or H.misc.nograv then H.setAntiPullEffects(true) end
  end
  local shakeOff, shakePatched = {}, {}
  local function noShakeOff()
    for _, n in ipairs({ "NoirNS1", "NoirNS2", "NoirNS3" }) do pcall(function() RunService:UnbindFromRenderStep(n) end) end
    for _, c in ipairs(shakeOff) do pcall(function() c:Enable() end) end
    for _, p in ipairs(shakePatched) do pcall(function() p[1][p[2]] = p[3] end) end
    shakeOff, shakePatched = {}, {}
  end
  function H.setNoShake(on)
    H.noShake = on
    noShakeOff()
    if not on then return end
    local cp = Enum.RenderPriority.Camera.Value
    RunService:BindToRenderStep("NoirNS1", cp - 1, function()
      local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
      if hum and hum.CameraOffset ~= Vector3.zero then hum.CameraOffset = Vector3.zero end
    end)
    local clean, pd, pr = nil, Vector3.zero, 0
    RunService:BindToRenderStep("NoirNS2", cp + 1, function()
      local c = workspace.CurrentCamera
      clean = c and c.CFrame
    end)
    RunService:BindToRenderStep("NoirNS3", Enum.RenderPriority.Last.Value, function()
      local c = workspace.CurrentCamera
      if not (c and clean) then return end
      local d, dr = c.CFrame.Position - clean.Position, (c.CFrame.LookVector - clean.LookVector).Magnitude
      if (d.Magnitude > 0.001 or dr > 0.0005) and d.Magnitude < 5 and dr < 0.4 and ((d - pd).Magnitude > 0.02 or math.abs(dr - pr) > 0.002) then c.CFrame = clean end
      pd, pr = d, dr
    end)
    pcall(function()
      for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
        if d.Name:lower():find("shake") then
          local sig = (d:IsA("RemoteEvent") and d.OnClientEvent) or (d:IsA("BindableEvent") and d.Event)
          if sig and type(getconnections) == "function" then
            for _, c in ipairs(getconnections(sig)) do
              if pcall(function() c:Disable() end) then shakeOff[#shakeOff + 1] = c end
            end
          elseif d:IsA("ModuleScript") then
            local ok, m = pcall(require, d)
            if ok and type(m) == "table" then
              for k, v in pairs(m) do
                if type(v) == "function" and tostring(k):lower():find("shake") then
                  shakePatched[#shakePatched + 1] = { m, k, v }
                  m[k] = function() end
                end
              end
            end
          end
        end
      end
    end)
  end
  local ZERO = Vector3.zero
  local ACTUATORS = {
    VectorForce = { Enabled = false }, LinearVelocity = { Enabled = false },
    LineForce = { Enabled = false }, AlignPosition = { Enabled = false },
    Torque = { Enabled = false }, AngularVelocity = { Enabled = false },
    BodyVelocity = { MaxForce = ZERO, Velocity = ZERO },
    BodyPosition = { MaxForce = ZERO },
    BodyForce = { Force = ZERO }, BodyThrust = { Force = ZERO },
    BodyAngularVelocity = { MaxTorque = ZERO, AngularVelocity = ZERO },
    RocketPropulsion = { MaxThrust = 0 },
  }
  local function getProp(obj, name)
    local ok, v = pcall(function() return obj[name] end)
    if ok then return v end
  end
  local function partAffectsCharacter(part, character, root)
    if not (part and part:IsA("BasePart")) then return false end
    if part:IsDescendantOf(character) then return true end
    local same = false
    pcall(function() same = root ~= nil and part.AssemblyRootPart == root.AssemblyRootPart end)
    return same
  end
  local function isEffectForce(obj, character)
    if not character or obj:GetAttribute("NoirOwned") then return false end
    if obj:IsDescendantOf(character) then return true end
    local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
    if obj:IsA("Constraint") then
      local a0, a1 = getProp(obj, "Attachment0"), getProp(obj, "Attachment1")
      return (a0 ~= nil and partAffectsCharacter(a0.Parent, character, root))
        or (a1 ~= nil and partAffectsCharacter(a1.Parent, character, root))
    end
    return partAffectsCharacter(obj.Parent, character, root)
  end
  local function enforce(obj, saved)
    for prop, neutral in pairs(ACTUATORS[obj.ClassName]) do
      local cur = getProp(obj, prop)
      if cur ~= nil and cur ~= neutral then
        saved.props[prop] = cur
        pcall(function() obj[prop] = neutral end)
      end
    end
  end
  local function release(obj, saved)
    saved.active = false
    for prop, value in pairs(saved.props) do pcall(function() obj[prop] = value end) end
    saved.props = {}
  end
  local function untrack(obj)
    local saved = H.antiPullForces[obj]
    if not saved then return end
    H.antiPullForces[obj] = nil
    for _, c in ipairs(saved.conns) do c:Disconnect() end
    release(obj, saved)
  end
  local function evaluate(obj)
    local saved = H.antiPullForces[obj]
    if not (saved and H.antiPullEffects) then return end
    if not obj.Parent then return untrack(obj) end
    if isEffectForce(obj, lp.Character) then
      saved.active = true
      enforce(obj, saved)
    elseif saved.active then
      release(obj, saved)
    end
  end
  local function track(obj)
    if not H.antiPullEffects or not ACTUATORS[obj.ClassName] or H.antiPullForces[obj] then return end
    local saved = { props = {}, conns = {}, active = false }
    H.antiPullForces[obj] = saved
    local function listen(prop, fn)
      local ok, sig = pcall(obj.GetPropertyChangedSignal, obj, prop)
      if ok then saved.conns[#saved.conns + 1] = sig:Connect(fn) end
    end
    for prop in pairs(ACTUATORS[obj.ClassName]) do
      listen(prop, function() if saved.active then enforce(obj, saved) end end)
    end
    local function recheck() evaluate(obj) end
    listen("Attachment0", recheck)
    listen("Attachment1", recheck)
    saved.conns[#saved.conns + 1] = obj.AncestryChanged:Connect(recheck)
    evaluate(obj)
  end
  function H.setAntiPullEffects(on)
    H.antiPullEffects = on and true or false
    if H.antiPullGravityConn then H.antiPullGravityConn:Disconnect(); H.antiPullGravityConn = nil end
    if H.forceAddedConn then H.forceAddedConn:Disconnect(); H.forceAddedConn = nil end
    if H.worldForceAddedConn then H.worldForceAddedConn:Disconnect(); H.worldForceAddedConn = nil end
    if H.forceCharConn then H.forceCharConn:Disconnect(); H.forceCharConn = nil end
    H.antiPullForces = H.antiPullForces or setmetatable({}, { __mode = "k" })
    if not H.antiPullEffects then
      for obj in pairs(H.antiPullForces) do untrack(obj) end
      return
    end
    for _, obj in ipairs(workspace:GetDescendants()) do track(obj) end
    H.worldForceAddedConn = workspace.DescendantAdded:Connect(track)
    H.forceCharConn = lp.CharacterAdded:Connect(function(character)
      for _, obj in ipairs(character:GetDescendants()) do track(obj) end
      for obj in pairs(H.antiPullForces) do evaluate(obj) end
    end)
  end
  function H.stop()
    pcall(H.setNoShake, false)
    pcall(H.setAntiPullEffects, false)
    for _, c in pairs(H.conns) do pcall(function() c:Disconnect() end) end
    H.conns = {}
    H.viewConn = nil
    H.unhookAll()
    if H.misc.vname then v235.HubOwned = false; pcall(function() v235.toggle(false) end) end
    if H.gui then
      local P = P
      if P and P.SetGuiEnabled then pcall(P.SetGuiEnabled, H.gui, false) else H.gui.Enabled = false end
    end
  end
end)()
v546.HubGroup = v545.Visuals:AddLeftGroupbox("Noir Effects")
v546.HubGroup:AddToggle("hubvisual", {
  Text = "Hub Visual",
  Tooltip = "Abre o hub Noir Effects",
  Default = false,
  Callback = function(value)
    local H = v546.Hub
    H.on = value
    if value then
      H.start()
      for _, k in ipairs({ "Effects", "Cards", "Balls", "Jerseys" }) do H.applyKind(k) end
      v174:Notify("Noir Effects ligado")
    else
      for _, n in ipairs({ "scoreeffect", "randomeffect", "playercard", "randomcard", "autoapplyball", "randomball", "autoapplyjersey" }) do
        pcall(function() if toggles[n] and toggles[n].Value then toggles[n]:SetValue(false) end end)
      end
      H.stop()
      v174:Notify("Noir Effects desligado")
    end
  end,
})
v546.HubGroup:AddSlider("hubsize", {
  Text = "Tamanho do hub (%)",
  Default = 90,
  Min = 50,
  Max = 160,
  Rounding = 0,
  Callback = function(value) pcall(function() v546.Hub.setScale(value / 100) end) end,
})
do
  local P = P
  local Players = game:GetService("Players")
  local RS = game:GetService("ReplicatedStorage")
  local RunService = game:GetService("RunService")
  local player = Players.LocalPlayer
  local F = { token = nil, gui = nil, hb = nil, conns = {} }
  P.AutoFarm = F
  local MIN_INTERVAL = 0.02
  local balls = {}
  local lastScan = 0
  local function getRF(name)
    local ok, rf = pcall(function()
      return RS.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.BallService.RF[name]
    end)
    if ok and rf then return rf end
    local ok2, rf2 = pcall(function()
      local packages = RS:FindFirstChild("Packages")
      if not packages then return nil end
      local index = packages:FindFirstChild("_Index")
      if not index then return nil end
      for _, folder in index:GetChildren() do
        if folder.Name:find("knit") then
          local path = folder:FindFirstChild("knit")
          if path then
            local svc = path:FindFirstChild("Services") and path.Services:FindFirstChild("BallService")
            if svc then
              local folderRF = svc:FindFirstChild("RF")
              if folderRF then return folderRF:FindFirstChild(name) end
            end
          end
        end
      end
      return nil
    end)
    return ok2 and rf2 or nil
  end
  local function resolve(v)
    local part = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart", true)
    if not part then return nil end
    local id = v:GetAttribute("ServerId")
      or part:GetAttribute("ServerId")
      or v:GetAttribute("Id")
      or part:GetAttribute("Id")
      or tonumber(v.Name:sub(13))
    if id then return part, id end
    return nil
  end
  local function track(v)
    if string.find(v.Name, "CLIENT_BALL_", 1, true) == 1 then
      balls[v] = true
    end
  end
  local function fullScan()
    lastScan = tick()
    for _, v in workspace:GetDescendants() do track(v) end
  end
  local function getBall()
    for v in balls do
      if v.Parent and v:IsDescendantOf(workspace) then
        local part, id = resolve(v)
        if part then return part, id end
      else
        balls[v] = nil
      end
    end
    if tick() - lastScan > 1 then
      fullScan()
      return getBall()
    end
    return nil, 0
  end
  local function getHRP()
    local c = player.Character
    return c and c:FindFirstChild("HumanoidRootPart")
  end
  local function setCF(hrp, cf) hrp.CFrame = cf end
  function F.stop()
    F.token = nil
    if F.hb then
      pcall(function() F.hb:Disconnect() end)
      F.hb = nil
    end
    for _, c in ipairs(F.conns) do pcall(function() c:Disconnect() end) end
    F.conns = {}
    table.clear(balls)
    if F.gui then
      pcall(function() F.gui:Destroy() end)
      F.gui = nil
    end
  end
  function F.start()
    if F.token then return end
    local token = {}
    F.token = token
    local CreateHitbox = getRF("CreateHitbox")
    local Interact = getRF("Interact")
    local Jump = getRF("Jump")
    local UpdateTilt = getRF("UpdateTilt")
    print("[INIT] CreateHitbox:", CreateHitbox and "FOUND" or "MISSING")
    print("[INIT] Interact:", Interact and "FOUND" or "MISSING")
    print("[INIT] Jump:", Jump and "FOUND" or "MISSING")
    print("[INIT] UpdateTilt:", UpdateTilt and "FOUND" or "MISSING")
    table.clear(balls)
    fullScan()
    F.conns = {
      workspace.DescendantAdded:Connect(track),
      workspace.DescendantRemoving:Connect(function(v) balls[v] = nil end),
    }
    local sg = Instance.new("ScreenGui")
    sg.Name = P.RandName()
    sg.ResetOnSpawn = false
    P.SafeParent(sg)
    F.gui = sg
    pcall(function() P.TrackGui(sg) end)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(0, 150, 0, 175)
    f.Position = UDim2.new(0.05, 0, 0.3, 0)
    f.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
    f.BorderSizePixel = 0
    f.Active = true
    f.Draggable = true
    f.Parent = sg
    local function mkTog(y, txt)
      local b = Instance.new("TextButton")
      b.Size = UDim2.new(0, 65, 0, 24)
      b.Position = UDim2.new(0, 8, 0, y)
      b.BackgroundColor3 = Color3.fromRGB(55, 55, 55)
      b.Text = txt .. " OFF"
      b.TextColor3 = Color3.new(1, 1, 1)
      b.TextSize = 12
      b.Font = Enum.Font.SourceSansBold
      b.Parent = f
      local on = false
      b.MouseButton1Click:Connect(function()
        on = not on
        b.Text = txt .. " " .. (on and "ON" or "OFF")
        b.BackgroundColor3 = on and Color3.fromRGB(0, 140, 0) or Color3.fromRGB(55, 55, 55)
      end)
      return function() return on end
    end
    local tpOn = mkTog(8, "TP")
    local blkOn = mkTog(36, "BALL")
    local spikeOn = mkTog(64, "SPIKE")
    local jumpOn = mkTog(92, "JUMP")
    local tb = Instance.new("TextBox")
    tb.Size = UDim2.new(0, 134, 0, 24)
    tb.Position = UDim2.new(0, 8, 0, 122)
    tb.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    tb.Text = "0.05"
    tb.PlaceholderText = "interval"
    tb.TextColor3 = Color3.new(1, 1, 1)
    tb.TextSize = 13
    tb.Font = Enum.Font.SourceSans
    tb.ClearTextOnFocus = false
    tb.Parent = f
    local jumpState = false
    local lastPrint = 0
    local function say(...)
      if tick() - lastPrint > 1 then
        print(...)
        lastPrint = tick()
      end
    end
    F.hb = RunService.Heartbeat:Connect(function()
      if F.token ~= token or not tpOn() then return end
      local ball = getBall()
      local hrp = getHRP()
      if ball and hrp then
        pcall(setCF, hrp, ball.CFrame)
      end
    end)
    task.spawn(function()
      while F.token == token do
        local waitT = math.max(tonumber(tb.Text) or 0.05, MIN_INTERVAL)
        local doBlock, doSpike, doJump = blkOn(), spikeOn(), jumpOn()
        if doBlock or doSpike or doJump then
          local ball, bid = getBall()
          local hrp = getHRP()
          local cam = workspace.CurrentCamera
          local look = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
          local move = hrp and hrp.CFrame.LookVector or Vector3.zero
          local okT, t = pcall(workspace.GetServerTimeNow, workspace)
          local ts = (okT and type(t) == "number") and t or tick()
          if doBlock then
            if bid == 0 or not ball then
              say("[BLOCK] No BID / ball found")
            elseif not CreateHitbox or not Interact then
              say("[BLOCK] Missing remote(s)")
            else
              say("[BLOCK] Using BallId:", bid)
              local tilt = Vector3.new(0, 1, 0)
              local key = "Block" .. math.random(1000000, 9999999)
              pcall(CreateHitbox.InvokeServer, CreateHitbox, {
                BallId = bid,
                Charge = 1,
                Key = key,
                ClientTimestamp = ts,
                Move = "Block",
              })
              pcall(Interact.InvokeServer, Interact, {
                Charge = 1,
                Move = "Block",
                SpecialCharge = 0,
                TiltDirection = tilt,
                BallId = bid,
                MoveDirection = move,
                Key = key,
                From = "Client",
                LookVector = look,
                Timestamp = ts,
                ClientCanRunSpecial = false,
                CustomClient = {},
              })
              if UpdateTilt then
                pcall(UpdateTilt.InvokeServer, UpdateTilt, tilt)
              end
            end
          end
          if doSpike then
            if bid == 0 or not ball then
              say("[SPIKE] No BID / ball found")
            elseif not Interact then
              say("[SPIKE] Missing Interact remote")
            else
              say("[SPIKE] Using BallId:", bid)
              local realTilt = Vector3.new(look.X, 1, look.Z)
              pcall(Interact.InvokeServer, Interact, {
                Charge = 1,
                Move = "Spike",
                SpecialCharge = 0,
                TiltDirection = realTilt,
                LookVector = look,
                MoveDirection = move,
                ClientCanRunSpecial = false,
                From = "Client",
                Timestamp = ts,
                BallId = bid,
                CustomClient = {},
              })
              if UpdateTilt then
                pcall(UpdateTilt.InvokeServer, UpdateTilt, realTilt)
              end
            end
          end
          if doJump and Jump then
            jumpState = not jumpState
            pcall(Jump.InvokeServer, Jump, jumpState)
          end
        end
        task.wait(waitT)
      end
    end)
  end
  table.insert(P.UnloadHooks, F.stop)
end
do
  local P = P
  local UIS = game:GetService("UserInputService")
  local Stats = game:GetService("Stats")
  local Players = game:GetService("Players")
  local function readPing()
    local perf = Stats:FindFirstChild("PerformanceStats")
    if perf then
      for _, n in ipairs({ "NetworkPing", "Ping" }) do
        local item = perf:FindFirstChild(n)
        if item then
          local ok, v = pcall(function() return item:GetValue() end)
          if ok and type(v) == "number" then return v end
        end
      end
    end
    local ok, v = pcall(function() return Players.LocalPlayer:GetNetworkPing() * 1000 end)
    if ok and type(v) == "number" then return v end
  end
  local H = {}
  P.PingHud = H
  local gui, label, stroke, conns
  local pos = UDim2.new(1, -10, 0, 10)
  function H.hide()
    if conns then
      for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
      conns = nil
    end
    if gui then pcall(function() gui:Destroy() end) end
    gui, label, stroke = nil, nil, nil
  end
  function H.show()
    if gui then return end
    local theme = v174.Theme or P.mkTheme()
    local g = Instance.new("ScreenGui")
    g.Name = P.RandName()
    g.ResetOnSpawn = false
    g.DisplayOrder = 999
    local l = Instance.new("TextLabel")
    l.AnchorPoint = Vector2.new(1, 0)
    l.Position = pos
    l.AutomaticSize = Enum.AutomaticSize.X
    l.Size = UDim2.fromOffset(0, 18)
    l.BackgroundColor3 = theme.Sunken
    l.BackgroundTransparency = 0.15
    l.BorderSizePixel = 0
    l.Active = true
    l.Font = Enum.Font.GothamBold
    l.TextSize = 11
    l.TextColor3 = theme.AccentSoft
    l.Text = "-- ms"
    l.Parent = g
    Instance.new("UICorner", l).CornerRadius = UDim.new(1, 0)
    local pad = Instance.new("UIPadding", l)
    pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
    local s = Instance.new("UIStroke", l)
    s.Thickness = 1
    s.Color = theme.Line
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    P.SafeParent(g)
    pcall(function() P.TrackGui(g) end)
    gui, label, stroke = g, l, s
    local drag, start, orig
    conns = {
      l.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
          drag, start, orig = true, i.Position, l.Position
          i.Changed:Connect(function()
            if i.UserInputState == Enum.UserInputState.End then drag = false end
          end)
        end
      end),
      UIS.InputChanged:Connect(function(i)
        if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
          local d = i.Position - start
          pos = UDim2.new(orig.X.Scale, orig.X.Offset + d.X, orig.Y.Scale, orig.Y.Offset + d.Y)
          l.Position = pos
        end
      end),
    }
    task.spawn(function()
      while gui == g do
        local v = readPing()
        l.Text = v and (math.floor(v + 0.5) .. " ms") or "-- ms"
        task.wait(0.5)
      end
    end)
  end
  if v174.ThemeListeners then
    table.insert(v174.ThemeListeners, function(theme)
      if not label then return end
      label.BackgroundColor3 = theme.Sunken
      label.TextColor3 = theme.AccentSoft
      stroke.Color = theme.Line
    end)
  end
  table.insert(P.UnloadHooks, H.hide)
end
v546.PingGroup = v545.Misc:AddRightGroupbox("Ping")
v546.PingGroup:AddToggle("pinghud", {
  Text = "Ping display",
  Tooltip = "Small draggable ping counter on screen",
  Default = true,
  Callback = function(value)
    if value then P.PingHud.show() else P.PingHud.hide() end
  end,
})
v546.FarmGroup = v545.Misc:AddLeftGroupbox("Auto Farm")
v546.FarmGroup:AddToggle("autofarm", {
  Risk = true,
  Text = "Auto Farm",
  Tooltip = "Abre o painel do farm (TP / BALL / SPIKE / JUMP) e roda o loop. Desligar fecha tudo",
  Default = false,
  Callback = function(value)
    if value then
      P.AutoFarm.start()
    else
      P.AutoFarm.stop()
    end
  end,
})
v546.MiscStyleGroup = v545.Misc:AddLeftGroupbox("Auto Style Spin")
v546.MiscStyleGroup:AddToggle("autostyle", {
  Text = "Auto Style Spin",
  Tooltip = "Auto spin until target style obtained",
  Default = false,
  Callback = function(value167)
    v213 = value167
    if value167 then
      f130()
    end
  end,
})
v546.MiscStyleGroup:AddDropdown("spintype", {
  Values = { "Normal", "Lucky" },
  Default = "Normal",
  Text = "Spin Type",
  Callback = function(value168) v217 = value168 end,
})
v546.MiscStyleGroup:AddInput("targetstyle", {
  Default = "",
  Text = "Target Style (Type manually)",
  Placeholder = "Sanju",
  Callback = function(value169) v215 = { value169 } end,
})
v546.MiscStyleGroup:AddDropdown("stylelist", {
  Values = {
    "Ronin", "Hidari", "Jinko", "Timeskip Hinto", "Timeskip Kyamo", "Akuto", "Taichou", "Sanju",
    "Mikage", "Kazana", "Timeskip Okazu", "Kisuki", "Bakuri", "Kyamo", "Okazu", "Hirakumi",
    "Kozai", "Azmei", "Uchikai", "Yokai", "Yogan", "Sazuroku", "Kyoshin", "Yomosuke", "Oyatsu",
    "Tsuchiro", "Imaezi", "Tonkura", "Ninyoku", "Hinto", "Hakochi", "Yakisukai", "Sagumi",
    "Koshoti",
  },
  Default = "Ronin",
  Text = "Style List (Select to auto-fill)",
  Callback = function(value170)
    options.targetstyle:SetValue(value170)
    v215 = { value170 }
  end,
})
v546.MiscAbilityGroup = v545.Misc:AddRightGroupbox("Auto Ability Spin")
v546.MiscAbilityGroup:AddToggle("autoabilityspin", {
  Text = "Auto Ability Spin",
  Tooltip = "Auto spin until target ability obtained",
  Default = false,
  Callback = function(value171)
    v214 = value171
    if value171 then
      f118()
    end
  end,
})
v546.MiscAbilityGroup:AddDropdown("abilityspintype", {
  Values = { "Normal", "Lucky" },
  Default = "Normal",
  Text = "Ability Spin Type",
  Callback = function(value172) v218 = value172 end,
})
v546.MiscAbilityGroup:AddInput("targetability", {
  Default = "",
  Text = "Target Ability (Type manually)",
  Placeholder = "Shield Breaker",
  Callback = function(value173) v216 = { value173 } end,
})
v546.MiscAbilityGroup:AddDropdown("abilitylist", {
  Values = {
    "Shield Breaker", "Magnetic Pull", "Lead Feet", "Extra Touch", "Godly", "Redirection Jump",
    "Curve Spike", "Divine Strength", "Legendary", "Steel Block", "Zero Gravity Set", "Rare",
    "Boom Jump", "Moonball", "Common", "Super Sprint", "Team Spirit", "Rolling Thunder",
  },
  Default = "Shield Breaker",
  Text = "Ability List (Select to auto-fill)",
  Callback = function(value174)
    options.targetability:SetValue(value174)
    v216 = { value174 }
  end,
})
do
  v546.GameJoinGroup = v545.GameJoin:AddLeftGroupbox("Game Modes")
  for index90, value176 in ipairs({
    { "Chaos Mode", "ChaosMode" }, { "1v1 Mini Map", "OnesMini" }, { "2v2 Ranked", "Twos" },
    { "3v3 Ranked", "Threes" }, { "4v4 Ranked", "Fours" }, { "6v6 Ranked", "Sixes" },
    { "Training", "Training" },
  }) do
    local Value176 = value176
    v546.GameJoinGroup:AddButton({
      Text = Value176[1],
      Func = function()
        v174:Notify("Joining " .. Value176[1] .. "...")
        local RF_12 = replicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit.Services.PartyService.RF
        local requestTeleport
        if RF_12 then
          requestTeleport = RF_12:FindFirstChild("RequestTeleport")
          if requestTeleport then
            pcall(function()
              requestTeleport:InvokeServer(Value176[2])
              v174:Notify("Joined " .. Value176[1] .. "!")
            end)
          end
        end
      end,
    })
  end
  v546.AppearGroup = v545["UI Settings"]:AddLeftGroupbox("Appearance")
  v546.AppearGroup:AddSlider("NoirTransparency", {
    Text = "Menu Transparency",
    Default = 0,
    Min = 0,
    Max = 80,
    Rounding = 0,
    Callback = function(value) v174:SetTransparency(value / 100) end,
  })
  local AddLeftGroupbox = v545["UI Settings"]:AddLeftGroupbox("Menu")
  AddLeftGroupbox:AddToggle("KeybindMenuOpen", {
    Default = v174.KeybindFrame.Visible,
    Text = "Open Keybind Menu",
    Callback = function(value177) v174.KeybindFrame.Visible = value177 end,
  })
  AddLeftGroupbox:AddDropdown("NotificationSide", {
    Values = { "Left", "Right" },
    Default = "Right",
    Text = "Notification Side",
    Callback = function(value178) v174:SetNotifySide(value178) end,
  })
  AddLeftGroupbox:AddDropdown("DPIDropdown", {
    Values = { "50%", "75%", "100%", "125%", "150%", "175%", "200%" },
    Default = "100%",
    Text = "DPI Scale",
    Callback = function(value179) v174:SetDPIScale((tonumber((value179:gsub("%%", ""))))) end,
  })
  AddLeftGroupbox:AddSlider("UICornerSlider", {
    Text = "Corner Radius",
    Default = v174.CornerRadius,
    Min = 0,
    Max = 20,
    Rounding = 0,
    Callback = function(value180) noirHUBWindow:SetCornerRadius(value180) end,
  })
  AddLeftGroupbox:AddDivider()
  AddLeftGroupbox:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", {
    Default = "RightShift",
    NoUI = true,
    Text = "Menu keybind",
  })
  do
    local P = P
    AddLeftGroupbox:AddLabel("Hide All bind"):AddKeyPicker("hideallbind", {
      Default = "End",
      NoUI = true,
      Mode = "Toggle",
      Text = "Hide All",
      Callback = function() pcall(P.ToggleHidden) end,
    })
    AddLeftGroupbox:AddButton("Hide All", function() pcall(P.ToggleHidden) end)
  end
  AddLeftGroupbox:AddButton("Unload", function() task.spawn(function() v174:Unload() end) end)
  v174.ToggleKeybind = options.MenuKeybind
end
do
  local P = P
  P.UnloadHooks = P.UnloadHooks or {}
  local InfoTab = v545.Info
  local alive = true
  local conns = {}
  local guis = {}
  table.insert(P.UnloadHooks, function()
    alive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    for _, g in ipairs(guis) do pcall(function() g:Destroy() end) end
  end)
  local function num(id, default)
    local o = options[id]
    if o and tonumber(o.Value) then return tonumber(o.Value) end
    return default
  end
  local function flag(id, default)
    local o = toggles[id]
    if o then return o.Value and true or false end
    return default
  end
  local function rgb(prefix, d)
    return Color3.fromRGB(
      math.clamp(num(prefix .. "_r", d[1]), 0, 255),
      math.clamp(num(prefix .. "_g", d[2]), 0, 255),
      math.clamp(num(prefix .. "_b", d[3]), 0, 255)
    )
  end
  local shortKey = {
    LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Bksp",
    Space = "Space", Insert = "Ins", Delete = "Del", PageUp = "PgUp", PageDown = "PgDn",
    One = "1", Two = "2", Three = "3", Four = "4", Five = "5",
    Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
  }
  local function keyText(k)
    return shortKey[k] or k
  end
  local function keyRows()
    local rows = {}
    for id, o in pairs(options) do
      if type(o) == "table" and o.Type == "KeyPicker" and id ~= "MenuKeybind"
        and not o.NoUI and o.Value and o.Value ~= "" then
        rows[#rows + 1] = { left = tostring(o.Label or id), right = keyText(o.Value) }
      end
    end
    table.sort(rows, function(a, b) return a.left < b.left end)
    return rows
  end
  local ignoreToggle = { KeybindMenuOpen = true }
  local function funcRows()
    local rows = {}
    for id, t in pairs(toggles) do
      if type(t) == "table" and t.Value and not ignoreToggle[id]
        and string.sub(id, 1, 5) ~= "info_" then
        rows[#rows + 1] = { left = tostring(t.Label or id), right = "ON" }
      end
    end
    table.sort(rows, function(a, b) return a.left < b.left end)
    return rows
  end
  local function makeBox(cfg)
    local id = cfg.id
    local gui = Instance.new("ScreenGui")
    gui.Name = tostring(v176) .. "_" .. id
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 9998
    if type(hidegui) == "function" then pcall(hidegui, gui) end
    if not gui.Parent then gui.Parent = localPlayer2:WaitForChild("PlayerGui") end
    guis[#guis + 1] = gui
    pcall(function() P.TrackGui(gui) end)
    local frame = Instance.new("Frame")
    frame.Name = "Box"
    frame.Active = true
    frame.AutomaticSize = Enum.AutomaticSize.Y
    frame.Size = UDim2.fromOffset(150, 0)
    frame.Position = cfg.pos
    frame.BorderSizePixel = 0
    frame.Visible = false
    frame.Parent = gui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1
    stroke.Transparency = 0.65
    stroke.Parent = frame
    local scale = Instance.new("UIScale")
    scale.Parent = frame
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 8)
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    pad.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 5)
    layout.Parent = frame
    local header = Instance.new("Frame")
    header.BackgroundTransparency = 1
    header.Size = UDim2.new(1, 0, 0, 16)
    header.LayoutOrder = 1
    header.Parent = frame
    local bar = Instance.new("Frame")
    bar.BorderSizePixel = 0
    bar.Size = UDim2.fromOffset(3, 14)
    bar.Position = UDim2.fromOffset(0, 1)
    bar.Parent = header
    local barCorner = Instance.new("UICorner")
    barCorner.CornerRadius = UDim.new(1, 0)
    barCorner.Parent = bar
    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.fromOffset(10, 0)
    title.Size = UDim2.new(1, -10, 1, 0)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = cfg.title
    title.Parent = header
    local line = Instance.new("Frame")
    line.BorderSizePixel = 0
    line.Size = UDim2.new(1, 0, 0, 1)
    line.BackgroundTransparency = 0.55
    line.LayoutOrder = 2
    line.Parent = frame
    local list = Instance.new("Frame")
    list.BackgroundTransparency = 1
    list.AutomaticSize = Enum.AutomaticSize.Y
    list.Size = UDim2.new(1, 0, 0, 0)
    list.LayoutOrder = 3
    list.Parent = frame
    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 3)
    listLayout.Parent = list
    local nameLabels, accentLabels = {}, {}
    local lastSig
    local function render()
      local rows = cfg.getRows()
      local parts = {}
      for i, r in ipairs(rows) do parts[i] = r.left .. "|" .. r.right end
      local sig = table.concat(parts, "\n")
      if sig == lastSig then return end
      lastSig = sig
      for _, c in ipairs(list:GetChildren()) do
        if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end
      end
      nameLabels, accentLabels = {}, {}
      if #rows == 0 then
        local empty = Instance.new("TextLabel")
        empty.BackgroundTransparency = 1
        empty.Size = UDim2.new(1, 0, 0, 14)
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 11
        empty.TextXAlignment = Enum.TextXAlignment.Left
        empty.Text = cfg.empty
        empty.Parent = list
        nameLabels[#nameLabels + 1] = empty
        return
      end
      for i, r in ipairs(rows) do
        local row = Instance.new("Frame")
        row.BackgroundTransparency = 1
        row.Size = UDim2.new(1, 0, 0, 15)
        row.LayoutOrder = i
        row.Parent = list
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.new(1, -40, 1, 0)
        l.Font = Enum.Font.GothamMedium
        l.TextSize = 11
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.Text = r.left
        l.Parent = row
        nameLabels[#nameLabels + 1] = l
        local k = Instance.new("TextLabel")
        k.BackgroundTransparency = 1
        k.AnchorPoint = Vector2.new(1, 0)
        k.Position = UDim2.new(1, 0, 0, 0)
        k.Size = UDim2.new(0, 40, 1, 0)
        k.Font = Enum.Font.GothamBold
        k.TextSize = 11
        k.TextXAlignment = Enum.TextXAlignment.Right
        k.Text = r.right
        k.Parent = row
        accentLabels[#accentLabels + 1] = k
      end
    end
    local dragging, dragStart, startPos
    conns[#conns + 1] = frame.InputBegan:Connect(function(input)
      if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = frame.Position
        input.Changed:Connect(function()
          if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
      end
    end)
    conns[#conns + 1] = userInputService.InputChanged:Connect(function(input)
      if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        local view = gui.AbsoluteSize
        local x = math.clamp(startPos.X.Offset + d.X, 0, math.max(0, view.X - 40))
        local y = math.clamp(startPos.Y.Offset + d.Y, 0, math.max(0, view.Y - 30))
        frame.Position = UDim2.fromOffset(x, y)
      end
    end)
    local box = { frame = frame, startPos = cfg.pos }
    function box.resetPos() frame.Position = cfg.pos end
    task.spawn(function()
      local lastRender = 0
      while alive and not v174.Unloaded and gui.Parent do
        local show = flag("info_" .. id .. "_show", false)
        frame.Visible = show
        if show then
          local accent = rgb("info_" .. id .. "_acc", { 235, 235, 235 })
          local bg = rgb("info_" .. id .. "_bg", { 8, 8, 8 })
          local txt = rgb("info_" .. id .. "_txt", { 240, 240, 240 })
          frame.BackgroundColor3 = bg
          frame.BackgroundTransparency = math.clamp(num("info_" .. id .. "_alpha", 12), 0, 95) / 100
          scale.Scale = math.clamp(num("info_" .. id .. "_scale", 100), 50, 200) / 100
          stroke.Color = accent
          bar.BackgroundColor3 = accent
          line.BackgroundColor3 = accent
          title.TextColor3 = txt
          if os.clock() - lastRender > 0.2 then
            lastRender = os.clock()
            render()
          end
          for _, l in ipairs(nameLabels) do l.TextColor3 = txt end
          for _, k in ipairs(accentLabels) do k.TextColor3 = accent end
        end
        task.wait(0.03)
      end
    end)
    return box
  end
  local function buildControls(group, id, title, box)
    group:AddToggle("info_" .. id .. "_show", {
      Text = title,
      Tooltip = "Mostra a caixinha na tela (arraste para mover)",
      Default = false,
    })
    group:AddDivider()
    local function trio(key, label, d)
      group:AddSlider("info_" .. id .. "_" .. key .. "_r", { Text = label .. " - R", Default = d[1], Min = 0, Max = 255, Rounding = 0 })
      group:AddSlider("info_" .. id .. "_" .. key .. "_g", { Text = label .. " - G", Default = d[2], Min = 0, Max = 255, Rounding = 0 })
      group:AddSlider("info_" .. id .. "_" .. key .. "_b", { Text = label .. " - B", Default = d[3], Min = 0, Max = 255, Rounding = 0 })
    end
    trio("acc", "Destaque", { 235, 235, 235 })
    trio("bg", "Fundo", { 8, 8, 8 })
    trio("txt", "Texto", { 240, 240, 240 })
    group:AddDivider()
    group:AddSlider("info_" .. id .. "_alpha", {
      Text = "Transparencia do fundo", Default = 12, Min = 0, Max = 95, Rounding = 0, Suffix = "%",
    })
    group:AddSlider("info_" .. id .. "_scale", {
      Text = "Tamanho", Default = 100, Min = 50, Max = 200, Rounding = 0, Suffix = "%",
    })
    group:AddButton({
      Text = "Resetar posicao",
      Func = function() box.resetPos() end,
    })
  end
  local kb = makeBox({
    id = "keybinds", title = "Key Binds", pos = UDim2.fromOffset(24, 140),
    getRows = keyRows, empty = "Nenhuma key definida",
  })
  local fe = makeBox({
    id = "funcs", title = "Functions Enabled", pos = UDim2.fromOffset(24, 320),
    getRows = funcRows, empty = "Nenhuma ativa",
  })
  do
    local bannerGroup = InfoTab:AddLeftGroupbox("Noir Menu")
    do
      local lbl = bannerGroup:AddLabel("")
      local li = lbl.Instance
      li.Text = ""
      li.AutomaticSize = Enum.AutomaticSize.None
      li.Size = UDim2.new(1, 0, 0, 112)
      li.BackgroundColor3 = v174.Theme.Sunken
      li.BackgroundTransparency = 0
      local corner = Instance.new("UICorner")
      corner.CornerRadius = UDim.new(0, 8)
      corner.Parent = li
      local img = Instance.new("ImageLabel")
      img.Size = UDim2.fromScale(1, 1)
      img.BackgroundTransparency = 1
      img.BorderSizePixel = 0
      img.ScaleType = Enum.ScaleType.Fit
      P.bindImage(img)
      img.Parent = li
    end
  end
  buildControls(InfoTab:AddLeftGroupbox("Key Binds"), "keybinds", "Key Binds", kb)
  buildControls(InfoTab:AddRightGroupbox("Functions Enabled"), "funcs", "Functions Enabled", fe)
  local AbilityGroup = InfoTab:AddLeftGroupbox("Ability ESP")
  AbilityGroup:AddToggle("abilityesp", {
    Text = "Ability ESP",
    Tooltip = "Barra de habilidade ao lado dos inimigos + aviso quando estiver pronta",
    Default = false,
    Callback = function(value)
      local ae = P.AbilityEsp
      ae.notify = function(msg) v174:Notify(msg) end
      ae.enabled = value
      if value then
        ae.start()
      else
        ae.stop()
      end
    end,
  })
  AbilityGroup:AddSlider("abilityesp_barwidth", {
    Text = "Bar Width", Default = 9, Min = 4, Max = 40, Rounding = 0,
    Callback = function(v) P.AbilityEsp.barWidth = v P.AbilityEsp.refresh() end,
  })
  AbilityGroup:AddSlider("abilityesp_barheight", {
    Text = "Bar Height", Default = 56, Min = 20, Max = 200, Rounding = 0,
    Callback = function(v) P.AbilityEsp.barHeight = v P.AbilityEsp.refresh() end,
  })
  AbilityGroup:AddSlider("abilityesp_namesize", {
    Text = "Name Size", Default = 11, Min = 8, Max = 30, Rounding = 0,
    Callback = function(v) P.AbilityEsp.nameSize = v P.AbilityEsp.refresh() end,
  })
end
do
  for _, k in ipairs({ "share_send", "share_see", "ballmarker", "fav_effects", "fav_random_effects", "fav_cards", "fav_random_cards", "effectselect", "effectselectsearch", "scoreeffect", "randomeffect", "tshanimation", "hidarianimation", "kazanabluejump", "kazanawhitejump", "share_send", "share_see", "cardselect", "cardselectsearch", "playercard", "randomcard", "ballskinselect", "ballskinselectsearch", "autoapplyball", "randomball", "jerseyselect", "jerseyselectsearch", "autoapplyjersey", "hubvisual", "hubsize", "item_arrow" }) do
    v174.AutosaveSkip[k] = true
  end
  for _, k in ipairs({ "characterlines", "linethickness", "linecolor", "hubvisual", "hubsize", "customprotect", "customprotectname", "customprotecttitle", "abilityesp", "abilityesp_barwidth", "abilityesp_barheight", "abilityesp_namesize", "NoirTheme", "NoirTransparency", "NotificationSide", "DPIDropdown", "UICornerSlider", "KeybindMenuOpen", "MenuKeybind" }) do
    v174.AutosaveOnly[k] = true
  end
  v174:SetConfigFolder("NoirMenu")
  v174:BuildConfigSection(v545["UI Settings"])
  do
    local P = P
    local H = v546.Hub
    local FILE = "NoirMenu/hubsave.json"
    local rfile = rawget(_G, "readfile") or readfile
    local wfile = rawget(_G, "writefile") or writefile
    local isf = rawget(_G, "isfile") or isfile
    local isd = rawget(_G, "isfolder") or isfolder
    local mkd = rawget(_G, "makefolder") or makefolder
    local UIS = game:GetService("UserInputService")
    local TABOK = { Effects = true, Cards = true, Balls = true, Jerseys = true, Name = true, Extras = true, Config = true }
    local MISCOK = { fps = true, vname = true, winstreak = true, noshake = true, antipull = true, nograv = true }
    P.HubHideKey = "Home"
    P.HubKeyListening = false
    local loadedPos
    if type(rfile) == "function" and type(wfile) == "function" then
      local okr, raw = pcall(function()
        if isf and not isf(FILE) then return nil end
        return rfile(FILE)
      end)
      if okr and type(raw) == "string" and raw ~= "" then
        local okd, d = pcall(httpService.JSONDecode, httpService, raw)
        if okd and type(d) == "table" then
          for k, items in pairs(type(d.sel) == "table" and d.sel or {}) do
            if H.sel[k] and type(items) == "table" then
              H.sel[k] = {}
              for _, it in ipairs(items) do
                if type(it) == "table" and type(it.name) == "string" then
                  H.sel[k][#H.sel[k] + 1] = { name = it.name, pct = tonumber(it.pct) or 0 }
                end
              end
            end
          end
          for k in pairs(H.stats) do
            if type(d.stats) == "table" and type(d.stats[k]) == "string" then H.stats[k] = d.stats[k] end
          end
          if type(d.vn) == "table" then
            if type(d.vn.name) == "string" then H.vn.name = d.vn.name end
            if type(d.vn.title) == "string" then H.vn.title = d.vn.title:gsub("<[^>]->", "") end
          end
          if type(d.misc) == "table" then
            for k, v in pairs(d.misc) do
              if MISCOK[k] and type(v) == "boolean" then H.misc[k] = v end
            end
            H.restoredMisc = true
          end
          if tonumber(d.alpha) then H.alpha = math.clamp(tonumber(d.alpha), 0, 0.7) end
          if type(d.tab) == "string" and TABOK[d.tab] then H.tab = d.tab end
          if type(d.hideKey) == "string" then P.HubHideKey = d.hideKey end
          if tonumber(d.scale) then
            H.setScale(tonumber(d.scale))
            pcall(function() options.hubsize:SetValue(math.floor(H.scale * 100 + 0.5)) end)
          end
          if type(d.pos) == "table" and #d.pos == 4 then
            loadedPos = { tonumber(d.pos[1]) or 1, tonumber(d.pos[2]) or -334, tonumber(d.pos[3]) or 0, tonumber(d.pos[4]) or 14 }
            H.pendingPos = loadedPos
          end
        end
      end
    end
    local origStart = H.start
    function H.start()
      origStart()
      if H.popIn then pcall(H.popIn) end
      if H.pendingPos and H.main then
        local p = H.pendingPos
        pcall(function() H.main.Position = UDim2.new(p[1], p[2], p[3], p[4]) end)
        H.pendingPos = nil
        if H.clamp then pcall(H.clamp) end
      end
    end
    local function snapshot()
      local s = {
        sel = {}, stats = {}, vn = {}, misc = {},
        alpha = H.alpha, scale = H.scale,
        tab = H.tab, hideKey = P.HubHideKey or "",
      }
      for k, items in pairs(H.sel) do
        s.sel[k] = {}
        for i, it in ipairs(items) do s.sel[k][i] = { name = it.name, pct = it.pct } end
      end
      for k, v in pairs(H.stats) do s.stats[k] = v end
      for k, v in pairs(H.vn) do s.vn[k] = v end
      for k, v in pairs(H.misc) do if type(v) == "boolean" then s.misc[k] = v end end
      if H.main and H.main.Parent then
        local p = H.main.Position
        s.pos = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }
      elseif loadedPos then
        s.pos = loadedPos
      end
      return s
    end
    local last
    do
      local ok, enc = pcall(httpService.JSONEncode, httpService, snapshot())
      if ok then last = enc end
    end
    local function step()
      if v174.Unloaded or type(wfile) ~= "function" then return end
      local ok, enc = pcall(httpService.JSONEncode, httpService, snapshot())
      if not ok or enc == last then return end
      if mkd and isd and not isd("NoirMenu") then pcall(mkd, "NoirMenu") end
      if pcall(wfile, FILE, enc) then last = enc end
    end
    P.HubSaveFlush = step
    if type(wfile) == "function" then
      task.spawn(function()
        while not v174.Unloaded do
          task.wait(2)
          if v174.Unloaded then break end
          pcall(step)
        end
      end)
    end
    local hk = UIS.InputBegan:Connect(function(i, gp)
      if gp or v174.Unloaded or P.HubKeyListening then return end
      if os.clock() - (P.HubKeyJustSet or 0) < 0.3 then return end
      local key = P.HubHideKey
      if not key or key == "" then return end
      if i.UserInputType ~= Enum.UserInputType.Keyboard or i.KeyCode.Name ~= key then return end
      if UIS:GetFocusedTextBox() then return end
      pcall(P.ToggleHidden)
    end)
    table.insert(P.UnloadHooks, function() pcall(function() hk:Disconnect() end) end)
  end
  v174.Booting = true
  pcall(function() v174:LoadAutosave() end)
  pcall(function() v174:LoadAutoloadConfig() end)
  pcall(function() P.LoadFloatPos() end)
  v174.Booting = false
  pcall(function() v174:StartAutosave() end)
  do
    local P = P
    local env = (type(getgenv) == "function" and getgenv()) or _G
    local hooks = P.UnloadHooks
    local destroyGuis = P.DestroyAllGuis
    local setHidden = P.SetHidden
    local mySession = {}
    local origUnload = v174.Unload
    local running = false
    P.Session = mySession
    function v174:Unload()
      if running then return end
      running = true
      pcall(function() if v174.AutosaveStep then v174.AutosaveStep() end end)
      pcall(function() if P.HubSaveFlush then P.HubSaveFlush() end end)
      v174.Unloaded = true
      pcall(setHidden, false)
      local H = v546 and v546.Hub
      pcall(function() if H then H.on = false end end)
      for _, tg in pairs(toggles) do
        pcall(function() if tg.Value then tg:SetValue(false) end end)
      end
      if H then
        pcall(H.stop)
        pcall(function() if H.gui then H.gui:Destroy() end end)
        pcall(function() for _, c in pairs(H.hookConns or {}) do c:Disconnect() end end)
      end
      for _, hook in ipairs(hooks or {}) do pcall(hook) end
      local session = env.NOIR_SESSION
      if type(session) == "table" and type(session.unload) == "function" then
        pcall(session.unload)
      end
      pcall(origUnload, v174)
      pcall(destroyGuis)
      if H then
        for k in pairs(H) do H[k] = nil end
      end
      _G.NOIR_WINDOW = nil
      if env.NOIR_SESSION == session then env.NOIR_SESSION = nil end
      if P.Session == mySession then
        for k in pairs(P) do P[k] = nil end
        if getgenv()[key] == P then getgenv()[key] = nil end
      end
    end
  end
  local function f132()
    local LocalPlayer_2 = players.LocalPlayer
    local NOIR_WINDOW = _G.NOIR_WINDOW
    local ScreenGui_7 = Instance.new("ScreenGui")
    ScreenGui_7.Name = P.RandName()
    ScreenGui_7.ResetOnSpawn = false
    ScreenGui_7.IgnoreGuiInset = true
    ScreenGui_7.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    ScreenGui_7.DisplayOrder = 9999
    P.SafeParent(ScreenGui_7)
    pcall(function() P.TrackGui(ScreenGui_7) end)
    local ImageButton = Instance.new("ImageButton")
    ImageButton.Size = UDim2.new(0, 55, 0, 55)
    ImageButton.Position = UDim2.new(0.01, 0, 0.5, -27.5)
    ImageButton.BackgroundColor3 = v174.Theme.Shell
    ImageButton.BackgroundTransparency = 0.15
    ImageButton.BorderSizePixel = 0
    ImageButton.Selectable = false
    ImageButton.ZIndex = 9999
    ImageButton.Image = P.image
    ImageButton.ImageTransparency = 0.1
    ImageButton.ScaleType = Enum.ScaleType.Crop
    ImageButton.Parent = ScreenGui_7
    pcall(function() P.bindImage(ImageButton) end)
    local UICorner_9 = Instance.new("UICorner")
    UICorner_9.CornerRadius = UDim.new(1, 0)
    UICorner_9.Parent = ImageButton
    local UIStroke = Instance.new("UIStroke")
    UIStroke.Color = v174.Theme.Accent
    UIStroke.Thickness = 2
    UIStroke.Transparency = 0.3
    UIStroke.Parent = ImageButton
    local UIGradient = Instance.new("UIGradient")
    UIGradient.Color = ColorSequence.new({
      ColorSequenceKeypoint.new(0, v174.Theme.Accent),
      ColorSequenceKeypoint.new(0.5, v174.Theme.AccentSoft),
      ColorSequenceKeypoint.new(1, v174.Theme.Accent),
    })
    UIGradient.Rotation = 45
    UIGradient.Parent = UIStroke
    table.insert(v174.ThemeListeners, function(theme)
      ImageButton.BackgroundColor3 = theme.Shell
      UIStroke.Color = theme.Accent
      UIGradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, theme.Accent),
        ColorSequenceKeypoint.new(0.5, theme.AccentSoft),
        ColorSequenceKeypoint.new(1, theme.Accent),
      })
    end)
    local v560 = false
    local position20, position21
    ImageButton.InputBegan:Connect(function(input11)
      if input11.UserInputType == Enum.UserInputType.MouseButton1
        or input11.UserInputType == Enum.UserInputType.Touch then
        v560 = true
        position20 = input11.Position
        position21 = ImageButton.Position
        input11.Changed:Connect(function()
          if input11.UserInputState == Enum.UserInputState.End then
            v560 = false
          end
        end)
      end
    end)
    ImageButton.InputChanged:Connect(function(input12)
      if v560
        and (input12.UserInputType == Enum.UserInputType.MouseMovement
          or input12.UserInputType == Enum.UserInputType.Touch) then
        local v561 = input12.Position - position20
        ImageButton.Position = UDim2.new(
          position21.X.Scale, position21.X.Offset + v561.X, position21.Y.Scale,
          position21.Y.Offset + v561.Y
        )
      end
    end)
    local function clampButton()
      if v560 or not ImageButton.Parent then return end
      local view = ScreenGui_7.AbsoluteSize
      if view.X < 1 or view.Y < 1 then return end
      local size = ImageButton.AbsoluteSize
      local topLeft = ImageButton.AbsolutePosition - ScreenGui_7.AbsolutePosition
      local margin = 6
      local nx = math.clamp(topLeft.X, margin, math.max(margin, view.X - size.X - margin))
      local ny = math.clamp(topLeft.Y, margin, math.max(margin, view.Y - size.Y - margin))
      if math.abs(nx - topLeft.X) > 0.5 or math.abs(ny - topLeft.Y) > 0.5 then
        local pos = ImageButton.Position
        ImageButton.Position = UDim2.new(
          pos.X.Scale, pos.X.Offset + (nx - topLeft.X), pos.Y.Scale,
          pos.Y.Offset + (ny - topLeft.Y)
        )
      end
    end
    ImageButton.InputEnded:Connect(function(input13)
      if input13.UserInputType == Enum.UserInputType.MouseButton1
        or input13.UserInputType == Enum.UserInputType.Touch then
        task.defer(clampButton)
      end
    end)
    task.spawn(function()
      while ImageButton.Parent do
        clampButton()
        task.wait(0.25)
      end
    end)
    ImageButton.MouseEnter:Connect(function()
      ImageButton.ImageTransparency = 0
      UIStroke.Transparency = 0
      ImageButton.BackgroundTransparency = 0.05
    end)
    ImageButton.MouseLeave:Connect(function()
      ImageButton.ImageTransparency = 0.1
      UIStroke.Transparency = 0.3
      ImageButton.BackgroundTransparency = 0.15
    end)
    local v562 = true
    ImageButton.MouseButton1Click:Connect(function()
      v562 = not v562
      if NOIR_WINDOW and NOIR_WINDOW.Instance then
        NOIR_WINDOW.Instance.Visible = v562
      end
      ImageButton.ImageTransparency = v562 and 0.1 or 0.7
      UIStroke.Transparency = v562 and 0.3 or 0.8
      ImageButton.BackgroundTransparency = v562 and 0.15 or 0.6
    end)
    return ImageButton
  end
  do
    local TAB_ORDER = {
      "Main", "Character", "Visuals", "Changers", "Misc", "GameJoin", "Info", "UI Settings",
    }
    local LAYOUT = {
      Main = {
        left = { "Spike Settings", "Auto Corner", "Auto Counter" },
        right = { "Max Serve", "Hitbox Settings" },
      },
      Character = {
        left = { "Attributes", "Air Movement" },
        right = { "Movement Skills" },
      },
      Visuals = {
        left = { "Noir Effects", "Ability ESP" },
        right = { "Ball Prediction", "ESP Line", "Protection", "Friend Sync" },
      },
      Changers = {
        left = { "Score Effect", "Player Card" },
        right = { "Ball Changer", "Jersey Changer" },
      },
      Misc = {
        left = { "Auto Farm", "Auto Style Spin", "Auto Ability Spin" },
        right = { "Performance", "Data", "Ping" },
      },
      GameJoin = {
        left = { "Game Modes" },
        right = {},
      },
      Info = {
        left = { "Noir Menu", "Key Binds" },
        right = { "Functions Enabled" },
      },
      ["UI Settings"] = {
        left = { "Appearance", "Menu" },
        right = { "Configuration" },
      },
    }
    local function columns(tab)
      if tab.Left and tab.Right then return tab.Left, tab.Right end
      local cols = {}
      for _, c in ipairs(tab.Page:GetChildren()) do
        if c:IsA("ScrollingFrame") then cols[#cols + 1] = c end
      end
      table.sort(cols, function(x, y) return x.Position.X.Scale < y.Position.X.Scale end)
      return cols[1], cols[2]
    end
    local function groupTitle(frame)
      for _, c in ipairs(frame:GetChildren()) do
        if c:IsA("Frame") and c.LayoutOrder == 0 then
          local lbl = c:FindFirstChildOfClass("TextLabel")
          if lbl then return lbl.Text end
        end
      end
    end
    local ok, err = pcall(function()
      local found = {}
      for _, tab in pairs(v545) do
        local l, r = columns(tab)
        for _, col in ipairs({ l, r }) do
          for _, fr in ipairs(col:GetChildren()) do
            if fr:IsA("Frame") then
              local t = groupTitle(fr)
              if t and not found[t] then found[t] = fr end
            end
          end
        end
      end
      local placed = {}
      for _, t in ipairs({ "Painel Rapido", "Random Favorites", "Custom Protect" }) do
        if found[t] then found[t].Visible = false; placed[found[t]] = true end
      end
      for tabKey, spec in pairs(LAYOUT) do
        local tab = v545[tabKey]
        if tab then
          local l, r = columns(tab)
          for side, list in pairs({ [l] = spec.left, [r] = spec.right }) do
            for i, title in ipairs(list) do
              local fr = found[title]
              if fr then
                fr.Parent = side
                fr.LayoutOrder = i
                placed[fr] = true
              end
            end
          end
        end
      end
      for _, fr in pairs(found) do
        if not placed[fr] then fr.LayoutOrder = 1000 + fr.LayoutOrder end
      end
      for i, key in ipairs(TAB_ORDER) do
        local tab = v545[key]
        if tab and tab.Button then tab.Button.LayoutOrder = i end
      end
    end)
    if not ok then warn("[NoirMenu] layout: " .. tostring(err)) end
  end
  f132()
  v174:Notify("Noir Menu loaded successfully!")
  task.spawn(function()
    local t = toggles and toggles.pinghud
    if t and t.Value then P.PingHud.show() end
  end)
  task.spawn(function() while task.wait(30) do local ok,s=pcall(function() return game:HttpGet("https://raw.githubusercontent.com/Tediokk/Noir-Menu/main/status.txt?t="..os.time()) end) if ok and type(s)=="string" and s:lower():match("^%s*off") then game:GetService("Players").LocalPlayer:Kick("Script em manutenção. Volte mais tarde!") break end end end)
end
