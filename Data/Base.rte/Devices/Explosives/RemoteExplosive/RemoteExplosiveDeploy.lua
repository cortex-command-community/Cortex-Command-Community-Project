function Create(self)
	self.alliedTeam = -1;
end

function Update(self)
	local parent = self:GetRootParent();
	if parent and IsAHuman(parent) then
		self.alliedTeam = ToAHuman(parent).Team;
		self.userID = parent.UniqueID;
	elseif self:IsActivated() then

		local explosive = CreateMOSRotating(self.PresetName .. " Active");
		explosive.Pos = self.Pos;
		explosive.Vel = self.Vel;
		explosive.RotAngle = self.Vel.AbsRadAngle + (self.HFlipped and math.pi * self.FlipFactor or 0);
		explosive.HFlipped = self.HFlipped;
		explosive.Sharpness = self.alliedTeam;
		MovableMan:AddParticle(explosive);

		--A deleted object's memory goes to the next object of its class, so the user is found again by its UniqueID instead of kept.
		local user = self.userID and MovableMan:FindObjectByUniqueID(self.userID);
		if user and IsAHuman(user) then
			user = ToAHuman(user);
			if user:IsPlayerControlled() then
				if not user:HasObject("Detonator") then
					user:AddInventoryItem(CreateHDFirearm("Base.rte/Detonator"));
				end
				if not user:EquipNamedDevice(self.PresetName, true) then
					user:EquipNamedDevice("Detonator", true);
				end
			else
				explosive:SetNumberValue("AutoDetonate", 1);
			end
		end
		self.ToDelete = true;
	else
		self.userID = nil;
	end
end