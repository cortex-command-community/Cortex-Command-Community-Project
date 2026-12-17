function OnMessage(self, message)
	if message == "RefineryAssault_S4TankBlownUp" then
		self.blowUpTimer = Timer();
		self.randTime = math.random(600, 750);
	end
end

function Create(self)
	self.GibSound = nil;
	self.MissionCritical = true;
	
	--A deleted MO's memory goes to the next MO of its class, so the doors are kept by UniqueID.
	self.doorsTable = {};
	for actor in MovableMan.Actors do
		if actor.PresetName == "Refinery Objective Blast Door Opening" then
			table.insert(self.doorsTable, actor.UniqueID);
		end
	end
end

function Update(self)
	if self.blowUpTimer and self.blowUpTimer:IsPastSimMS(self.randTime) then
		self.MissionCritical = false;
		self:GibThis();
		local activity = ActivityMan:GetActivity();
		activity:SendMessage("RefineryAssault_S4DoorsBlownUp");
		for k, doorID in pairs(self.doorsTable) do
			local door = MovableMan:FindObjectByUniqueID(doorID);
			-- one of these 2 extra tanks will blow up earlier, we expect a validmo check to fail on one of em
			if MovableMan:ValidMO(door) then
				ToMOSRotating(door):GibThis();
			end
		end
	end
end