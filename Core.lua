local _, ns = ...
MurlocRPGDB = MurlocRPGDB or {}
MurlocRPGGlobalDB = MurlocRPGGlobalDB or {}
local G = {}
ns.Game = G
local SAVE_VERSION = 8
ns.SAVE_SLOTS = 4
ns.DEFAULT_NAME = "Murk"
function ns.Sound(key)
	if SOUNDKIT and PlaySound and SOUNDKIT[key] then pcall(PlaySound, SOUNDKIT[key]) end
end

local function UpgradeDB()
	if MurlocRPGDB.version == 7 and MurlocRPGDB.class then
		local old = {}
		for k, v in pairs(MurlocRPGDB) do
			old[k] = v
		end

		old.version = nil
		old.name = ns.DEFAULT_NAME
		wipe(MurlocRPGDB)
		MurlocRPGDB.slots = {old}
	elseif MurlocRPGDB.version ~= SAVE_VERSION then
		wipe(MurlocRPGDB)
	end
end

function G:Init()
	if type(MurlocRPGDB) ~= "table" then MurlocRPGDB = {} end
	if type(MurlocRPGGlobalDB) ~= "table" then MurlocRPGGlobalDB = {} end
	if MurlocRPGGlobalDB.uiScale == nil and MurlocRPGDB.uiScale ~= nil then MurlocRPGGlobalDB.uiScale = MurlocRPGDB.uiScale end
	MurlocRPGDB.uiScale = nil
	if MurlocRPGGlobalDB.minimapButton == nil then MurlocRPGGlobalDB.minimapButton = true end
	ns:InitLanguage({
		getDB = function() return MurlocRPGGlobalDB end,
		key = "LANGUAGE",
		onChange = function()
			if ns.UI and ns.UI.RefreshLanguage then ns.UI:RefreshLanguage() end
		end
	})
	UpgradeDB()
	MurlocRPGDB.version = SAVE_VERSION
	if type(MurlocRPGDB.slots) ~= "table" then MurlocRPGDB.slots = {} end
	for i = 1, ns.SAVE_SLOTS do
		if type(MurlocRPGDB.slots[i]) ~= "table" then MurlocRPGDB.slots[i] = {} end
	end

	ns.SetUserScale(self:UIScale())
	self:SelectSlot(MurlocRPGDB.slot or 1)
end

function G:UIScale()
	return MurlocRPGGlobalDB.uiScale or 1
end

function G:SetUIScale(value)
	MurlocRPGGlobalDB.uiScale = value
	ns.SetUserScale(value)
end

function G:SelectSlot(index)
	index = math.max(1, math.min(ns.SAVE_SLOTS, index or 1))
	MurlocRPGDB.slot = index
	self.slot = index
	self.db = MurlocRPGDB.slots[index]
	self.battle = nil
	self.turnLocked = false
	self.victory = false
end

function G:SlotData(index)
	return MurlocRPGDB.slots and MurlocRPGDB.slots[index]
end

function G:SlotUsed(index)
	local slot = self:SlotData(index)
	return slot ~= nil and slot.class ~= nil
end

function G:SlotName(index)
	local slot = self:SlotData(index)
	return slot and slot.name or ns.DEFAULT_NAME
end

function G:DeleteSlot(index)
	local slot = self:SlotData(index)
	if not slot then return end
	wipe(slot)
	if index == self.slot then
		self.battle = nil
		self.turnLocked = false
		self.victory = false
	end
end

function G:Name()
	return self.db and self.db.name or ns.DEFAULT_NAME
end

function G:HasSave()
	return self.db ~= nil and self.db.class ~= nil
end

function G:NewGame(classId, hardcore, name)
	wipe(self.db)
	self.db.name = name and name ~= "" and name or ns.DEFAULT_NAME
	self.db.class = classId
	self.db.hardcore = hardcore and true or false
	self.db.kills = 0
	self.db.earned = 0
	self.db.level = 1
	self.db.xp = 0
	self.db.meat = 0
	self.db.supplies = {
		spiced_wolf_meat = 1
	}

	self.db.quest = "none"
	self.db.questIndex = 1
	self.db.questProgress = 0
	self.db.dquest = "none"
	self.db.dquestIndex = 1
	self.db.dquestProgress = 0
	self.db.talents = {}
	self.db.bag = {"worn_dagger"}
	self.db.equipped = {
		CHEST = "old_rag"
	}

	self.db.money = 0
	self.db.dead = false
	local s = self:Stats()
	self.db.hp = s.maxHP
	self.db.mp = s.maxMP
	self.battle = nil
	self.turnLocked = false
	self.victory = false
end

function G:Streak()
	return self.streak or 0
end

function G:StreakMult()
	return 1 + ns.STREAK_STEP * self:Streak()
end

function G:ResetStreak()
	self.streak = 0
end

function G:Hardcore()
	return self.db.hardcore and true or false
end

function G:AddKill()
	self.db.kills = (self.db.kills or 0) + 1
end

function G:QuestsDone()
	return math.max(0, (self.db.questIndex or 1) - 1) + math.max(0, (self.db.dquestIndex or 1) - 1)
end

function G:RunScore()
	return (self.db.level or 1) * 100 + self:QuestsDone() * 250 + (self.db.kills or 0) * 10 + math.floor((self.db.earned or 0) / 100)
end

function G:EndRun(killedBy, keep)
	local summary = {
		level = self.db.level or 1,
		xp = self.db.xp or 0,
		questsDone = self:QuestsDone(),
		questTotal = #ns.QUESTS + #ns.DUNGEON_QUESTS,
		kills = self.db.kills or 0,
		earned = self.db.earned or 0,
		killedBy = killedBy,
		score = self:RunScore(),
	}

	if not keep then wipe(self.db) end
	self.battle = nil
	self.turnLocked = false
	self.victory = false
	return summary
end

function G:DeleteSave()
	wipe(self.db)
	self.battle = nil
	self.turnLocked = false
	self.victory = false
end

function G:DisableHardcore()
	self.db.hardcore = false
	self.db.dead = true
end

function G:Resurrect()
	local s = self:Stats()
	self.db.dead = false
	self.db.hp = math.max(1, math.ceil(s.maxHP * 0.35))
	self.db.mp = math.ceil(s.maxMP * 0.35)
	ns.UI:Log(ns:Trans("LID_RESURRECTED"), 0.6, 0.9, 0.6)
	ns.Sound("IG_QUEST_LIST_COMPLETE")
end

function G:Class()
	return ns.CLASS_BY_ID[self.db.class]
end

function G:Mods()
	local m = {
		str = 0,
		stm = 0,
		int = 0,
		agi = 0,
		dmg = 0,
		crit = 0,
		armor = 0,
		regen = 0,
		cost = 0,
		lifesteal = 0
	}

	local class = self:Class()
	if not class then return m end
	local base = ns.BASE_STATS[self.db.class]
	if base then
		m.str = base.str
		m.stm = base.stm
		m.int = base.int
		m.agi = base.agi
	end

	if type(self.db.talents) == "table" then
		for treeIndex, tree in ipairs(class.trees) do
			local learned = self.db.talents[treeIndex]
			if type(learned) == "table" then
				for i in pairs(learned) do
					local talent = tree.talents[i]
					if talent and m[talent.stat] then m[talent.stat] = m[talent.stat] + talent.value end
				end
			end
		end
	end

	if type(self.db.equipped) == "table" then
		for _, slotKey in ipairs(ns.SLOT_ORDER) do
			local item = ns.ITEM_BY_ID[self.db.equipped[slotKey]]
			if item then
				for key, value in pairs(item.stats) do
					if m[key] then m[key] = m[key] + value end
				end
			end
		end
	end
	return m
end

function G:Weapon()
	return ns.ITEM_BY_ID[self:Equipped().MAINHAND]
end

function G:Stats()
	local level = self.db.level or 1
	local m = self:Mods()
	local dmgFactor = 1 + m.dmg / 100
	local weapon = self:Weapon()
	local wMin, wMax = 1, 2
	if weapon then
		wMin = weapon.stats.minDmg or 0
		wMax = weapon.stats.maxDmg or 0
	end

	local lowMult, highMult = 1, 1
	if weapon then
		lowMult = math.floor(m.str / 4) + 1
		highMult = math.floor(m.str / 4) + level
	end
	return {
		str = m.str,
		stm = m.stm,
		int = m.int,
		agi = m.agi,
		maxHP = ns.MaxHealth(m.stm, level),
		maxMP = ns.MaxMana(m.int),
		minDmg = math.max(1, math.floor(lowMult * wMin * dmgFactor + 0.5)),
		maxDmg = math.max(1, math.floor(highMult * wMax * dmgFactor + 0.5)),
		spellFactor = 1 + m.int / 100,
		crit = math.min(95, m.agi + m.crit),
		armor = m.armor,
		soak = math.floor(m.armor / ns.ARMOR_DIVISOR),
		regen = 2 + m.regen,
		lifesteal = m.lifesteal,
		costMod = math.max(0.4, 1 - m.cost / 100),
	}
end

function G:IsMaxLevel()
	return (self.db.level or 1) >= ns.MAX_LEVEL
end

function G:XPMax()
	return ns.XPToLevel(self.db.level or 1)
end

function G:Abilities()
	local class = self:Class()
	local list = {}
	if not class then return list end
	for _, a in ipairs(class.abilities) do
		if self.db.level >= a.level then list[#list + 1] = a end
	end
	return list
end

function G:AbilityCost(ability)
	return math.max(1, math.floor(ability.cost * self:Stats().costMod + 0.5))
end

function G:TalentSpent()
	local n = 0
	if type(self.db.talents) ~= "table" then return 0 end
	for _, tree in pairs(self.db.talents) do
		if type(tree) == "table" then
			for _ in pairs(tree) do
				n = n + 1
			end
		end
	end
	return n
end

function G:TreeSpent(treeIndex)
	local tree = self.db.talents and self.db.talents[treeIndex]
	local n = 0
	if type(tree) == "table" then
		for _ in pairs(tree) do
			n = n + 1
		end
	end
	return n
end

function G:TalentPoints()
	return (self.db.level or 1) - self:TalentSpent()
end

function G:HasTalent(treeIndex, talentIndex)
	local tree = self.db.talents and self.db.talents[treeIndex]
	return type(tree) == "table" and tree[talentIndex] == true
end

function G:CanLearn(treeIndex, talent)
	if self:HasTalent(treeIndex, talent.index) then return false, "known" end
	if self:TalentPoints() <= 0 then return false, "points" end
	if self:TreeSpent(treeIndex) < talent.tier - 1 then return false, "tier" end
	return true
end

function G:LearnTalent(treeIndex, talent)
	local ok, reason = self:CanLearn(treeIndex, talent)
	if not ok then
		if reason == "points" then
			ns.UI:Log(ns:Trans("LID_TALENT_NONE"), 1, 0.4, 0.4)
		elseif reason == "tier" then
			local tree = self:Class().trees[treeIndex]
			ns.UI:Log(format(ns:Trans("LID_TALENT_NEED"), talent.tier - 1, ns:Trans(tree.name)), 1, 0.4, 0.4)
		end
		return false
	end

	self.db.talents[treeIndex] = self.db.talents[treeIndex] or {}
	self.db.talents[treeIndex][talent.index] = true
	local s = self:Stats()
	self.db.hp = math.min(self.db.hp, s.maxHP)
	self.db.mp = math.min(self.db.mp, s.maxMP)
	ns.UI:Log(format(ns:Trans("LID_TALENT_LEARNED"), ns:Trans(talent.name)), 0.4, 0.8, 1)
	ns.Sound("IG_CHARACTER_INFO_TAB")
	return true
end

function G:ResetTalents()
	self.db.talents = {}
	local s = self:Stats()
	self.db.hp = math.min(self.db.hp, s.maxHP)
	self.db.mp = math.min(self.db.mp, s.maxMP)
	ns.UI:Log(ns:Trans("LID_TALENT_CLEARED"), 0.7, 0.7, 0.7)
end

function G:Bag()
	if type(self.db.bag) ~= "table" then self.db.bag = {} end
	return self.db.bag
end

function G:Equipped()
	if type(self.db.equipped) ~= "table" then self.db.equipped = {} end
	return self.db.equipped
end

function G:HasWeapon()
	return self:Equipped().MAINHAND ~= nil
end

function G:BagSize()
	local size = ns.BAG_SIZE
	local equipped = self:Equipped()
	for _, slotKey in ipairs(ns.BAG_SLOT_ORDER) do
		local item = ns.ITEM_BY_ID[equipped[slotKey]]
		if item then size = size + (item.stats.slots or 0) end
	end
	return size
end

function G:BagFull()
	return #self:Bag() >= self:BagSize()
end

function G:BagFits(removedId, addedItem, extraItems)
	local removed = ns.ITEM_BY_ID[removedId]
	local size = self:BagSize()
	if removed then size = size - (removed.stats.slots or 0) end
	if addedItem then size = size + (addedItem.stats.slots or 0) end
	return #self:Bag() + (extraItems or 0) <= size
end

function G:AddItem(itemId)
	if self:BagFull() then return false end
	tinsert(self:Bag(), itemId)
	self.db.newItems = (self.db.newItems or 0) + 1
	return true
end

function G:NewItems()
	return math.min(self.db.newItems or 0, #self:Bag())
end

function G:ClearNewItems()
	self.db.newItems = 0
end

function G:ClampVitals()
	local s = self:Stats()
	self.db.hp = math.min(self.db.hp or s.maxHP, s.maxHP)
	self.db.mp = math.min(self.db.mp or s.maxMP, s.maxMP)
end

function G:TargetSlot(item)
	local equipped = self:Equipped()
	if item.slotType == "BAG" then
		local weakest, weakestSlots
		for _, slotKey in ipairs(ns.BAG_SLOT_ORDER) do
			local current = ns.ITEM_BY_ID[equipped[slotKey]]
			if not current then return slotKey end
			local slots = current.stats.slots or 0
			if not weakestSlots or slots < weakestSlots then
				weakest = slotKey
				weakestSlots = slots
			end
		end
		return weakest
	end

	if item.slotType ~= "FINGER" then return item.slotType end
	if not equipped.FINGER1 then return "FINGER1" end
	if not equipped.FINGER2 then return "FINGER2" end
	return "FINGER1"
end

function G:Money()
	if type(self.db.money) ~= "number" then self.db.money = 0 end
	return self.db.money
end

function G:AddMoney(copper)
	local gain = math.max(0, math.floor(copper or 0))
	self.db.money = self:Money() + gain
	self.db.earned = (self.db.earned or 0) + gain
end

function G:CanAfford(copper)
	return self:Money() >= copper
end

function G:Supplies()
	if type(self.db.supplies) ~= "table" then self.db.supplies = {} end
	return self.db.supplies
end

function G:SupplyCount(id)
	return self:Supplies()[id] or 0
end

function G:AddSupply(id, count)
	local supplies = self:Supplies()
	supplies[id] = (supplies[id] or 0) + (count or 1)
end

function G:BuySupply(id)
	local supply = ns.CONSUMABLE_BY_ID[id]
	if not supply then return false end
	if not self:CanAfford(supply.value) then
		ns.UI:Log(format(ns:Trans("LID_SHOP_NO_MONEY"), ns:Trans(supply.name)), 1, 0.4, 0.4)
		return false
	end

	self.db.money = self:Money() - supply.value
	self:AddSupply(id, 1)
	ns.UI:Log(format(ns:Trans("LID_SHOP_BOUGHT"), ns:Trans(supply.name), ns.MoneyText(supply.value)), 0.8, 0.8, 0.8)
	ns.Sound("IG_BACKPACK_OPEN")
	return true
end

function G:ShopStock()
	local list = {}
	for _, itemId in ipairs(ns.VENDOR_STOCK) do
		local item = ns.ITEM_BY_ID[itemId]
		if item and item.level <= (self.db.level or 1) + 2 then list[#list + 1] = item end
	end

	for _, entry in ipairs(ns.VENDOR_BAGS) do
		local item = ns.ITEM_BY_ID[entry.id]
		if item and (self.db.level or 1) >= entry.level then list[#list + 1] = item end
	end
	return list
end

function G:Buy(itemId)
	local item = ns.ITEM_BY_ID[itemId]
	if not item then return false end
	if not self:CanAfford(item.value) then
		ns.UI:Log(format(ns:Trans("LID_SHOP_NO_MONEY"), ns.ItemLink(item)), 1, 0.4, 0.4)
		return false
	end

	if not self:AddItem(item.id) then
		ns.UI:Log(ns:Trans("LID_BAG_FULL"), 1, 0.4, 0.4)
		return false
	end

	self.db.money = self:Money() - item.value
	ns.UI:Log(format(ns:Trans("LID_SHOP_BOUGHT"), ns.ItemLink(item), ns.MoneyText(item.value)), 0.8, 0.8, 0.8)
	ns.Sound("IG_BACKPACK_OPEN")
	return true
end

function G:Sell(bagIndex)
	local bag = self:Bag()
	local item = ns.ITEM_BY_ID[bag[bagIndex]]
	if not item then return false end
	if item.value <= 0 then
		ns.UI:Log(format(ns:Trans("LID_SHOP_WORTHLESS"), ns.ItemLink(item)), 1, 0.4, 0.4)
		return false
	end

	tremove(bag, bagIndex)
	self:AddMoney(item.value)
	ns.UI:Log(format(ns:Trans("LID_SHOP_SOLD"), ns.ItemLink(item), ns.MoneyText(item.value)), 0.8, 0.8, 0.8)
	ns.Sound("IG_BACKPACK_OPEN")
	return true
end

function G:Equip(bagIndex)
	local bag = self:Bag()
	local item = ns.ITEM_BY_ID[bag[bagIndex]]
	if not item then return false end
	if self.db.level < item.level then
		ns.UI:Log(format(ns:Trans("LID_ITEM_LEVEL"), item.level), 1, 0.4, 0.4)
		return false
	end

	local slotKey = self:TargetSlot(item)
	local equipped = self:Equipped()
	local previous = equipped[slotKey]
	if item.slotType == "BAG" and not self:BagFits(previous, item) then
		ns.UI:Log(ns:Trans("LID_BAG_KEEP"), 1, 0.4, 0.4)
		return false
	end

	tremove(bag, bagIndex)
	equipped[slotKey] = item.id
	if previous then tinsert(bag, previous) end
	self:ClampVitals()
	ns.UI:Log(format(ns:Trans("LID_ITEM_EQUIPPED"), ns.ItemLink(item)), 0.8, 0.8, 0.8)
	ns.Sound("IG_BACKPACK_OPEN")
	return true
end

function G:Unequip(slotKey)
	local equipped = self:Equipped()
	local item = ns.ITEM_BY_ID[equipped[slotKey]]
	if not item then return false end
	if self:BagFull() then
		ns.UI:Log(ns:Trans("LID_BAG_FULL"), 1, 0.4, 0.4)
		return false
	end

	if item.slotType == "BAG" and not self:BagFits(item.id, nil, 1) then
		ns.UI:Log(ns:Trans("LID_BAG_KEEP"), 1, 0.4, 0.4)
		return false
	end

	equipped[slotKey] = nil
	tinsert(self:Bag(), item.id)
	self:ClampVitals()
	ns.UI:Log(format(ns:Trans("LID_ITEM_UNEQUIPPED"), ns.ItemLink(item)), 0.8, 0.8, 0.8)
	return true
end

function G:DestroyItem(bagIndex)
	local bag = self:Bag()
	local item = ns.ITEM_BY_ID[bag[bagIndex]]
	if not item then return false end
	tremove(bag, bagIndex)
	ns.UI:Log(format(ns:Trans("LID_ITEM_DESTROYED"), ns.ItemLink(item)), 0.7, 0.7, 0.7)
	return true
end

function G:Restore()
	local s = self:Stats()
	self.db.hp = s.maxHP
	self.db.mp = s.maxMP
end

function G:AddXP(amount)
	local db = self.db
	if self:IsMaxLevel() then return end
	db.xp = db.xp + amount
	while not self:IsMaxLevel() and db.xp >= self:XPMax() do
		db.xp = db.xp - self:XPMax()
		db.level = db.level + 1
		self:Restore()
		ns.UI:Log(format(ns:Trans("LID_LEVELUP"), db.level), 1, 0.85, 0.2)
		ns.UI:Log(ns:Trans("LID_POINT_GAINED"), 0.4, 0.8, 1)
		ns.Sound("IG_CHARACTER_INFO_TAB")
		local class = self:Class()
		if class then
			for _, a in ipairs(class.abilities) do
				if a.level == db.level then ns.UI:Log(format(ns:Trans("LID_LEARNED"), ns:Trans(a.name)), 0.4, 0.8, 1) end
			end
		end
	end

	if self:IsMaxLevel() then
		db.xp = 0
		ns.UI:Log(ns:Trans("LID_AT_MAX"), 0.7, 0.7, 0.7)
	end
end

function G:QuestTrack(track)
	return ns.QUEST_TRACKS[track] or ns.QUEST_TRACKS.main
end

function G:QuestIndex(track)
	local t = self:QuestTrack(track)
	local i = self.db[t.index]
	if type(i) ~= "number" or i < 1 then
		i = 1
		self.db[t.index] = i
	end
	return i
end

function G:CurrentQuest(track)
	local t = self:QuestTrack(track)
	return t.list[self:QuestIndex(track)]
end

function G:QuestActive(track)
	return self.db[self:QuestTrack(track).state] == "active"
end

function G:QuestProgress(track)
	local q = self:CurrentQuest(track)
	if not q then return 0 end
	if q.kind == "meat" then return math.min(self.db.meat or 0, q.need) end
	return math.min(self.db[self:QuestTrack(track).progress] or 0, q.need)
end

function G:QuestReady(track)
	local q = self:CurrentQuest(track)
	return q ~= nil and self:QuestActive(track) and self:QuestProgress(track) >= q.need
end

function G:QuestUnlocked(track)
	local t = self:QuestTrack(track)
	local level = self.db.level or 1
	if t.elite and level < ns.DUNGEON_LEVEL then return false end
	local q = self:CurrentQuest(track)
	return q ~= nil and level >= (q.level or 1)
end

function G:QuestAvailable(track)
	return not self:QuestActive(track) and self:QuestUnlocked(track)
end

function G:QuestKill(track, enemyId)
	local q = self:CurrentQuest(track)
	if not q or not self:QuestActive(track) then return end
	if q.kind == "kill" then
		if q.enemy ~= enemyId then return end
	elseif q.kind ~= "hunt" then
		return
	end

	local t = self:QuestTrack(track)
	self.db[t.progress] = math.min((self.db[t.progress] or 0) + 1, q.need)
end

function G:GiveQuestReward(q)
	self:AddMoney(q.money or 0)
	ns.UI:Log(format(ns:Trans("LID_Q_REWARD"), q.xp), 0.4, 1, 0.4)
	if q.money and q.money > 0 then ns.UI:Log(format(ns:Trans("LID_Q_REWARD_MONEY"), ns.MoneyText(q.money)), 0.9, 0.85, 0.5) end
	if q.supply then
		local supply = ns.CONSUMABLE_BY_ID[q.supply.id]
		if supply then
			self:AddSupply(supply.id, q.supply.count)
			ns.UI:Log(format(ns:Trans("LID_Q_REWARD_SUPPLY"), q.supply.count, ns:Trans(supply.name)), 0.9, 0.85, 0.5)
		end
	end

	if q.item then
		local item = ns.ITEM_BY_ID[q.item]
		if item then
			if self:AddItem(item.id) then
				ns.UI:Log(format(ns:Trans("LID_Q_REWARD_ITEM"), ns.ItemLink(item)), 0.9, 0.85, 0.5)
			else
				ns.UI:Log(ns:Trans("LID_BAG_FULL"), 1, 0.4, 0.4)
			end
		end
	end

	self:AddXP(q.xp)
end

function G:AcceptQuest(track)
	if not self:QuestAvailable(track) then return false end
	local t = self:QuestTrack(track)
	local q = self:CurrentQuest(track)
	self.db[t.state] = "active"
	self.db[t.progress] = 0
	ns.UI:Log(ns.QuestText(q, "OFFER"), 1, 0.85, 0.2)
	ns.UI:Log(format(ns:Trans("LID_Q_ACCEPTED"), ns.QuestText(q, "NAME")), 0.4, 1, 0.4)
	ns.Sound("IG_QUEST_LIST_OPEN")
	ns.UI:Refresh()
	return true
end

function G:TurnInQuest(track)
	if not self:QuestReady(track) then return false end
	local t = self:QuestTrack(track)
	local q = self:CurrentQuest(track)
	if q.kind == "meat" then self.db.meat = self.db.meat - q.need end
	ns.UI:Log(ns.QuestText(q, "TURNIN"), 1, 0.85, 0.2)
	ns.Sound("IG_QUEST_LIST_COMPLETE")
	self:GiveQuestReward(q)
	self.db[t.progress] = 0
	self.db[t.index] = self:QuestIndex(track) + 1
	if t.list[self.db[t.index]] then
		self.db[t.state] = "ready"
	else
		self.db[t.state] = "all_done"
		ns.UI:Log(ns:Trans("LID_Q_ALL_DONE"), 0.6, 0.6, 0.6)
	end

	ns.UI:Refresh()
	return true
end

function G:Rest()
	self:Restore()
	ns.UI:Log(ns:Trans("LID_RESTED"), 0.6, 0.9, 0.6)
	ns.UI:Refresh()
end

SLASH_MURLOCRPG1 = "/murloc"
SLASH_MURLOCRPG2 = "/mrpg"
SLASH_MURLOCRPG3 = "/멀록"
SLASH_MURLOCRPG4 = "/鱼人"
SLASH_MURLOCRPG5 = "/魚人"
SLASH_MURLOCRPG6 = "/мурлок"
SlashCmdList["MURLOCRPG"] = function() ns.UI:Toggle() end
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_REGEN_DISABLED" then
		ns.UI:CombatHide()
		return
	end

	if event == "PLAYER_REGEN_ENABLED" then
		ns.UI:CombatShow()
		return
	end

	self:UnregisterEvent("PLAYER_LOGIN")
	ns:SetAddonOutput()
	ns:SetVersion()
	G:Init()
	ns.UI:Create()
	ns.UI:CreateMinimapIcon()
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	print(ns:Trans("LID_LOADED"))
end)
