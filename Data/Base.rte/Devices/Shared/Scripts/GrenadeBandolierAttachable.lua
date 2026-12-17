local modifyGrenadeCount = function(self, rootParent, numberOfGrenadesToAddOrRemove, doNotDeleteAttachableIfThereAreNoMoreGrenades)
	-- This is probably an unnecessary safety check, but it may be possible for some combination of replenish delays and replenish gui time limits to result in wonky behaviour, so it's best to be extra safe.
	if self.currentGrenadeCount < 0 then
		self.ToDelete = true;
		return;
	end

	self.currentGrenadeCount = self.infiniteGrenades and 1 or (self.currentGrenadeCount + numberOfGrenadesToAddOrRemove);
	self.Mass = self.bandolierMass + (self.grenadeMass * self.currentGrenadeCount);
	if rootParent then
		rootParent:SetNumberValue(self.bandolierKey, self.currentGrenadeCount);
		rootParent:SetGoldValue(rootParent:GetGoldValue(rootParent.ModuleID, 1, 1) + (self.grenadeObjectGoldValue * numberOfGrenadesToAddOrRemove));
	end

	if self.currentGrenadeCount <= 0 and not doNotDeleteAttachableIfThereAreNoMoreGrenades then
		self.ToDelete = true;
	end
end

-- Note: This function returns whether or not the replenished grenade was equipped.
local replenishGrenade = function(self, rootParent, forceEquipGrenade)
	rootParent:AddInventoryItem(self.grenadeObject:Clone());

	if forceEquipGrenade or self.grenadeReplenishDelay < 100 then
		self:modifyGrenadeCount(rootParent, -1);
		rootParent.UpperBodyState = AHuman.WEAPON_READY;
		-- Only actually equip the grenade if the root parent was previously holding one, or we're forcing it to equip it. This avoids issues when, for example, removing a grenade from the root parent's inventory via Lua.
		return (forceEquipGrenade or self.grenadePreviouslyHeldByRootParentID) and rootParent:EquipNamedDevice(self.grenadeTech, self.grenadeName, true);
	else
		self.grenadeReplenishGUITimer:Reset();
		self:modifyGrenadeCount(rootParent, -1, true);
	end
	return false;
end

function Create(self)
	self.modifyGrenadeCount = modifyGrenadeCount;
	self.replenishGrenade = replenishGrenade;

	self.DeleteWhenRemovedFromParent = true;

	local rootParent = self:GetRootParent();
	if not IsAHuman(rootParent) then
		self.ToDelete = true;
		return;
	end
	rootParent = ToAHuman(rootParent);
	--A deleted object's memory goes to the next object of its class, so the root parent and the grenade it held are found again by their UniqueIDs instead of kept.
	self.rootParentID = rootParent.UniqueID;
	self.isHumanTeam = ActivityMan:GetActivity():IsHumanTeam(rootParent.Team);

	self.grenadeName = self:GetStringValue("GrenadeName");
	self.grenadeTech = self:GetStringValue("GrenadeTech");

	local appropriateGrenadeCreateFunction = self:NumberValueExists("GrenadeIsThrownDevice") and CreateThrownDevice or CreateTDExplosive;
	self.grenadeObject = appropriateGrenadeCreateFunction(self.grenadeName, self.grenadeTech);

	self.bandolierName = self:GetStringValue("BandolierName");
	self.bandolierKey = self.grenadeTech .. "/" .. self.bandolierName;
	self.bandolierMass = self:GetNumberValue("BandolierMass");

	self.grenadeReplenishDelay = self:GetNumberValue("ReplenishDelay");
	self.grenadeReplenishTimer = Timer();
	self.grenadeReplenishTimer:SetSimTimeLimitMS(self.grenadeReplenishDelay);

	self.grenadeMass = self:GetNumberValue("GrenadeMass");
	self.grenadesPerBandolier = self:GetNumberValue("GrenadesPerBandolier");
	if self.grenadesPerBandolier == -1 then
		self.infiniteGrenades = true;
	end
	self.grenadeObjectGoldValue = self.grenadeObject:GetGoldValue(self.grenadeObject.ModuleID, 1, 1);

	self.currentGrenadeCount = rootParent:GetNumberValue(self.bandolierKey);
	local grenadesToAdd = self:NumberValueExists("GrenadesRemainingInBandolier") and self:GetNumberValue("GrenadesRemainingInBandolier") or self.grenadesPerBandolier;
	self:RemoveNumberValue("GrenadesRemainingInBandolier");
	self:modifyGrenadeCount(rootParent, self.currentGrenadeCount == 0 and grenadesToAdd or 0);

	self.grenadeAmmoIcon = CreateMOSParticle("Ammo Icon", "Base.rte");

	self.grenadeReplenishGUITimer = Timer();
	self.grenadeReplenishGUITimer:SetSimTimeLimitMS(1500);
	self.grenadeReplenishGUITimer.ElapsedSimTimeMS = self.grenadeReplenishGUITimer:GetSimTimeLimitMS() + 1000;
	self.grenadeReplenishIcon = self.grenadeObject;
	-- TODO maybe change sprite or at least sprite colour for refresh plus
	self.grenadeReplenishPlusIcon = CreateMOSParticle("Particle Heal Effect", "Base.rte");
	
	self.bandolierObjectForDropping = appropriateGrenadeCreateFunction(self.bandolierName, self.grenadeTech);
	
	local rootParentEquippedItemModuleAndPresetName = rootParent.EquippedItem ~= nil and rootParent.EquippedItem:GetModuleAndPresetName() or nil;
	if rootParentEquippedItemModuleAndPresetName ~= self.grenadeObject:GetModuleAndPresetName() then
		self:replenishGrenade(rootParent, true);
	end
end

function Update(self)
	local rootParent = self.rootParentID and MovableMan:FindObjectByUniqueID(self.rootParentID);
	
	if rootParent and IsAHuman(rootParent) then
		rootParent = ToAHuman(rootParent);

		if rootParent.Health <= 0 then
			return;
		end

		local rootParentController = rootParent:GetController();
		local rootParentEquippedItemModuleAndPresetName = rootParent.EquippedItem ~= nil and rootParent.EquippedItem:GetModuleAndPresetName() or nil;
		local rootParentIsHoldingGrenade = rootParentEquippedItemModuleAndPresetName == self.grenadeObject:GetModuleAndPresetName();

		-- If the root parent is holding a grenade bandolier, merge it and replace it with a grenade.
		if rootParentEquippedItemModuleAndPresetName == self.bandolierKey then
			local rootParentEquippedItem = rootParent.EquippedItem;
			rootParentEquippedItem:RemoveFromParent();
			local bandolierGrenadeCount = rootParentEquippedItem:NumberValueExists("GrenadesRemainingInBandolier") and rootParentEquippedItem:GetNumberValue("GrenadesRemainingInBandolier") or self.grenadesPerBandolier;
			self:modifyGrenadeCount(rootParent, bandolierGrenadeCount);
			rootParentIsHoldingGrenade = self:replenishGrenade(rootParent, true);
		end

		local rootParentHasGrenadeInInventory = false;

		-- Merge any grenades or grenade bandoliers in the root parent's inventory.
		if rootParent:HasObject(self.grenadeName) or rootParent:HasObject(self.bandolierName) then
			local rootParentHasGrenadeOrBandolierSoAnyCopiesCanBeMerged = rootParentIsHoldingGrenade;
			for inventoryItem in rootParent.Inventory do
				if inventoryItem:GetModuleAndPresetName() == self.bandolierKey or inventoryItem:GetModuleAndPresetName() == self.grenadeObject:GetModuleAndPresetName() then
					rootParentHasGrenadeInInventory = rootParentHasGrenadeInInventory or inventoryItem.PresetName == self.grenadeName;
					if not rootParentHasGrenadeOrBandolierSoAnyCopiesCanBeMerged then
						rootParentHasGrenadeOrBandolierSoAnyCopiesCanBeMerged = true;
					else
						self:modifyGrenadeCount(rootParent, inventoryItem.PresetName == self.bandolierName and self.grenadesPerBandolier or 1);
						rootParent:RemoveInventoryItem(self.grenadeTech, inventoryItem.PresetName);
					end
				end
			end
		end

		-- Draw the grenade ammo icon and text.
		if rootParent.HUDVisible and rootParentIsHoldingGrenade and rootParent:IsPlayerControlled() and not (rootParent.Jetpack and rootParent.Jetpack:IsEmitting()) then
			local distanceBetweenIconAndText = 2 + math.floor(self.grenadeAmmoIcon:GetSpriteWidth() * 0.5);
			local drawPosition = rootParent.AboveHUDPos + Vector(-distanceBetweenIconAndText, rootParentController:IsState(Controller.PIE_MENU_ACTIVE) and -1	 or 2);

			PrimitiveMan:DrawBitmapPrimitive(rootParentController.Player, drawPosition, self.grenadeAmmoIcon, math.pi, 0, true, true);
			drawPosition = drawPosition + Vector(distanceBetweenIconAndText, -self.grenadeAmmoIcon:GetSpriteHeight() * 0.5);
			PrimitiveMan:DrawTextPrimitive(rootParentController.Player, drawPosition, (self.infiniteGrenades and "Infinite" or tostring(self.currentGrenadeCount + 1)), true, 0);
		end

		-- Give the root parent a grenade if the timer is ready and they don't already have a copy of the grenade.
		if rootParentIsHoldingGrenade or rootParentHasGrenadeInInventory then
			self.grenadeReplenishTimer:Reset();
		elseif self.grenadeReplenishTimer:IsPastSimTimeLimit() then
			self:replenishGrenade(rootParent);
			self.grenadeReplenishTimer:Reset();
		end

		-- Draw grenade replenish icons, and delete the Attachable in the case where the icons are finished drawing and the current grenade count is <= 0, but the Attachable needed to stick around to draw the icons.
		if self.isHumanTeam and self.HUDVisible and not self.grenadeReplenishGUITimer:IsPastSimTimeLimit() then
			local grenadeReplenishIconPos = rootParent.AboveHUDPos + Vector(25, 24);
			PrimitiveMan:DrawBitmapPrimitive(rootParentController.Player, grenadeReplenishIconPos, self.grenadeReplenishIcon, math.pi, 0, true, true);
			PrimitiveMan:DrawBitmapPrimitive(rootParentController.Player, grenadeReplenishIconPos + Vector(self.grenadeReplenishIcon:GetSpriteWidth(), 0), self.grenadeReplenishPlusIcon, math.pi, 0, true, true);
		elseif self.currentGrenadeCount <= 0 and self.grenadeReplenishGUITimer:IsPastSimTimeLimit() then
			self.ToDelete = true;
		end
		
		self.grenadePreviouslyHeldByRootParentID = rootParentIsHoldingGrenade and rootParent.EquippedItem.UniqueID or nil;
	end
end

function Destroy(self)
	local rootParent = self.rootParentID and MovableMan:FindObjectByUniqueID(self.rootParentID);
	if rootParent then
		rootParent:RemoveNumberValue(self.bandolierKey);
	end
	if self.currentGrenadeCount > 0 then
		local bandolierPosition = self.Pos;
		local bandolierVel = self.Vel;
		local bandolierRotAngle = self.RotAngle;
		local bandolierAngularVel = self.AngularVel;
		
		local grenadePreviouslyHeldByRootParent = self.grenadePreviouslyHeldByRootParentID and MovableMan:FindObjectByUniqueID(self.grenadePreviouslyHeldByRootParentID);
		if MovableMan:ValidMO(grenadePreviouslyHeldByRootParent) and IsHeldDevice(grenadePreviouslyHeldByRootParent) and not ToHeldDevice(grenadePreviouslyHeldByRootParent):IsActivated() then
			grenadePreviouslyHeldByRootParent.ToDelete = true;
			self:modifyGrenadeCount(rootParent, 1);
			
			bandolierPosition = grenadePreviouslyHeldByRootParent.Pos;
			bandolierVel = grenadePreviouslyHeldByRootParent.Vel;
			bandolierRotAngle = grenadePreviouslyHeldByRootParent.RotAngle;
			bandolierAngularVel = grenadePreviouslyHeldByRootParent.AngularVel;
		end
		
		if self.currentGrenadeCount > 0 then
			self.bandolierObjectForDropping:SetNumberValue("GrenadesRemainingInBandolier", self.currentGrenadeCount);
			
			self.bandolierObjectForDropping.Pos = bandolierPosition;
			self.bandolierObjectForDropping.Vel = bandolierVel;
			self.bandolierObjectForDropping.RotAngle = bandolierRotAngle;
			self.bandolierObjectForDropping.AngularVel = bandolierAngularVel;
			
			self.bandolierObjectForDropping.Mass = self.bandolierMass + (self.grenadeMass * self.currentGrenadeCount);
			
			MovableMan:AddItem(self.bandolierObjectForDropping);
		end
	end
end